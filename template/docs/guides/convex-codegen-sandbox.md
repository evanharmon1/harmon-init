# Anonymous Convex sandboxes in worktrees

Two local backends can both be called `anonymous-agent` and have different
admin keys. If they share ports, code generation in one checkout can reach
the other backend and fail with `401 BadAdminKey`.

## Create a worktree

Run `task worktree:new -- feature` as usual when a checkout already has an
anonymous sandbox. To start the first one in a project with a direct Convex
dependency, `convex/` or `convex.json`, run `CONVEX_AGENT_MODE=anonymous task worktree:new -- feature`.
The allocator requires Python 3 on macOS or Linux. A pending reservation
also signals anonymous intent while its installer is running. An explicit
different deployment, deploy key, deployment token or self-hosted selector
in the environment, `.env.local` or `.env` takes precedence over that inference.
The process environment wins over both files, followed by `.env.local`.
Convex accepts both `anonymous-agent` and `anonymous:anonymous-agent` as
deployment selectors. Setting `CONVEX_ALLOW_ANONYMOUS=false` disables
anonymous setup even with either selector.

Other anonymous names, such as `anonymous-chess` or
`anonymous:anonymous-chess`, require a matching project-local config in
the new checkout. Convex can otherwise adopt legacy state or create
`anonymous-agent` instead. The task stops before installation on a mismatch.
Use the first-launch examples below only for a fresh `anonymous-agent`
sandbox. Keep the selected name when reusing a configured sandbox.

Before installing dependencies, the task takes a shared repository lock and
checks both ports in every registered checkout's
`.convex/local/default/config.json`, including the main checkout. It reserves
the first disjoint pair starting at 3210/3211 by creating an empty directory
in the new checkout, for example `.convex/worktree-ports-3230-3231`.
The directory moves with the worktree and disappears on removal. Wait for
active creations to finish and pause new ones during `git worktree move`.
A concurrent scan can miss both the old and new paths. Keep the directory
until setup finishes. Deleting local state or running a cleanup that removes
empty directories can release the pair.

Siblings count both reserved and saved ports, even if they differ during
installation. The reservation and both port variables remain available
through the deferred Lefthook `post-checkout` hook, even with `--no-install`.
After that hook, the task checks any saved anonymous config against the
reserved pair before releasing it. Switching deployments or opting out
prevents further automatic startup, but a leftover anonymous config must
still match. A genuine `local-*` deployment keeps its own ports.

If anonymous setup is still pending, the directory remains for manual
startup until worktree removal. The lock covers allocation only. Other
repositories and unrelated processes can still occupy a port.

## Which CLI runs and what it changes

The task pins an existing anonymous config before installation. For a fresh
sandbox it normally installs dependencies first, so a branch upgrading
Convex uses its own CLI. If the installer has not already started Convex,
the task runs `convex dev --once --skip-push` in the new checkout. Automatic
startup requires a direct `convex` dependency or dev dependency in the root
`package.json`. A transitive CLI alone does not qualify.

**Check `git status --short` and `git diff` in the new worktree before
editing.** In Convex 1.52.0, `--skip-push` prevents deploying functions,
but the CLI still initializes a new project. It can download the backend,
write `.env.local`, add its ignore rule to the root `.gitignore`, and set
up AI files. In the functions directory (usually `convex/`), it creates
`_generated/`, adds a missing `tsconfig.json`, writes a README for a new
directory, and **deletes the legacy `_generated.ts` file if present**.
The task leaves these changes for review. Keep `.convex/` and `.env.local`
out of Git. To defer automatic initialization, use `--no-install` and
check whether your deferred checkout hook starts Convex.

## Legacy sandbox protection

Installers keep their original `HOME`, package manager settings and caches.
Before the first project-local config exists, Convex can adopt a legacy
sandbox from `~/.convex/anonymous-convex-backend-state/anonymous-agent/`.
Even an empty directory counts. When `CONVEX_PROVISION_HOST` is set, Convex
uses `.convex-test` for a missing port or port 8050 and
`.convex-test-<port>` otherwise.

Only when that legacy directory exists does the task use the main
checkout's CLI to create a project-local config before install hooks.
That CLI gets a temporary `HOME`. If the main CLI is missing or incompatible,
the task stops before an installer or deferred checkout hook can adopt
legacy state. Install a compatible Convex CLI in the main checkout, then
retry `task worktree:new` with installation enabled. Leave the legacy
directory in place. The task also checks for legacy state before target CLI
startup in case installation changed the effective provision host.

## Installers and deferred Lefthook hooks

