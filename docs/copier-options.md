# Copier options

Flat lookup — **grep it, don't read it.** Every input harmon-init's template
consumes, plus the deliberate answer set each harmon-platform repo targets.

**Verified against:** `19952672` with the notification answers (#2395),
2026-12-27. Counts below come from [Regeneration recipes](#regeneration-recipes).

| Kind | Count |
|---|---|
| Questions in `copier.yml` (asked + hidden) | **77** |
| — asked | **66** |
| — conditionally asked | **22** |
| — hidden (`when: false`) | **11** |
| Security-sensitive questions | **42** |
| Template-level `_`-prefixed keys | **9** |
| Distinct Jinja path-gate conditions under `template/` | **34** (over 124 gated paths, 9 of them directories) |

> The historical snapshots in
> [#544](https://github.com/evanharmon1/harmon-init/issues/544) read
> `grep -cE '^[a-z][a-z_]*:'` as "asked questions". It is not — it counts
> *every* top-level question key, asked and hidden alike. **Asked = total −
> hidden.** The drift so far: 54/21 (v4.14.3) → 55/20 (v4.17.1) → 56/20
> (v4.25.1) → 57/20 (#850) → 58/20 → 59/20 (#1042) → 60/20 → 61/20 → … →
> 69/20 (#1908) → 72/20 (#1787) → 73/20 (#1733) → 73/11 (#659) →
> 75/11 → 77/11 (#2395).

---

## Asked questions (66)

In prompt order, as defined in `copier.yml`. "Asked when" is the question's
`when:`; when the condition is false the key is **absent** from the repo's
`.copier-answers.yml` — absence means *not applicable*, not `false`.

| # | Question | Type | Default | Asked when | Drives |
|---|---|---|---|---|---|
| 1 | `project_name` | str | *(placeholder)* | always | Titles across README/docs; the `.meta` Bunch/Obsidian filenames |
| 2 | `project_slug` | str | slugified `project_name` | always | Directory/repo name, GHCR image, `.code-workspace` |
| 3 | `project_description` | str | `TODO: project_description` | always | README, package metadata |
| 3a | `author_first_name` | str | Evan | always | Per-repo author identity |
| 3b | `author_last_name` | str | Harmon | always | Per-repo author identity |
| 3c | `author_full_name` | str | `author_first_name + ' ' + author_last_name` | always | Per-repo author identity |
| 3d | `author_email` | str | `evan@evanharmon.com` | always | Per-repo author identity |
| 3e | `author_url` | str | `https://evanharmon.com` | always | Per-repo author identity |
| 3f | `author_git_provider_username` | str | `evanharmon1` | always | **Security-sensitive**: seeds repository owner, code owner and Claude allowlist defaults |
| 4 | `github_org` | str | `[[ author_git_provider_username ]]` | always | Repo URL, GHCR namespace; **≠ author ⇒ `task setup:github` adds the bot collaborator**, and seeds the `github_owner_kind` default |
| 4a | `github_owner_kind` | choice `organization`/`user` | `organization` when `github_org` ≠ author, else `user` | always | Whether the owner is an organization or a personal account: **`organization` ⇒ org-only files and branches render** (native issue types and fields, `project-automation.yml`, the organization ruleset bypass, the merge-queue question). The default is the old inference; answer `user` for a personal account that is not the author's own (#872). Once recorded, the answer no longer follows `github_org`, so a repository that moves between a personal account and an organization must change `github_owner_kind` together with `github_org`; **security-sensitive** (selects the ruleset bypass principal and the GitHub App's organization permissions) |
| 4b | `merge_queue_available` | bool | **no** | `github_owner_kind == 'organization'` | Opt in to the merge queue rule for public organization repositories or private organizations on Enterprise Cloud; unavailable on private Team repositories |
| 5 | `code_owner` | str | `[[ author_git_provider_username ]]` | always | `.github/CODEOWNERS` (frozen after first render — see `_skip_if_exists`) |
| 6 | `claude_authorized_members` | str (CSV) | `[[ author_git_provider_username ]]` | always | allowlist for the `@claude` commands (plan/implement/review) |
| 7 | `project_type` | choice `general`/`web-astro`/`web-app`/`iac`/`docs` | `general` | always | Taskfile, CI jobs, devcontainer tooling; **seeds 6 asked answers** (+ hidden `use_node`/`use_python`, and it gates `deploy_cloudflare_workers`'s `when:`) |
| 7a | `use_renovate_preset` | bool | **no** | `web-astro` or `web-app` | **Security-sensitive**: opts into the [Renovate preset pilot](guides/renovate-preset-publication.md#node-pilot), which fetches policy from a public release |
| 8 | `snyk_scan_schedule` | choice `off`/`weekly`/`daily` | `off` | always | `snyk-scheduled.yml` + its cron (`weekly` = Sunday `23 6 * * 0`) |
| 8a | `notification_channel` | choice `none`/`slack`/`telegram`/`discord` | `none` | always | **Security-sensitive**: the second step, the start by hand and the secrets in `report-failed-runs.yml`; `send-notification.sh` + its test and the guide. Limits and prices: see [Services for notifications](#services-for-notifications) |
| 8b | `use_pushover` | bool | no | always | **Security-sensitive**, **paid** after a trial: emergency messages for the workflows marked `# urgent`, with any channel or none; one can also name workflows without the mark that started to fail at the same time; renders the same files as 8a |
| 9 | `include_terraform` | bool | `project_type == 'iac'` | always | `terraform/`, `.tflint.hcl`, `terraform.yml`, 4 terraform scripts |
| 10 | `include_ansible` | bool | `project_type == 'iac'` | always | `ansible/`, `.ansible-lint`; seeds `use_python` |
| 11 | `ci_runner` | choice `ubuntu-latest`/`self-hosted` | `ubuntu-latest` | always | Render-time `runs-on`; self-hosted also enables repository-variable setup |
| 11a | `ci_runner_labels` | str (CSV) | `self-hosted,linux` | `ci_runner == 'self-hosted'` | CI workflow fallback and `--ci-runs-on` reconciliation; browser, image-build, multicore and isolated classes have separate flags |
| 12 | `deploy_cloudflare_workers` | bool | `project_type == 'web-astro'` | `project_type in ['web-astro','web-app']` | `wrangler.jsonc`, `deploy-preview.yml` |
| 13 | `license` | choice `mit`/`private` | `mit` | always | `LICENSE` (private Licensor = `organization`; MIT author = `author_full_name`) |
| 14 | `use_release_please` | bool | **yes** | always | `release.yml`, release-please config/manifest, changelog scripts |
| 15 | `release_content_paths` | str (space-separated) | `""` | `use_release_please` | `release-content-guard.yml`; **empty = no guard** |
| 16 | `use_skills_sync` | bool | **yes** | always | `.skills-sync.yaml`, `sync-harmon-devkit.yml`, `task sync:skills` / `verify:skills`; seeds `claim_release_available` |
| 17 | `skill_categories` | multiselect `universal`/`backend`/`frontend`/`infra`/`matt-pocock`/`mobile`/`repo` | seeded from `project_type` | `use_skills_sync` | **Seeds `.skills-sync.yaml` only** — never a file gate (see below) |
| 18 | `use_shared_agents` | bool | **yes** | `use_skills_sync` | Also vendors devkit subagents into `.claude/agents` + `.codex/agents/implementer.toml` |
| 19 | `use_foreman` | bool | **no** | always | `taskfiles/`, `.foreman.toml`, tag-protection rulesets, `audit-foreman-adapters.sh`; **requires `devcontainer`** (validator on Q28) |
| 19a | `ci_app_integration_id` | str | `""` | `use_foreman` | Numeric GitHub App / Integration ID for the Version Tag Creation bypass; blank means release-please cannot create version tags after the ruleset is imported; **validator** requires a positive integer |
| 20 | `foreman_additional_trusted_actors` | str (CSV) | `""` | `use_foreman` | Additional GitHub logins trusted to arm Foreman or supply prompt content; security-sensitive and deduplicated with the built-in actors |
| 20a | `trusted_orchestrator_actor_ids` | str (CSV) | `""` | always | **Security-sensitive**: GitHub actor IDs trusted for Dev Flow evidence and run records |
| 21 | `use_codeql` | bool | `project_type in ['web-astro','web-app']` | always | `codeql.yml` — free on public repos; private needs Code Security + `FULL_SECURITY_SCAN` |
| 22 | `codeql_languages` | multiselect `javascript-typescript`/`python` | seeded; `[]` when `use_codeql` off | always | CodeQL matrix — **validator**: ≥1 required when `use_codeql` |
| 23 | `use_codex_review` | bool | no | always | `docs/guides/codex-review.md`, `codex-review.sh`, `codex-gate.sh`, `task challenge` / `task review` |
| 24 | `use_codex_cloud_review` | bool | no | `use_codex_review` | Makes a terminal Codex review a **required shepherd signal** — **validator** |
| 24a | `use_claude_review` | bool | no | always | On-request `claude-review.yml` + finder; **security-sensitive** opt-in requiring paid Claude subscription or API billing, a CI GitHub App and workflow secrets; no free hosted-review tier assumed, and private repos require explicit App access. Existing adopters must opt in to retain the workflow |
| 24b | `claude_review_actor_id` | str | `""` | `use_claude_review` | **Required when on**, **security-sensitive** numeric user ID of the CI App bot posting reviews; **validator**; does not reuse `ci_app_integration_id` or the public Claude bot ID |
| 24c | `claude_review_actor_login` | str | `""` | `use_claude_review` | **Required when on**, **security-sensitive** login of that same CI App bot, including `[bot]`; verify it matches the actor ID; **validator**; never substitute `ci_app_integration_id` |
| 25 | `use_coderabbit` | bool | no | always | `.coderabbit.yaml` + bot trust |
| 25a | `coderabbit_review_trigger` | choice `on-request`/`automatic` | `on-request` | `use_coderabbit` | `.coderabbit.yaml` `reviews.auto_review` (off under `on-request`, on with drafts under `automatic`), `chat.auto_reply`, and the CHECKLIST install item; repos that answered `use_coderabbit` before it existed get `on-request` on update; **security-sensitive** (selects reviewer execution) |
| 26 | `use_gemini_code_assist` | bool | no | always | `.gemini/` (`config.yaml` + `styleguide.md`) |
| 27 | `use_greptile` | bool | no | always | `.greptile/config.json` with automatic reviews off; requires a Greptile account and App |
| 28 | `devcontainer` | bool | **yes** | always | The whole dual-profile `.devcontainer/`, `devcontainer-build.yml`, 4 scripts, 4 guides — **validator** rejects `use_foreman` without it. Turning it off later leaves the agent access entries in `.claude/settings.json`, `.gemini/settings.json` and the Codex `config.toml`, so remove them by hand. |
| 28a | `tailscale_required` | bool | no | `devcontainer` | **Security-sensitive**: requires a valid Tailscale auth key for the dev devcontainer to start |
| 29 | `use_statusline_pr_lookup` | bool | no | `devcontainer` | `statusline-pr-lookup.enabled`; read-only, bounded cached `gh pr view` fallback when Claude omits PR data — requires authenticated GitHub CLI and never prompts |
| 30 | `devcontainer_coder_folder_uri` | str | `""` | `devcontainer` | Optional captured `vscode-remote://dev-container+…` URI for the personal Coder README badge; **validator**, empty keeps only the local fallback |
| 31 | `use_antigravity_cli` | bool | no | `devcontainer` | Prompt-free Google Antigravity CLI in the bot profile — **validator** |
| 32 | `use_copilot_cli` | bool | no | `devcontainer` | Prompt-free GitHub Copilot CLI in the **bot** profile only — `COPILOT_ALLOW_ALL` + the `~/.local/bin/copilot` wrapper; **validator**, **security-sensitive** |
| 33 | `use_alternative_claude_providers` | bool | no | `devcontainer` | `claude-kimi`/`-deepseek`/`-glm` wrappers; routes **paid** keys into *both* profiles |
| 33a | `use_fly_sprites` | bool | no | `devcontainer` | `sprites/network-policy.sh` (a Fly.io Sprite's egress policy, generated from the shared allowlist) + the human-only Sprites checklist item; **paid** Fly.io org — **validator** requires `devcontainer` |
| 34 | `project_management` | choice `none`/`github`/`linear` | `none` | always | `docs/project-management.md`, `setup:github-project` / `-labels`, `close-milestone-on-release.yml` |
| 35 | `git_init` | bool | **yes** | always | `_tasks`: `git init` + scaffold commit (copy only); also the fresh-scaffold signal for the other side effects |
| 36 | `github_remote_create` | bool | no | always | `_tasks`: `gh repo create --private --push` (copy only) |
| 37 | `github_release_init` | bool | no | always | `_tasks`: `task release:init` (copy only) |
| 38 | `bunch_add` | bool | no | always | `.meta/*.bunch` + `_tasks`: `task util:bunch-install` (macOS) |
| 39 | `bunches_directory` | str | `~/Library/Mobile Documents/com~apple~CloudDocs/Bunches` | `bunch_add` | Bunch install destination — **validator** (shell-unsafe characters) |
| 40 | `obsidian_project_add` | bool | no | always | `.meta/<project>.md` + `_tasks`: `task util:obsidian-install` (macOS) |
| 41 | `obsidian_directory` | str | `~/Local/Memex/Professional` | `obsidian_project_add` | Vault destination — **validator** (shell-unsafe characters) |
| 42 | `run_task_install` | bool | no | always | `_tasks`: `task install` — **ungated on `_copier_operation`, so it re-runs on every update** |
| 42a | `organization` | str | Harmon Lab | always | Per-repo organization identity; `organization` is the private LICENSE Licensor |
| 42b | `organization_url` | str | `https://harmonlab.net` | always | Per-repo organization identity; `organization` is the private LICENSE Licensor |
| 42c | `organization_email` | str | `evan@evanharmon.com` | always | Per-repo organization identity; `organization` is the private LICENSE Licensor |
| 43 | `decisions_seed_date` | str | today (`'%Y-%m-%d' \| strftime`) | always | Names and dates the seed decision record `docs/decisions/<date>-record-architecture-decisions.md` (and its index link) — **validator** (real calendar date); recorded once, so updates never rename the seed |

### Conditionally asked (22)

`merge_queue_available`, `use_renovate_preset`, `ci_runner_labels`,
`deploy_cloudflare_workers`, `release_content_paths`, `skill_categories`,
`use_shared_agents`, `ci_app_integration_id`, `foreman_additional_trusted_actors`,
`use_codex_cloud_review`, `claude_review_actor_id`, `claude_review_actor_login`,
`coderabbit_review_trigger`, `tailscale_required`, `use_statusline_pr_lookup`,
`devcontainer_coder_folder_uri`, `use_antigravity_cli`, `use_copilot_cli`,
`use_alternative_claude_providers`, `use_fly_sprites`, `bunches_directory`,
`obsidian_directory`.

### Validators (15)

| Question | Rule |
|---|---|
| `ci_runner_labels` | comma-separated safe labels containing `self-hosted`; rejects empty labels and characters outside ASCII letters, numbers, dots, underscores, and hyphens |
| `ci_app_integration_id` | empty, or a positive integer GitHub App / Integration ID for the Foreman version-tag ruleset bypass |
| `codeql_languages` | ≥1 language when `use_codeql` |
| `use_codex_cloud_review` | requires `use_codex_review` |
| `claude_review_actor_id` | when `use_claude_review` is on, requires a positive numeric CI App bot user ID; empty is refused, and the App integration ID must not be substituted |
| `claude_review_actor_login` | when `use_claude_review` is on, requires the CI App bot login with its `[bot]` suffix; empty is refused |
| `devcontainer` | rejects `use_foreman and not devcontainer` — deliberately declared **here**, not on `use_foreman`: a validator on the earlier question reads this one's raw default and lets the forbidden combination through |
| `devcontainer_coder_folder_uri` | empty, or a captured `vscode-remote://dev-container+<even-length hex>@ssh-remote+<host>/workspaces/<workspace>` folder URI (`+` may be captured as `%2B`); rejects generic/local commands, non-hex authorities, noncanonical schemes, and incomplete captures |
| `use_antigravity_cli` | requires `devcontainer` |
| `use_copilot_cli` | requires `devcontainer` |
| `bunches_directory` | rejects any of `` ' " : # $ ` \ `` — the path renders into a Taskfile command, where those break the YAML scalar or the shell quoting around it |
| `obsidian_directory` | same character rule |
| `decisions_seed_date` | a real `YYYY-MM-DD` calendar date (month 1–12, day within the month, Gregorian leap years) — it becomes a filename and a `Date:` line, so a syntactically shaped but impossible value would be persisted forever |

### Side-effectful answers must default to `no`

`bunch_add`, `obsidian_project_add`, `github_remote_create`,
`github_release_init`, `run_task_install` — so `copier copy --defaults` stays
CI-safe. **`git_init` is the documented exception** (defaults yes; it only
touches the new project directory).

---

## Per-repo identity and organization overrides

The nine `author_*` and `organization*` questions above keep their previous
defaults and now persist in `.copier-answers.yml`. Interactive copy/update asks
them normally; `--defaults` accepts saved answers, or the unchanged defaults
when no answer exists. `author_full_name` defaults to first + last name until
saved; override it explicitly when changing a previously saved name.

Supply overrides on copy or update (repeat `--data key=value` for any of the
nine questions):

```sh
copier copy --trust --defaults --data project_name="Example" \
  --data organization="Example Company" --data author_first_name="Alex" \
  gh:evanharmon1/harmon-init example
cd example
copier update --trust --defaults --data organization="New Company"
```

Copier records those choices and reuses them on subsequent updates. A repo may
also edit the saved values in `.copier-answers.yml` before updating. Existing
repos without these keys receive the same identity defaults as before; generated
content is unchanged apart from recording these nine answers. The secret-question
list is unchanged. Review `github_org`, `code_owner`, and
`claude_authorized_members` separately when changing the author username: their
previously saved answers retain precedence over their defaults.

## Hidden answers (11, `when: false`)

Never written to `.copier-answers.yml`; recomputed on every render.

### Static (3)

| Group | Keys | Baked value |
|---|---|---|
| Paths | `projects_directory` | `~/git` — must stay `~`-relative so a generated repo never carries a one-machine absolute path |
| Demographics | `country`, `state` | United States / Kansas |

### Computed (8)

| Key | Expression |
|---|---|
| `repo_url` | `https://github.com/<github_org>/<project_slug>` |
| `ci_runs_on_default` | JSON array rendered from `ci_runner_labels` when self-hosted, else `"ubuntu-latest"` |
| `claim_release_available` | `use_skills_sync` — gates `claim-release.yml` |
| `use_node` | `project_type in ['web-astro','web-app']` |
| `use_python` | `include_ansible or project_type == 'iac'` |
| `devcontainer_image` | `ghcr.io/<github_org>/<project_slug>-devcontainer` |
| `current_date` | `'%Y-%m-%d' \| strftime` |
| `current_year` | `'%Y' \| strftime` |

`claim_release_available` gates on `use_skills_sync` **alone** — deliberately
not on `'universal' in skill_categories`. See
[conventions.md → Template authoring](conventions.md#template-authoring) for the
rule and [#622](https://github.com/evanharmon1/harmon-init/issues/622) for the
analysis; do not restate it here.

---

## Derived file/dir switches

**34 distinct conditions** gate 124 paths under `template/`, 9 of which are
directories: `terraform`, `ansible`, `taskfiles`, `.gemini`, `.greptile`, the main
`.devcontainer`, the separately gated `.devcontainer` tree containing the
status-line marker, and `sprites`. The condition lives in the *filename*, so a
false condition renders the name empty and copier drops the path.

| Condition | Renders (selection) |
|---|---|
| `devcontainer` | `.devcontainer/`, `devcontainer-build.yml`, 4 devcontainer scripts, 4 guides |
| `devcontainer and use_statusline_pr_lookup` | `.devcontainer/config/statusline-pr-lookup.enabled` |
| `use_release_please` | `release.yml`, `release-please-config.json`, `.release-please-manifest.json`, `.markdownlint-cli2.jsonc`, 3 release scripts |
| `use_node` | `.env.example`, `pnpm-workspace.yaml`, `prettier.config.cjs`, `.prettierignore`, 3 pnpm/e2e scripts |
| `include_terraform` | `terraform/`, `.tflint.hcl`, `terraform.yml`, 4 terraform scripts |
| `use_python` | `.python-version`, `pyproject.toml`, `.envrc`, `.envrc.tpl`, `python-audit.sh`, `local-secrets.md` |
| `use_skills_sync` | `.skills-sync.yaml`, `sync-harmon-devkit.yml`, `sync-skills.sh`, `sync-devkit-release.sh` + its test |
| `use_foreman` | `taskfiles/`, `.foreman.toml`, both tag-protection rulesets, `audit-foreman-adapters.sh` |
| `project_type == 'web-astro'` | `eslint.config.js`, `lighthouserc.json`, 3 `validate-*.mjs` scripts |
| `use_codex_review` | `docs/guides/codex-review.md`, `codex-review.sh` + its test, `codex-gate.sh` |
| `project_management == 'github'` | `docs/project-management.md`, `setup-github-project.sh` + its test |
| `project_type in ['web-astro','web-app']` | `design-language.md`, `tests/a11y.spec.ts` |
| `project_type == 'web-app'` | `eslint.config.js`, `codegen.sh` |
| `project_management == 'github' and github_owner_kind == 'organization'` | `setup-github-issue-fields.sh` + its test |
| `include_ansible` | `ansible/`, `.ansible-lint` |
| `github_owner_kind == 'organization'` | `project-automation.yml`, `setup-github-issue-types.sh` |
| `deploy_cloudflare_workers` | `wrangler.jsonc`, `deploy-preview.yml` |
| `use_skills_sync and use_shared_agents` | `.codex/agents/implementer.toml` |
| `use_release_please and release_content_paths` | `release-content-guard.yml` |
| `use_release_please and project_management == 'github'` | `close-milestone-on-release.yml` |
| `project_management == 'github' or use_foreman` | `setup-github-labels.sh` |
| `use_claude_review` | `.github/workflows/claude-review.yml` |
| `notification_channel != 'none' or use_pushover` | `send-notification.sh` + its test, `docs/guides/notifications.md` |
| `use_coderabbit` | `.coderabbit.yaml` |
| `use_gemini_code_assist` | `.gemini/` |
| `use_greptile` | `.greptile/` |
| `use_codeql` | `codeql.yml` |
| `use_alternative_claude_providers` | `.devcontainer/config/claude-providers.sh` |
| `snyk_scan_schedule != 'off'` | `snyk-scheduled.yml` |
| `project_management == 'linear'` | `docs/project-management.md` (stub) |
| `obsidian_project_add` | `.meta/<project_name>.md` |
| `claim_release_available` | `claim-release.yml` |
| `bunch_add` | `.meta/Code Project - <project_name>.bunch` |

**Never gate a template file on `skill_categories`** — not a filename, not a
`[% if %]`, not a computed answer's `default:`/`when:`. `task
test:category-gates` enforces it by allowlist; the reasoning is in
[conventions.md → Template authoring](conventions.md#template-authoring).

---

## Template-level settings (9)

Not answers — copier's own configuration, all in `copier.yml`.

| Key | Value / effect |
|---|---|
| `_min_copier_version` | `9.8.0` |
| `_subdirectory` | `template` |
| `_preserve_symlinks` | `true` — keeps `CLAUDE.md`/`GEMINI.md` as symlinks to `AGENTS.md` rather than dereferenced duplicates |
| `_envops` | `[[ ]]` / `[% %]` / `[# #]`, `trim_blocks`, `lstrip_blocks` — so Actions `${{ }}`, go-task `{{.VAR}}`, and lefthook `{staged_files}` appear verbatim with zero escaping |
| `_secret_questions` | `password`, `key` — excluded from the answers file. **Neither is a defined question today**; it is a pre-emptive filter |
| `_skip_if_exists` | 6 entries — see [Consumer-owned files](#consumer-owned-files) |
| `_tasks` | 8 post-generation commands |

### `_tasks` (8)

| Command | Gate |
|---|---|
| `[ -d .git ] \|\| git init -b main` | `git_init and _copier_operation == 'copy'` |
| `bash scripts/sync-agent-access.sh` (agent access to the related repos; only warns on failure) | `devcontainer and _copier_operation == 'copy'` |
| scaffold commit (guarded on `HEAD` not existing) | `git_init and _copier_operation == 'copy'` |
| `gh repo create --private --source=. --push` (guarded on no `origin`) | `git_init and github_remote_create and _copier_operation == 'copy'` |
| `task install` | `run_task_install` — **the one ungated task**; re-running it on update refreshes dependencies (Brewfile, uv, pnpm, Terraform) and lefthook hooks |
| `task release:init` (guarded on no tags) | `git_init and github_release_init and _copier_operation == 'copy'` |
| `task util:bunch-install` | `git_init and bunch_add and _copier_operation == 'copy'` |
| `task util:obsidian-install` | `git_init and obsidian_project_add and _copier_operation == 'copy'` |

Both git commands are idempotent, so adopting harmon-init **into** an existing
repo is a safe no-op. The fresh-scaffold-only side effects are additionally
gated on `git_init` because `copier copy` seeds defaults from an existing
`.copier-answers.yml` — without it a re-adopt would carry a stale `true`
forward and re-run `gh repo create` or cut a bogus `v0.1.0`.

Copier-injected context the template reads: `_copier_operation`,
`_copier_conf.answers_file`, `_copier_answers`.

---

## Inputs Copier does not own

A generated repo's behavior also depends on state no answer captures.

### GitHub Actions variables (11)

| Variable | Effect |
|---|---|
| `CI_RUNS_ON` | General CI selector; reconcile with `--ci-runs-on` and replace intentionally with `--replace-ci-runs-on`. |
| `BROWSER_RUNS_ON` | Browser-job selector; `--browser-runs-on` / `--replace-browser-runs-on`. |
| `MULTICORE_RUNS_ON` | Measured core-scaling jobs; `--multicore-runs-on` / `--replace-multicore-runs-on`. |
| `IMAGE_BUILD_RUNS_ON` | Image-build selector; `--image-build-runs-on` / `--replace-image-build-runs-on`. |
| `ISOLATED_RUNS_ON` | Isolated-job selector; `--isolated-runs-on` / `--replace-isolated-runs-on`, subject to the fail-closed invariant below. |
| `CI_APP_CLIENT_ID` | CI GitHub App client ID (paired with `CI_APP_PRIVATE_KEY`) |
| `FULL_SECURITY_SCAN` | On a repo rendered with `use_codeql: true`, opts a private repo into CodeQL (requires GitHub Code Security) and, in the same move, suppresses the Semgrep CE step in `build.yml` — a swap, not an addition. Compared as the string `'true'`. **Inert on a `use_codeql: false` repo** — see the note below |
| `ORG_PROJECT_ID` | Org Projects V2 board the automation writes to |
| `TERRAFORM_CI_ENABLED` | Enables the terraform CI job |
| `CLOUDFLARE_ACCOUNT_ID` | Cloudflare Workers deploy target |

"safe" means the selector carries no `self-hosted` label, not that it is GitHub-hosted;
a custom-label or group selector is the operator's attestation.

Routing values are JSON strings or label arrays; isolated selectors also accept
objects with a usable `labels` string or string array. On private/internal
repositories, `scripts/setup-github.sh --repo <host/owner/repo>` creates a missing
class only when its value flag is supplied and preserves existing safe values
unless that class's replace flag accompanies the value. `task setup:github`
supplies the rendered CI runner answer; pass additional class flags after `--`,
for example `task setup:github -- --browser-runs-on '"ubuntu-latest"'`. Repository values shadow inherited organization values.

Public repositories always receive all five repository overrides as exact
`"ubuntu-latest"`, even without class or replace flags. This is mandatory safety
enforcement against persistent runners inherited from an organization.

`ISOLATED_RUNS_ON` refuses `self-hosted` labels case-insensitively, including
`{group, labels}` selectors. A requested unsafe or unsupported selector fails
before any GitHub access or write. An existing unsafe repository selector fails
unless the operator supplies a safe isolated value with
`--replace-isolated-runs-on`; public repositories repair unsafe and unsupported existing values automatically
before checking organization routing. Private/internal unsupported shapes still
fail closed. Unsafe or unsupported organization selectors fail only when actually
inherited (no repository isolated override). A safe repository value, or an
explicit safe isolated value plus its replace flag, shadows them and succeeds
with a warning. Ask the organization's routing owner (whoever manages organization
Actions variables) to repair inherited values, or supply a safe repository override. An unreadable or
incomplete organization inventory is reported as unknown and does not fail the
run. `task status:setup` reports active unsafe or unsupported selectors as
violations and shadowed organization values as warnings.

**`FULL_SECURITY_SCAN` only means anything on a `use_codeql: true` repo.** Both
reads of the variable are gated on that answer. `codeql.yml` exists only when
the repo was rendered with `use_codeql: true` (it is a gated path — see the
derived-switch table). The Semgrep CE step in `build.yml` is always rendered,
but the `if:` that suppresses it is *itself* wrapped in `[% if use_codeql %]`
(`template/.github/workflows/build.yml.jinja`, the `SAST (Semgrep Community
Edition)` step) — so a `use_codeql: false` render emits the step with **no
`if:` at all** and Semgrep runs regardless of the variable. On a private repo:

| Rendered with | `FULL_SECURITY_SCAN` unset | `FULL_SECURITY_SCAN=true` |
|---|---|---|
| `use_codeql: true` | Semgrep CE | CodeQL — a swap, not an addition |
| `use_codeql: false` | Semgrep CE | Semgrep CE — the variable is inert: nothing suppresses the step and there is no `codeql.yml` to turn on |

So the variable never leaves a repo without SAST; it also cannot add CodeQL to
a repo that was not rendered with it. To move a `use_codeql: false` repo onto
CodeQL, re-render with the answer flipped — setting the variable alone changes
nothing. (On a *public* repo rendered with `use_codeql: true` the variable is
likewise redundant: `codeql.yml` runs because the repo is public, and the
Semgrep step's `if:` is false either way.)

### Secrets (14 consumed + 1 built-in + 1 commented example + 1 test fixture)

Consumed by generated workflows: `CI_APP_PRIVATE_KEY`,
`CLAUDE_CODE_OAUTH_TOKEN`, `SNYK_TOKEN`, `CLOUDFLARE_API_TOKEN`,
`R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, the six of the
[services for notifications](#services-for-notifications), plus the built-in
`GITHUB_TOKEN` that Actions supplies.

`TF_VAR_CLOUDFLARE_API_TOKEN` is **an example, not a requirement**: its only
occurrence is a commented-out `env:` line in
`template/.github/workflows/…terraform.yml….jinja`, shown as the pattern for
passing a Terraform variable through. Do not provision it unless you have
uncommented that line. The regeneration recipe below greps text and cannot see
that it is commented, so it reports 17 names; discount this example and the `OPENAI_API_KEY` test
fixture rather than provisioning them.

### Consumer-owned files

Seeded once, then frozen by `_skip_if_exists` so `copier update` never
regenerates them. Reasons are recorded inline in `copier.yml`, in the comment
block introducing `_skip_if_exists` and beside each entry:

| Path | Why frozen |
|---|---|
| `CHANGELOG.md` | release-please owns it; template merges would fight it |
| `*.code-workspace` | Generated once with a random peacock color, then tracked — regenerating churns it on every update |
| `.github/CODEOWNERS` | Encodes real access control; the template renders only `* @code_owner`, so an unfrozen copy would silently **drop** additional owners on adopt |
| `.devcontainer/related-repos.txt` | The repo's curated sibling list; the scripts stay template-owned, the list does not. A first scaffold lists `evanharmon1/harmon-init` and `evanharmon1/harmon-devkit` by default; delete either line to remove it, but keep the file, because the next `copier update` creates a deleted file again |
| `.release-please-manifest.json` | release-please state (current released version), not template content — an unfrozen copy conflicts on every update |
| `.security-audit-allowances.json` | Reviewed, expiring Node audit exceptions belong to the consumer; seeded empty once |

Also consumer-owned but *not* frozen: `.skills-sync.yaml` (the devkit pin +
category list, editable post-generation — which is exactly why nothing may gate
on `skill_categories`).

### Human-configured prerequisites (no API confirms these)

- **Codex Auto review left off**, with the repository preference *and* its
  review Trigger set to *Follow personal* — settled configuration once
  recorded under docs/CHECKLIST.md's [human-only] item (`AGENTS.md`, "Codex
  Automatic reviews must stay disabled"). Nothing in the lifecycle gates on
  it; an unsolicited Codex review is the drift signature worth reporting.
- Codex cloud-review connector installed on the repository
  (`use_codex_cloud_review` is inert without it).
- CodeRabbit GitHub App installation (`use_coderabbit`); under the default
  `coderabbit_review_trigger: on-request` automatic reviews are off and the dev
  loop requests them, so the organization's Automatic Review setting in the
  CodeRabbit UI should be off too.
- Greptile account and GitHub App installation (`use_greptile`); automatic reviews
  are off and the dev loop requests them. Starter includes one developer and
  50 credits/month, including private repos; Pro is $30/seat/month after a
  14-day trial. Qualifying non-commercial OSI open-source projects are free on
  application.
- A bot, webhook or app and its Actions secrets for `notification_channel` and
  `use_pushover`; see [Services for notifications](#services-for-notifications).
- Accounts and plans: Snyk, Cloudflare, Google (Antigravity), and the paid
  per-token keys for the alternative Claude providers.
- **GitHub plan** — draft PRs are paid-only on private repos, and the agent
  lifecycle opens every PR as a draft.
- Branch/tag protection rulesets applied.
- Foreman operator setup: bot identity and the `foreman:*` arming labels.

### Services for notifications

Read on 2026-12-27 from the services' own pages, which the generated
[notifications guide](guides/notifications.md) links.

| Answer | Actions secrets | Cost and limits |
|---|---|---|
| `slack` | `SLACK_WEBHOOK_URL` | Free plan: 10 apps, 90 days of visible messages, deletion after one year |
| `telegram` | `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` | No charge for normal bot messages; 1 a second in a chat, 20 a minute in a group |
| `discord` | `DISCORD_WEBHOOK_URL` | No price named on the pages that could be read; 15 webhooks. Messages a minute and history: not verified |
| `use_pushover` | `PUSHOVER_APP_TOKEN`, `PUSHOVER_USER_KEY` | 30-day trial, then 4.99 USD once for each platform and person. People cannot share a license, so a company pays for each person; the team plan is 5 USD for each person and month. 10,000 messages a month are free for an account, 25,000 for a team |

**Private repositories:** the names of the repository, the branch, the workflows and
the jobs, and links to GitHub, leave GitHub. A private repository of an organization on
GitHub Free cannot read organization secrets and needs its own.

---

## Fleet decision table

The deliberate per-repo target answers, from
[#544](https://github.com/evanharmon1/harmon-init/issues/544)
([updated table](https://github.com/evanharmon1/harmon-init/issues/544#issuecomment-5208033428),
2026-08-06). These are targets, not a snapshot of what each repo currently
carries — pins are brought current by the per-repo update issues under #544.
The 13 fleet repos are listed in
[`managed-repositories.yml`](../managed-repositories.yml); harmon-init itself is
not a consumer.

| Repo | project_type | foreman | foreman_trusted_extra | codex_review | codex_cloud | coderabbit | skills_sync | skill_categories | shared_agents | codeql | codeql_languages | devcontainer | alt_providers | project_mgmt | snyk |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| harmon-init *(dogfood)* | general | ✅ | AdmiralFraggle | ✅ | ✅ | ✅ | ✅ | universal, repo | ✅ | ❌ | — | ✅ | ✅ | github | weekly |
| harmon-devkit | general | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal, repo | ✅ | ❌ | — | ✅ | ✅ | github | weekly |
| evanharmon-site | web-astro | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal, frontend | ✅ | ✅ | js-ts, python | ✅ | ✅ | github | weekly |
| harmon-dotfiles | general | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal | ✅ | ❌ | — | ❌ | n/a | github | off |
| harmon-infra | iac | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal, infra | ✅ | ✅ | python | ✅ | ✅ | github | weekly |
| sommerlawn-site | web-astro | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal, frontend | ✅ | ✅ | js-ts, python | ✅ | ✅ | github | weekly |
| sommerlawn-infra | iac | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal, infra | ✅ | ✅ | python | ✅ | ✅ | github | weekly |
| sommerlawn-zoho | ? | ✅ | — | ✅ | ✅ | ❌ | ✅ | ? | ✅ | ? | ? | ✅ | ✅ | github | weekly |
| omator | web-app | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal, frontend, backend | ✅ | ✅ | js-ts | ✅ | ✅ | github | weekly |
| foreman | general | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal, repo | ✅ | ✅ | python | ✅ | ✅ | github | weekly |
| ponderous-docs | docs | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal | ✅ | ❌ | — | ✅ | ✅ | github | weekly |
| ponderous-infra | iac | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal, infra | ✅ | ✅ | python | ✅ | ✅ | github | weekly |
| ponderous-site | web-astro | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal, frontend | ✅ | ✅ | js-ts, python | ✅ | ✅ | github | weekly |
| lawnomator-site | web-astro | ✅ | — | ✅ | ✅ | ❌ | ✅ | universal, frontend | ✅ | ✅ | js-ts, python | ✅ | ✅ | github | weekly |

`?` = to be settled when sommerlawn-zoho migrates
(sommerlawn/sommerlawn-zoho#67). `—` = an intentionally empty answer or no
selected value. `n/a` = a `when:` condition excludes the question.

### Notes

- **`codex_cloud_review` everywhere** implies `use_codex_review: true`
  everywhere (cloud review requires it) — so the `AGENTS.md` readiness gate
  includes the current-head Codex cycle for every fleet repo, not just this one.
- **`use_codeql`** is on only where the repo has first-party source CodeQL can
  analyze. Only `web-astro` / `web-app` **seed** it — `copier.yml`'s
  `use_codeql` default is `project_type in ['web-astro','web-app']`. The `iac`
  rows (harmon-infra, sommerlawn-infra, ponderous-infra) and `foreman` are
  therefore **deliberate overrides of the default**, not seeds; so is the
  `python` entry on the four `web-astro` rows, since `codeql_languages` seeds
  `python` from `include_ansible or project_type == 'iac'` and that whole
  default is itself gated on `use_codeql` (an `iac` repo left at its defaults
  gets `use_codeql: false`, `codeql_languages: []`). On a private repo the
  workflow self-skips via its
  ``github.event.repository.private == false || vars.FULL_SECURITY_SCAN == 'true'``
  guard — the quotes matter, `vars.*` is always a string and the unquoted form
  compares as a number and is always false — so it costs nothing and lights up
  without a re-render if the repo goes public or gets Code Security.
- **`devcontainer` everywhere except harmon-dotfiles**, where it does not make
  sense; `use_alternative_claude_providers` is therefore `n/a` there.
- **`snyk: weekly`** everywhere except harmon-dotfiles. The cron is Sunday
  (`23 6 * * 0`).
- **`skill_categories`** follows the template seeds: `general` → universal;
  `web-astro` → universal, frontend; `web-app` → universal, frontend, backend;
  `iac` → universal, infra; `docs` → universal. **`repo` is never seeded** — no
  `project_type` produces it — so every `universal, repo` row above is manually
  added for a dev-tooling repo.
- **Absent answers.** A question that postdates a repo's pin takes the
  **current default** on the next `copier update`, not the previous behavior.
  This table is the deliberate record that replaces that default —
  `use_shared_agents` (default **yes**) being the consequential one.

### harmon-init's own row is derived, not maintained here

[`.dogfood-answers.yml`](../.dogfood-answers.yml) is the live, checked-in,
drift-gated record of harmon-init's answers — it is what `task audit:dogfood`
and `task test:dogfood-structure` read. The row above is derived from it.

The two answer different questions, so a disagreement is not automatically an
error in either: **the file wins on what this repo renders today**, and the
table states the target. Reconcile in whichever direction the decision points —
correct the row when it merely transcribed the file wrong, change the file when
the target is the deliberate one — but never leave a disagreement unrecorded.

Two entries are worth naming explicitly:

- **`use_codeql: false`** for harmon-init. The file records the reason: no
  first-party source language remains (Foreman is a pinned external CLI, not
  vendored Python), so CodeQL has nothing to analyze, and there is no root
  `codeql.yml`. #657's issue body carried an amendment reading "harmon-init
  keeps `use_codeql: true` with `python`"; that traces to #544's resolved
  question 3, which is about **`ponderousdev/foreman`**, not harmon-init, and
  #544's own decision table has always shown ❌ / — for harmon-init. Superseded
  by the maintainer decision of 2026-08-10: harmon-init stays `false`.
- **`snyk_scan_schedule`** is `off` in the file and `weekly` in the table.
  Moving the dogfood to the table is
  [#658](https://github.com/evanharmon1/harmon-init/issues/658); until that
  lands, the file is the accurate statement of what this repo renders.

---

## Dispositions

Findings carried over from #544, recorded with their evidence.

| Finding | Disposition |
|---|---|
| `_commit` recorded as a raw SHA in every `.copier-answers.yml` | **Deliberate policy.** Tags are mutable; commits are proof. The answers file is written verbatim by copier (`template/[[ _copier_conf.answers_file ]].jinja` is just `_copier_answers \| to_nice_yaml`), so this is copier's own behavior and not something the template chooses. Resolve a pin for reading with `git describe --tags <sha>`. |
| Org-repo read blocker (#544 §2) — `harmonops/*`, `ponderousdev/*`, `sommerlawn/*` returned 404 | **Resolved.** All 13 fleet repos readable as of 2026-08-07; the table above covers every one. |
| harmon-ops is 13 minor versions behind | **Excluded — deprecated.** Superseded in 2025 and split into harmon-dotfiles / harmon-infra / harmon-devkit (see the root [`README.md`](../README.md)). Deprecation is its documented reason for a stale pin; it is absent from `managed-repositories.yml` by design. |

---

## Regeneration recipes

Run from a harmon-init checkout. Update the **Verified against** stamp at the
top when you re-run these.

```sh
# every question (asked + hidden)
grep -cE '^[a-z][a-z_]*:' copier.yml                    # 77

# hidden questions (when: false)
grep -cE '^[[:space:]]+when: false' copier.yml          # 11

# template-level keys (_tasks, _subdirectory, ...)
grep -cE '^_[a-z_]*:' copier.yml                        # 9

# asked-only question names, so "asked" is never re-derived by subtraction alone
hidden="$(mktemp)"
awk '/^[a-z][a-z_]*:/{n=$1} /^[[:space:]]+when: false/{print n}' copier.yml \
  | sort > "$hidden"
grep -oE '^[a-z][a-z_]*:' copier.yml | sort | comm -23 - "$hidden"     # 66 names
rm -f "$hidden"

# conditionally asked question names and sensitive catalog size
yq -o=json '.' copier.yml | jq -r 'to_entries[] | select(.key | startswith("_") | not) |
  select((.value | type) == "object" and (.value.when | type) == "string") | .key' # 22 names
yq '._sensitive_questions | length' copier.yml          # 42

# distinct Jinja path-gate conditions, with a count of the paths each gates
# (no `find -printf` — that is GNU-only; plain `find` already prints the paths
# and the grep does not care about the `template/` prefix)
find template -name '*[[]%*' \
  | grep -oE '\[% if [^%]*%\]' | sort | uniq -c | sort -rn             # 34 lines

# gated paths (9 of them directories)
find template -name '*[[]%*' | wc -l                    # 124
find template -name '*[[]%*' -type d | wc -l            # 9

# runtime inputs Copier does not own. The `0-9` in the class is load-bearing:
# without it `R2_ACCESS_KEY_ID` and `R2_SECRET_ACCESS_KEY` both truncate to
# `secrets.R` and collapse into one line, silently dropping two secrets.
grep -rhoE 'vars\.[A-Z0-9_]+' template | sort -u        # 11
# 17 lines = 14 consumed + built-in GITHUB_TOKEN + TF_VAR_CLOUDFLARE_API_TOKEN
# (a commented example) + OPENAI_API_KEY (a test fixture). Discount the example
# and fixture by hand rather than provisioning unused credentials.
grep -rhoE 'secrets\.[A-Z0-9_]+' template | sort -u     # 17

# this doc is routed from the hub
grep -n copier-options docs/index.md
```

The **indented** `when: false` pattern is deliberate: an unanchored
`grep -c 'when: false'` also matches the section-header comment.

Read one fleet repo's live answers (repeat per repo in
`managed-repositories.yml`), and resolve its pin:

```sh
gh api repos/<owner>/<repo>/contents/.copier-answers.yml --jq '.content' | base64 -d
git describe --tags <sha>            # what that _commit resolves to
git describe --tags --abbrev=0       # the tag the fleet is measured against
```

A repo is **current** when its `_commit` resolves to the latest tag. A key is
**deliberately absent** only when a `when:` condition in `copier.yml` excludes
it — otherwise absence means the question postdates the pin.
