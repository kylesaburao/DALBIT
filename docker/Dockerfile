# syntax=docker/dockerfile:1
# The Linux image for this repository (brief 84, docs/ops/container.md): everything the repo runs, each piece pinned.
# The repo is mounted, never copied (docker/compose.yaml). Owns: the base and apt snapshot, the toolchains and tools
# (Rust with the Windows cross target, luau, luau-lsp, rojo, stylua, selene, the GitHub CLI, jq, ffmpeg, Claude Code, Blender
# on amd64 only), the pinned Python packages, the macOS /private/tmp mirror, the non-root user and docker/entrypoint.sh.
# Every download is sha checked. Every tool version and sha lives in docker/pins.env (the Dockerfile and
# docker/wsl-setup.sh read the same file); to move a pin, change its line there.
#
# Build: docker compose -f docker/compose.yaml build   (needs MOONLIGHT_ROOT set, see compose.yaml)

ARG TARGETARCH
ARG BASE=python:3.15.2-slim-trixie@sha256:65a65fc7b30b06cb6df4930fd4650697cb23f4c2698ab81fc87e4b031bc36928

# --- the base with apt pinned to a snapshot date (the date the base image itself was built from) --------------------
FROM ${BASE} AS os
ARG DEBIAN_SNAPSHOT=20261104T212339Z
RUN printf '%s\n' \
      'Types: deb' \
      "URIs: http://snapshot.debian.org/archive/debian/${DEBIAN_SNAPSHOT}/" \
      'Suites: trixie trixie-updates' \
      'Components: main' \
      'Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp' \
      '' \
      'Types: deb' \
      "URIs: http://snapshot.debian.org/archive/debian-security/${DEBIAN_SNAPSHOT}/" \
      'Suites: trixie-security' \
      'Components: main' \
      'Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp' \
      > /etc/apt/sources.list.d/debian.sources \
 && printf 'Acquire::Check-Valid-Until "false";\nAcquire::Retries "5";\n' > /etc/apt/apt.conf.d/90snapshot

