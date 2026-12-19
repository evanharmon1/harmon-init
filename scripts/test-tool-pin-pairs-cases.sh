#!/usr/bin/env bash
# Behavioural fixtures for scripts/test-tool-pin-pairs.sh: each case builds a
# throwaway repo whose base commit pins a tool at one release, applies a change,
# and asserts the guard's verdict and message.
set -euo pipefail

# A migration verifies against a commit outside these throwaway repositories.
# Let each fixture select its own base, including the invalid-base case.
unset PIN_PAIRS_BASE

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
guard="${repo_root}/scripts/test-tool-pin-pairs.sh"

tmp="$(mktemp -d -t harmon-init-pin-pairs-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

fail() {
    echo "TEST FAIL: $*" >&2
    exit 1
}

OLD_AMD=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
OLD_ARM=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
NEW_AMD=cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
NEW_ARM=dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd

# Spelled through a variable so no Renovate manager (which watches scripts/*.sh)
# mistakes these fixture pins for real ones and opens bump PRs against them.
ann='# renovate'

# write_action <version> <amd64 tag> <amd64 hash> <arm64 tag> <arm64 hash>
write_action() {
    mkdir -p .github/actions/setup
    cat >.github/actions/setup/action.yml <<EOF
runs:
  using: composite
  steps:
    - shell: bash
      run: |
        ${ann}: datasource=github-releases depName=mvdan/sh extractVersion=^v?(?<version>.+)$
        SHFMT_VERSION=$1 # pin-pair: shfmt
        case "\$runner_arch" in
          X64|x86_64)
            ${ann}: datasource=github-release-attachments depName=mvdan/sh digestVersion=$2
            shfmt_sha256=$3 # pin-pair: shfmt
            ;;
          ARM64|arm64|aarch64)
            ${ann}: datasource=github-release-attachments depName=mvdan/sh digestVersion=$4
            shfmt_sha256=$5 # pin-pair: shfmt
            ;;
        esac
EOF
}

# new_repo <name>: a repo whose `base` branch pins shfmt 3.13.1, checked out on
# a `work` branch ready for the case's change.
new_repo() {
    local dir="${tmp}/$1"
    mkdir -p "$dir"
    cd "$dir"
    git init -q .
    git config user.email test@example.com
    git config user.name Test
    git config maintenance.auto false
    git config gc.auto 0
    git checkout -q -b base
    write_action 3.13.1 v3.13.1 "$OLD_AMD" v3.13.1 "$OLD_ARM"
    git add -A
    git commit -qm base
    git checkout -q -b work
}

# run_guard: runs the guard in the current repo, capturing status and output.
# GITHUB_BASE_REF is cleared unless a case sets it: this suite runs inside
# harmon-init's own pull-request CI, where the real value would point the
# fixture repos at an origin they do not have.
run_guard() {
    status=0
    output="$(PIN_PAIRS_BASE="${PIN_PAIRS_BASE-base}" GITHUB_BASE_REF="${CASE_GITHUB_BASE_REF:-}" "$guard" 2>&1)" || status=$?
}

expect_fail() {
    [ "$status" -ne 0 ] || fail "$1: guard passed; output: ${output}"
}

expect_pass() {
    [ "$status" -eq 0 ] || fail "$1: guard failed; output: ${output}"
}

expect_output() {
    case "$output" in
    *"$2"*) : ;;
    *) fail "$1: output lacks '$2'; output: ${output}" ;;
    esac
}

echo "==> stale hash: version and tags bumped, hashes left at the old release -> fails, names the tool and the fix"
new_repo stale-hash
write_action 3.14.1 v3.14.1 "$OLD_AMD" v3.14.1 "$OLD_ARM"
git commit -qam "bump version only"
start="$(date +%s)"
run_guard
elapsed=$(($(date +%s) - start))
expect_fail stale-hash
expect_output stale-hash "pin-pair 'shfmt'"
expect_output stale-hash "SHFMT_VERSION changed 3.13.1 -> 3.14.1"
expect_output stale-hash "curl -fsSL https://github.com/mvdan/sh/releases/download/"
expect_output stale-hash "sha256sum"
[ "$elapsed" -lt 5 ] || fail "stale-hash: guard took ${elapsed}s (budget: under 5s)"

echo "==> one architecture left behind -> fails, naming only that line"
new_repo one-stale
write_action 3.14.1 v3.14.1 "$NEW_AMD" v3.14.1 "$OLD_ARM"
git commit -qam "bump, arm64 hash forgotten"
run_guard
expect_fail one-stale
expect_output one-stale "these paired hash lines did not: 15."

echo "==> the stale state is caught before it is committed (working tree vs merge-base)"
new_repo uncommitted
write_action 3.14.1 v3.14.1 "$OLD_AMD" v3.14.1 "$OLD_ARM"
run_guard
expect_fail uncommitted

