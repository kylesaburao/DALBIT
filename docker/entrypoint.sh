#!/bin/sh
# The container's start (docker/Dockerfile ENTRYPOINT; docker/compose.yaml): as root it makes the volume mount points
# writable and re-runs itself as the image's user; as that user it links the wrappers' cargo targets into the cache
# volume, registers the Studio MCP bridge for Claude Code, installs the PATH binaries when missing or their crate
# sources changed, sets Blender's path or says it is skipped, then runs the command. The command `mbridge-exe` instead cross-builds
# mbridge.exe for a Windows host into <checkout>/out/ (gitignored, so the host sees it) and exits.
set -u
MAIN=${MOONLIGHT_MAIN:-$PWD}
STAMPS=$HOME/.cache/moonlight-installed
MCP_PORT=${MOONLIGHT_MCP_PORT:-44890}
BLENDER=/opt/blender/blender

if [ "$(id -u)" = 0 ]; then
  chown moon:moon "$MAIN/cache" /home/moon 2>/dev/null
  exec setpriv --reuid=moon --regid=moon --init-groups env HOME=/home/moon USER=moon LOGNAME=moon "$0" "$@"
fi

# the wrappers' shared cargo targets (/private/tmp/moonlight-rs-target) live inside the cache volume: the prebuilt cache
# hard-links binaries into them, which works only within one mount, and they then survive runs
mkdir -p "$MAIN/cache/moonlight-rs-target" && ln -sfn "$MAIN/cache/moonlight-rs-target" /private/tmp/moonlight-rs-target

# the tools/rs tree's git id stamps each install: a binary is rebuilt only when it is missing or the tree changed
TREE=$(git -C "$PWD" rev-parse HEAD:tools/rs 2>/dev/null)
install_bin() {  # stamp name, a binary it installs, cargo install arguments
  stamp=$1 bin=$2; shift 2
  [ -n "$TREE" ] || return 0
  [ "$(cat "$STAMPS/$stamp" 2>/dev/null)" = "$TREE" ] && command -v "$bin" >/dev/null 2>&1 && return 0
  echo "moonlight: installing $stamp" >&2
  mkdir -p "$STAMPS"
  (cd tools/rs && CARGO_BUILD_JOBS=2 cargo install --locked "$@") >&2 && echo "$TREE" > "$STAMPS/$stamp" \
    || echo "moonlight: $stamp did not install" >&2
}
if [ -f tools/rs/Cargo.toml ]; then
  install_bin mjob mwait --path mjob --bin mwait --bin mtargets
  install_bin mstatus mstatus --path mstatus
  install_bin msizes msizes --path msizes
  install_bin mcheck mcheck --path mcheck
  [ -f tools/rs/mbridge/Cargo.toml ] && install_bin mbridge mbridge --path mbridge
fi

# the Studio MCP on the host, reached through mbridge (user scope, in this home only)
if command -v mbridge >/dev/null 2>&1 && ! claude mcp get Roblox_Studio >/dev/null 2>&1; then
  claude mcp add --scope user Roblox_Studio -- mbridge connect "host.docker.internal:$MCP_PORT" >/dev/null 2>&1 \
    || echo "moonlight: could not register the Roblox_Studio MCP server" >&2
fi

if [ "${1:-}" = mbridge-exe ]; then
  [ -f tools/rs/mbridge/Cargo.toml ] || { echo "moonlight: tools/rs/mbridge not found in $PWD" >&2; exit 1; }
  WINTARGET=$MAIN/cache/moonlight-rs-target-windows
  mkdir -p "$WINTARGET" out
  (cd tools/rs && CARGO_TARGET_DIR=$WINTARGET cargo build --locked --release --target x86_64-pc-windows-gnu -p mbridge) \
    && cp "$WINTARGET/x86_64-pc-windows-gnu/release/mbridge.exe" out/mbridge.exe \
    && echo "moonlight: wrote $PWD/out/mbridge.exe"
  exit $?
fi

if [ -x "$BLENDER" ]; then
  export TABLEMESHES_BLENDER=$BLENDER
else
  echo "moonlight: Blender skipped (no official Linux arm64 build); the host's Blender does the mesh exports" >&2
fi
exec "$@"