# --- luau built from its tag: there is no arm64 Linux release ------------------------------------------------------
FROM os AS luau
COPY pins.env /pins.env
RUN apt-get update && apt-get install -y --no-install-recommends build-essential cmake curl ca-certificates \
 && rm -rf /var/lib/apt/lists/*
RUN . /pins.env \
 && curl -fsSL -o luau.tgz "https://github.com/luau-lang/luau/archive/refs/tags/${LUAU_VERSION}.tar.gz" \
 && echo "${LUAU_SHA256}  luau.tgz" | sha256sum -c - \
 && mkdir src && tar xzf luau.tgz -C src --strip-components=1 \
 && cmake -S src -B build -DCMAKE_BUILD_TYPE=Release -DLUAU_BUILD_TESTS=OFF -DLUAU_BUILD_WEB=OFF \
 && cmake --build build --target Luau.Repl.CLI Luau.Analyze.CLI -j 6 \
 && install -m 755 build/luau build/luau-analyze /usr/local/bin/

# --- Blender: the official Linux x64 build only; on arm64 the stage is empty and the entrypoint says it is skipped ---
FROM os AS blender-arm64
RUN mkdir -p /opt/blender
FROM os AS blender-amd64
COPY pins.env /pins.env
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates xz-utils \
 && rm -rf /var/lib/apt/lists/*
RUN . /pins.env \
 && curl -fsSL -o blender.tar.xz "https://download.blender.org/release/Blender5.3/blender-${BLENDER_VERSION}-linux-x64.tar.xz" \
 && echo "${BLENDER_SHA256}  blender.tar.xz" | sha256sum -c - \
 && mkdir -p /opt/blender && tar xJf blender.tar.xz -C /opt/blender --strip-components=1
FROM blender-${TARGETARCH} AS blender

# --- the image ------------------------------------------------------------------------------------------------------
FROM os AS final
ARG TARGETARCH
ARG UID=1000
ARG GID=1000
COPY pins.env /pins.env

# apt: git, zsh, the tools' needs, the C toolchain cargo links with, the mingw linker for mbridge.exe; Blender's runtime libraries on amd64 only
RUN apt-get update && apt-get install -y --no-install-recommends \
      git zsh curl ca-certificates lsof procps unzip xz-utils util-linux build-essential pkg-config \
      gcc-mingw-w64-x86-64 \
 && if [ "$TARGETARCH" = amd64 ]; then apt-get install -y --no-install-recommends \
      libgl1 libegl1 libxi6 libxrender1 libxkbcommon0 libxxf86vm1 libxfixes3 libsm6 libx11-6 libxext6; fi \
 && rm -rf /var/lib/apt/lists/* \
 && git config --system --add safe.directory '*'

# the macOS temp layout: /private/tmp is the folder, /tmp links to it, so every /private/tmp constant works unchanged;
# /usr/bin/python3 is the pinned Python (the hooks in .claude/settings.json run it by that path)
RUN rm -rf /tmp && mkdir -p /private/tmp && chmod 1777 /private/tmp && ln -s /private/tmp /tmp \
 && ln -s /usr/local/bin/python3 /usr/bin/python3

# the user: ids from the build args so a Linux or WSL2 host's files stay the host user's
RUN groupadd -g "$GID" moon && useradd -m -u "$UID" -g "$GID" -s /usr/bin/zsh moon

# the pinned Python packages the frozen tools use
RUN . /pins.env && pip install --no-cache-dir "numpy==$NUMPY_VERSION" "matplotlib==$MATPLOTLIB_VERSION" "Pillow==$PILLOW_VERSION"

COPY --from=luau /usr/local/bin/luau /usr/local/bin/luau-analyze /usr/local/bin/
COPY --from=blender /opt/blender /opt/blender

# luau-lsp, rojo, stylua, the GitHub CLI (git's push credentials: `gh auth setup-git`), jq and Claude Code, each from
# its pinned release, checked before use
RUN set -eu; . /pins.env; \
    if [ "$TARGETARCH" = amd64 ]; then L=x86_64; R=x86_64; C=x64; SY=x86_64; LS=$LUAU_LSP_SHA256_AMD64; RS=$ROJO_SHA256_AMD64; CS=$CLAUDE_SHA512_AMD64; YS=$STYLUA_SHA256_AMD64; G=amd64; GS=$GH_SHA256_AMD64; JS=$JQ_SHA256_AMD64; \
    else L=arm64; R=aarch64; C=arm64; SY=aarch64; LS=$LUAU_LSP_SHA256_ARM64; RS=$ROJO_SHA256_ARM64; CS=$CLAUDE_SHA512_ARM64; YS=$STYLUA_SHA256_ARM64; G=arm64; GS=$GH_SHA256_ARM64; JS=$JQ_SHA256_ARM64; fi; \
    mkdir /dl; cd /dl; \
    curl -fsSL -o stylua.zip "https://github.com/JohnnyMorganz/StyLua/releases/download/v${STYLUA_VERSION}/stylua-linux-$SY.zip"; \
    echo "$YS  stylua.zip" | sha256sum -c -; unzip -q stylua.zip -d stylua; install -m 755 stylua/stylua /usr/local/bin/; \
    curl -fsSL -o lsp.zip "https://github.com/JohnnyMorganz/luau-lsp/releases/download/${LUAU_LSP_VERSION}/luau-lsp-linux-$L.zip"; \
    echo "$LS  lsp.zip" | sha256sum -c -; unzip -q lsp.zip -d lsp; install -m 755 lsp/luau-lsp /usr/local/bin/; \
    curl -fsSL -o rojo.zip "https://github.com/rojo-rbx/rojo/releases/download/v${ROJO_VERSION}/rojo-${ROJO_VERSION}-linux-$R.zip"; \
    echo "$RS  rojo.zip" | sha256sum -c -; unzip -q rojo.zip -d rojo; install -m 755 rojo/rojo /usr/local/bin/; \
    curl -fsSL -o gh.tgz "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_$G.tar.gz"; \
    echo "$GS  gh.tgz" | sha256sum -c -; tar xzf gh.tgz; install -m 755 gh_${GH_VERSION}_linux_$G/bin/gh /usr/local/bin/; \
    curl -fsSL -o jq "https://github.com/jqlang/jq/releases/download/jq-${JQ_VERSION}/jq-linux-$G"; \
    echo "$JS  jq" | sha256sum -c -; install -m 755 jq /usr/local/bin/jq; \
    curl -fsSL -o cc.tgz "https://registry.npmjs.org/@anthropic-ai/claude-code-linux-$C/-/claude-code-linux-$C-${CLAUDE_VERSION}.tgz"; \
    echo "$CS  cc.tgz" | sha512sum -c -; tar xzf cc.tgz; install -m 755 package/claude /usr/local/bin/claude; \
    cd /; rm -rf /dl

# ffmpeg and ffprobe: the pinned static build (docker/pins.env), as docker/wsl-setup.sh installs it
RUN set -eu; . /pins.env; \
    if [ "$TARGETARCH" = amd64 ]; then A=$FFMPEG_ARCHIVE_AMD64; FS=$FFMPEG_SHA256_AMD64; else A=$FFMPEG_ARCHIVE_ARM64; FS=$FFMPEG_SHA256_ARM64; fi; \
    curl -fsSL -o /tmp/ffmpeg.tar.xz "https://github.com/BtbN/FFmpeg-Builds/releases/download/${FFMPEG_RELEASE}/$A"; \
    echo "$FS  /tmp/ffmpeg.tar.xz" | sha256sum -c -; \
    mkdir /tmp/ff; tar xJf /tmp/ffmpeg.tar.xz -C /tmp/ff --strip-components=1; \
    install -m 755 /tmp/ff/bin/ffmpeg /tmp/ff/bin/ffprobe /usr/local/bin/; rm -r /tmp/ff /tmp/ffmpeg.tar.xz

# Rust: rustup's pinned installer and the toolchain tools/rs/rust-toolchain.toml names, plus the Windows target that
# `moonlight-entrypoint mbridge-exe` cross-builds mbridge.exe for (its linker is set in ENV below). CARGO_HOME is a named volume in
# compose (the registry and the installed tool binaries live there); RUSTUP_HOME stays in the image.
ENV RUSTUP_HOME=/opt/rustup CARGO_HOME=/opt/cargo
RUN set -eu; . /pins.env; \
    if [ "$TARGETARCH" = amd64 ]; then T=x86_64-unknown-linux-gnu; S=$RUSTUP_SHA256_AMD64; else T=aarch64-unknown-linux-gnu; S=$RUSTUP_SHA256_ARM64; fi; \
    curl -fsSL -o /tmp/rustup-init "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/$T/rustup-init"; \
    echo "$S  /tmp/rustup-init" | sha256sum -c -; chmod +x /tmp/rustup-init; \
    /tmp/rustup-init -y --no-modify-path --profile minimal --default-toolchain "$RUST_TOOLCHAIN" -c rustfmt -c clippy -t x86_64-pc-windows-gnu; \
    rm /tmp/rustup-init; chown -R moon:moon /opt/rustup /opt/cargo

# selene (the gate's linter): no Linux arm64 release and not on crates.io, so both architectures build it from
# its git tag's commit with the lockfile it ships
RUN . /pins.env && PATH=/opt/cargo/bin:$PATH CARGO_HOME=/tmp/selene-cargo cargo install --locked --root /usr/local --git https://github.com/Kampfkarren/selene --rev "$SELENE_REV" selene \
 && rm -rf /tmp/selene-cargo

COPY entrypoint.sh /usr/local/bin/moonlight-entrypoint
RUN chmod 755 /usr/local/bin/moonlight-entrypoint

ENV PATH=/opt/cargo/bin:/usr/local/bin:/usr/bin:/bin \
    MOONLIGHT_CONTAINER=1 \
    CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER=x86_64-w64-mingw32-gcc \
    ROJO_ADDRESS=0.0.0.0 \
    DISABLE_AUTOUPDATER=1

ENTRYPOINT ["moonlight-entrypoint"]
CMD ["zsh", "-l"]
