# Shared devcontainer image

Harmon Init owns the canonical repository-independent development toolchain at
`images/devcontainer/` and publishes it as:

```text
ghcr.io/evanharmon1/harmon-devcontainer
```

Generated repositories remain separate container instances. They keep their
profiles, Features, mounts, secrets allow-lists, ports, lifecycle commands, and
checked-in `.devcontainer/config/` policy; only the expensive common toolchain
is centralized.

## Artifact contract

Every recommended reference has both human-readable provenance and registry
immutability:

```text
ghcr.io/evanharmon1/harmon-devcontainer:sha-<40-character-source-commit>@sha256:<manifest-digest>
```

The image:

- publishes linux/amd64 and linux/arm64 in one manifest list;
- carries OCI source, revision, version, description, and license labels;
- contains `/usr/local/share/harmon-devcontainer/manifest.json` with its source
  revision, architecture, and important tool versions;
- retains the base image's Git. Per-platform smoke checks execute the Git on
  PATH with `git --version`, validate its version against the manifest, and
  reject empty regular files under `/usr/local/bin`;
- installs ShellCheck from checksum-pinned GitHub release archives for each
  architecture, matching the setup action's version;
- includes pinned Terraform CLI and TFLint releases, with their archives
  checksum-verified before installation. HashiCorp's Terraform checksum catalog
  is additionally verified with its pinned PGP fingerprint; TFLint uses reviewed
  architecture-specific SHA-256 pins alongside its Renovate-managed version;
- deliberately does **not** include Ansible or Checkov. Ansible remains in each
  repository's project-owned uv environment, while Checkov remains an on-demand
  pinned `uvx` scan, so the shared image does not own repository Python
  dependency graphs;
- pins the agent CLI versions it ships and disables the Claude Code and OpenCode
  auto-updaters (`DISABLE_AUTOUPDATER=1` and
  `OPENCODE_DISABLE_AUTOUPDATE=true`), so a running container cannot drift off
  the tested version — upgrades arrive by rebuilding the image and moving the
  consumer pin;
- contains `/usr/local/sbin/install-harmon-repo-config`, the stable contract by
  which a consumer installs its checked-in policy overlay;
- contains `/usr/local/share/harmon-devcontainer/{versions.env,install/}`, the
  shared installs it was built from — so "the image and the remote bootstrap
  ran the same scripts" is checkable on the image itself rather than asserted;
- contains no repository checkout, project dependencies, credentials, secrets,
  mounts, ports, or repository-specific config;
- finishes as `root`, ready for an extension layer. A thin consumer explicitly
  returns to `USER vscode` after installing its overlay.

The producer build context is `images/devcontainer/`, whose `.dockerignore`
allows only the Dockerfile, the contract helpers, and the shared install
scripts below. This is the primary control that prevents unrelated repository
contents from entering a layer.

## Shared installs and the pin split

The Dockerfile is no longer the only thing that installs this toolchain. The
scripts under `images/devcontainer/install/`, reading their versions from
`images/devcontainer/versions.env`, are run **both** by this image and by
`images/devcontainer/bootstrap-remote.sh` on a stock Ubuntu VM that cannot pull
the image at all. So the pins are split by audience:

- **`versions.env`** — every pin on the remote path: Node, uv, go-task,
  lefthook, gh, yq, shellcheck, shfmt, actionlint, hadolint, gitleaks, lychee, semgrep,
  copier, markdownlint-cli2, the Codex CLI, Playwright.
- **Dockerfile `ARG`s** — everything the remote path never installs: Terraform,
  TFLint, the interactive-terminal tools, the other agent CLIs.

