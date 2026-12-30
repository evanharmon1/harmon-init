#!/usr/bin/env bash
# test-oh-my-pi-pin.sh — fail fast when OH_MY_PI_VERSION has moved past the
# hand-verified `# verified-for:` marker, instead of discovering it only
# after a ~22-minute devcontainer image build reaches `sha256sum --check`
# (harmon-init#1338).
#
# oh-my-pi ships unsigned release binaries, so OH_MY_PI_SHA256_AMD64/ARM64 in
# images/devcontainer/Dockerfile are intentionally NOT Renovate-managed: a
# person must download each release, check its release notes and provenance,
# and compute the sha256 of both architectures before the hashes (and the
# `# verified-for:` marker directly above them) can move. This guard only
# checks that the marker's version matches OH_MY_PI_VERSION — it never
# touches the hashes themselves, and it cannot (without re-downloading and
# re-hashing the release) prove that a moved marker was backed by an
# actually-redone verification. That trust boundary is the PR review, same
# as any other hand-verified pin; Renovate itself never touches this marker,
# since the hash ARGs carry no Renovate annotation.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

dockerfile="images/devcontainer/Dockerfile"

version="$(sed -n 's/^ARG OH_MY_PI_VERSION=\(.*\)$/\1/p' "$dockerfile")"
if [ -z "$version" ]; then
    echo "oh-my-pi-pin: could not find 'ARG OH_MY_PI_VERSION=' in ${dockerfile}" >&2
    exit 1
fi

# The marker must sit directly above the amd64 hash ARG — anywhere else is
# not proof that it was reviewed alongside that specific pin.
marker_line="$(awk '
    /^ARG OH_MY_PI_SHA256_AMD64=/ { print prev; exit }
    { prev = $0 }
' "$dockerfile")"
verified="$(printf '%s\n' "$marker_line" | sed -n 's/^# verified-for: \(.*\)$/\1/p')"

if [ -z "$verified" ]; then
    echo "oh-my-pi-pin: no '# verified-for: <version>' marker directly above 'ARG OH_MY_PI_SHA256_AMD64=' in ${dockerfile}" >&2
    exit 1
fi

# Only print stable versions from the Dockerfile in copyable commands and URLs.
stable='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
if ! [[ "$version" =~ $stable && "$verified" =~ $stable ]]; then
    echo "oh-my-pi-pin: expected X.Y.Z for OH_MY_PI_VERSION and its marker. See docs/architecture/devcontainer-image.md." >&2
    exit 1
fi

if [ "$version" != "$verified" ]; then
    cat >&2 <<EOF
oh-my-pi-pin: OH_MY_PI_VERSION (${version}) has moved past the hand-verified release (${verified}) in ${dockerfile}.

oh-my-pi ships unsigned release binaries, so OH_MY_PI_SHA256_AMD64/ARM64 are
intentionally not Renovate-managed. On a fresh branch from main, run
  task deps:oh-my-pi:prepare -- ${version}
Read the release notes and provenance: https://github.com/can1357/oh-my-pi/releases/tag/v${version}
The helper verifies the GitHub attestation and signed checksum manifest.
It will download and sha256sum each binary asset (not the source archives):
  https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-linux-x64   (amd64)
  https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-linux-arm64 (arm64)
If verification fails, stop. Do not move the marker by hand.
After approval, review both hashes and '# verified-for: ${version}' in ${dockerfile}.
EOF
    exit 1
fi

echo "oh-my-pi-pin OK: OH_MY_PI_VERSION and the verified-for marker both name ${version}"