echo "==> matched bump: version, tags and every hash move together -> passes"
new_repo matched
write_action 3.14.1 v3.14.1 "$NEW_AMD" v3.14.1 "$NEW_ARM"
git commit -qam "matched bump"
run_guard
expect_pass matched
expect_output matched "drift checked against base"

echo "==> unchanged pins on a branch -> passes"
new_repo unchanged
run_guard
expect_pass unchanged

echo "==> hand bump of the version line alone: tags still name the old release -> fails statically"
new_repo tag-mismatch
write_action 3.14.1 v3.13.1 "$NEW_AMD" v3.13.1 "$NEW_ARM"
run_guard
expect_fail tag-mismatch
expect_output tag-mismatch "annotated for v3.13.1 but SHFMT_VERSION is 3.14.1"

echo "==> a paired hash with no github-release-attachments annotation -> fails"
new_repo unannotated
# Drop the annotation line directly above the amd64 hash.
awk -v t="shfmt_sha256=${OLD_AMD}" '
    NR > 1 { if (!done && index($0, t)) done = 1; else print prev }
    { prev = $0 }
    END { print prev }
' .github/actions/setup/action.yml >action.tmp
mv action.tmp .github/actions/setup/action.yml
grep -q "shfmt_sha256=${OLD_AMD}" .github/actions/setup/action.yml || fail "unannotated: fixture edit removed the hash line"
run_guard
expect_fail unannotated
expect_output unannotated "not directly under a"

echo "==> a hash annotated for a different project than its version line -> fails"
new_repo wrong-dep
sed -i.bak 's#depName=mvdan/sh digestVersion=v3.13.1#depName=mvdan/other digestVersion=v3.13.1#' .github/actions/setup/action.yml
rm -f .github/actions/setup/action.yml.bak
run_guard
expect_fail wrong-dep
expect_output wrong-dep "is annotated for mvdan/other but SHFMT_VERSION"

echo "==> a version line with no Renovate annotation above it -> fails"
new_repo unannotated-version
awk -v t="SHFMT_VERSION=3.13.1" '
    NR > 1 { if (!done && index($0, t)) done = 1; else print prev }
    { prev = $0 }
    END { print prev }
' .github/actions/setup/action.yml >action.tmp
mv action.tmp .github/actions/setup/action.yml
run_guard
expect_fail unannotated-version
expect_output unannotated-version "version SHFMT_VERSION is not directly under a"

echo "==> a hash name the Renovate checksum manager cannot extract -> fails"
new_repo uppercase-hash
sed -i.bak 's/shfmt_sha256=/SHFMT_SHA256=/' .github/actions/setup/action.yml
rm -f .github/actions/setup/action.yml.bak
run_guard
expect_fail uppercase-hash
expect_output uppercase-hash "must be lowercase"

echo "==> a marker on a line that is not NAME=value -> fails"
new_repo bad-marker
printf '%s\n' '        echo hi # pin-pair: shfmt' >>.github/actions/setup/action.yml
run_guard
expect_fail bad-marker
expect_output bad-marker "is not \`NAME=value # pin-pair: <tool>\`"

echo "==> hashes with no version line -> fails"
new_repo no-version
sed -i.bak 's/^        SHFMT_VERSION=3.13.1 # pin-pair: shfmt$/        SHFMT_VERSION=3.13.1/' .github/actions/setup/action.yml
rm -f .github/actions/setup/action.yml.bak
run_guard
expect_fail no-version
expect_output no-version "has hash lines but no"

echo "==> no merge-base (no remote, no PIN_PAIRS_BASE) -> static checks only, passes with a notice"
new_repo no-base
write_action 3.14.1 v3.14.1 "$OLD_AMD" v3.14.1 "$OLD_ARM"
PIN_PAIRS_BASE='' run_guard
expect_pass no-base
expect_output no-base "drift check skipped"

echo "==> a pull request with no merge-base (shallow checkout) -> fails rather than skipping the drift check"
new_repo pr-no-base
PIN_PAIRS_BASE='' CASE_GITHUB_BASE_REF=main run_guard
expect_fail pr-no-base
expect_output pr-no-base "fetch-depth: 0"

echo "==> a pull request whose base resolves -> drift is checked against origin/<base>"
new_repo pr-base
git update-ref refs/remotes/origin/main refs/heads/base
write_action 3.14.1 v3.14.1 "$OLD_AMD" v3.14.1 "$OLD_ARM"
PIN_PAIRS_BASE='' CASE_GITHUB_BASE_REF=main run_guard
expect_fail pr-base
expect_output pr-base "since origin/main"

