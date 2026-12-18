# Brewfile for harmon-init (template maintenance tooling)
# Install with: task install  (brew bundle --file=Brewfile)
#
# Base-OS prerequisite, deliberately not a brew entry: `file(1)`, which
# scripts/lint-hygiene.sh requires. macOS ships /usr/bin/file and every
# mainstream Linux distro installs it in the base system, so a brew formula
# would shadow the system binary to no benefit. CI provisions it explicitly via
# scripts/ensure-file.sh; if it is somehow absent locally, lint-hygiene.sh says
# so by name and exits rather than misreporting binaries as text.

# Template engine. On a Homebrew host this is copier's source (installed on PATH
# by brew); the brew-less devcontainer installs it via uv instead (see
# scripts/install-copier.sh) — the same platform split as `cask "codex" if
# OS.mac?` below.
brew "copier"

# Task runner + git hooks
brew "go-task"
brew "lefthook"

# Git / GitHub
brew "git"
brew "gh"
brew "git-delta"

# Lint / format
brew "shellcheck"
brew "shfmt"
brew "actionlint"
brew "yamllint"

# Security
brew "gitleaks"
brew "gnupg" # gpgv for the root signed Node updater and its offline tests

# Devcontainer
brew "hadolint"

# Skills sync (scripts/sync-skills.sh reads .skills-sync.yaml)
brew "yq"

# Python tool runner (Semgrep CE and the pinned foreman CLI run via uvx,
# which provisions its own interpreter)
brew "uv"
# lint-hygiene.sh parses .foreman.toml (tomllib, >= 3.11) and several repo
# scripts parse JSON with bare `python3`; stock macOS ships 3.9 and uv
# provides no `python3` shim, so the interpreter itself is still a dependency.
brew "python"

# Runtime for npx-based tools (commitlint, markdownlint-cli2)
brew "node"

# Utilities
# coreutils provides `timeout`, which stock macOS lacks — scripts/status.sh
# bounds its network probes with it.
brew "coreutils"
brew "direnv"
brew "jq"
brew "fzf"
brew "fd"
brew "ripgrep"
brew "bat"
brew "tokei"
brew "gum"          # status dashboard rendering (scripts/status.sh)
brew "television"   # interactive task menu (`task` / task menu-tv → tv)
brew "act"

# macOS apps
cask "visual-studio-code"
cask "bunch"
# Second-model review (task challenge / task review drive the Codex CLI).
# Cask = macOS only; on Linux/devcontainers install with
# `npm install -g @openai/codex` (a bare cask line would abort `brew bundle`
# on Linux before any of the remaining deps install).
cask "codex" if OS.mac?
