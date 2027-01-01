#!/usr/bin/env bash
# Post-create, before uv sync. Docker can create both .cache and its mount
# points as root. Never recurse as root or prune an unmounted host cache.
set -euo pipefail

cache="$HOME/.cache"
for name in pnpm uv convex ms-playwright; do
    if [ -L "$cache" ] || [ -L "$cache/$name" ] || ! mountpoint -q "$cache/$name"; then
        echo "Skipping devcontainer cache maintenance without the four cache mounts." >&2
        exit 0
    fi
done
sudo chown -h vscode:vscode "$cache" "$cache/pnpm" "$cache/uv" "$cache/convex" "$cache/ms-playwright"

# Two checkouts of the same project can have different pins. Serialize
# their post-create maintenance and remember each path on each volume, so
# resetting one cache cannot re-enable pruning on the others. Keep these
# markers outside the tool stores (uv prunes unknown entries).
[ -n "${HARMON_CACHE_CHECKOUT:-}" ] || exit 0
exec 9<"$cache/pnpm"
flock 9
checkout="$(printf '%s' "$HARMON_CACHE_CHECKOUT" | shasum -a 256 | cut -d ' ' -f 1)"
private_cache() {
    local dir="$cache/$1" marker
    mkdir -p "$dir/.checkout-$checkout" || return 1
    for marker in "$dir"/.checkout-*; do
        [ "$marker" = "$dir/.checkout-$checkout" ] || return 1
    done
}

# Across filesystems pnpm copies packages instead of hard-linking them.
# Pruning on every rebuild could therefore empty a warm store every time.
# Start the clock on first use and retry a failed prune on the next create.
prune_store() {
    local tool="$1" stamp="$cache/$1/.last-prune"
    private_cache "$tool" || return 0
    [ ! -L "$stamp" ] || return 0
    if [ ! -e "$stamp" ]; then
        touch "$stamp"
    elif [ -n "$(find "$stamp" -mtime +29 -print)" ]; then
        if "$@"; then
            touch "$stamp"
        else
            echo "WARN: $tool cache maintenance failed, will retry on rebuild." >&2
        fi
    fi
}

# Keep project config and package-manager hooks out of maintenance.
(
    cd "$HOME"
    prune_store pnpm store prune
    prune_store uv cache prune
)

# Convex's npm version is not a backend pin. Only the project-local
# deployment records the selected build. Never print the config (adminKey).
binaries="$cache/convex/binaries"
config=.convex/local/default/config.json
if private_cache convex && [ -d "$binaries" ] && [ ! -L "$binaries" ] && [ -f "$config" ] &&
    pin="$(jq -er '.backendVersion | strings | select(test("^precompiled-[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-zA-Z0-9_.-]+$"))' "$config" 2>/dev/null)" &&
    [ ! -L "$binaries/$pin" ] && [ -f "$binaries/$pin/convex-local-backend" ]; then
    for dir in "$binaries"/precompiled-*; do
        [ -d "$dir" ] && [ ! -L "$dir" ] && [ "$dir" != "$binaries/$pin" ] || continue
        rm -rf -- "$dir"
    done
fi