echo "==> a pull request never falls back to another base when origin/<base> is missing"
new_repo pr-no-fallback
git update-ref refs/remotes/origin/main refs/heads/base
write_action 3.14.1 v3.14.1 "$OLD_AMD" v3.14.1 "$OLD_ARM"
PIN_PAIRS_BASE='' CASE_GITHUB_BASE_REF=release run_guard
expect_fail pr-no-fallback
expect_output pr-no-fallback "no merge-base with origin/release"

echo "==> a version bump that drops one architecture's hash line -> fails"
new_repo dropped-arch
write_action 3.14.1 v3.14.1 "$NEW_AMD" v3.14.1 "$NEW_ARM"
awk -v t="shfmt_sha256=${NEW_ARM}" '
    NR > 1 { if (!done && index($0, t)) done = 2; else if (done == 2) done = 1; else print prev }
    { prev = $0 }
    END { if (done != 2) print prev }
' .github/actions/setup/action.yml >action.tmp
mv action.tmp .github/actions/setup/action.yml
grep -q "shfmt_sha256=${NEW_ARM}" .github/actions/setup/action.yml && fail "dropped-arch: fixture edit kept the arm64 hash"
grep -q "shfmt_sha256=${NEW_AMD}" .github/actions/setup/action.yml || fail "dropped-arch: fixture edit removed the amd64 hash"
run_guard
expect_fail dropped-arch
expect_output dropped-arch "for branch \`ARM64|arm64|aarch64\` existed at base and is gone"

echo "==> dropping one architecture's hash WITHOUT a version change -> fails"
new_repo dropped-arch-same-version
awk -v t="shfmt_sha256=${OLD_ARM}" '
    NR > 1 { if (!done && index($0, t)) done = 2; else if (done == 2) done = 1; else print prev }
    { prev = $0 }
    END { if (done != 2) print prev }
' .github/actions/setup/action.yml >action.tmp
mv action.tmp .github/actions/setup/action.yml
grep -q "shfmt_sha256=${OLD_ARM}" .github/actions/setup/action.yml && fail "dropped-arch-same-version: fixture edit kept the arm64 hash"
run_guard
expect_fail dropped-arch-same-version
expect_output dropped-arch-same-version "existed at base and is gone"

echo "==> an architecture's hash moved into another branch (count unchanged) -> fails"
new_repo arch-swap
write_action 3.14.1 v3.14.1 "$NEW_AMD" v3.14.1 "$NEW_ARM"
# Rename the arm64 branch's pattern so its hash now sits in a second X64 branch.
sed -i.bak 's/^          ARM64|arm64|aarch64)$/          X64|x86_64)/' .github/actions/setup/action.yml
rm -f .github/actions/setup/action.yml.bak
run_guard
expect_fail arch-swap
expect_output arch-swap "assigns shfmt_sha256 twice in the same branch"

echo "==> an explicit PIN_PAIRS_BASE that does not resolve -> fails rather than silently skipping"
new_repo bad-base
PIN_PAIRS_BASE=does-not-exist run_guard
expect_fail bad-base
expect_output bad-base "does not resolve"

echo "==> no markers at all -> passes"
mkdir -p "${tmp}/none" && cd "${tmp}/none" && git init -q .
PIN_PAIRS_BASE='' run_guard
expect_pass none
expect_output none "no '# pin-pair:' markers"

echo "tool pin-pair guard cases: PASS"

# Dockerfile pins use separate marker lines because Docker does not support inline comments.
write_image() {
    mkdir -p images/devcontainer
    cat >images/devcontainer/Dockerfile <<EOF
${ann}: datasource=github-releases depName=example/tool
ARG TOOL_VERSION=$1
# pin-pair: tool
${ann}: datasource=github-release-attachments depName=example/tool digestVersion=v$1
ARG TOOL_SHA256_AMD64=$2
# pin-pair: tool
${ann}: datasource=github-release-attachments depName=example/tool digestVersion=v$1
ARG TOOL_SHA256_ARM64=$3
# pin-pair: tool
EOF
}
new_repo image-stale
write_image 1.0.0 "$OLD_AMD" "$OLD_ARM"
git add images/devcontainer/Dockerfile
git commit -qm 'image baseline'
git branch -f base HEAD
write_image 2.0.0 "$OLD_AMD" "$OLD_ARM"
run_guard
expect_fail image-stale
expect_output image-stale "TOOL_VERSION changed"
write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
run_guard
expect_pass image-matched
# Use a real PR merge-base and a real checksum consumed by the fixture.
git update-ref refs/remotes/origin/main "$(git rev-parse base)"
git commit -qam 'matched image pins'
CASE_GITHUB_BASE_REF=main PIN_PAIRS_BASE='' run_guard
expect_pass image-pr-matched
printf probe >probe
if command -v sha256sum >/dev/null 2>&1; then
    checksum_cmd=(sha256sum)
else
    checksum_cmd=(shasum -a 256)
