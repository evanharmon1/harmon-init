#!/usr/bin/env bash
# Prove that a source-declared formatter owns only provenance-managed skills.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
helper="$repo_root/template/scripts/skills-shfmt.sh"
scratch="$(mktemp -d -t skills-shfmt-XXXXXX)"
fixture="$scratch/repo"
trap 'rm -rf "$scratch"' EXIT

fail() {
    echo "test-skills-shfmt: $*" >&2
    exit 1
}

grep -Fq 'f2492d84c0608cccadabf7b1f94f0b669352f17c5d19ecac5f1418b6835f5e41' "$helper" ||
    fail "missing the trusted Linux amd64 producer formatter checksum"
grep -Fq '80d76b688845a088c186a33842ab92678de473535e8c4a52a8777d0c69bd435a' "$helper" ||
    fail "missing the trusted Linux arm64 producer formatter checksum"
grep -Fq '443074cbeda9421d3733e33f2600f918f92a0e3386dfd012379a7c933f06e89d' "$helper" ||
    fail "missing the trusted macOS amd64 producer formatter checksum"
grep -Fq 'f47c095e05b61181986ae2043ff5025b6b7232ac194a75f519ab3f8e364653a9' "$helper" ||
    fail "missing the trusted macOS arm64 producer formatter checksum"

bin="$fixture/bin"
mkdir -p "$bin" "$fixture/.claude/skills/universal/assets" "$fixture/.claude/skills/dev-flow-support/assets"
printf '%s\n' 'source:' '  repo: https://github.com/evanharmon1/harmon-devkit.git' '  ref: v0.79.1' \
    'categories: [universal]' 'dest: .claude/skills' >"$fixture/.skills-sync.yaml"
printf '%s\n' '# managed: universal, dev-flow-support' >"$fixture/.claude/skills/.SKILLS_PROVENANCE"
printf '%s\n' 3.15.0 >"$fixture/.claude/skills/dev-flow-support/assets/shfmt-version"
printf '%s\n' '#!/usr/bin/env bash' 'echo local' >"$fixture/local.sh"
printf '%s\n' '#!/usr/bin/env bash' 'echo managed' >"$fixture/.claude/skills/universal/assets/managed.sh"
git -C "$fixture" init -q
git -C "$fixture" add .

cat >"$bin/yq" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "${TEST_DEST:-.claude/skills}"
EOF
cat >"$bin/uname" <<'EOF'
#!/usr/bin/env bash
case "${1:-}" in
-s) printf '%s\n' Darwin ;;
-m) printf '%s\n' arm64 ;;
*) exit 2 ;;
esac
EOF
cat >"$bin/shfmt" <<'EOF'
#!/usr/bin/env bash
if [ "${1:-}" = --version ]; then
    printf '%s\n' v3.14.1
    exit 0
fi
printf 'local %s\n' "$*" >>"${SKILLS_SHFMT_CALLS:?}"
EOF
cat >"$bin/shfmt-3.15.0" <<'EOF'
#!/usr/bin/env bash
if [ "${1:-}" = --version ]; then
    printf '%s\n' v3.15.0
    exit 0
fi
printf 'producer %s\n' "$*" >>"${SKILLS_SHFMT_CALLS:?}"
EOF
chmod +x "$bin/yq" "$bin/uname" "$bin/shfmt" "$bin/shfmt-3.15.0"

calls="$fixture/calls"
: >"$calls"
(
    cd "$fixture"
    PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls" "$helper" check local.sh .claude/skills/universal/assets/managed.sh
)
expected_calls=$'local -d local.sh\nproducer -d .claude/skills/universal/assets/managed.sh'
[ "$(cat "$calls")" = "$expected_calls" ] ||
    fail "check did not split local and producer-owned files"

: >"$calls"
(
    cd "$fixture"
    PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls" "$helper" format local.sh .claude/skills/universal/assets/managed.sh
)
[ "$(cat "$calls")" = 'local -w local.sh' ] ||
    fail "format rewrote or skipped the wrong files"

