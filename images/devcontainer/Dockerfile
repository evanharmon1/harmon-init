# hadolint global ignore=DL3002,DL3008,DL3059
FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04@sha256:d94c97dd9cacf183d0a6fd12a8e87b526e9e928307674ae9c94139139c0c6eae

ARG TARGETARCH
ARG IMAGE_REVISION

# ---------- version pins ----------
# The producer is the one canonical owner of shared devcontainer tool pins.
#
# IMAGE-ONLY pins live here. Every pin on the REMOTE path lives in
# ./versions.env instead, because bootstrap-remote.sh installs those tools by
# running the very scripts this Dockerfile runs (./install/), from that one
# file — so the devcontainer and every remote environment move together and a
# remote bootstrap cannot pin anything the image does not. Put a new pin here
# only when the remote path will never install the tool;
# scripts/test-bootstrap-remote.sh fails if the two sets ever overlap.
# renovate: datasource=github-releases depName=terraform-docs/terraform-docs extractVersion=^v?(?<version>.+)$
ARG TERRAFORM_DOCS_VERSION=0.25.1
# renovate: datasource=github-releases depName=hashicorp/terraform extractVersion=^v?(?<version>.+)$
ARG TERRAFORM_VERSION=1.17.3
# renovate: datasource=github-releases depName=terraform-linters/tflint extractVersion=^v?(?<version>.+)$
ARG TFLINT_VERSION=0.66.0
# pin-pair: tflint
# Renovate computes these release-attachment digests at lookup time; builds
# verify downloaded assets against the pinned values. The same applies to the
# managed fresh and ttt digests below.
# renovate: datasource=github-release-attachments depName=terraform-linters/tflint digestVersion=v0.66.0
ARG TFLINT_SHA256_AMD64=22be11cadc25cd02401e94c0ccc91aa63467debb8485c2a755d98f4c0a9d1e2e
# pin-pair: tflint
# renovate: datasource=github-release-attachments depName=terraform-linters/tflint digestVersion=v0.66.0
ARG TFLINT_SHA256_ARM64=1105a0a5ddee7cdac7957a3475571a946b839192ea1bc0c722c6c4686001067e
# pin-pair: tflint
# renovate: datasource=github-releases depName=zellij-org/zellij extractVersion=^v?(?<version>.+)$
ARG ZELLIJ_VERSION=0.46.1
# renovate: datasource=github-releases depName=raine/workmux extractVersion=^v?(?<version>.+)$
ARG WORKMUX_VERSION=0.1.286
# renovate: datasource=github-releases depName=njbrake/agent-of-empires extractVersion=^v?(?<version>.+)$
ARG AOE_VERSION=1.27.0
# renovate: datasource=npm depName=@anthropic-ai/claude-code
ARG CLAUDE_CODE_VERSION=2.1.341
# renovate: datasource=npm depName=@github/copilot
ARG COPILOT_VERSION=1.0.124
# renovate: datasource=npm depName=@earendil-works/pi-coding-agent
ARG PI_VERSION=1.9.0
# renovate: datasource=github-releases depName=can1357/oh-my-pi extractVersion=^v?(?<version>.+)$
ARG OH_MY_PI_VERSION=19.4.11
# oh-my-pi ships unsigned release binaries: the version pin above is
# Renovate-managed, but these architecture-specific digests are not. Before
# moving them, a person must download the new release's omp-linux-x64 and
# omp-linux-arm64 binaries (not the source archives), check the release notes
# and provenance, and compute their sha256. scripts/test-oh-my-pi-pin.sh fails
# fast until the marker below is moved to match OH_MY_PI_VERSION.
# verified-for: 19.4.11
ARG OH_MY_PI_SHA256_AMD64=677e13a5741fbb7b5485799f90e2c5493d3aec9cc22ccb98bd8fe81cdac344e7
ARG OH_MY_PI_SHA256_ARM64=ec7a53418562a4975026276d9c6750a81cf1cc2570071a5def56a0110afe6566
# renovate: datasource=npm depName=opencode-ai
ARG OPENCODE_VERSION=1.19.6
# Pinned from Google's per-platform release manifests. Keep the version, build,
# URLs, and SHA-512 values here and in ensure-antigravity-cli.sh in one update.
ARG ANTIGRAVITY_CLI_VERSION=1.1.11
ARG ANTIGRAVITY_CLI_BUILD=4956531888881664
# renovate: datasource=github-releases depName=asheshgoplani/agent-deck extractVersion=^v?(?<version>.+)$
ARG AGENT_DECK_VERSION=1.16.44
# Upstream v2.30.0 was published without release assets; stay on 2.29.0 until fixed
# renovate: datasource=github-releases depName=joshmedeski/sesh extractVersion=^v?(?<version>.+)$
ARG SESH_VERSION=2.29.0
# Apache-2.0 as of v0.8.0 (AGPL-3.0 before) — never pin below 0.8.0
# renovate: datasource=github-releases depName=herdrdev/herdr extractVersion=^v?(?<version>.+)$
ARG HERDR_VERSION=0.9.5
# herdr-core (`hc`) is the backend the Herdr desktop app (herdrdev/herdr-app)
# drives over SSH; it is a separate project from the `herdr` TUI above and
# both stay installed. Apache-2.0. Binaries ship from releases.herdr.dev, not
# GitHub release assets, so Renovate tracks the tag only.
# renovate: datasource=github-tags depName=herdrdev/herdr-core extractVersion=^v?(?<version>.+)$
ARG HERDR_CORE_VERSION=0.1.23
# renovate: datasource=npm depName=dmux
ARG DMUX_VERSION=5.11.1
# renovate: datasource=github-releases depName=getsops/sops extractVersion=^v?(?<version>.+)$
ARG SOPS_VERSION=3.13.3
# renovate: datasource=github-releases depName=nektos/act extractVersion=^v?(?<version>.+)$
ARG ACT_VERSION=0.2.99
# renovate: datasource=github-releases depName=wagoodman/dive extractVersion=^v?(?<version>.+)$
ARG DIVE_VERSION=0.13.1
# renovate: datasource=github-releases depName=antonmedv/fx extractVersion=^v?(?<version>.+)$
ARG FX_VERSION=40.0.2
# renovate: datasource=github-releases depName=sinelaw/fresh extractVersion=^v?(?<version>.+)$
ARG FRESH_VERSION=0.5.11
# pin-pair: fresh
# renovate: datasource=github-release-attachments depName=sinelaw/fresh digestVersion=v0.5.11
ARG FRESH_SHA256_AMD64=d241a4380cc9e0b9f4361b6b1d1194c907f705ab00cedd156bd586e2c8263adc
# pin-pair: fresh
# renovate: datasource=github-release-attachments depName=sinelaw/fresh digestVersion=v0.5.11
ARG FRESH_SHA256_ARM64=3e61dd5fed040360b92c0d272728f8be97e0bdc6f02f392ca19640e9c1b8a6e8
# pin-pair: fresh
# renovate: datasource=github-releases depName=eugenioenko/ttt extractVersion=^v?(?<version>.+)$
ARG TTT_VERSION=1.14.0
# pin-pair: ttt
# renovate: datasource=github-release-attachments depName=eugenioenko/ttt digestVersion=v1.14.0
ARG TTT_SHA256_AMD64=f5e41a3d15683b9bf65b995c743ba4690bc7067f9d7786efe70297737433ab5d
# pin-pair: ttt
# renovate: datasource=github-release-attachments depName=eugenioenko/ttt digestVersion=v1.14.0
ARG TTT_SHA256_ARM64=899326d7e88512644042f8e1746b5ba095652d1c665b344cc624b93d53929693
# pin-pair: ttt
# renovate: datasource=github-releases depName=charmbracelet/glow extractVersion=^v?(?<version>.+)$
ARG GLOW_VERSION=3.1.0
# renovate: datasource=github-releases depName=jesseduffield/lazygit extractVersion=^v?(?<version>.+)$
ARG LAZYGIT_VERSION=0.67.0
# Upstream v13.0.0+ publishes no prebuilt binary assets; stay on 13.0.0-alpha.0
# renovate: datasource=github-releases depName=XAMPPRocky/tokei extractVersion=^v?(?<version>.+)$
ARG TOKEI_VERSION=13.0.0-alpha.0
# renovate: datasource=github-releases depName=dlvhdr/gh-dash extractVersion=^v?(?<version>.+)$
ARG GH_DASH_VERSION=4.27.0
# renovate: datasource=github-releases depName=charmbracelet/gum extractVersion=^v?(?<version>.+)$
ARG GUM_VERSION=2.0.2
# renovate: datasource=github-releases depName=o2sh/onefetch extractVersion=^v?(?<version>.+)$
ARG ONEFETCH_VERSION=3.3.0
# renovate: datasource=github-releases depName=wtfutil/wtf extractVersion=^v?(?<version>.+)$
ARG WTF_VERSION=0.51.1
# renovate: datasource=github-releases depName=ducaale/xh extractVersion=^v?(?<version>.+)$
ARG XH_VERSION=0.26.3
# renovate: datasource=github-releases depName=alexpasmantier/television extractVersion=^v?(?<version>.+)$
ARG TV_VERSION=0.15.9
# renovate: datasource=github-releases depName=starship/starship extractVersion=^v?(?<version>.+)$
ARG STARSHIP_VERSION=1.28.0