fi
checksum="$("${checksum_cmd[@]}" probe | cut -d ' ' -f 1)"
printf 'ARG EXTRA_CHECKSUM=%s\nRUN echo "${EXTRA_CHECKSUM}  probe" | sha256sum --check -\n' "$checksum" >>images/devcontainer/Dockerfile
printf '%s  probe\n' "$checksum" | "${checksum_cmd[@]}" --check - >/dev/null
git commit -qam 'unclassified checksum'
CASE_GITHUB_BASE_REF=main PIN_PAIRS_BASE='' run_guard
expect_fail image-pr-unclassified-checksum
expect_output image-pr-unclassified-checksum 'neither Renovate-managed nor guarded'
for quote in '"' "'"; do
    write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
    printf 'ARG EXTRA_CHECKSUM=%s%s%s\nRUN echo "${EXTRA_CHECKSUM}  probe" | sha256sum --check -\n' "$quote" "$checksum" "$quote" >>images/devcontainer/Dockerfile
    git commit -qam 'quoted unclassified checksum'
    CASE_GITHUB_BASE_REF=main PIN_PAIRS_BASE='' run_guard
    expect_fail image-pr-quoted-unclassified-checksum
    expect_output image-pr-quoted-unclassified-checksum 'neither Renovate-managed nor guarded'
done
for value in "${checksum}''" "${checksum:0:32}'${checksum:32}'" "'${checksum:0:32}'\"${checksum:32}\""; do
    write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
    printf 'ARG EXTRA_CHECKSUM=%s\nRUN echo "${EXTRA_CHECKSUM}  probe" | sha256sum --check -\n' "$value" >>images/devcontainer/Dockerfile
    git commit -qam 'unsupported composed checksum default'
    CASE_GITHUB_BASE_REF=main PIN_PAIRS_BASE='' run_guard
    expect_fail image-pr-composed-checksum
    expect_output image-pr-composed-checksum 'unsupported ARG default quote placement'
done
write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
printf '%s\n' 'ARG PLAIN=1.2.3' 'ARG SINGLE='"'stable'" 'ARG DOUBLE="stable"' 'ARG EMPTY_SINGLE='"''" 'ARG EMPTY_DOUBLE=""' >>images/devcontainer/Dockerfile
git commit -qam 'supported nonchecksum defaults'
CASE_GITHUB_BASE_REF=main PIN_PAIRS_BASE='' run_guard
expect_pass image-pr-nonchecksum-defaults
write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
printf 'ARG OTHER_SHA256_AMD64=%s\n' "$NEW_AMD" >>images/devcontainer/Dockerfile
run_guard
expect_fail image-unclassified
expect_output image-unclassified 'neither Renovate-managed nor guarded'

for declaration in '  ARG OTHER_SHA256_AMD64=' 'ARG  OTHER_SHA256_AMD64=' 'arg OTHER_SHA256_AMD64='; do
    write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
    printf '%s%s\n' "$declaration" "$NEW_AMD" >>images/devcontainer/Dockerfile
    run_guard
    expect_fail image-noncanonical
    expect_output image-noncanonical 'unsupported ARG spelling'
done
write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
printf '# verified-for: v2.0.0\nARG OH_MY_PI_SHA256_AMD64=%s\n' "$NEW_AMD" >>images/devcontainer/Dockerfile
CASE_GITHUB_BASE_REF=main PIN_PAIRS_BASE='' run_guard
expect_pass image-verified

# Every ARG must use the supported single-line form before digest classification.
for declaration in 'ARG \' 'ARG `' 'ARG OTHER_VERSION=1.0.0 OTHER_SHA256_AMD64=abc'; do
    write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
    printf '%s\n%s\n' "$declaration" "  OTHER_SHA256_AMD64=$NEW_AMD" >>images/devcontainer/Dockerfile
    run_guard
    expect_fail image-unsupported-layout
    expect_output image-unsupported-layout 'unsupported ARG spelling'
done
write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
printf '%s\n' 'ARG OTHER_SHA256_AMD64' >>images/devcontainer/Dockerfile
run_guard
expect_fail image-bare-digest
expect_output image-bare-digest 'has no pinned value'
write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
printf '%s\n' 'ARG TARGETARCH' 'ARG IMAGE_REVISION' >>images/devcontainer/Dockerfile
run_guard
expect_pass image-bare-platform

write_image 2.0.0 "$NEW_AMD" "$NEW_ARM"
cat >>images/devcontainer/Dockerfile <<EOF
${ann}: datasource=github-release-attachments depName=example/tool digestVersion=v2.0.0
ARG other_sha256=$NEW_AMD
# pin-pair: tool
EOF
run_guard
expect_fail image-managed-extractor-grammar
expect_output image-managed-extractor-grammar 'does not match the image Renovate extractor name grammar'