(
    cd "$fixture"
    export PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls"
    mkdir "custom skills"
    cp -R .claude/skills "custom skills/tree"
    : >"$calls"
    TEST_DEST="./custom skills//./tree/" "$helper" check "custom skills/tree/universal/assets/managed.sh"
    [ "$(cat "$calls")" = 'producer -d custom skills/tree/universal/assets/managed.sh' ] ||
        fail "custom destination did not use the producer formatter"
    ln -s "$fixture" "$scratch/checkout-alias"
    : >"$calls"
    "$helper" format "$scratch/checkout-alias/.claude/skills/universal/assets/managed.sh"
    [ ! -s "$calls" ] || fail "rewrote a managed file through an absolute checkout alias"
    mkdir no-yq
    for tool in bash git shfmt; do
        ln -s "$(command -v "$tool")" "no-yq/$tool"
    done
    if PATH="$fixture/no-yq" "$helper" format "custom skills/tree/universal/assets/managed.sh" 2>missing-yq; then
        fail "accepted an unreadable destination without yq"
    fi
    grep -q 'yq is required' missing-yq || fail "wrong error for missing yq"
    [ ! -s "$calls" ] || fail "ran a formatter without yq"
    if TEST_DEST="./custom skills/../tree" "$helper" check local.sh; then
        fail "accepted traversal in a custom destination"
    fi
    printf 'invalid index' >bad-index
    if GIT_INDEX_FILE="$PWD/bad-index" "$helper" format; then
        fail "format silently accepted a broken Git index"
    fi
)

mkdir -p "$fixture/.agents/skills"
ln -s ../../.claude/skills/universal "$fixture/.agents/skills/universal"
: >"$calls"
(
    cd "$fixture"
    PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls" "$helper" format .agents/skills/universal/assets/managed.sh
)
[ ! -s "$calls" ] || fail "format followed an agent skill compatibility link and rewrote a managed file"

rm "$fixture/.claude/skills/dev-flow-support/assets/shfmt-version"
: >"$calls"
(
    cd "$fixture"
    PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls" "$helper" check local.sh .claude/skills/universal/assets/managed.sh
)
expected_calls='local -d local.sh .claude/skills/universal/assets/managed.sh'
[ "$(cat "$calls")" = "$expected_calls" ] ||
    fail "legacy skills without a marker did not use the consumer formatter"

printf '%s\n' 3.15.0 >"$fixture/.claude/skills/dev-flow-support/assets/shfmt-version"
printf '%s\n' '# managed: universal' >"$fixture/.claude/skills/.SKILLS_PROVENANCE"
: >"$calls"
if (
    cd "$fixture"
    PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls" "$helper" check local.sh .claude/skills/universal/assets/managed.sh
); then
    fail "accepted a producer marker outside the declared managed set"
fi
[ ! -s "$calls" ] || fail "ran a formatter before rejecting invalid provenance"

printf '%s\n' '# managed: universal, dev-flow-support' >"$fixture/.claude/skills/.SKILLS_PROVENANCE"
printf '%s\n' 9.9.9 >"$fixture/.claude/skills/dev-flow-support/assets/shfmt-version"
: >"$calls"
if (
    cd "$fixture"
    PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls" "$helper" check .claude/skills/universal/assets/managed.sh
); then
    fail "accepted an unpinned producer formatter version"
fi
[ ! -s "$calls" ] || fail "ran an unsupported producer formatter"

printf '%s\n' 3.15.0 >"$fixture/.claude/skills/dev-flow-support/assets/shfmt-version"
cat >"$bin/uname" <<'EOF'
#!/usr/bin/env bash
case "${1:-}" in
-s) printf '%s\n' Linux ;;
-m) printf '%s\n' x86_64 ;;
*) exit 2 ;;
esac
EOF
cat >"$bin/curl" <<'EOF'
#!/usr/bin/env bash
while [ "$#" -gt 0 ]; do
    case "$1" in
    --output) output="$2"; shift 2 ;;
    *) shift ;;
    esac
