# Codex second-model review

A second AI model — the [OpenAI Codex CLI](https://developers.openai.com/codex/cli)
— reviews changes in this repo: manual review/challenge tasks, plus an optional
automatic Claude Code → Codex stop-gate. Those tasks are local and advisory:
nothing runs in CI, no PR check depends on Codex, and `verify`/`ci` never invoke
it. Repositories can separately opt into a required current-head result from
Codex cloud review during the integration stage. Findings are hypotheses for the
primary agent to adjudicate — the protocol and the loop caps live in AGENTS.md
("Second-Model Review").

## Setup

1. **Install the Codex CLI**: `brew install --cask codex` (macOS) or
   `npm install -g @openai/codex` (anywhere Node ≥ 18 runs).
2. **Authenticate**: `codex login` (browser OAuth against a ChatGPT account —
   the free tier has tight usage limits) or
   `printenv OPENAI_API_KEY | codex login --with-api-key` (billed API usage).
   Confirm with `codex login status`.
3. **Trust the repo in Codex** when prompted on first run. The committed
   `.codex/config.toml` raises the project-instruction budget to 128 KiB. Review
   tasks explicitly select `gpt-6.2-sol` with high reasoning, independently of
   the interactive default. A flag or a policy file can name another model or
   effort for one run (see [Finder and policy flags](#finder-and-policy-flags)).
4. **For the automatic stop-gate only — the Claude Code codex plugin.** This
   repo's `.claude/settings.json` declares the `openai-codex` marketplace and
   enables `codex@openai-codex`, so Claude Code installs/offers the plugin
   when you trust the folder. Manual install, inside Claude Code:

   ```text
   /plugin marketplace add openai/codex-plugin-cc
   /plugin install codex@openai-codex
   /codex:setup
   ```

5. **If `use_codex_cloud_review` is enabled, connect this repository to Codex
   cloud review for PR integration.** The Copier opt-in adds the policy but
   cannot grant GitHub access: a maintainer must connect Codex through ChatGPT
   and allow the repository in the GitHub connector. Availability and quotas
   depend on the maintainer's ChatGPT plan, and private repositories require
   explicit connector access. Cloud review is a required integration signal, not
   a required GitHub status check; if it stays unavailable for both bounded
   attempts, the agent stops and escalates. Where Foreman is also enabled,
   `.foreman.toml`'s `[reviewer]` table holds the same contract for
   Foreman-integrated PRs: foreman posts the configured `@codex review`
   request itself and promotes a draft only on a current-head result from the
   configured login — fail-closed, with bounded attempts.

6. **Then disable Codex Automatic reviews** — personal Auto review off, the
   repository's Auto code review preference set to **Follow personal**, and its
   review **Trigger** set to Follow personal too (an "On every push" trigger
   sits dormant while Auto review is off and arms the moment the personal
   toggle changes). Codex triggers a cloud review on three events: opening a
   PR for review, marking a draft ready, and an explicit `@codex review`. Only
   the third is usable before handoff: promotion would start a new asynchronous
   review after the handoff check. The orchestrator continues to own and watch
   the PR after promotion. Record the
   three knobs under docs/CHECKLIST.md's [human-only] item; once recorded it
   is settled configuration — nothing in the lifecycle gates on it, and the
   one thing worth reporting later is an unsolicited Codex review, the
   signature of the knobs drifting back on.

### Remote lanes

Do this setup on the machine that drives the lanes, never inside an ephemeral
remote environment (Claude Code on the web, Codex cloud): those never hold a
Codex login, so no device login, copied auth file, or API key is part of a
lane's setup. The orchestrator runs `task challenge` and `task review` against
the lane's pushed branch from its own local pane, and the lane's PR body records
that review in its stage ledger as `reviewed from <host> at <head>`. A
persistent environment (the agent devcontainer, Sprites) gets one login of its
own, made once by the maintainer when provisioning it (never by an agent), and
runs Codex locally. The rule and its reasons are in AGENTS.md
("Remote environments").

## Manual reviews

| Command | What it does |
|---|---|
| `task challenge` | Adversarial review — tries to break the change: architecture, authz bypasses, data-loss paths, unsafe rollback, races, hidden coupling, operational failure modes, needless complexity |
| `task review` | Verification checkpoint — double-checks implementation, consistency with repo conventions, error handling, and test coverage |

Both accept an explicit target and free-text focus after `--`:

```bash
task challenge                                     # auto: commits beyond the base AND uncommitted work — whatever exists
task challenge -- --base main                      # committed history only, vs main explicitly
task review -- --uncommitted                       # staged + unstaged + untracked only
task challenge -- --base main focus on the update/migration path
```

With no target flag, **both halves of the change are in scope**: the commits
beyond the auto-detected base (`origin/HEAD`, else a local `main`/`master`)
*and* the working tree. When both exist the prompt carries one manifest split
into a `Committed changes` and an `Uncommitted changes` section, and the
[embedded diff](#the-embedded-diff) is labelled the same way; when only one
exists it is reviewed on its own. If the base cannot be resolved at all, the run refuses
(exit 2) rather than falling back to the worktree half — a partial review that
exits 0 is indistinguishable from a clean pass. The explicit flags stay narrow
deliberately — `--base` is committed history only and `--uncommitted` is the
worktree only — so they remain escapes you opt into rather than a default that
quietly drops half the change.

Whichever target you pick, an empty one is refused before Codex is invoked,
with a non-zero exit. An empty scope has no correct outcome — the model either
invents one or declines, and a decline reads exactly like a clean pass, so a
capped challenge/review round would be spent banking a review that never
happened. `--base` on a dirty tree also says so on stderr: it reviews
committed history only, and the uncommitted work it excludes is often the very
change you meant to review.

`--base` also warns when the ref you named lags its own upstream and your
branch already carries some of the difference — `--base main` on a checkout
whose local `main` trails `origin/main` puts those already-merged commits
inside `main...HEAD`, so the review spends a round on findings against files
your branch never touched. The warning counts the already-merged commits caught
in the scope and names the remote-qualified alternative (`--base origin/main`),
and it is advisory: an intentionally older base still runs. Partly-updated
branches count too — rebasing onto a mid-point of the gap still leaves those
commits in scope. It stays quiet when the base has no upstream (a tag, a sha,
`origin/main` itself), when your branch carries none of the upstream commits,
when the base has run *ahead* of its upstream rather than behind, and when the
gap changes no files at all (a change and its revert) — the two scopes are
byte-identical there, so there is nothing to warn about.

### Finder and policy flags

With skills sync enabled, `task challenge` and `task review` run the resolved
stage list in order and print each finder name. Include `universal` in the
categories in `.skills-sync.yaml`, run `task sync:skills` and commit the
pinned `dev-flow-support` assets to the base branch. Its reader, the registry and
`.devflow.toml` must be present at the merge base with the default branch
(or the supplied `--base`). The tasks accept trailing focus text or
`--focus` and can select one listed finder with `--finder`. Selecting an
unlisted finder fails before any reviewer starts.

Copilot and agent prompts include the repository guidelines. For
`--uncommitted`, the guidelines table, file and default focus come from
captured `HEAD`. Finder selection and the TOML parser still come from the
merge base. Caller focus replaces the stage’s configured default focus and keeps
the guidelines. The pinned CodeRabbit CLI cannot accept prompt instructions,
so the task refuses a list containing that CLI when repository instructions
would be omitted. Codex loads its own guidelines.

Before any finder starts, the task checks that the whole list can review
the selected scope. For automatic and `--uncommitted` reviews, the pinned
non-Codex CLI combines tracked edits into one diff. If a path has both
staged and unstaged edits, that diff can lose the staged version. Select
the Codex finder alone or separate the edits. Multi-CLI worktree reviews
also check staged, unstaged and untracked changes between passes.
Committed-only reviews with `--base` or `--commit` ignore unrelated worktree edits.

For `--commit`, the governing revision is the merge base of the commit’s
first parent and the default branch. This excludes the commit itself and
earlier feature-branch edits. The task refuses a commit without a governing
parent or when the pinned dispatcher would use a different registry.

```bash
task challenge -- --finder codex-adversarial --focus "check rollback"
task review -- --finder codex-verification --policy ~/policy.json
```

A list containing an agent requires a clean local branch and a base that
shares the default branch's merge base. Each agent gets a temporary record
with the resolved policy, tier, captured head and finder slot. The task
prints the candidate JSON before removing the record. To keep a candidate
in an existing run, select one agent and pass its full `--envelope` arguments
and run policy. Agent passes cannot review uncommitted work or a single
commit. Use `--model` only for a single finder. If any selected finder is an
agent, the task rejects `--reasoning` before starting any reviewer because
policy sets the agent's effort.

`task challenge:codex` and `task review:codex` always run Codex directly.
Without skills sync the public tasks keep those same bindings. These direct
calls accept only the stage's built-in Codex slug and take focus as trailing
text. Without `--policy` they use the script defaults.

`--policy <file>` supplies an already resolved JSON projection. The stage
list comes from `stages` and model settings from `finder_models`. A relative
path starts at the repository root for tasks. Keep the projection outside
the worktree so it stays out of the review. Public stage tasks with skills
sync take one snapshot for all finders. An explicit agent envelope still
requires that snapshot to match the run’s `policy.json` byte for byte.

The dev-flow skills make the policy file and pass it; if you make one yourself,
resolve it with the vendored reader from the merge base with the default branch,
as `AGENTS.md` ("Rigor and Strategy") says, because a branch must not choose the
model that reviews it. A repository without the vendored skills can use a file
resolved elsewhere, or leave the flag out.

For the model and the effort separately, the first of these that names a value
wins: `--model` or `--reasoning`, then the policy file, then the script default.
As shipped, the registry and policy name neither for the Codex finders, so the
defaults apply. When either flag is given, the run says on stderr what it uses
and where each value came from, before Codex starts:

```text
==> codex-adversarial: model gpt-6.2-sol [default — ...]; reasoning effort high [default — ...]
```

The direct Codex script exits 2, before Codex starts, on a finder this script does not run, a
finder the policy does not list for the stage, a finder the policy gives to
another tool, a file that is missing, unreadable, or not a resolved policy, a
policy the reader rejected (`cross_validation.errors`), a schema v3 policy, and
a model name, effort, or other text value that is not valid. Exit status 2 is
the script's own: plain `task` turns it into 201, and `task --exit-code` passes
it on. `--policy` needs `jq`.

### Read-only reviews

A review is meant to read the change, not to run the project. The script asks for
that in two ways, and no option or focus text removes either of them:

- It starts `codex exec --sandbox read-only review`, unless your own Codex
  configuration selects a [permission profile](#permission-profiles). The flag
  sets the sandbox for the commands that Codex runs under it. Codex can still
  read files and run commands that only read, but a command in this sandbox that
  writes a file, in the repository or in the temporary directory, fails. During a
  review Codex also refuses requests to run a command outside the sandbox. Allow
  rules are an exception, described below.
- The prompt ends with a rule not to run tests, builds or any other project
  task. It comes after the focus text, the guidelines and the diff. If only a
  test run could settle a finding, Codex says so in the finding.

The rule in the prompt is an instruction to a model, so it lowers the chance of
a test run but cannot exclude one. The read-only sandbox keeps such a run from
leaving files behind, unless a Codex allow rule matches the command.

An allow rule is a rule with `decision = "allow"`. Codex loads such rules from
the `rules` folder of your Codex home directory, from the system's folder
`/etc/codex/rules`, and from the repository itself if you have marked the
repository as trusted. A command that matches an allow rule runs outside the
sandbox, without a question, and can write files. The header still says
`sandbox: read-only`. This was seen on 2026-12-26 with Codex 0.178.0 and
0.180.0: with an allow rule for `touch`, that command created files in the
repository and in the temporary directory, and a shell script with an allow rule
wrote a file too. Writing commands that matched no rule still failed. This
script does not change these rules, so an allow rule for a test or build command
also applies during a review.

A branch under review can therefore bring its own allow rule into a trusted
repository, and a command that matches it can write files although the flag is
set. This was also seen on 2026-12-26 with Codex 0.178.0 and 0.180.0. So check
the repository's Codex rules before you review a branch that you do not trust.

`--config sandbox_mode="read-only"` would not be enough. Where
`/etc/codex/managed_config.toml` sets `sandbox_mode`, as the devcontainer image
does, Codex ignores that override without saying so. The `--sandbox` flag works
there and also wins over the user's own `config.toml`. It belongs to
`codex exec` and must stand before `review`. Codex 0.178.0 and 0.180.0 were
checked with real write attempts on 2026-12-26. To check another version, look
for `sandbox: read-only` in the header that Codex prints at the start of a run.

The read-only sandbox needs the same support from the system as Codex's other
sandboxes. Where a container does not allow it, Codex cannot run any shell
command during a review, and reviews from the embedded diff alone.

#### Permission profiles

A permission profile is a `[permissions.<name>]` table in the Codex
configuration, and the key `default_permissions` selects it. A profile can
forbid Codex to read some paths. The `--sandbox` flag would replace the profile,
and Codex could then read those paths. So the script leaves the flag off when it
finds that key in your own Codex configuration.

The script looks for the key in these files, in every line but a comment:

- `config.toml` in your Codex home directory, also where `CODEX_HOME` moves it
- `/etc/codex/config.toml`
- `/etc/codex/managed_config.toml`

A note at the start of the review names the file. If one of these files exists
but cannot be read, the script also leaves the flag off and says so. The rule in
the prompt always stays.

The script looks nowhere else. An organization can also send Codex settings
through macOS device management or its cloud policies, and the script does not
see a profile that is selected there. It passes the flag, the flag replaces that
profile, and Codex can then read the paths that the profile forbids. The script
prints no note about it. This is a known gap. Limits that the organization sets
as a requirement, not as a setting, stay in force. If you also set
`default_permissions` in your own Codex configuration, the script leaves the flag
off. The gap is known from the source of Codex 0.180.0 and from a test on
2026-12-26 with a stand-in for such a setting on Linux. It was not tried on a
real Mac or with a real cloud policy.

The script does not read a Codex configuration file inside the repository. The
branch under review could change that file, and so choose the permissions for its
own review. A profile that is selected only there is therefore replaced by the
flag during a review. If you want to keep a profile, select it in your own Codex
configuration.

Codex itself still reads the repository's file if you have marked the repository
as trusted. When your own profile keeps the flag off, a profile selected in that
file replaces yours, also one that allows writes. This was seen on 2026-12-26
with Codex 0.180.0. So check that file before you review a branch that you do
not trust.

An administrator can require a profile in `/etc/codex/requirements.toml`. The
script does not read that file. Such a profile can stay in force whatever the
script passes, also one that allows writes. The `sandbox:` line that Codex prints
at the start of a review shows which sandbox is really in force. It does not show
which paths a profile forbids Codex to read.

Without the flag, only your profile can keep Codex from writing files during a
review. A profile that should do that has to say so itself:

```toml
default_permissions = "fenced"

[permissions.fenced]
extends = ":read-only"

[permissions.fenced.filesystem]
"/path/to/private/files" = "deny"
```

On 2026-12-26, with Codex 0.180.0, a review with such a profile could not read
the denied folder and could not write a file.

Where a managed configuration sets `sandbox_mode`, as the devcontainer image
does, a profile has no effect, with or without the flag. If you still select one
there, the flag stays off and the managed mode decides what a review can write.

### The embedded diff

The prompt carries the diff itself, for exactly the scope the manifest lists,
so Codex can review the change even where it is not allowed to run a shell.
Codex may still read files for context where it can. For uncommitted work the
diff has separate staged, unstaged, and untracked parts, and they come before
the committed part. The run reports what it embedded:

```text
==> Embedded diff: 12 of 12 file diffs, 48211 bytes
```

The diff is limited to `CODEX_REVIEW_MAX_DIFF_BYTES` (default 400000; `0`
removes the limit). A file whose diff does not fit is left out whole, and
smaller files after it are still embedded. If no file fits, the first one is
cut at a line boundary. The prompt and stderr both name:

- every file left out or cut, with its size. The manifest still lists it, up
  to the manifest's own 200-entry cap, and the reviewer is told to name each
  one it could not review;
- files git does not show as text: binary files, and files a `-diff` attribute
  marks as binary;
- untracked Git repositories and untracked links to directories, because what
  they lead to is not in the diff. A scope that holds nothing but such paths
  is refused, naming them.

The Codex CLI refuses a prompt that is not valid UTF-8. Bytes in the diff that
are not valid UTF-8 are shown as `�`, and a NUL byte as `?`. A change in such
bytes may be invisible in the diff, so such a file must be read directly. The
prompt and stderr say so, even if that file was then left out for its size,
which is measured after the replacement. This check needs Node. Without it the run says so on
stderr and sends the diff unchecked, and the CLI refuses the prompt if it holds
such bytes.

The diff shows content as Git would commit it, after clean filters such as Git
LFS, so an LFS file appears as its pointer. A submodule shows only its commit
ids, never its content.

Read an `INCOMPLETE DIFF` note as a gap in the review unless the verdict covers
those files. Raise the limit or review the change in parts. The CLI also has its
own limit on prompt length and fails the run when the prompt exceeds it.

The change under review is untrusted text inside the prompt. It sits between
`BEGIN DIFF` and `END DIFF` lines that carry the diff's own content hash, which
the diff cannot contain, and the prompt tells Codex to treat everything between
them as data. That lowers the risk of a change steering its own review; it does
not remove it, so findings and verdicts are still hypotheses to adjudicate.

External diff drivers, textconv filters, colour, context size, and path
prefixes are fixed, whatever the local Git configuration says. A diff that
cannot be produced stops the run with exit 2 before Codex is invoked, and so
does a working tree that has unresolved conflicts or whose file list changes
while the diff is collected.

### Review guidelines

Both modes send the repository's own reviewer instructions — review
priorities, the normative P0–P3 severity scale, and the repository-specific
invariants — from **one canonical file**,
[docs/review-guidelines.md](../review-guidelines.md) by convention, so the
local finder and the PR-side reviewers read the same copy. `.devflow.toml`
names it:

```toml
[review_guidelines]
file            = "docs/review-guidelines.md"  # repo-relative; or set `text` instead
# text          = "First rule\nSecond rule"  # inline alternative; mutually exclusive with `file`
challenge_focus = ""   # appended to every local challenge pass when the CLI gives no focus text
review_focus    = ""   # likewise for the local review pass
```

The prompt is assembled as the mode preamble, then the guidelines, then the
severity scale, then the focus — the CLI's focus text when given, else the
configured `*_focus` for the mode — then the manifest and the embedded diff, and
last the [reading-only rule](#read-only-reviews). With nothing configured and no
conventional file, the instructions are the built-in text alone, byte for byte
(the test holds a golden copy of the whole prompt).

**Both the table and the file are read from the review's base revision, never
the working tree** — the merge base for a branch-scoped review (explicit
`--base`, or the auto-detected union of commits and worktree), the commit's
parent for direct Codex `--commit`, `HEAD` for `--uncommitted`. For a public
stage with skills sync, `--commit` reads the guidelines and reader at the
same governing revision as the finder list, derived from the first parent
and the default branch. Committed guideline edits take effect immediately
for `--uncommitted` and after merge for a new branch review. Codex materializes
the policy reader from the same revision as the instructions. It uses
harmon-init’s own reader here and the vendored `dev-flow-support` copy
where available elsewhere. A reader that predates the table
ignores it — the pinned harmon-devkit reader does until
evanharmon1/harmon-devkit#1289 is released and pinned — and the finder then
falls back to the conventional path at that revision, so the table can ship
before the reader projects it. The run says which copy governed:

```text
==> Review guidelines: docs/review-guidelines.md at 1f7f961b
```

Where the reader knows the table, a configured `file` that does not exist at the
base revision stops the run with exit 2, before Codex starts. An unsafe path —
absolute, option-like, a `..` segment, a backslash or NUL — does not stop it:
the runner prints a note and reads the conventional `docs/review-guidelines.md`.
The schema refuses an unsafe path. The validation rules and the reader's
projection are in [devflow.md](devflow.md) under "Review guidelines".

### Trusted runner for another checkout

A confidence-stage launcher can hold the runner and its libraries fixed while
reviewing a different candidate checkout:

```bash
/path/to/trusted-release/scripts/codex-review.sh challenge \
  --repo-root /absolute/path/to/candidate --base origin/main
```

`--repo-root` changes only the repository being reviewed. The runner still
loads `review-scope.sh` and any profile instructions from its own trusted tree,
then runs every Git scope operation and Codex itself from the target. The path
is resolved physically and must name the target worktree root, not a
subdirectory. Omitting the option preserves the ordinary same-checkout
behavior used by `task challenge` and `task review`.

The option does not decide what is trusted. The launcher must obtain the
runner from the target repository's captured default branch or from an
operator-pinned, immutable released checkout outside the candidate. The latter
is the first-adoption path when the candidate introduces this interface or
changes the confidence machinery itself; without either source, fail closed
instead of executing the candidate copy.

### Standardize application profile

For a committed harmon-init update, the local review runner accepts the
`standardize` profile and a pre-generated frozen-render bundle:

```bash
task challenge -- --profile standardize --release v4.44.0 \
  --frozen-render /path/to/review-render-bundle --base origin/main
task review -- --profile standardize --release v4.44.0 \
  --frozen-render /path/to/review-render-bundle --base origin/main
```

The bundle is one directory shared by every finder in the run. It contains
`metadata`, `previous/` and `current/` render trees, plus NUL-delimited
`conflict-resolutions.nul` and `repo-owned.nul` path lists (empty files are
valid). Its `metadata` file has exactly these fields:

```text
format=harmon-devkit-review-frozen-render-v1
release=<requested release>
previous-release=<previous release>
base=<full merge-base commit object ID>
head=<full reviewed-head commit object ID>
```

The runner refuses a bundle whose release or commit IDs do not match the
review. It takes `diff-template.sh` from the merge base, checking the consumer
layouts (`.claude/skills/...` and `.agents/skills/...`) before harmon-devkit's
source layout. Generated repositories need a synced standardize-repo skill
with this capability committed at the merge base; a helper added only at the
reviewed head is insufficient. `diff-template.sh --review-exclusions` reads the frozen trees
and emits the NUL-delimited paths that both match the previous render at the
merge base and the requested render at the head, including Git mode. It does
not invoke Copier or fetch a template, so every finder gets the same
pre-generated input.

From harmon-devkit v0.66.0 the helper also authenticates the bundle. Produce
it with the sibling `render-bundle.sh` instead of by hand:
`render-bundle.sh --previous-release <previous> --release <release> --base
<merge base> --head <head> --output <bundle> <repo>`. That writes `-v2`
metadata, and its own documented requirements are Python 3, Copier and yq v4.
The runner takes the verifier from the same merge-base package as the helper,
and the helper refuses exclusions when it is missing. Verification re-renders
both releases with Copier, so authenticated review needs Copier wherever it
runs; the v1 description above applies to earlier packages.
Customized files, `.copier-answers.yml`, listed conflict resolutions, and
repo-owned files stay in scope. If filtering would remove the whole diff, the
runner clears the exclusions and restores the full diff under the standardize
profile. That fallback uses the ordinary capped manifest and its Git
re-enumeration marker, which recovers the exact full scope because no paths are
excluded. A filtered scope over 200 entries is refused because re-enumerating
the unfiltered diff could include paths the profile excluded; narrow the
committed diff and retry. This profile requires an
explicit `--base` and follows the committed-only scope of that target; a dirty
tree produces the usual warning that its uncommitted work is outside the
review.

Review whether the release was applied correctly to this repository and treat
template content as given. The default disposition for a template-content
finding is **filed upstream**; that determines where its fix lands, not its
severity. A confirmed P0/P1 affecting this repository still blocks and needs a
local override, a release choice that avoids the issue, or escalation, with the
template defect filed upstream as well.

Inside Claude Code the plugin's slash commands are the interactive
equivalents: `/codex:review` and
`/codex:adversarial-review --base main --background` (with extra focus text
allowed after the flags), plus `/codex:status` / `/codex:result` for
background runs.

### Duration and backgrounding

A round is **minutes, not seconds** — 5–15 is ordinary and passing ten is not
unusual. The cost tracks how much the reviewer *reads*, not how large the diff
is: it re-reads AGENTS.md, this guide, and whatever those point at on every
round, so a three-line docs change can run as long as a feature branch.

That is longer than a typical agent's tool-call timeout (Claude Code's Bash
tool caps at 600s), so an agent must **start these tasks in the background and
poll** rather than blocking one call on them — otherwise an ordinary round
surfaces as a timeout and reads like a hang. Use the harness's own background
execution (in Claude Code, the Bash tool's background option): it owns the
process, reports completion, and can cancel the run and its children. Where a
harness has no such primitive, run the task in a terminal you can watch —
do not hand-roll a supervisor around it in the shell, which trades a ten-minute
wait for orphaned processes, races over shared log files, and a completion
signal that the reviewed diff can spoof.

Two things not to change when backgrounding:

- **The target.** Bare `task challenge` keeps the auto-selection above — the
  branch's commits and the working tree, whichever exist. At this point in the
  loop the tree is normally dirty *and* the branch has commits, so a hardcoded
  `-- --base main` would review the committed branch and silently skip the
  very work being challenged (and name the wrong base in a repo that does not
  use `main`). Add a target flag only when you mean to narrow. Note
  `origin/HEAD` is a *cached* ref: if the remote's default branch moved,
  refresh it with `git remote set-head origin --auto`, or the auto-selected
  base is silently the old one.

  The explicit scopes do not overlap: `--uncommitted` reads the worktree,
  `--base` diffs commits, and **neither covers both**. That is why passing one
  mid-loop is risky — an uncommitted fix under `--uncommitted` narrows the
  re-run to just that fix, and the clean pass then attests to the fix rather
  than to the whole change. Bare `task challenge` covers both halves, so it is
  the right thing to re-run — and it is why commit boundaries never change what
  a round sees.

  Commit anyway, and push: each adjudicated round ends in one conventional
  commit pushed to the branch, which the Dev Loop makes the rule rather than a
  tidiness preference. It also keeps the committed half authoritative and
  shrinks what Codex has to reconcile. What it does not do is decide the exit
  condition — that is still the adjudicated rounds, whatever the tree looked
  like when each one ran.
- **The runner.** Background `task challenge` itself, not
  `/codex:adversarial-review --background`: the slash command calls Codex
  directly, so it never receives the P0/P1/P2/P3 scale that
  `scripts/codex-review.sh` writes into the prompt. Fine for an interactive
  spot-check; it cannot establish the adjudicated-clean rounds this loop gates
  on.

**Then leave the tree alone until it finishes.** `codex-review.sh` captures the
file manifest and the diff at launch, but Codex reads the files around the
change as it runs — so editing, staging, or committing mid-review has it read a
repository that no longer matches the diff it was given. Backgrounding buys
polling, not parallel edits: if there is other work to do, do it after the
verdict. Should you capture the output to a file, keep it under
`git rev-parse --git-path` rather than in the worktree — for the same reason
the deferred-findings sidecar lives there, a stray worktree file lands in the
next bare `task challenge`'s scope as part of the change under review.

**Still running is not hung.** `codex exec` streams events as it works, so
growing output is the liveness signal — poll it instead of inferring. Long
gaps between events are normal, and relaunching never resumes a run, it starts
a fresh one, so re-running a live review doubles both the wall clock and the
Codex usage the first one already spent. Bound the patience rather than the
run: if the output has been static for **~20 minutes** — well past any normal
gap — treat it as wedged on a stalled API call rather than thinking, cancel it
through the harness that started it, and only then start over.

## The automatic stop-gate

```bash
task codex:gate:enable    # turn on for this repo on this machine
task codex:gate:disable   # turn off
task codex:gate:status    # inspect
```

Disarming the gate is a human-only action, enforced in layers: the toggles
sit in `permissions.ask` in `.claude/settings.json`, and `disable`
additionally refuses to run without an interactive terminal — permission
prefix rules alone can be sidestepped with flag placement (e.g.
`task --silent codex:gate:disable`), but agent shells never have a TTY. A
gated agent must never disable the gate to get past a BLOCK — adjudicate or
escalate instead. (This is friction against silent disarmament, not an
absolute boundary: the plugin's own `/codex:setup --disable-review-gate` is
outside this repo's control, which is why the AGENTS.md prohibition exists.)
`enable` also refuses when the plugin is explicitly disabled in Claude Code
settings (`enabledPlugins`): an installed-but-disabled plugin registers no
Stop hook, so the armed flag would report protection that does not exist.

Mechanics: the codex plugin registers a Claude Code **Stop hook**. While the
gate is enabled for a workspace, every time Claude finishes a turn the hook
runs a fresh, read-only Codex task over the repo and Claude's last message;
Codex answers `ALLOW:` or `BLOCK: <reason>`. A block feeds the reason back
into Claude, which must address it (or refute it — see the adjudication
protocol) before it can finish. Non-editing turns are allowed through.

The tasks flip the same per-workspace `stopReviewGate` flag as
`/codex:setup --enable-review-gate` (plugin data dir keyed by workspace path
— note a git worktree is a different workspace with its own flag; the state
is per-user and per-machine, never committed). Fail-open is **narrower than
it looks**: only a missing codex binary makes the hook log guidance and let
Claude stop. An installed-but-unauthenticated codex makes the review task
fail, which the hook converts into a **block on every turn** — so
`task codex:gate:enable` refuses to arm the gate unless `codex login status`
succeeds, and if auth expires while the gate is on, recover with
`codex login` or `task codex:gate:disable` (disable/status never require
auth; disable does require an interactive terminal).

Loop safety: Claude Code caps consecutive stop-hook continuations, and repo
policy caps the adversarial/review loops (AGENTS.md "Dev Loop"). The
gate reviews after **every** turn while enabled and each run costs Codex
usage — enable it for high-consequence work (migrations, auth, concurrency,
release plumbing), disable it for routine development.

## Intended workflow

```text
task check      # fast inner loop while editing
task verify     # definition-of-done gate
task challenge  # adversarial second model — adjudicate, fix, re-challenge
                # until TWO CONSECUTIVE rounds adjudicate to zero P0/P1
                # (a round with no findings ends it once the level's
                # min_rounds floor is met), under the challenge cap
                # resolved from .devflow.toml
task review     # verification checkpoint — same convergence rule, under its
                # own resolved review cap
task security   # Semgrep CE + gitleaks + dependency audit — pre-publication gate
# → open a DRAFT PR, then integrate it: watch CI + reviews, settle the deferred
#   P2s, adjudicate → fix → push, under the integration and remediation caps
#   (independent of the loops above)
#   where Codex cloud review is connected: one terminal clean current-head cycle
#   with all findings settled ends the stage
#   where Codex cloud review is connected: two consecutive clean cycles stop
#   P2 fix pushes; P0/P1 still get fixed within cap
#   every readiness gate still applies
# → readiness gate passes → gh pr ready (the handoff to a human)
# → merging stays a human decision
```

The full staged loop, including PR integration and the handoff check, is defined
in AGENTS.md ("Dev Loop"). The PR is a **draft** during those stages; promotion
is the handoff, and the orchestrator owns and watches it until merge or close.

The caps are not written down here, or in AGENTS.md. They live in
[`.devflow.toml`](../../.devflow.toml): a `rigor` level selects a
`[rigor.<level>]` profile pointing to a `[rounds.*]` policy that sets
`challenge`, `review`, `integration`, and `remediation` ceilings plus
`min_rounds`, and **AGENTS.md alone defines how a change resolves
one** — restating that chain here would only give it a second place to drift
from, and which inputs are even available depends on how the repository is
set up. Challenge and review bound confidence passes; where Codex cloud review
is connected, `integration` bounds current-head Codex review cycles;
`remediation` bounds integration-stage fix
pushes. These numbers move together with the resolved policy, and a cap of 0
disables only the work it names, never a deterministic gate, a security scan, or
the other readiness-gate conditions — under an `integration` cap of 0 only the
current-head Codex condition drops out, exactly as `AGENTS.md` § Handoff check
states; CI, thread replies, and the rest still apply. Announce
the resolved profile — caps and floor included — when you enter the loop.

If Codex cloud review is connected to the repo, PRs
get a cloud pass too: inline comments only for high-priority findings, a
👍 from the pinned Codex bot actor ID `199175422` on the exact
`@codex review` trigger comment as the clean pass. That reaction must post
after both the current head was pushed and its review request was created —
with one exception: where the integration stage implements **carry**, a clean
verdict on an earlier head (a 👍 included) also attests a head that moved only
by a base catch-up merge leaving the change's canonical diff byte-identical, so
no new request is made for that head. That catch-up is normally GitHub's
update-branch, and `carry` runs only after CI settles on the new head. `AGENTS.md` § "Dev Loop" (the
current-head Codex contract) states the condition and when carry is active.
Those requests are explicit and made while the PR is draft — which is why
Automatic reviews must be off (setup step 6): an automatic review triggered by
`gh pr ready` would land after the gate that promoted the PR.

## Convergence: when a stage ends

A stage — `challenge` and `review`, counted separately — ends when
**two consecutive rounds adjudicate to zero P0 and zero P1 findings**. Those
rounds may come back empty, all-P2 as labeled, or P1-labeled and adjudicated
down to
P2; what counts is the **adjudicated** column of your adjudication table, not
the label Codex attached. The second such round *is* the confirmation, so no
extra run is owed after it. A stage whose resolved cap is **0 never opens**:
zero rounds run, and none of what follows applies to it — every deterministic
gate and adjudication obligation elsewhere is unaffected. For any stage whose
cap is 1 or more, two cases exit faster still than the two-consecutive rule.
A round with **no
findings at all** ends the stage on the spot **once the level's `min_rounds`
floor is met** (`0 <= min_rounds <= cap`; the built-in fallback of 1 applies
only when `.devflow.toml` is entirely absent — a *present* config's review
policy omitting `min_rounds` is a validation error, never a silent default)
— an empty round is exactly
the older "clean re-run" exit, so neither a trivial change nor a clean
post-fix re-run pays for a confirmation pass, and the floor only delays
that one shortcut. The other two exits need no separate floor check: two
consecutive clean rounds are two rounds regardless of the floor, and a capped
final round runs exactly the cap, which is always at least `min_rounds` by
construction. And a **capped
final round** — including a cap of exactly 1, where that single round is
both the first and the last — that adjudicates to zero P0/P1 ends the stage
by itself: the
confirmation it would otherwise owe is a run the cap forbids, and escalation
at the cap is reserved for P0/P1 findings that persist — a clean last round
is convergence, not disagreement.

The old rule charged for three things it never delivered. A confirmation run
after an all-P2 round: `harmon-init#725` ran roughly ten gate iterations for a
six-line documentation fix, most of them re-attesting a change nobody disputed.
Label inflation: a reviewer-labeled P1 that adjudication settled as a P2 still
bought a fix-and-re-run cycle, which is how `harmon-init#664`/`#666` spent
their late rounds — at 30–45 minutes apiece. And scaffolding drift: each round
of hardening added surface for the next round to attack, and every finding
along the way was individually defensible.

The **scaffolding damper** is what replaces the cap as the first line of
defense. At round 2 — the earliest round that can show the pattern — say on
the table, for each finding, whether its subject exists only because an earlier
round of the same stage added it. Where it does, adjudicate it with one of
four dispositions written down: delete the scaffolding, restructure it to
invariants, split the mechanism out (only when and exactly as harmon-devkit's
`specs/dev-flow-v2.md` § "The split strategy" allows), or state that the code
is in scope and why the change needs it.

**Restructuring to invariants** is deletion by abstraction, and it is the
disposition to reach for when plain deletion is unavailable. Some artifacts —
specs, policy documents, AGENTS.md itself — accrete procedure-prose that
earlier rounds legitimately demanded, so it cannot just be dropped without
dropping the obligation with it. Instead, replace the attackable procedure with
the universally-quantified property it was approximating, delegate the
mechanism to the implementation surface that can actually be tested, and carry
the round's attack scenarios across as required test cases. The wording seam
the next round would have attacked is gone, and the obligation survives as a
property plus its tests rather than as prose. Three rounds of trust-rule
whack-a-mole in the 2026-08-13/14 spec session ended in exactly one such
restructure. It shares deletion's accounting: it does not re-score the round
that raised the findings, and it must be named on the table and in the commit
message, because "the procedure is gone" and "the requirement is gone" look
identical in a diff and are not the same thing.

A deletion does not re-score the round
that flagged the code — the finding keeps its adjudicated priority there, and
it is the **next** round, reviewing the tree without it, that finds nothing
left to re-raise and counts toward convergence. Reflexively hardening the
previous round's fix is the failure mode; naming it on the table is the
check.

Two things do not move. The **per-stage cap** stands — whatever rigor level
resolved it — and persistent
P0/P1 disagreement at the cap is escalated rather than iterated on. And the
deferred-P2 chain is a **precondition** of the exit, not a casualty of it:
every P2 open at convergence must already be in the sidecar below, so
`gh pr create` can move it into the PR body and the integration stage can settle it. An
exit that drops a P2 is not an exit.

Where Codex cloud review is connected (the `use_codex_cloud_review` answer),
integration retains its ordinary exit: one terminal clean current-head Codex
cycle with every finding settled ends the stage. Clean means zero adjudicated
P0/P1; P2-only counts as clean, so a P2-only cycle 1 whose findings are declined
or filed needs no second cycle on that unchanged head. Two consecutive clean
cycles bound **fixing P2s**: no further remediation push is made for P2 findings;
settle them without a push, declined with evidence or filed together as one
follow-up issue. A confirmed P0/P1 from any reviewer, including a late human
review, breaks the streak and is fixed within the remaining `remediation` cap.
Record dispositions, thread replies and ticked PR-body entries; every readiness
condition still applies. Exempt cycles count, carries do not, and incomplete
attempts or retries cannot supply another completed cycle.

Where Codex cloud review is connected (the `use_codex_cloud_review` answer),
from integration cycle 2 onward, record each finding's origin in earlier
remediation pushes and its delete / restructure / keep-with-scope-reason
disposition on the table. When every finding concerns that added surface (the
tell), never make another hardening push. Deletion or restructure pushes are
permitted within the `remediation` cap; otherwise settle P2s by filing.
**Filing settles P2s only**: a tell holding confirmed P0/P1 keeps the PR draft,
and escalation **leads with descoping**. On a second finding of the same kind,
sweep every surface that states or feeds the rule before fixing it: rule copies
across twins/docs, and input surfaces enumerated one member at a time. The earlier
finding's fix counts as one already-covered surface; fix the confirmed cause
across the rest of that set in one remediation round.

Where Codex cloud review is connected (the `use_codex_cloud_review` answer),
the ledger names which exit ended the stage — settled clean cycle, P2 fixing
ceiling, tell, or cap — and its qualifying cycles, preserving separate
integration/remediation and exempt/carried accounting.

## Finding priorities

Both modes ask Codex to label every finding on the P0–P3 scale. **The scale's
single normative statement is [docs/review-guidelines.md](../review-guidelines.md)
("Severity scale")**; it is not restated here. `scripts/codex-review.sh` sends
those same lines in its prompt — not the Codex CLI's own priority labels,
which are an undocumented convention that can change, so the gate still means
what it says when Codex's output format moves — and `task test:codex-review`
fails when the file and the prompt differ. The label is the reviewer's opening
claim; what the local loops gate on is the **adjudicated** priority — your
verdict after verifying the finding (see "Convergence: when a stage ends"
above). Adjudication may downgrade a label with evidence, never silently drop
one. Only `P0` and `P1` gate `challenge`/`review`.

That prompt reaches the **local** tasks only. Codex **cloud** review runs on
its own instructions and has been seen badging a finding off this scale (a
real `P3` on `harmon-init#918`, before P3 was defined here). So the scale
closes with a property rather than a list.

**A label is a hypothesis; the adjudicated severity is the verdict.** This
holds for every finding from every reviewer, and P3 is not an exception to it:

- The severity that counts is the one **you** adjudicate on evidence, never
  the one the reviewer wrote. That is already how P0 and P1 are handled; the
  scale just makes it explicit at the bottom too.
- **Adjudication alone decides deferral.** The sidecar records what is
  *deferred*, so an entry is owed only for a finding that is both unresolved
  and carried forward: one fixed in place leaves nothing to defer, and one
  adjudicated genuinely cosmetic leaves nothing to carry. What the badge may
  never do is skip the adjudication that decides which of those it is — the
  `P3` on harmon-init#918 was a real parsing defect, so this is an observed
  failure mode, not a hypothetical one.
- A badge **off** the scale, or absent entirely, starts at **at least a P2**.
  A future `P4` is triaged, never dropped for being unrecognized.

Nothing in that depends on which reviewer produced the badge, so no
provenance rule is needed: an under-labelled finding is caught by adjudicating
it, wherever it came from.

**Calibration.** In the guidelines file the fenced scale is followed by a few
short examples of where a P1 badge usually belongs at P2 or P3, and where it
stays P1, because a finder left to the abstract definitions over-badges P1.
They sit outside the fence, so the built-in prompt is unchanged. They reach
the local finder because it sends the whole guidelines file
(`task test:codex-review` checks that they do), and the PR-side reviewers
because they read that file or the rendered copy of its shared block. To
calibrate for your own repository, add examples to the repository-specific
part of that file, after the invariants list and under their own label (a
**Repository calibration.** paragraph, say), not as invariants: the file
treats every invariant violation as at least a P1. Only the shared block is
rendered into `AGENTS.md` and the other reviewer copies, so your own examples
reach the reviewers that read the guidelines file itself, the local finder
included, and not those copies. Like any guidelines edit, they govern reviews
of branches based after the edit merges.

**The mechanism belongs to the integration stage, not to this prose.** How a
cloud finding is answered depends on the surface it landed on, and `AGENTS.md`
is the authority — it carries both procedures, because a repository can answer
`use_codex_review` yes and `use_skills_sync` no, which renders this guide with
no vendored checker at all. Follow whichever of the two applies to your
checkout; nothing below overrides it.

**Where the pinned checker is vendored**
(`.claude/skills/integrate/assets/check-codex-cloud-review.sh`), its exit codes
are the contract. Two things about it are worth knowing because they are not
symmetric:

- An **inline** finding is classified independently of its badge and is
  answered by a trusted in-thread reply, so an inline cloud P3 is on the
  ordinary reply path with everything else.
- A badged finding stated **outside** an inline thread has no reply linkage,
  and `settle` currently refuses a badge it does not recognize as `p[0-2]`.
  So an unfixed, non-inline cloud P3 has no way to be recorded as settled
  *by that checker*: fix it and push (which starts a fresh-head cycle and
  resolves it), or if it genuinely needs no change, report the blocker and
  leave the PR draft. That gap is being fixed upstream in
  evanharmon1/harmon-devkit#530 and re-pinned here; it is a limitation of the
  current pin, not a rule.

**Where it is not vendored**, that limitation does not exist to work around:
`AGENTS.md`'s checker-absent procedure governs, and a non-inline finding is
answered and its disposition recorded on the pull request in the ordinary way.
Do not import the paragraph above into that configuration — leaving a PR draft
indefinitely over a `settle` call your checkout has no way to make would be
the wrong reading.

P2s are **reported, adjudicated, and deferred**, never suppressed: they carry
to the PR integration stage, where they are fixed, declined with reasoning, or
filed as follow-up issues. That keeps the expensive local loops focused on
what actually blocks a merge, without losing the smaller findings.

The deferral needs somewhere to land. These tasks run **locally** — their
output lives in a terminal and nowhere else — and the cloud reviewer reposts
only high-priority findings, so a deferred P2 that is not written down is
gone. Write each one into the **PR description** under a
`## Deferred findings` heading, as an unchecked task-list item:

```markdown
## Deferred findings

- [ ] scripts/foo.sh:42 — P2: retry loop has no upper bound
```

Both tasks run before `gh pr create`, so write each finding down the moment
you defer it, in the git directory rather than the worktree:

```bash
note="$(git rev-parse --git-path \
  "deferred-findings/$(git branch --show-current)")"
mkdir -p "$(dirname "$note")"
cat >>"$note" <<'DEFERRED'
- [ ] scripts/foo.sh:42 — P2: retry loop has no upper bound
DEFERRED
```

One file **per branch**: an ordinary clone switches branches in place, so a
single shared sidecar would let branch B's PR absorb branch A's findings — and
then delete A's only copy when it clears the file. The branch name is used as
a path rather than flattened, so `feat/x` and `feat-x` stay distinct — and
without an extension, so `foo` cannot block `foo.md/bar`. That makes the
sidecar tree mirror git's ref namespace, which already forbids one live
branch from being a path prefix of another.

The **quoted** heredoc delimiter is load-bearing: findings routinely quote
code with backticks or `$(…)`, and inside a double-quoted string the shell
would run it. Quoting disables expansion, not termination — so pick a
delimiter the finding text cannot contain.

Check the file before appending: an unchanged P2 is unchanged code, so it comes
back every remaining round and again in the next stage — deferring it does not
silence it. Add it once, matching on location and substance rather than exact
wording.

Move the list into the PR description when you open the PR, then delete the
file — and sweep the tree for strays while you are there:

```bash
ls -R "$(git rev-parse --git-path deferred-findings)"
```

Renaming or deleting a branch strands its notes under the old name, where
nothing looks for them again. Account for every file the sweep shows: adopt an
orphan if it belongs to this work, otherwise leave it and mention it. One
command beats rename-migration logic that would need its own correctness
argument. The location is deterministic, so a later session finds it the same
way, and `git status` never sees it — a note left in the *worktree* would be
worse than none, because a dirty tree puts it in the next bare
`task challenge`'s scope: a file of open findings, handed to the reviewer as
part of the change to adjudicate.

The integration stage settles every entry and ticks it off in the body as it
goes, so the checkbox — not anyone's memory — is what says whether a finding
is still open. The PR is not green while an unchecked entry remains.
AGENTS.md ("Dev Loop") carries that obligation, so it holds even where the
optional integration skill (`/integrate`, or the retired `/shepherd` at an older pin) that automates it is not installed.

Note that the automatic stop-gate is not on this scale — the plugin's Stop
hook uses its own notion of a material finding and may BLOCK on a P2.
Adjudicate it; never disable the gate to get past a BLOCK.

## Troubleshooting

- **`codex` not found** — install per Setup; on Linux/devcontainers use the
  npm install (the Homebrew `codex` cask is macOS-only).
- **Auth expired** — `codex login status`, then `codex login` (or
  `codex login --device-auth` without a browser).
- **`/codex:*` commands missing in Claude Code** — trust the folder so the
  repo-declared plugin installs, or install manually (Setup step 4), then
  restart Claude Code.
- **Gate toggle "plugin not installed"** — the `codex:gate:*` tasks drive the
  plugin's own runtime under `~/.claude/plugins`; install the plugin first
  (Setup step 4).
- **Gate enabled but nothing happens** — `task codex:gate:status`; remember
  the flag is per workspace path (worktrees toggle separately) and fails open
  when Codex is unavailable.
- **Nothing to review** — the resolved target is empty, so the run refuses
  (exit 1) instead of asking Codex to review nothing; the message names the
  condition and the way out. Reaching it from `task challenge` with no flags
  means a clean tree with no commits beyond the base. Reaching it from
  `--base <ref>` usually means the work is still uncommitted — drop the flag
  to review both halves, or use `--uncommitted`.
- **Could not resolve a base to review this branch against** — no
  `origin/HEAD` and no local `main`/`master`, or the detected base shares no
  history with `HEAD` (exit 2). It refuses on a dirty tree too, rather than
  quietly reviewing the worktree alone: which commits are missing is exactly
  what cannot be determined, and a partial review that exits 0 reads as a
  clean pass. Fix the cached ref (`git remote set-head origin --auto`) or use
  `--base <ref>` for a committed branch review. With skills sync enabled,
  public tasks need a governing base even with `--policy` or `--uncommitted`.
  Without one, use `task challenge:codex -- --uncommitted` or
  `task review:codex -- --uncommitted` for a worktree-only Codex review.
- **A captured log is enormous, and the verdict is buried** — the CLI logs
  some errors with the entire API response inlined, so one line can run to
  hundreds of kilobytes and a retry loop repeats it. `codex-review.sh` bounds
  each **stderr** line to `CODEX_REVIEW_MAX_STDERR_BYTES` (default 1024) and
  marks what it cut; stdout, where the verdict is, is never filtered. Set the
  variable to `0` to capture a payload in full when debugging the CLI itself.
  A recurring dump usually means the CLI is older than the API it is talking
  to — compare `codex --version` against the version your devcontainer image
  ships, and rebuild or pull a newer image if it lags.
- **`WARNING: Codex reasoning effort mismatch`** — after every Codex run,
  `codex-review.sh` prints
  `Codex reasoning effort: requested=… effective=… source=… matched=…` on
  stderr, right after this warning when there is one. `effective` is what
  Codex's own start banner reported, or `unknown` when the banner gave no single
  usable value. The review skill copies the line into the record of an
  orchestrated pass and treats a pass without it as blocked, so keep it when you
  capture a run. Codex can quote an older such line, so the last line that
  begins with `Codex reasoning effort:` counts. A mismatch only warns and never
  changes the exit status; the next entry covers the usual cause.
- **A requested `-c` override is silently ignored, and the run header shows a
  different value** — if this repo ships the devcontainer, it installs two
  Codex config layers, and only one of them is overridable:

  | File | Layer | Overridable? |
  | --- | --- | --- |
  | `/etc/codex/config.toml` | system **defaults** (`codex-system-config.toml`) | yes |
  | `/etc/codex/managed_config.toml` | legacy MDM **requirements** (`codex-managed-config*.toml`) | **no** |

  Every key in the managed layer is a hard requirement: it outranks `-c`,
  `~/.codex/config.toml`, and a trusted project `.codex/config.toml` alike,
  without logging that it overrode anything. The explicit `-m` flag was the
  one model override that still took effect, which is why a pinned `model`
  looked half-working rather than plainly broken. That is
  deliberate for `sandbox_mode` and `approval_policy`, which nothing should be
  able to relax — and it is why model, reasoning effort, the project-doc
  budget, and the TUI status line live in the defaults layer instead. Pinning
  reasoning effort in the managed layer makes every worker dispatched at a
  higher effort silently run at the pinned one. The `--sandbox` flag of
  `codex exec` can still make the sandbox stricter than the pinned mode, never
  looser, which is how a review gets
  [its read-only sandbox](#read-only-reviews).

  Codex 0.180.0 introduced `--effort`, and the review script falls back to
  `--config model_reasoning_effort=<level>` when older versions lack it.

  Read the run header rather than trusting the request — it reports what the
  run will actually use (this example requires Codex 0.180.0 or later):

  ```sh
  # 2>&1 is load-bearing: codex exec writes the run header to stderr and only
  # the assistant's reply to stdout, so a stdout-only pipeline prints nothing.
  codex exec --effort xhigh --skip-git-repo-check \
      'Reply with exactly: ok' 2>&1 | grep -iE '^model:|reasoning effort'
  ```

  If the header disagrees with what you asked for, read the **live** file the
  container is actually using — not the checkout:

  ```sh
  grep -nE '^[[:space:]]*"?(model|model_reasoning_effort)"?[[:space:]]*=' \
      /etc/codex/managed_config.toml
  ```

  Any hit there is the cause. `task test:devcontainer:permissions` checks the
  repository's copies and will not catch this on its own: a container built
  before the split keeps the old `/etc/codex/managed_config.toml` no matter what
  the checkout says, so the check passes while the running container still pins
  the effort. Rebuild the container once the files are right.
  The wrapper accepts `low | medium | high | xhigh | max | ultra`.
  A 2026-11-14 probe on `gpt-6.1-sol` confirmed that Codex CLI accepted
  `max` and `ultra`: each printed its run header and returned a reply.
  The API refused `minimal`: "Unsupported value: 'minimal' is not supported
  with the 'gpt-6.1-sol' model. Supported values are: 'low', 'medium', 'high',
  'xhigh', and 'max'." The models cache lists `ultra` on 6 of 10 models and
  `minimal` on none. This proves **acceptance**, not take-effect; take-effect
  remains unproven and tracked by #1847.
