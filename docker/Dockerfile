# syntax=docker/dockerfile:1
# The Linux image for this repository (brief 84, docs/ops/container.md): everything the repo runs, each piece pinned.
# The repo is mounted, never copied (docker/compose.yaml). Owns: the base and apt snapshot, the toolchains and tools
# (Rust with the Windows cross target, luau, luau-lsp, rojo, the GitHub CLI, Claude Code, Blender on amd64 only), the
# pinned Python packages, the macOS /private/tmp mirror, the non-root user and docker/entrypoint.sh. Every download is
# sha checked; to move a pin, change its ARG.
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
ARG LUAU_VERSION=0.747
ARG LUAU_SHA256=2c72471f91c42af7f2c07cc4cc602b27c215346d491d7ab3d80da63050ad43f2
RUN apt-get update && apt-get install -y --no-install-recommends build-essential cmake curl ca-certificates \
 && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL -o luau.tgz "https://github.com/luau-lang/luau/archive/refs/tags/${LUAU_VERSION}.tar.gz" \
 && echo "${LUAU_SHA256}  luau.tgz" | sha256sum -c - \
 && mkdir src && tar xzf luau.tgz -C src --strip-components=1 \
 && cmake -S src -B build -DCMAKE_BUILD_TYPE=Release -DLUAU_BUILD_TESTS=OFF -DLUAU_BUILD_WEB=OFF \
 && cmake --build build --target Luau.Repl.CLI Luau.Analyze.CLI -j 6 \
 && install -m 755 build/luau build/luau-analyze /usr/local/bin/

# --- Blender: the official Linux x64 build only; on arm64 the stage is empty and the entrypoint says it is skipped ---
FROM os AS blender-arm64
RUN mkdir -p /opt/blender
FROM os AS blender-amd64
ARG BLENDER_VERSION=5.3.0
ARG BLENDER_SHA256=dacb8264197a3f7fda6001285a5a506fc97ee943881261c2c3bd63c882f22e05
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates xz-utils \
 && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL -o blender.tar.xz "https://download.blender.org/release/Blender5.3/blender-${BLENDER_VERSION}-linux-x64.tar.xz" \
 && echo "${BLENDER_SHA256}  blender.tar.xz" | sha256sum -c - \
 && mkdir -p /opt/blender && tar xJf blender.tar.xz -C /opt/blender --strip-components=1
FROM blender-${TARGETARCH} AS blender

# --- the image ------------------------------------------------------------------------------------------------------
FROM os AS final
ARG TARGETARCH
ARG UID=1000
ARG GID=1000
ARG RUSTUP_VERSION=1.29.3
ARG RUSTUP_SHA256_ARM64=9f608c142e0e38a78957d0661ba1dfaf0b6fb37184cfaa4b9a0aa57af6184282
ARG RUSTUP_SHA256_AMD64=b1c8cb14e30889e7e2999e6b69e62d9e9b9ffc0f4df8180564d306d9680e6c55
ARG RUST_TOOLCHAIN=1.99.1
ARG LUAU_LSP_VERSION=1.70.1
ARG LUAU_LSP_SHA256_ARM64=6062345b95124ca937b8c324b74bc3fddb1d6919ba133c58f8b17945ce1acbc2
ARG LUAU_LSP_SHA256_AMD64=1a2ea1ae4f98f8946cefd970a4b54853e11ab4775e6932faa7f60cf920346567
ARG ROJO_VERSION=7.7.1
ARG ROJO_SHA256_ARM64=7190d4bcfd95b4d6d37d8c0837f4a52acaec096cdf10417918559d26535dcf77
ARG ROJO_SHA256_AMD64=00feb4fa0829a1dd72b49df2639da519a352bfe13cadcd83969e2ba2bb5693c4
ARG STYLUA_VERSION=2.6.0
ARG STYLUA_SHA256_ARM64=8e67539e5fdf7a81cd03cf592b0df18d3bb96ee17a5ea5d9bf67b86387b903b0
ARG STYLUA_SHA256_AMD64=a485f72bbfa22e4642e77a84b5edc2611a5cab7477b34e2e709dd8f78e919895
ARG SELENE_REV=77986ebb6bd5ef9406b5dc5b6fb13cb972550833
ARG GH_VERSION=2.103.3
ARG GH_SHA256_ARM64=ee32df2323c8847f5fac6cb6b4b69ca75828e9329a8f22f677021f7b3306ce63
ARG GH_SHA256_AMD64=4c806978ffce1cec70853302a56d70ac6da4f19bae7adca4e1a8ab00633dd91d
ARG CLAUDE_VERSION=2.1.329
ARG CLAUDE_SHA512_ARM64=2221b9ba6153a120955aa075944b31c702312a0c4f5f26770d153dd79bfc278073e50dc9a6c94cd1ec359b9c9a4fe9455c13ef6319ac1208b45c8ebc5c7343d0
ARG CLAUDE_SHA512_AMD64=fa7e25bb5b9b600a74d98d17fcc0149f1c3dc98e921c767bec5f88a16f95d3056816e888f68a5d1fa8287e37f5e205c908460c4cda64b3b1a7d62f1765328058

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
RUN pip install --no-cache-dir numpy==2.5.4 matplotlib==3.11.2 Pillow==13.0.0

