#!/usr/bin/env bash
# Behavioural fixtures for scripts/test-oh-my-pi-pin.sh: each case builds a
# throwaway repo with a fixture images/devcontainer/Dockerfile and asserts the
# guard's verdict, message, and speed.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
guard="${repo_root}/scripts/test-oh-my-pi-pin.sh"

tmp="$(mktemp -d -t harmon-init-oh-my-pi-pin-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

fail() {
    echo "TEST FAIL: $*" >&2
    exit 1
}

AMD_HASH=0000000000000000000000000000000000000000000000000000000000000000
ARM_HASH=1111111111111111111111111111111111111111111111111111111111111111

# write_dockerfile <version> <marker mode>
# marker mode is a verified-for value, or one of:
#   omit-marker   — no verified-for line; the explanatory comment sits directly above the hash instead
#   wrong-comment — an unrelated comment sits directly above the hash instead
write_dockerfile() {
    mkdir -p images/devcontainer
    {
        echo "FROM scratch"
        echo "# renovate: datasource=github-releases depName=can1357/oh-my-pi extractVersion=^v?(?<version>.+)\$"
        echo "ARG OH_MY_PI_VERSION=$1"
        echo "# oh-my-pi ships unsigned release binaries: verify a bump by hand before moving this marker."
        case "$2" in
        omit-marker) : ;; # the comment above is the last line before the hash
        wrong-comment) echo "# some unrelated comment" ;;
        *) echo "# verified-for: $2" ;;
        esac
        echo "ARG OH_MY_PI_SHA256_AMD64=${AMD_HASH}"
        echo "ARG OH_MY_PI_SHA256_ARM64=${ARM_HASH}"
    } >images/devcontainer/Dockerfile
}

new_repo() {
    local dir="${tmp}/$1"
    mkdir -p "$dir"
    cd "$dir"
    git init -q .
    git config user.email test@example.com
    git config user.name Test
}

run_guard() {
    status=0
    output="$("$guard" 2>&1)" || status=$?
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

echo "==> OH_MY_PI_VERSION matches the verified-for marker -> passes"
new_repo match
write_dockerfile 18.2.6 18.2.6
start="$(date +%s)"
run_guard
elapsed=$(($(date +%s) - start))
expect_pass match
expect_output match "18.2.6"
[ "$elapsed" -lt 5 ] || fail "match: guard took ${elapsed}s (budget: under 5s)"

echo "==> OH_MY_PI_VERSION bumped past the verified-for marker -> fails fast, names the verification procedure"
new_repo malformed
for bad in '18.3.0 extra' '18.3' '018.3.0' '18.3.0-rc1'; do
    for pair in version marker; do
        if [ "$pair" = version ]; then
            write_dockerfile "$bad" 18.2.6
        else
            write_dockerfile 18.3.0 "$bad"
        fi
        run_guard
        expect_fail malformed
        expect_output malformed "expected X.Y.Z"
        case "$output" in
        *"$bad"* | *"task deps:"*) fail "malformed pin echoed or command suggested" ;;
        esac
    done
done

new_repo mismatch
write_dockerfile 18.3.0 18.2.6
start="$(date +%s)"
run_guard
elapsed=$(($(date +%s) - start))
expect_fail mismatch
expect_output mismatch "18.3.0"
expect_output mismatch "18.2.6"
expect_output mismatch "task deps:oh-my-pi:prepare -- 18.3.0"
expect_output mismatch "If verification fails, stop"
expect_output mismatch "Read the release notes and provenance"
expect_output mismatch "sha256sum each binary asset (not the source archives)"
expect_output mismatch "https://github.com/can1357/oh-my-pi/releases/download/v18.3.0/omp-linux-x64"
expect_output mismatch "https://github.com/can1357/oh-my-pi/releases/download/v18.3.0/omp-linux-arm64"
[ "$elapsed" -lt 5 ] || fail "mismatch: guard took ${elapsed}s (budget: under 5s)"

echo "==> no verified-for marker at all -> fails, says so"
new_repo no-marker
write_dockerfile 18.2.6 omit-marker
run_guard
expect_fail no-marker
expect_output no-marker "no '# verified-for:"

echo "==> a different comment sits where the marker belongs -> fails"
new_repo wrong-line
write_dockerfile 18.2.6 wrong-comment
run_guard
expect_fail wrong-line
expect_output wrong-line "no '# verified-for:"

echo "==> no OH_MY_PI_VERSION line at all -> fails"
new_repo no-version
mkdir -p images/devcontainer
echo "FROM scratch" >images/devcontainer/Dockerfile
run_guard
expect_fail no-version
expect_output no-version "could not find"

# Bind the fixture verdict to both real workflows. Reject a conditional or
# continue-on-error guard, even if its command is still in the right place.
workflow="$repo_root/.github/workflows/publish-harmon-devcontainer.yml"
yq -o=json '.jobs' "$workflow" | jq -e '
    all((.candidate, .publish);
        (.steps[0].uses | startswith("actions/checkout@")) and
        (.steps[1] | del(.name) == {"run":"./scripts/test-oh-my-pi-pin.sh"}))
' >/dev/null || fail "candidate and publish must check pins immediately after checkout"
yq -o=json '.tasks' "$repo_root/Taskfile.yml" | jq -e '
    (.["deps:oh-my-pi:prepare"].interactive == true) and
    (.check.deps | index("lint") != null) and
    (.lint.deps | index("lint:oh-my-pi-pin") != null) and
    (.["lint:oh-my-pi-pin"].cmds == ["./scripts/test-oh-my-pi-pin.sh"])
' >/dev/null || fail "preparation must be interactive and task check must run the same guard"

yq -o=json '.jobs' "$repo_root/.github/workflows/build.yml" | jq -e '
    any(.check.steps[]; .run == "task check") and
    (.verify.needs | index("check") != null) and
    any(.verify.steps[];
        .env.CHECK_RESULT == "${{ needs.check.result }}" and
        (.run | contains("./scripts/verify-ci-results.sh") and contains("check=${CHECK_RESULT}")))
' >/dev/null || fail "required verify must include the check result"

# A successful guard is what allows Actions to reach the next step.
candidate_result() {
    run_guard
    if [ "$status" -eq 0 ]; then
        result=success
    else
        result=failure
    fi
}

new_repo candidate
write_dockerfile 19.4.11 19.4.1
candidate_result
expect_fail version-only
expect_output version-only "19.4.1"
if "$repo_root/scripts/verify-ci-results.sh" "check=$result" >/dev/null 2>&1; then
    fail "required verify accepted the failed pin check"
fi

# Model a reviewed pair, then a change to a different tool.
AMD_HASH=2222222222222222222222222222222222222222222222222222222222222222
ARM_HASH=3333333333333333333333333333333333333333333333333333333333333333
write_dockerfile 19.4.11 19.4.11
candidate_result
expect_pass reviewed
"$repo_root/scripts/verify-ci-results.sh" "check=$result"
echo 'ARG OTHER_VERSION=2.0.0' >>images/devcontainer/Dockerfile
candidate_result
expect_pass unrelated
"$repo_root/scripts/verify-ci-results.sh" "check=$result"

echo "oh-my-pi pin guard cases: PASS"