Putting a pin in `versions.env` is a promise that both paths install that tool,
and `scripts/test-bootstrap-remote.sh` enforces it in both directions: no
install script or bootstrap may declare a version of its own (nor type one
into a download URL), and the Dockerfile may not re-declare one that moved.
Both paths end by running the same `generate-manifest.sh`, so for one release
tag the image's `manifest.json` and a VM's
`/usr/local/share/harmon-remote-env/manifest.json` can be diffed on the
shared keys; the one-line comparison is in
[remote-environments.md](remote-environments.md). Two of those installs changed
source when they moved, because a shared script cannot reach a host one side is
denied — Node now comes from the checksum-pinned `nodejs.org` tarball rather
than `deb.nodesource.com`, and uv from its checksum-pinned GitHub release
rather than `astral.sh`. Node is pinned to an exact patch release as a result;
the apt repository pinned only its major.

The Node installer records the pinned version and hashes of its four executable
targets only after publishing the whole distribution. The receipt proves that
publication completed and the four executable files remain present and unchanged;
it does not check package versions or changes behind unchanged launcher scripts.
Missing or changed executable files, or executable targets outside the managed
prefix, force a reinstall. Before copying Node, the installer refuses symlinked
destination directories and removes destination leaf symlinks. A platform's
`bin/node` link is replaced without changing its target. The shared binary
publisher atomically replaces the destination entry, including links to
directories, and preserves it when the rename fails. npm globals use an explicit
managed prefix and verify the published command there, regardless of inherited
npm configuration.
The VM bootstrap matches locale lines literally and publishes its login profile
by staging beside the destination and renaming. When source provenance cannot be
established, it removes any previous VM manifest; reconciliation then reports
an unknown environment revision instead of an obsolete one.

The full contract, the remote environment's observed properties, and the
per-platform adapters are in
[remote-environments.md](remote-environments.md).

## Thin consumers

The root `.devcontainer/Dockerfile` and its template twin are byte-identical
thin overlays over the published image:

```dockerfile
FROM ghcr.io/evanharmon1/harmon-devcontainer:sha-<source-commit>@sha256:<digest>

USER root
COPY .devcontainer/config/ /usr/local/share/devcontainer-config/
RUN /usr/local/sbin/install-harmon-repo-config
USER vscode
```

Rules that `devcontainer-assert.sh` enforces:

- exactly one `FROM`, and it must be the approved public package pinned by
  **both** the `sha-<40-hex-source-commit>` tag and the manifest-list digest —
  floating tags (`latest`, `main`, release aliases) and digestless tags are
  rejected;
- the overlay installer runs and the file finishes as `USER vscode`;
- in container mode, the running image's `manifest.json` revision must match
  the Dockerfile pin, and critical tools (e.g. `task`) must match the
  manifest's versions — consumer Dockerfiles no longer carry tool ARGs, so
  Renovate coverage for shared tool pins lives only in `images/devcontainer/`.

**Customization:** genuinely repository-specific native packages go in a
clearly delimited layer between `FROM` and the overlay installer. Shared
tooling belongs in the canonical image, not in consumers; do not create image
variants for one repository's needs.

**Updates:** the image reference is template-owned, not a persisted Copier
answer — a normal `copier update` advances the approved pin. Within
harmon-init, the rolling `bot/sync-harmon-devcontainer` PR is the reviewed
bridge from "image bytes exist" to "harmon-init recommends those bytes".

**Rollback:** revert the `FROM` line to the previous reviewed `tag@digest`.
Source-commit tags are immutable, so a rollback cannot silently resolve to
different bytes.

That one-line guarantee constrains how managed settings may reference hooks.
A `claude-settings.json` entry pointing at `/etc/claude-code/hooks/…` is only
valid for images whose installer places that hook there, so rolling the pin
back past the image that introduced one would leave the setting invoking a
command that does not exist — silently, for a hook that is deliberately
`async` and quiet. Optional hooks are therefore referenced at their **staged**
path, `/usr/local/share/devcontainer-config/claude-hooks/…`: the consumer's own
`COPY .devcontainer/config/` puts them there regardless of which image is
pinned, so the setting and the script it names ship as one artifact and roll
back together. Mandatory hooks keep the `/etc/claude-code/…` path — the
installer's `required_files` check guarantees them in every image, so no
version coupling exists to break.