**Never start Convex from a hand-written Git `post-checkout` hook during
worktree creation.** Git runs it at `git worktree add`, before the task
reserves ports or checks for legacy state. `LEFTHOOK=0` suppresses only
Lefthook. The task clears inherited port variables, and even values set
by the hook itself cannot establish a reservation for the new checkout.

Move startup to the installer or the deferred Lefthook `post-checkout` hook.
Alternatively, wait for provisioning to finish, then use the saved config
or follow [Manual installation](#manual-installation) if setup is pending.

The following recipe applies only to installers and deferred Lefthook
`post-checkout` hooks in packages that declare Convex. A hook that starts the sandbox
before a config exists **must** pass the reservation on that first launch.
Convex does not read these variables itself. After checking that anonymous
development is still selected, use the following command.

```sh
CONVEX_AGENT_MODE=anonymous CONVEX_DEPLOYMENT=anonymous:anonymous-agent \
  pnpm exec convex dev --once --skip-push \
    --local-cloud-port "${WORKTREE_CONVEX_CLOUD_PORT:?}" \
    --local-site-port "${WORKTREE_CONVEX_SITE_PORT:?}"
```

Leave the ordinary install path unchanged when the variables are absent.
A hook that ignores the pair can contact another backend before the task
detects the mismatch. The task rejects an incomplete or mismatched config
after startup. Convex 1.52.0 needs a deployment name for project-local
discovery, an admin key and a backend version. The instance secret is optional.

## Manual installation

Before a manual first launch, check the legacy directory described above.
If it exists, use the main checkout's CLI to seed the project through
`task worktree:new` with installation enabled instead of running unseeded
install hooks. The following recipe assumes no legacy sandbox.

After `--no-install` or a missing CLI, **export both printed ports in the
new checkout before running any installer**. The creation command's exports
end when it exits. For example, for 3230/3231 in a pnpm project, use the
following subshell so the exports expire when setup finishes. Convex 1.52.0
supports these hidden flags.

```sh
(
  export WORKTREE_CONVEX_CLOUD_PORT=3230 WORKTREE_CONVEX_SITE_PORT=3231
  export CONVEX_AGENT_MODE=anonymous CONVEX_DEPLOYMENT=anonymous:anonymous-agent
  pnpm install --frozen-lockfile &&
    pnpm exec convex dev --once --skip-push \
      --local-cloud-port "$WORKTREE_CONVEX_CLOUD_PORT" \
      --local-site-port "$WORKTREE_CONVEX_SITE_PORT"
)
```

Before using the printed pair, including after a move, confirm the matching
empty directory still exists and the project declares Convex. If the marker
is gone, discard the old numbers. Check for an existing config first. If
neither a reservation nor a config exists, create a fresh worktree before
starting the sandbox.

## Repair a collision

Stop the affected backend and pause worktree creation. Check the reservations
and each checkout's saved ports without printing credentials.

```sh
git worktree list --porcelain | while IFS= read -r line; do
  case "$line" in
    "worktree "*)
      for marker in "${line#worktree }/.convex"/worktree-ports-*; do
        if [ -d "$marker" ]; then printf '%s\n' "$marker"; fi
      done
      cfg="${line#worktree }/.convex/local/default/config.json"
      if [ -f "$cfg" ]; then
        printf '%s ' "${line#worktree }"
        jq -c .ports "$cfg"
      fi
      ;;
  esac
done
```

In the affected checkout, confirm the root package declares Convex and
substitute two free, unreserved ports below.
Preserve the deployment name, admin key and instance secret. A ports-only
file cannot bootstrap a new sandbox.

```sh
cfg=.convex/local/default/config.json
name=$(jq -er '.deploymentName | select(startswith("anonymous-"))' "$cfg") &&
  tmp=$(mktemp "$cfg.XXXXXX") &&
  jq '.ports.cloud=3230 | .ports.site=3231' "$cfg" >"$tmp" &&
  mv "$tmp" "$cfg" &&
  CONVEX_AGENT_MODE=anonymous CONVEX_DEPLOYMENT="anonymous:$name" \
    pnpm exec convex dev --once --skip-push
```

Repeat the port check. In each worktree with an `anonymous-agent` sandbox,
run the following commands concurrently with the other worktree.

```sh
CONVEX_AGENT_MODE=anonymous CONVEX_DEPLOYMENT=anonymous:anonymous-agent task verify
```

Confirm that `guard:codegen` runs Convex in both logs. A message that no
generator or deployment is configured means the check skipped Convex.
Both verifications must finish without `401 BadAdminKey` and the two
configs must still have disjoint ports.
