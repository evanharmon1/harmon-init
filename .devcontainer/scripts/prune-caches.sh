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

# Register before trying the lock so even a checkout that skips maintenance
# protects its pins. Keep markers outside the stores (uv prunes unknown files).
[ -n "${HARMON_CACHE_CHECKOUT:-}" ] || exit 0
checkout="$(printf '%s' "$HARMON_CACHE_CHECKOUT" | shasum -a 256 | cut -d ' ' -f 1)"
for name in pnpm uv convex; do
    mkdir -p "$cache/$name/.checkout-$checkout" || exit 0
done
exec 9<"$cache/pnpm" || exit 0
flock -n 9 || exit 0

private_cache() {
    local dir="$cache/$1" marker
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
    if [ -e "$stamp" ]; then
        [ -n "$(find "$stamp" -maxdepth 0 -mtime +29 -print)" ] || return 0
        if ! timeout -k 5s 30s "$@"; then
            echo "WARN: $tool cache maintenance failed, will retry on rebuild." >&2
            return 0
        fi
    fi
    touch "$stamp" || echo "WARN: could not record $tool cache maintenance." >&2
}

# Start the Corepack shim in the checkout to select its packageManager.
# Run pnpm itself from home with project hooks disabled.
prune_store pnpm --dir "$HOME" --config.ignore-pnpmfile=true store prune
(cd "$HOME" && prune_store uv cache prune)

# Convex's npm version is not a backend pin. Only the project-local
# deployment records the selected build. Never print the config (adminKey).
binaries="$cache/convex/binaries"
config=.convex/local/default/config.json
if private_cache convex && [ -d "$binaries" ] && [ ! -L "$binaries" ] && [ -f "$config" ] &&
    pin="$(jq -er '.backendVersion | strings | select(test("^precompiled-[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-zA-Z0-9_.-]+$"))' "$config" 2>/dev/null)" &&
    [ ! -L "$binaries/$pin" ] && [ -f "$binaries/$pin/convex-local-backend" ]; then
    for dir in "$binaries"/precompiled-*; do
        [ -d "$dir" ] && [ ! -L "$dir" ] && [ "$dir" != "$binaries/$pin" ] || continue
        rm -rf -- "$dir" || echo "WARN: could not prune a Convex build." >&2
    done
fi