The staged path is chosen for rollback safety, **not** as a security boundary,
and it should not be described as one. The staged directory is root-owned while
the container runs as `vscode`, so an *unprivileged* write cannot modify it —
but that is the whole of the property. `vscode` has passwordless `sudo` (the
Microsoft devcontainer base grants it, and the lifecycle scripts rely on it
non-interactively), and the bot profile runs Claude in `bypassPermissions`, so
an agent can overwrite the staged hook. `/etc/claude-code/` is no better:
the bot-autonomy `claude-code` module already writes the managed settings
there with `sudo`. Neither location is protected from an agent that wants to
change it.

**Outage behavior:** pulls need no GHCR credential; if GHCR is unavailable,
existing local/runner caches keep working and clean builders fail closed
rather than falling back to an unpinned image.

## Validation and publication

`publish-harmon-devcontainer.yml` has three trusted paths:

1. An in-repository pull request builds and smokes the native image and current
   repository overlay, then proves the arm64 producer builds. Fork-controlled
   Dockerfiles are deliberately not executed.
2. A merge to `main` that changes producer inputs publishes the newest commit
   touching those inputs at or before the push head. This remains stable when a
   multi-commit push has an unrelated tail commit. An existing source tag is
   validated and never overwritten.
3. A daily reconciliation applies the same producer-path resolution rule, so an
   interrupted publish or pin sync recovers without selecting a different
   source revision or needing an unsafe branch-selectable `workflow_dispatch`.

### Preparing an oh-my-pi update

