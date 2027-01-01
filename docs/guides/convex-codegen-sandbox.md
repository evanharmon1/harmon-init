# Anonymous Convex sandboxes in worktrees

Two local backends can both be called `anonymous-agent` and have different
admin keys. If they share ports, code generation in one checkout can reach
the other backend and fail with `401 BadAdminKey`.

## Create a worktree

Run `task worktree:new -- feature` as usual when a checkout already has an
anonymous sandbox. To start the first one in a project with `convex/` or
`convex.json`, run `CONVEX_AGENT_MODE=anonymous task worktree:new -- feature`.
The allocator requires Python 3 on macOS or Linux.

Before installing dependencies, the task takes a shared repository lock and
checks both ports in every registered checkout's
`.convex/local/default/config.json`, including the main checkout. It reserves
the first disjoint pair starting at 3210/3211 in `convex-ports.json` in the
common Git directory. The next allocation drops removed trees. The lock
covers allocation only. Other repositories and unrelated processes can
still occupy a port.

The task updates only the ports of an existing anonymous config. For a fresh
sandbox it runs the installed Convex CLI once with the reserved ports so the
CLI creates its own credentials. This can download the backend and generate
files. Keep `.convex/` and `.env.local` out of Git.

With `--no-install` or a missing CLI, install dependencies in the new checkout
and use the two numbers printed by the task on the **first** launch. For
example, if the reservation was 3230/3231, run the following command. These
hidden flags are supported by Convex 1.52.0.

```sh
CONVEX_AGENT_MODE=anonymous CONVEX_DEPLOYMENT=anonymous:anonymous-agent \
  pnpm exec convex dev --once --local-cloud-port 3230 --local-site-port 3231
```

## Repair a collision

Stop the affected backend and pause worktree creation. Check the reservations
and each checkout's saved ports without printing credentials.

```sh
cat "$(git rev-parse --git-common-dir)/convex-ports.json"
git worktree list --porcelain | while IFS= read -r line; do
  case "$line" in
    "worktree "*)
      cfg="${line#worktree }/.convex/local/default/config.json"
      if [ -f "$cfg" ]; then
        printf '%s ' "${line#worktree }"
        jq -c .ports "$cfg"
      fi
      ;;
  esac
done
```

In the affected worktree, substitute two free, unreserved ports below.
Preserve the deployment name, admin key and instance secret. A ports-only
file cannot bootstrap a new sandbox.

```sh
cfg=.convex/local/default/config.json
tmp=$(mktemp "$cfg.XXXXXX") &&
  jq '.ports.cloud=3230 | .ports.site=3231' "$cfg" >"$tmp" &&
  mv "$tmp" "$cfg" &&
  CONVEX_AGENT_MODE=anonymous CONVEX_DEPLOYMENT=anonymous:anonymous-agent \
    pnpm exec convex dev --once
```

Repeat the port check and run `task verify` concurrently in both worktrees.
