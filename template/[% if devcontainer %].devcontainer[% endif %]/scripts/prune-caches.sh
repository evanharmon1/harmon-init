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

# Across filesystems pnpm copies packages instead of hard-linking them.
# Pruning on every rebuild could therefore empty a warm store every time.
# Start the clock on first use and retry a failed prune on the next create.
prune_store() {
    local tool="$1" stamp="$cache/$1/.last-prune"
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

# Keep using browsers baked into the image without copying hundreds of MB.
# Playwright collects unused downloads on install using its .links registry.
# Register the image too, and retire links left by a previous image revision.
browsers="$cache/ms-playwright"
for link in "$browsers"/*-*; do
    if [ -L "$link" ] && [ ! -e "$link" ] && [ "$(readlink "$link")" = "/ms-playwright/${link##*/}" ]; then
        rm -- "$link"
    fi
done
for source in /ms-playwright/*-*; do
    link="$browsers/${source##*/}"
    if [ -f "$source/INSTALLATION_COMPLETE" ] && [ ! -e "$link" ] && [ ! -L "$link" ]; then
        ln -s "$source" "$link"
    fi
done
# The CLI rewrites its registration, so give it a writable copy.
if [ -d /ms-playwright/.links ] && [ ! -L "$browsers/.links" ]; then
    mkdir -p "$browsers/.links"
    for source in /ms-playwright/.links/*; do
        link="$browsers/.links/${source##*/}"
        if [ -f "$source" ] && [ ! -e "$link" ] && [ ! -L "$link" ]; then
            cp "$source" "$link"
        fi
    done
fi

# Convex's npm version is not a backend pin. Only the project-local
# deployment records the selected build. Never print the config (adminKey).
binaries="$cache/convex/binaries"
config=.convex/local/default/config.json
if [ -d "$binaries" ] && [ ! -L "$binaries" ] && [ -f "$config" ] &&
    pin="$(jq -er '.backendVersion | strings | select(test("^precompiled-[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-zA-Z0-9_.-]+$"))' "$config" 2>/dev/null)" &&
    [ ! -L "$binaries/$pin" ] && [ -f "$binaries/$pin/convex-local-backend" ]; then
    for dir in "$binaries"/precompiled-*; do
        [ -d "$dir" ] && [ ! -L "$dir" ] && [ "$dir" != "$binaries/$pin" ] || continue
        rm -rf -- "$dir"
    done
fi