Renovate lists new versions on the [Dependency Dashboard](https://github.com/evanharmon1/harmon-init/issues/995).
**Leave the checkbox unchecked** and avoid bulk approval while oh-my-pi
is pending. Either action can create a version-only PR that fails the guard.
Dashboard approval applies to new branches. If a version-only PR such as
[#2383](https://github.com/evanharmon1/harmon-init/pull/2383) already exists,
review its diff for manual work and have the maintainer close it once the
complete replacement PR is open. Renovate may keep refreshing it until then.

Start from current `main` in a dedicated feature worktree. Avoid editing
the Dockerfile concurrently. The helper checks for changes before replacing
the file but cannot lock out an editor during the final rename.

Use a terminal with Python 3.10+, an authenticated GitHub CLI supporting
`gh attestation verify` with `--source-digest` and `--signer-workflow`,
`openssl` with CMS support and trusted CA roots, and room for both Linux
binaries (about 800 MB for 19.8.14). The helper rejects advertised sizes
above 1 GiB per binary or 8 MiB per verification file before downloading.

The GitHub attestation binds the manifest to the release commit and upstream
workflow. Separately, OpenSSL verifies the CMS signature against your trusted
roots. The helper checks the signer’s organization, code signing and digital
signature usages. It does not pin a publisher key.

1. Run `task deps:oh-my-pi:prepare -- 19.8.14`, replacing the example with
   the newer stable version from the dashboard. Use digits and dots without
   the leading `v`. The three-day release age still applies.
2. Open the release link. Review the changes and confirm the tag and source
   commit, the upstream `ci.yml` attestation, the Stencil Labs, Inc. signature
   on the checksum manifest, and both Linux digests. The helper downloads
   the binaries and checks their sizes, architectures and SHA-256 values
   without running them.
3. Type `approve 19.8.14` with your exact version only if the evidence checks
   out. Cancel if anything is unexpected. A failed check or declined prompt
   leaves the Dockerfile alone. The signing chain must be valid today.
   An expired certificate stops preparation even for a timestamped signature.
   Wait for a release signed with a current certificate.
4. Inspect `git diff -- images/devcontainer/Dockerfile`. Expect the version,
   `# verified-for:` marker, x64 hash for `OH_MY_PI_SHA256_AMD64` and arm64
   hash for `OH_MY_PI_SHA256_ARM64` together. The task runs
   `task lint:oh-my-pi-pin`. Run `task verify` and submit all four values in
   one commit through the usual PR process. The helper makes no GitHub writes.

The candidate and publication jobs check the marker before Docker setup.
A stale marker also fails `task check` and therefore the required `verify`
gate. The marker records human review. The Dockerfile independently verifies
the downloaded bytes against the hash for each architecture.

### Package visibility

GitHub creates a repository's first container package as private. Before the
first run can pass anonymous validation, a repository owner must open the
`harmon-devcontainer` package settings, change its visibility to **Public**, and
rerun the failed publish job (or let the daily reconciliation retry it). The
immutable tag already pushed by that first attempt is validated rather than
overwritten. This is the only visibility bootstrap: the workflow intentionally
does not receive a long-lived personal token or permission to change package
settings, and consumer propagation cannot begin while the package is private.

Publication fails closed unless the manifest digest is valid, both required
architectures exist, the source label and tool manifest match, and each
platform's image can be pulled with an empty Docker credential directory.
Validation pulls each platform by its own child-manifest digest resolved from
the validated index — two platforms pulled through the shared top-level
reference would collide locally on the second pull ("cannot overwrite
digest"). A failed check cannot advance consumers.

## Pin propagation

After publication, `scripts/sync-devcontainer-image.sh` validates the public
manifest and maintains one `bot/sync-harmon-devcontainer` PR. It changes only
the validated `FROM` line in the root and template Dockerfiles, preserving any
identical repository-specific extension commands. It runs the release-title
guard and repository verification, never writes `main`, and never merges.
Commit ancestry prevents a delayed workflow from rolling the open PR back to an
older source image, and a force-with-lease prevents concurrent writers from
overwriting a newer rolling branch. Preparation and all repository verification
finish in a credential-free job. Its one-commit Git bundle crosses to a fresh
publisher runner, which validates the exact parent, changed paths, and pin before
minting the short-lived App token. Mutable installers and verification processes
therefore never share a process namespace with repository-write credentials.

The first image is a deliberate bootstrap exception: consumers keep their
standalone Dockerfile until a public digest exists. The first adoption is a
normal reviewed `fix:` PR that runs the helper's `bootstrap` command together
with the assertion, test, documentation, and Renovate migration. Once that PR
merges, every later publication takes the rolling automated path.

## Local commands

```bash
# Offline pin contract for the shared installs and the remote bootstrap
task test:bootstrap-remote

# Offline manifest/reference/sync tests
task test:devcontainer:image:automation

# Heavy native image + current overlay build (needs a Docker daemon)
task test:devcontainer:image

# Manual recovery, run as two separate processes so verification never shares
# a process tree with an exported write token
task sync:devcontainer-image:prepare \
  SOURCE_SHA=<40-character-commit> \
  MANIFEST_DIGEST=sha256:<64-hex-digest>
task sync:devcontainer-image:publish \
  SOURCE_SHA=<40-character-commit> \
  MANIFEST_DIGEST=sha256:<64-hex-digest>
```

The heavy candidate build is intentionally outside `task ci`, like the existing
dual-profile prebuild workflow: it requires a Docker daemon, multi-architecture
emulation, substantial disk, and registry-backed CI infrastructure. Its offline
contract and automation tests remain inside `task verify`.

## Rollback

A consumer rollback restores the previous reviewed `tag@digest` line. Tags are
never overwritten, so the old reference cannot silently change. Existing local
and runner caches remain usable during a registry outage; clean builders fail
instead of falling back to a floating image.

**arm64: if git is empty after a pull.** The inspected published arm64 layers
contain a complete Git binary; an empty local copy can indicate a corrupt Docker
Desktop snapshot or hard-link handling problem. Remove the affected local image,
prune its unused builder cache, then re-pull the pinned image and rebuild the
container. Per-platform smoke checks reject empty files under `/usr/local/bin`
and require the Git on PATH to print a valid version matching the manifest;
confirm `git --version` prints a version after the rebuild.