done
printf '%s\n' '#!/usr/bin/env bash' 'touch "${UNVERIFIED_EXECUTION:?}"' >"${output:?}"
EOF
cat >"$bin/sha256sum" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
chmod +x "$bin/uname" "$bin/curl" "$bin/sha256sum"
rm "$bin/shfmt-3.15.0"
unverified_execution="$fixture/unverified-execution"
if (
    cd "$fixture"
    PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls" UNVERIFIED_EXECUTION="$unverified_execution" \
        "$helper" check .claude/skills/universal/assets/managed.sh
); then
    fail "accepted a formatter whose download failed checksum verification"
fi
[ ! -e "$unverified_execution" ] || fail "executed a formatter before checksum verification"

# A platform sha256sum without the GNU options (macOS ships one) still
# verifies: the helper only asks a tool to hash the file. This stub rejects any
# option and answers a plain invocation with the pinned Linux amd64 digest, so
# a helper that passes --check fails here, and one that hashes and compares
# accepts the download and runs it.
cat >"$bin/curl" <<'EOF'
#!/usr/bin/env bash
while [ "$#" -gt 0 ]; do
    case "$1" in
    --output) output="$2"; shift 2 ;;
    *) shift ;;
    esac
done
printf '%s\n' '#!/usr/bin/env bash' 'printf "producer %s\n" "$*" >>"${SKILLS_SHFMT_CALLS:?}"' >"${output:?}"
EOF
cat >"$bin/sha256sum" <<'EOF'
#!/usr/bin/env bash
case "${1:-}" in
-*)
    echo 'usage: sha256sum [-bctwz] [files ...]' >&2
    exit 1
    ;;
esac
printf '%s  %s\n' f2492d84c0608cccadabf7b1f94f0b669352f17c5d19ecac5f1418b6835f5e41 "$1"
EOF
chmod +x "$bin/curl" "$bin/sha256sum"
: >"$calls"
(
    cd "$fixture"
    PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls" "$helper" check .claude/skills/universal/assets/managed.sh
) || fail "rejected a verified download when sha256sum lacks the GNU options"
[ "$(cat "$calls")" = 'producer -d .claude/skills/universal/assets/managed.sh' ] ||
    fail "did not run the verified formatter when sha256sum lacks the GNU options"

# With no tool able to produce a digest, the helper stops with a clear message
# and never runs the download.
cat >"$bin/curl" <<'EOF'
#!/usr/bin/env bash
while [ "$#" -gt 0 ]; do
    case "$1" in
    --output) output="$2"; shift 2 ;;
    *) shift ;;
    esac
done
printf '%s\n' '#!/usr/bin/env bash' 'touch "${UNVERIFIED_EXECUTION:?}"' >"${output:?}"
EOF
printf '%s\n' '#!/usr/bin/env bash' 'exit 1' >"$bin/sha256sum"
printf '%s\n' '#!/usr/bin/env bash' 'exit 1' >"$bin/shasum"
chmod +x "$bin/curl" "$bin/sha256sum" "$bin/shasum"
if (
    cd "$fixture"
    PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls" UNVERIFIED_EXECUTION="$unverified_execution" \
        "$helper" check .claude/skills/universal/assets/managed.sh 2>"$fixture/no-digest"
); then
    fail "accepted a download that no tool could hash"
fi
grep -Fq 'no usable SHA-256 tool' "$fixture/no-digest" ||
    fail "did not explain that no SHA-256 tool could hash the download"
[ ! -e "$unverified_execution" ] || fail "executed a formatter that no tool could hash"
rm "$bin/shasum"

fresh="$fixture/fresh"
mkdir -p "$fresh"
printf '%s\n' 'source:' '  repo: https://github.com/evanharmon1/harmon-devkit.git' '  ref: v0.79.1' >"$fresh/.skills-sync.yaml"
printf '%s\n' '#!/usr/bin/env bash' 'echo fresh' >"$fresh/fresh.sh"
git -C "$fresh" init -q
git -C "$fresh" add .
: >"$calls"
(
    cd "$fresh"
    PATH="$bin:$PATH" SKILLS_SHFMT_CALLS="$calls" "$helper" check fresh.sh
)
[ "$(cat "$calls")" = 'local -d fresh.sh' ] ||
    fail "fresh unsynced scaffold did not use the consumer formatter"

echo "test-skills-shfmt: PASS"