LABEL org.opencontainers.image.source="https://github.com/evanharmon1/harmon-init" \
    org.opencontainers.image.revision="${IMAGE_REVISION}" \
    org.opencontainers.image.version="sha-${IMAGE_REVISION}" \
    org.opencontainers.image.description="Shared Harmon development and agent toolchain" \
    org.opencontainers.image.licenses="MIT"

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# ---------- shared install scripts ----------
# The single copy of the toolchain installs. bootstrap-remote.sh runs these
# same files on a stock Ubuntu VM, which is what makes "the image and the
# remote environment install the same tools from the same pins" a property of
# the code rather than a convention two copies are supposed to honour.
COPY versions.env /usr/local/share/harmon-devcontainer/versions.env
COPY install/ /usr/local/share/harmon-devcontainer/install/
RUN chmod 0755 /usr/local/share/harmon-devcontainer/install/*.sh

# ---------- apt packages ----------
# The core distribution packages come from install/apt-core.sh (shared with the
# remote path); the rest are this image's interactive extras, passed as
# arguments so both sets land in ONE apt transaction. HARMON_IMAGE_BUILD=1 is
# what lets the script wipe /var/lib/apt/lists afterwards — layer hygiene
# here, a host's package index on a VM, where it is never wiped.
RUN HARMON_IMAGE_BUILD=1 /usr/local/share/harmon-devcontainer/install/apt-core.sh \
        bat \
        btop \
        direnv \
        dnsutils \
        eza \
        fd-find \
        ffmpeg \
        fzf \
        git-crypt \
        git-delta \
        git-extras \
        git-lfs \
        gron \
        htop \
        imagemagick \
        jo \
        lynx \
        mc \
        micro \
        mkcert \
        nano \
        nmap \
        ncdu \
        ncurses-bin \
        netcat-openbsd \
        pandoc \
        pv \
        ripgrep \
        sd \
        socat \
        strace \
        tealdeer \
        tmux \
        tree \
        vim \
        w3m \
        zip \
        zoxide \
        zsh \
    && git --version \
    && git lfs install --system \
    && ln -sf /usr/bin/batcat /usr/local/bin/bat \
    && ln -sf /usr/bin/fdfind /usr/local/bin/fd \
    && chsh -s /usr/bin/zsh vscode

RUN if [ ! -f /usr/share/doc/fzf/examples/key-bindings.zsh ]; then \
        mkdir -p /usr/share/doc/fzf/examples \
        && apt-get update -qq \
        && apt-get download fzf \
        && dpkg-deb -x fzf_*.deb / \
        && rm -f fzf_*.deb \
        && rm -rf /var/lib/apt/lists/*; \
    fi

# ---------- shell environment ----------
USER vscode
RUN if [ ! -d "$HOME/.oh-my-zsh" ]; then \
        sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended; \
    fi \
    && git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions \
        "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/zsh-autosuggestions" \
    && git clone --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting \
        "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting"
RUN git clone --single-branch https://github.com/gpakosz/.tmux.git "$HOME/.tmux" \
    && ln -s -f "$HOME/.tmux/.tmux.conf" "$HOME/.tmux.conf"
# Build continues with system-wide installs; this is not the runtime-user decision.
# nosemgrep: dockerfile.security.last-user-is-root.last-user-is-root
USER root

# ---------- shared core tier ----------
# Node, uv, task, lefthook, gh, yq, shellcheck, shfmt, actionlint, hadolint, gitleaks,
# lychee, semgrep, copier and markdownlint-cli2 — the dev-loop gate, installed
# by the same script bootstrap-remote.sh runs on a stock Ubuntu VM. Node comes
# from the checksum-pinned nodejs.org tarball and uv from its checksum-pinned
# GitHub release: deb.nodesource.com and astral.sh are both denied on the
# remote VM, and an apt repo pinned only Node's MAJOR anyway.
RUN /usr/local/share/harmon-devcontainer/install/install-core.sh
ENV COREPACK_ENABLE_DOWNLOAD_PROMPT=0

# ---------- infrastructure and secrets tools ----------
# Terraform and TFLint are standalone, cross-project IaC CLIs. Verify their
# upstream release metadata before installing them: HashiCorp signs the
# Terraform checksum catalog, and TFLint's reviewed per-architecture checksums
# are pinned alongside its Renovate-managed release version.
#
# Ansible intentionally stays in each project's uv environment, where its
# Python dependencies are project-owned. Checkov likewise remains an on-demand,
# explicitly pinned `uvx` tool rather than a shared-image dependency.
RUN case "${TARGETARCH}" in \
        "amd64") export TERRAFORM_ARCH="amd64" ;; \
        "arm64") export TERRAFORM_ARCH="arm64" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && terraform_gnupg_home="$(mktemp -d)" \
    && export GNUPGHOME="${terraform_gnupg_home}" \
    && curl -fsSL https://keybase.io/hashicorp/pgp_keys.asc -o /tmp/hashicorp-pgp-keys.asc \
    && gpg --batch --import /tmp/hashicorp-pgp-keys.asc \
    && fpr="$(gpg --batch --with-colons --fingerprint 34365D9472D7468F \
        | awk -F: '$1 == "fpr" && !seen { print $10; seen = 1 }')" \
    && [ "$fpr" = 'C874011F0AB405110D02105534365D9472D7468F' ] \
    && curl -fsSL "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_${TERRAFORM_ARCH}.zip" \
        -o "/tmp/terraform_${TERRAFORM_VERSION}_linux_${TERRAFORM_ARCH}.zip" \
    && curl -fsSL "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_SHA256SUMS" \
        -o "/tmp/terraform_${TERRAFORM_VERSION}_SHA256SUMS" \
    && curl -fsSL "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_SHA256SUMS.sig" \
        -o "/tmp/terraform_${TERRAFORM_VERSION}_SHA256SUMS.sig" \
    && gpg --batch --status-fd 1 --verify "/tmp/terraform_${TERRAFORM_VERSION}_SHA256SUMS.sig" \
        "/tmp/terraform_${TERRAFORM_VERSION}_SHA256SUMS" 2>/dev/null \
        | awk '$1 == "[GNUPG:]" && $2 == "VALIDSIG" && $NF == "C874011F0AB405110D02105534365D9472D7468F" { valid = 1 } END { exit !valid }' \
    && cd /tmp \
    && grep " terraform_${TERRAFORM_VERSION}_linux_${TERRAFORM_ARCH}.zip$" \
        "terraform_${TERRAFORM_VERSION}_SHA256SUMS" \
        | sha256sum --check - \
    && unzip -q "/tmp/terraform_${TERRAFORM_VERSION}_linux_${TERRAFORM_ARCH}.zip" -d /usr/local/bin \
    && rm -rf "$GNUPGHOME" /tmp/hashicorp-pgp-keys.asc \
        "/tmp/terraform_${TERRAFORM_VERSION}_linux_${TERRAFORM_ARCH}.zip" \
        "/tmp/terraform_${TERRAFORM_VERSION}_SHA256SUMS" \
        "/tmp/terraform_${TERRAFORM_VERSION}_SHA256SUMS.sig"

RUN case "${TARGETARCH}" in \
        "amd64") export TFLINT_ARCH="amd64" TFLINT_SHA256="${TFLINT_SHA256_AMD64}" ;; \
        "arm64") export TFLINT_ARCH="arm64" TFLINT_SHA256="${TFLINT_SHA256_ARM64}" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/terraform-linters/tflint/releases/download/v${TFLINT_VERSION}/tflint_linux_${TFLINT_ARCH}.zip" \
        -o "/tmp/tflint_linux_${TFLINT_ARCH}.zip" \
    && echo "${TFLINT_SHA256}  /tmp/tflint_linux_${TFLINT_ARCH}.zip" | sha256sum --check - \
    && unzip -p "/tmp/tflint_linux_${TFLINT_ARCH}.zip" tflint >/usr/local/bin/tflint \
    && chmod 0755 /usr/local/bin/tflint \
    && rm -f "/tmp/tflint_linux_${TFLINT_ARCH}.zip"

RUN case "${TARGETARCH}" in \
        "amd64") export TFDOCS_ARCH="amd64" SOPS_ARCH="amd64" ACT_ARCH="x86_64" ;; \
        "arm64") export TFDOCS_ARCH="arm64" SOPS_ARCH="arm64" ACT_ARCH="arm64" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/terraform-docs/terraform-docs/releases/download/v${TERRAFORM_DOCS_VERSION}/terraform-docs-v${TERRAFORM_DOCS_VERSION}-linux-${TFDOCS_ARCH}.tar.gz" \
        | tar -xz -C /usr/local/bin terraform-docs \
    && curl -fsSL "https://github.com/getsops/sops/releases/download/v${SOPS_VERSION}/sops-v${SOPS_VERSION}.linux.${SOPS_ARCH}" \
        -o /usr/local/bin/sops \
    && chmod +x /usr/local/bin/sops \
    && curl -fsSL "https://github.com/nektos/act/releases/download/v${ACT_VERSION}/act_Linux_${ACT_ARCH}.tar.gz" \
        | tar -xz -C /usr/local/bin act

# ---------- CLI utilities ----------
RUN case "${TARGETARCH}" in \
        "amd64") export GLOW_ARCH="x86_64" GUM_ARCH="x86_64" XH_ARCH="x86_64" FX_ARCH="amd64" \
            LAZYGIT_ARCH="x86_64" TOKEI_ARCH="x86_64" DIVE_ARCH="amd64" \
            GH_DASH_ARCH="amd64" WTF_ARCH="amd64" TV_ARCH="x86_64" ;; \
        "arm64") export GLOW_ARCH="arm64" GUM_ARCH="arm64" XH_ARCH="aarch64" FX_ARCH="arm64" \
            LAZYGIT_ARCH="arm64" TOKEI_ARCH="aarch64" DIVE_ARCH="arm64" \
            GH_DASH_ARCH="arm64" WTF_ARCH="arm64" TV_ARCH="aarch64" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/wagoodman/dive/releases/download/v${DIVE_VERSION}/dive_${DIVE_VERSION}_linux_${DIVE_ARCH}.tar.gz" \
        | tar -xz -C /usr/local/bin dive \
    && curl -fsSL "https://github.com/antonmedv/fx/releases/download/${FX_VERSION}/fx_linux_${FX_ARCH}" -o /usr/local/bin/fx \
    && chmod +x /usr/local/bin/fx \
    && curl -fsSL "https://github.com/charmbracelet/glow/releases/download/v${GLOW_VERSION}/glow_${GLOW_VERSION}_Linux_${GLOW_ARCH}.tar.gz" \
        | tar -xz --strip-components=1 -C /usr/local/bin "glow_${GLOW_VERSION}_Linux_${GLOW_ARCH}/glow" \
    && curl -fsSL "https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION}_linux_${LAZYGIT_ARCH}.tar.gz" \
        | tar -xz -C /usr/local/bin lazygit \
    && curl -fsSL "https://github.com/XAMPPRocky/tokei/releases/download/v${TOKEI_VERSION}/tokei-${TOKEI_ARCH}-unknown-linux-gnu.tar.gz" \
        | tar -xz -C /usr/local/bin tokei \
    && curl -fsSL "https://github.com/ducaale/xh/releases/download/v${XH_VERSION}/xh-v${XH_VERSION}-${XH_ARCH}-unknown-linux-musl.tar.gz" \
        | tar -xz --strip-components=1 -C /usr/local/bin "xh-v${XH_VERSION}-${XH_ARCH}-unknown-linux-musl/xh" \
    && ln -sf /usr/local/bin/xh /usr/local/bin/xhs \
    && curl -fsSL "https://github.com/charmbracelet/gum/releases/download/v${GUM_VERSION}/gum_${GUM_VERSION}_Linux_${GUM_ARCH}.tar.gz" \
        | tar -xz --strip-components=1 -C /usr/local/bin "gum_${GUM_VERSION}_Linux_${GUM_ARCH}/gum" \
    && curl -fsSL "https://github.com/dlvhdr/gh-dash/releases/download/v${GH_DASH_VERSION}/gh-dash_v${GH_DASH_VERSION}_linux-${GH_DASH_ARCH}" \
        -o /usr/local/bin/gh-dash \
    && chmod +x /usr/local/bin/gh-dash \
    && curl -fsSL "https://github.com/wtfutil/wtf/releases/download/v${WTF_VERSION}/wtf_${WTF_VERSION}_linux_${WTF_ARCH}.tar.gz" \
        | tar -xz -C /usr/local/bin wtfutil \
    && if [ "${TARGETARCH}" = "amd64" ]; then \
        curl -fsSL "https://github.com/o2sh/onefetch/releases/download/${ONEFETCH_VERSION}/onefetch-linux.tar.gz" \
            | tar -xz -C /usr/local/bin; \
    fi \
    && curl -fsSL "https://github.com/alexpasmantier/television/releases/download/${TV_VERSION}/tv-${TV_VERSION}-${TV_ARCH}-unknown-linux-gnu.tar.gz" \
        | tar -xz --strip-components=1 -C /usr/local/bin "tv-${TV_VERSION}-${TV_ARCH}-unknown-linux-gnu/tv"

# ---------- terminal / workflow tools ----------
RUN case "${TARGETARCH}" in \
        "amd64") export ZELLIJ_ARCH="x86_64" WORKMUX_ARCH="amd64" AOE_ARCH="amd64" AGENT_DECK_ARCH="amd64" SESH_ARCH="x86_64" \
            HERDR_ARCH="x86_64" ;; \
        "arm64") export ZELLIJ_ARCH="aarch64" WORKMUX_ARCH="arm64" AOE_ARCH="arm64" AGENT_DECK_ARCH="arm64" SESH_ARCH="arm64" \
            HERDR_ARCH="aarch64" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/zellij-org/zellij/releases/download/v${ZELLIJ_VERSION}/zellij-${ZELLIJ_ARCH}-unknown-linux-musl.tar.gz" \
        | tar -xz -C /usr/local/bin zellij \
    && curl -fsSL "https://github.com/raine/workmux/releases/download/v${WORKMUX_VERSION}/workmux-linux-${WORKMUX_ARCH}.tar.gz" \
        | tar -xz -C /usr/local/bin workmux \
    && curl -fsSL "https://github.com/njbrake/agent-of-empires/releases/download/v${AOE_VERSION}/aoe-linux-${AOE_ARCH}.tar.gz" \
        | tar -xz -C /tmp "aoe-linux-${AOE_ARCH}" \
    && install -m 0755 "/tmp/aoe-linux-${AOE_ARCH}" /usr/local/bin/aoe \
    && rm -f "/tmp/aoe-linux-${AOE_ARCH}" \
    && curl -fsSL "https://github.com/asheshgoplani/agent-deck/releases/download/v${AGENT_DECK_VERSION}/agent-deck_${AGENT_DECK_VERSION}_linux_${AGENT_DECK_ARCH}.tar.gz" \
        | tar -xz -C /usr/local/bin agent-deck \
    && curl -fsSL "https://github.com/joshmedeski/sesh/releases/download/v${SESH_VERSION}/sesh_Linux_${SESH_ARCH}.tar.gz" \
        | tar -xz -C /usr/local/bin sesh \
    && curl -fsSL "https://github.com/herdrdev/herdr/releases/download/v${HERDR_VERSION}/herdr-linux-${HERDR_ARCH}" \
        -o /usr/local/bin/herdr \
    && chmod +x /usr/local/bin/herdr

# Keep Herdr's default-session server socket out of ~/.config/herdr — that
# directory is volume-persisted across rebuilds and a stale socket must not
# ride along. (Herdr derives the client socket from this too:
# /tmp/herdr-client.sock. Named sessions ignore this override and keep their
# sockets under ~/.config/herdr/sessions/<name>/, where a stale one may
# persist — harmless but not covered.)
ENV HERDR_SOCKET_PATH=/tmp/herdr.sock

# herdr-core: the Herdr desktop app's backend. The app adds this container as
# an SSH machine (`coder.<workspace>.devcontainer`) and runs `hc connect`
# here, so `hc` must be on the non-interactive PATH. The archive is checked
# against the sha256 in that version's release manifest. It comes from the
# same origin as the binary, so it catches corruption and a moved artifact,
# not a compromised release host (the `herdr` download above has no check).
# The core keeps its socket and state under ~/.local/state/herdr-core, which
# is container-local, so no stale socket survives a rebuild.
RUN case "${TARGETARCH}" in \
        "amd64") export HC_TARGET="linux-x86_64" ;; \
        "arm64") export HC_TARGET="linux-aarch64" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && hc_base="https://releases.herdr.dev/core/${HERDR_CORE_VERSION}" \
    && curl -fsSL "${hc_base}/manifest.json" -o /tmp/hc-manifest.json \
    && [ "$(jq -r '.version' /tmp/hc-manifest.json)" = "${HERDR_CORE_VERSION}" ] \
    && hc_sha256="$(jq -er --arg t "${HC_TARGET}" '.targets[$t].sha256' /tmp/hc-manifest.json)" \
    && curl -fsSL "${hc_base}/herdr-core-${HC_TARGET}.tar.gz" -o /tmp/herdr-core.tar.gz \
    && echo "${hc_sha256}  /tmp/herdr-core.tar.gz" | sha256sum --check - \
    && tar -xzf /tmp/herdr-core.tar.gz -C /tmp herdr-core \
    && install -m 0755 /tmp/herdr-core /usr/local/bin/herdr-core \
    && ln -sf herdr-core /usr/local/bin/hc \
    && rm -f /tmp/herdr-core /tmp/herdr-core.tar.gz /tmp/hc-manifest.json \
    && hc --version

# ---------- prompt tooling ----------
# uv is installed by the shared core tier above, from its checksum-pinned
# GitHub release rather than the astral.sh installer.
RUN curl -fsSL https://starship.rs/install.sh | sh -s -- --yes --version "v${STARSHIP_VERSION}"

# ---------- Node.js global packages ----------
# markdownlint-cli2 is installed by the shared core tier above (the dev-loop
# gate needs it on a remote VM too); commitlint is image-only.
# hadolint ignore=DL3016
RUN npm install -g \
        "@commitlint/cli" \
        "@commitlint/config-conventional" \
    && npm cache clean --force

# Antigravity ships native archives rather than an npm package. Verify Google's
# published per-platform SHA-512 before installing the binary system-wide.
RUN case "${TARGETARCH}" in \
        "amd64") \
            AGY_PLATFORM="linux-x64"; \
            AGY_ARCHIVE="cli_linux_x64"; \
            AGY_SHA512="32d64529cf035ab9790352069dd0df4525d7c920b42872de1775e65455e77fd983b37a6dee81a6345b060c98d5f350729bb5e2ae881bbda80f46b7487af4588d" ;; \
        "arm64") \
            AGY_PLATFORM="linux-arm"; \
            AGY_ARCHIVE="cli_linux_arm64"; \
            AGY_SHA512="fb1acacdbde606a60a8002b6dc0a8c9800bb84aef3add069f843f6ffa3efaafe4a52fce440505c6f16aebd6b1257cce5ecfaec2dbab21732c625943422318cdb" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && AGY_TARBALL="/tmp/${AGY_ARCHIVE}.tar.gz" \
    && curl -fsSL \
        "https://storage.googleapis.com/antigravity-public/antigravity-cli/${ANTIGRAVITY_CLI_VERSION}-${ANTIGRAVITY_CLI_BUILD}/${AGY_PLATFORM}/${AGY_ARCHIVE}.tar.gz" \
        -o "${AGY_TARBALL}" \
    && echo "${AGY_SHA512}  ${AGY_TARBALL}" | sha512sum --check - \
    && tar -xzf "${AGY_TARBALL}" -C /tmp antigravity \
    && install -m 0755 /tmp/antigravity /usr/local/bin/agy \
    && rm -f "${AGY_TARBALL}" /tmp/antigravity

ENV PLAYWRIGHT_BROWSERS_PATH=/ms-playwright
RUN /usr/local/share/harmon-devcontainer/install/install-browsers.sh \
    && rm -rf /var/lib/apt/lists/*

# semgrep and copier are installed by the shared core tier above, into the same
# system-wide UV_TOOL_BIN_DIR/UV_TOOL_DIR. These two are image-only Python
# dependencies of the devcontainer itself.
RUN uv pip install --system --break-system-packages --no-cache toml aiogram

# Keep frequently updated agent CLIs in the final expensive-tool layer.
# GitHub Copilot CLI's npm package ships no platform binary itself: it
# declares per-platform packages (@github/copilot-linux-{x64,arm64}) as
# optionalDependencies, which npm resolves and downloads during `npm install`
# itself -- not via a postinstall script and not deferred to first run. The
# trailing `copilot --version` proves that resolution actually landed a
# runnable binary in this same layer, so a freshly created container never
# needs network access on its first invocation.
# hadolint ignore=DL3016
RUN npm install -g \
        "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}" \
        "@github/copilot@${COPILOT_VERSION}" \
        "opencode-ai@${OPENCODE_VERSION}" \
        "dmux@${DMUX_VERSION}" \
    && npm cache clean --force \
    && copilot --version

# ---------- shared agents tier ----------
# The Codex CLI is the one agent CLI the remote path installs too, so it comes
# from the shared script and the shared pin rather than the list above.
RUN /usr/local/share/harmon-devcontainer/install/install-agents.sh

# pi installs in its own layer, isolated from the combined install above.
# --ignore-scripts is pure hardening for pi itself (its published package
# ships no install/postinstall lifecycle hook); keeping it separate avoids
# any interaction with Copilot's own npm-managed platform-binary resolution
# in the combined layer.
RUN npm install -g "@earendil-works/pi-coding-agent@${PI_VERSION}" --ignore-scripts \
    && npm cache clean --force

# oh-my-pi ships prebuilt binaries with no npm package (its npm distribution
# is bun-only). Verify the downloaded binary against a per-architecture
# digest reviewed and pinned above -- not a SHA256SUMS.txt fetched from the
# same release at build time -- matching TFLint's pattern elsewhere in this
# file: the trust anchor is the reviewer, not the mutable release itself.
RUN case "${TARGETARCH}" in \
        "amd64") export OMP_ARCH="x64" OMP_SHA256="${OH_MY_PI_SHA256_AMD64}" ;; \
        "arm64") export OMP_ARCH="arm64" OMP_SHA256="${OH_MY_PI_SHA256_ARM64}" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/can1357/oh-my-pi/releases/download/v${OH_MY_PI_VERSION}/omp-linux-${OMP_ARCH}" \
        -o "/tmp/omp-linux-${OMP_ARCH}" \
    && echo "${OMP_SHA256}  /tmp/omp-linux-${OMP_ARCH}" | sha256sum --check - \
    && install -m 0755 "/tmp/omp-linux-${OMP_ARCH}" /usr/local/bin/omp \
    && rm -f "/tmp/omp-linux-${OMP_ARCH}"

# Fresh editor ships prebuilt binaries. Verify the downloaded archive against a
# per-architecture digest reviewed and pinned above -- not a SHA256SUMS.txt
# fetched from the same release at build time -- matching TFLint and oh-my-pi.
# Installed after all npm layers to guarantee command resolution.
RUN case "${TARGETARCH}" in \
        "amd64") export FRESH_ARCH="x86_64" FRESH_SHA256="${FRESH_SHA256_AMD64}" ;; \
        "arm64") export FRESH_ARCH="aarch64" FRESH_SHA256="${FRESH_SHA256_ARM64}" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/sinelaw/fresh/releases/download/v${FRESH_VERSION}/fresh-editor-${FRESH_ARCH}-unknown-linux-gnu.tar.xz" \
        -o "/tmp/fresh-editor-${FRESH_ARCH}-unknown-linux-gnu.tar.xz" \
    && echo "${FRESH_SHA256}  /tmp/fresh-editor-${FRESH_ARCH}-unknown-linux-gnu.tar.xz" | sha256sum --check - \
    && tar -xJf "/tmp/fresh-editor-${FRESH_ARCH}-unknown-linux-gnu.tar.xz" \
        --strip-components=1 -C /usr/local/bin "fresh-editor-${FRESH_ARCH}-unknown-linux-gnu/fresh" \
    && rm -f "/tmp/fresh-editor-${FRESH_ARCH}-unknown-linux-gnu.tar.xz" \
    && chmod 0755 /usr/local/bin/fresh \
    && /usr/local/bin/fresh --version

# TTT editor ships prebuilt raw binaries per architecture. Verify against
# the reviewed and pinned digests above.
RUN case "${TARGETARCH}" in \
        "amd64") export TTT_SHA256="${TTT_SHA256_AMD64}" ;; \
        "arm64") export TTT_SHA256="${TTT_SHA256_ARM64}" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/eugenioenko/ttt/releases/download/v${TTT_VERSION}/ttt-linux-${TARGETARCH}" \
        -o "/tmp/ttt-linux-${TARGETARCH}" \
    && echo "${TTT_SHA256}  /tmp/ttt-linux-${TARGETARCH}" | sha256sum --check - \
    && install -m 0755 "/tmp/ttt-linux-${TARGETARCH}" /usr/local/bin/ttt \
    && rm -f "/tmp/ttt-linux-${TARGETARCH}" \
    && /usr/local/bin/ttt --version

# Claude Code is installed globally as root above, but containers run as
# `vscode`, so its in-place auto-updater can never write to
# /usr/local/lib/node_modules/@anthropic-ai/claude-code and fails every attempt with
# `no_permissions` -- surfacing a warning in `claude doctor` that no consumer
# can act on. Self-update is also unwanted here: the version is pinned by
# CLAUDE_CODE_VERSION above (Renovate-managed) and rolled out by rebuilding
# this image and bumping the digest consumers pin, so a container that updated
# itself would silently drift off the tested, reviewed version. Disabling it
# makes `claude doctor` report an accurate "disabled by env" status instead.
# Set after the npm layer so toggling it does not bust that cache.
ENV DISABLE_AUTOUPDATER=1
# OpenCode is pinned and root-owned for the same reason. Its built-in updater
# must not replace the reviewed image version or attempt to write into the
# system-wide npm installation while the container runs as vscode.
ENV OPENCODE_DISABLE_AUTOUPDATE=true
# Antigravity 1.1.3+ automatically falls back to file-backed OAuth storage when
# no D-Bus keyring is available. ~/.gemini is a named volume in both profiles,
# so the pinned 1.1.11 build keeps an interactive login across rebuilds.
ENV AGY_CLI_DISABLE_AUTO_UPDATE=true
# Copilot CLI is pinned by COPILOT_VERSION above (Renovate-managed); its own
# auto-update would silently replace the reviewed image version. Auto-update
# defaults to disabled in CI environments already, but this holds regardless
# of how a build or run environment identifies itself.
ENV COPILOT_AUTO_UPDATE=false
# pi is pinned by PI_VERSION above, for the same reason.
ENV PI_SKIP_VERSION_CHECK=1

# ---------- image/overlay contract ----------
COPY generate-manifest.sh smoke.sh /usr/local/sbin/
COPY install-repo-config.sh /usr/local/sbin/install-harmon-repo-config
# The pins the remote path shares live in versions.env rather than in ARGs, so
# the manifest sources it. `set -a` exports every assignment for the
# substitutions below; nothing else in this layer reads the environment.
# hadolint ignore=SC2153
RUN set -a \
    && . /usr/local/share/harmon-devcontainer/versions.env \
    && set +a \
    && chmod 0755 \
        /usr/local/sbin/generate-manifest.sh \
        /usr/local/sbin/install-harmon-repo-config \
        /usr/local/sbin/smoke.sh \
    && /usr/local/sbin/generate-manifest.sh "${IMAGE_REVISION}" "${TARGETARCH}" \
        "task=${TASK_VERSION}" \
        "node=${NODE_VERSION}" \
        "gh=${GH_VERSION}" \
        "lychee=${LYCHEE_VERSION}" \
        "markdownlint-cli2=${MARKDOWNLINT_CLI2_VERSION}" \
        "git=$(git --version | awk '{print $3}')" \
        "shellcheck=${SHELLCHECK_VERSION}" \
        "shfmt=${SHFMT_VERSION}" \
        "hadolint=${HADOLINT_VERSION}" \
        "actionlint=${ACTIONLINT_VERSION}" \
        "terraform-docs=${TERRAFORM_DOCS_VERSION}" \
        "terraform=${TERRAFORM_VERSION}" \
        "tflint=${TFLINT_VERSION}" \
        "yq=${YQ_VERSION}" \
        "zellij=${ZELLIJ_VERSION}" \
        "workmux=${WORKMUX_VERSION}" \
        "aoe=${AOE_VERSION}" \
        "claude-code=${CLAUDE_CODE_VERSION}" \
        "codex=${CODEX_VERSION}" \
        "copilot=${COPILOT_VERSION}" \
        "pi=${PI_VERSION}" \
        "omp=${OH_MY_PI_VERSION}" \
        "opencode=${OPENCODE_VERSION}" \
        "antigravity-cli=${ANTIGRAVITY_CLI_VERSION}" \
        "agent-deck=${AGENT_DECK_VERSION}" \
        "sesh=${SESH_VERSION}" \
        "herdr=${HERDR_VERSION}" \
        "herdr-core=${HERDR_CORE_VERSION}" \
        "dmux=${DMUX_VERSION}" \
        "semgrep=${SEMGREP_VERSION}" \
        "copier=${COPIER_VERSION}" \
        "playwright=${PLAYWRIGHT_VERSION}" \
        "playwright-cli=${PLAYWRIGHT_CLI_VERSION}" \
        "sops=${SOPS_VERSION}" \
        "act=${ACT_VERSION}" \
        "lefthook=${LEFTHOOK_VERSION}" \
        "gitleaks=${GITLEAKS_VERSION}" \
        "fresh=${FRESH_VERSION}" \
        "ttt=${TTT_VERSION}" \
        "uv=${UV_VERSION}" \
        "starship=${STARSHIP_VERSION}"

# Extension contract: downstream Dockerfiles run the overlay installer as root
# and explicitly return to USER vscode after repository policy is installed.
# nosemgrep: dockerfile.security.last-user-is-root.last-user-is-root
USER root
