# Guides

Calm, repeatable how-tos read *in advance* (the crisis counterpart is
[runbooks/](../runbooks/index.md)).

- [onboarding.md](onboarding.md) — get a new dev or agent productive: setup,
  where things live, the dev loop. The human entry procedure.
- [dependency-maintenance.md](dependency-maintenance.md) — measure dependency
  update maintenance proxies across cycles.
- [deploying.md](deploying.md) — how to cut/promote a release (the calm
  procedure); cross-links a rollback runbook for when it goes wrong.
- [troubleshooting.md](troubleshooting.md) — symptom → cause → fix for **dev**
  problems (broken build, failing local setup). Distinct from runbooks, which
  cover prod incidents.
- [devflow.md](devflow.md) — the `rigor`/`strategy` execution-policy model
  behind `.devflow.toml`: what each axis means, how they resolve and
  conflict, role-tier overrides, budgets, reviewer selection, registry
  ownership boundaries, and the natural-language interface.
- [bot-account.md](bot-account.md) — the `evanharmon1-bot` machine account: how
  it gets repo access, how to mint and rotate its fine-grained PAT, and why the
  collaborator grant — not the token — is where per-repo granularity lives.
- [devcontainers.md](devcontainers.md) — the dual-profile devcontainer (bot vs
  dev), local secrets via **1Password Environments**, GHCR prebuilds, and
  **Coder** setup.
- [devcontainer-performance.md](devcontainer-performance.md) — tuning CPU/RAM
  for the devcontainer; the real levers live in Coder and WSL2, not this repo.
- [devcontainer-incidents.md](devcontainer-incidents.md) — worked diagnoses of
  real devcontainer failures (lifecycle chain aborts, Claude auth lost on
  rebuild, stale Coder volumes) and where the shipped fix for each lives.
- [codex-review.md](codex-review.md) — second-model review via the OpenAI
  Codex CLI: `task challenge` / `task review`, the automatic Claude → Codex
  stop-gate toggle, and where the finding-adjudication protocol lives.
- [notifications.md](notifications.md) — messages to Slack, Telegram or Discord
  when an unattended run fails, and Pushover for emergencies: set up each
  service, store and replace its secrets, mark a workflow as urgent, and send a
  test message.
- [worktrees.md](worktrees.md) — when a piece of work earns its own git
  worktree (the three-question rule: commits, repo tooling, durability) and
  the one sanctioned way to create and remove one (`task worktree:new` /
  `task worktree:rm`), including how it pairs with Herdr.
- [herdr.md](herdr.md) — using Herdr for real work: workspaces, tabs, panes,
  agents and sessions and how they relate; everyday workflows; worktrees;
  fanning out many worker sessions from one orchestrator (subagents vs pane
  workers, lifecycle, cleanup); and running several harnesses — Claude Code,
  Codex, Antigravity, OpenCode — side by side on their own subscriptions.
- [claude-code-web.md](claude-code-web.md) — the one Claude Code on the web
  environment for all repos: setup script at a pinned release tag, network
  level, secrets and identity, what the platform's GitHub proxy does to the
  `gh` calls in the dev loop (with a call inventory), the `--cloud` /
  `--teleport` bridges, and the observations still pending a live session.
- [codex-cloud.md](codex-cloud.md) — the Codex cloud environment: the two
  documented generations and which surfaces use which, the setup script at a
  pinned release tag, agent-phase network level, secrets, what a Codex mention
  starts, the `codex cloud exec` / `apply` implementer-lane bridge, and the
  observations still pending a provisioned environment.
- [sprites.md](sprites.md) — Fly.io Sprites, the paid opt-in platform for
  autonomous remote lanes (`use_fly_sprites`): cost and account, provisioning
  from the shared bootstrap with a checkpoint, credentials on stdin, the
  network policy generated from the shared egress allowlist and applied from
  outside the VM, Herdr attachment, and the observations still pending a
  provisioned Sprite.
- [renovate-preset-publication.md](renovate-preset-publication.md) — publish
  the shared Renovate preset, then adopt it after release with policy parity
  checks and pilot repositories.

TODO: add more guides, e.g. "local development setup", "add a feature", "how X works".