COPY --from=luau /usr/local/bin/luau /usr/local/bin/luau-analyze /usr/local/bin/
COPY --from=blender /opt/blender /opt/blender

# luau-lsp, rojo, stylua, the GitHub CLI (git's push credentials: `gh auth setup-git`) and Claude Code, each from its
# pinned release, checked before use
RUN set -eu; \
    if [ "$TARGETARCH" = amd64 ]; then L=x86_64; R=x86_64; C=x64; SY=x86_64; LS=$LUAU_LSP_SHA256_AMD64; RS=$ROJO_SHA256_AMD64; CS=$CLAUDE_SHA512_AMD64; YS=$STYLUA_SHA256_AMD64; G=amd64; GS=$GH_SHA256_AMD64; \
    else L=arm64; R=aarch64; C=arm64; SY=aarch64; LS=$LUAU_LSP_SHA256_ARM64; RS=$ROJO_SHA256_ARM64; CS=$CLAUDE_SHA512_ARM64; YS=$STYLUA_SHA256_ARM64; G=arm64; GS=$GH_SHA256_ARM64; fi; \
    mkdir /dl; cd /dl; \
    curl -fsSL -o stylua.zip "https://github.com/JohnnyMorganz/StyLua/releases/download/v${STYLUA_VERSION}/stylua-linux-$SY.zip"; \
    echo "$YS  stylua.zip" | sha256sum -c -; unzip -q stylua.zip -d stylua; install -m 755 stylua/stylua /usr/local/bin/; \
    curl -fsSL -o lsp.zip "https://github.com/JohnnyMorganz/luau-lsp/releases/download/${LUAU_LSP_VERSION}/luau-lsp-linux-$L.zip"; \
    echo "$LS  lsp.zip" | sha256sum -c -; unzip -q lsp.zip -d lsp; install -m 755 lsp/luau-lsp /usr/local/bin/; \
    curl -fsSL -o rojo.zip "https://github.com/rojo-rbx/rojo/releases/download/v${ROJO_VERSION}/rojo-${ROJO_VERSION}-linux-$R.zip"; \
    echo "$RS  rojo.zip" | sha256sum -c -; unzip -q rojo.zip -d rojo; install -m 755 rojo/rojo /usr/local/bin/; \
    curl -fsSL -o gh.tgz "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_$G.tar.gz"; \
    echo "$GS  gh.tgz" | sha256sum -c -; tar xzf gh.tgz; install -m 755 gh_${GH_VERSION}_linux_$G/bin/gh /usr/local/bin/; \
    curl -fsSL -o cc.tgz "https://registry.npmjs.org/@anthropic-ai/claude-code-linux-$C/-/claude-code-linux-$C-${CLAUDE_VERSION}.tgz"; \
    echo "$CS  cc.tgz" | sha512sum -c -; tar xzf cc.tgz; install -m 755 package/claude /usr/local/bin/claude; \
    cd /; rm -rf /dl

# Rust: rustup's pinned installer and the toolchain tools/rs/rust-toolchain.toml names, plus the Windows target that
# `moonlight-entrypoint mbridge-exe` cross-builds mbridge.exe for (its linker is set in ENV below). CARGO_HOME is a named volume in
# compose (the registry and the installed tool binaries live there); RUSTUP_HOME stays in the image.
ENV RUSTUP_HOME=/opt/rustup CARGO_HOME=/opt/cargo
RUN set -eu; \
    if [ "$TARGETARCH" = amd64 ]; then T=x86_64-unknown-linux-gnu; S=$RUSTUP_SHA256_AMD64; else T=aarch64-unknown-linux-gnu; S=$RUSTUP_SHA256_ARM64; fi; \
    curl -fsSL -o /tmp/rustup-init "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/$T/rustup-init"; \
    echo "$S  /tmp/rustup-init" | sha256sum -c -; chmod +x /tmp/rustup-init; \
    /tmp/rustup-init -y --no-modify-path --profile minimal --default-toolchain "$RUST_TOOLCHAIN" -c rustfmt -c clippy -t x86_64-pc-windows-gnu; \
    rm /tmp/rustup-init; chown -R moon:moon /opt/rustup /opt/cargo

# selene 0.32.0 (the gate's linter): no Linux arm64 release and not on crates.io, so both architectures build it from
# its git tag's commit with the lockfile it ships
RUN PATH=/opt/cargo/bin:$PATH CARGO_HOME=/tmp/selene-cargo cargo install --locked --root /usr/local --git https://github.com/Kampfkarren/selene --rev "$SELENE_REV" selene \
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
