#!/bin/sh
# Native setup for the desktop's WSL2 Ubuntu (brief 84 item 10, docs/ops/container.md): installs the container's pinned
# tools straight into the user's home, so a Claude session in WSL runs the hooks, suites, gate and `places.sh serve`
# natively. It reads docker/pins.env, the same list docker/Dockerfile reads, so the two can't drift. It is a shell script,
# not a Rust crate, because it bootstraps Rust itself (and the PATH tools it ends with are built by that Rust).
#
#   sh docker/wsl-setup.sh [--no-check] [--help]
#
# Never sudo: a Claude session can't answer a sudo prompt. Everything lands under $HOME (~/.local/bin, ~/.cargo,
# ~/.local/opt, ~/.local/share/moonlight). Claude Code is not installed (the user already runs it).
#
# Order of work:
#   1. Prerequisites that only apt can give (a C toolchain, cmake, pkg-config, zsh, git, curl, xz, python3 with venv,
#      /private/tmp as a world-writable folder, and on amd64 Blender's runtime libraries). If any is missing the script
#      prints one `NEED: run in your own WSL window: ...` line naming only what is missing, and exits 2; the user runs it
#      in their own window and reruns.
#   2. Each tool, idempotently: rust (rustup and the pinned toolchain), luau and luau-analyze (built from the pinned
#      tag), luau-lsp, rojo, stylua, gh, jq, ffmpeg and ffprobe, selene (built from its pinned commit), Blender (amd64;
#      arm64 prints SKIP), the pinned Python packages in a venv, and the PATH tools of tools/rs (mjob with mwait and
#      mtargets, mstatus, msizes, mcheck), stamped by their build inputs so a rerun skips them. A tool already on
#      PATH at the pinned version (wherever it lives) prints `PASS <tool> <version> (already)` and is left alone;
#      otherwise it is downloaded, sha checked, installed and verified and prints `PASS <tool> <version>`. Any failure
#      prints `FAIL <tool>: <why>` and exits 1.
#   3. One marked block (`# >>> moonlight >>>` to `# <<< moonlight <<<`) at the top of ~/.profile and ~/.bashrc, above
#      ~/.bashrc's interactive-only guard, moved there and refreshed on a rerun: PATH, MOONLIGHT_ROOT (the parent of
#      this checkout) and TABLEMESHES_BLENDER (amd64). Prints `PASS profile`.
#   4. The check, run from this checkout: the no_absolute_paths suite and the code-quality gate (`PASS suite
#      no_absolute_paths`, `PASS code_quality`), then the last line `wsl-setup: ALL PASS`. `--no-check` skips it.
# Downloads and builds go to a temp folder under ${TMPDIR:-/tmp}, removed at the end.
set -u

HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(dirname "$HERE")
. "$HERE/pins.env"

CHECK=1
for arg in "$@"; do
  case $arg in
    --no-check) CHECK=0 ;;
    --help | -h)
      sed -n '2,/^# Downloads and builds/p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "wsl-setup: unknown option $arg (see --help)" >&2
      exit 1
      ;;
  esac
done

LOCAL=$HOME/.local
BIN=$LOCAL/bin
CARGO_BIN=${CARGO_HOME:-$HOME/.cargo}/bin
STATE=$LOCAL/share/moonlight
VENV=$STATE/venv
STAMPS=$HOME/.cache/moonlight-installed
MOONLIGHT_ROOT=$(dirname "$REPO")
SELENE_GIT=https://github.com/Kampfkarren/selene
PRIVATE_TMP=/private/tmp
BLENDER_DIR=$LOCAL/opt/blender-$BLENDER_VERSION
BLENDER_BIN=
PROFILE_BEGIN='# >>> moonlight >>>'
PROFILE_END='# <<< moonlight <<<'

case $(uname -m) in
  x86_64 | amd64)
    ARCH=amd64 RT=x86_64-unknown-linux-gnu RUSTUP_SHA=$RUSTUP_SHA256_AMD64
    LSP_ARCH=x86_64 LSP_SHA=$LUAU_LSP_SHA256_AMD64 ROJO_ARCH=x86_64 ROJO_SHA=$ROJO_SHA256_AMD64
    STYLUA_ARCH=x86_64 STYLUA_SHA=$STYLUA_SHA256_AMD64 GH_ARCH=amd64 GH_SHA=$GH_SHA256_AMD64
    JQ_SHA=$JQ_SHA256_AMD64
    ;;
  aarch64 | arm64)
    ARCH=arm64 RT=aarch64-unknown-linux-gnu RUSTUP_SHA=$RUSTUP_SHA256_ARM64
    LSP_ARCH=arm64 LSP_SHA=$LUAU_LSP_SHA256_ARM64 ROJO_ARCH=aarch64 ROJO_SHA=$ROJO_SHA256_ARM64
    STYLUA_ARCH=aarch64 STYLUA_SHA=$STYLUA_SHA256_ARM64 GH_ARCH=arm64 GH_SHA=$GH_SHA256_ARM64
    JQ_SHA=$JQ_SHA256_ARM64
    ;;
  *)
    echo "FAIL platform: $(uname -m) is neither amd64 nor arm64"
    exit 1
    ;;
esac

PATH=$BIN:$CARGO_BIN:$PATH
export PATH

say() { printf '%s\n' "$*"; }
die() { # tool, reason
  say "FAIL $1: $2"
  exit 1
}
have() { command -v "$1" >/dev/null 2>&1; }
reports() { # command, version, [flag]: true when `command <flag>` (default --version) prints the version
  out=$("$1" "${3:---version}" 2>&1) || return 1
  case $out in *"$2"*) return 0 ;; esac
  return 1
}
fetch() { # url, file, expected sum, algorithm (sha256 or sha512): download and check
  curl -fsSL --retry 3 -o "$2" "$1" || return 1
  got=$("$4"sum "$2" | cut -d' ' -f1)
  [ "$got" = "$3" ] || {
    echo "$4 of $1 is $got, expected $3" >&2
    return 1
  }
}
run_logged() { # tool, command...: output kept in the temp folder, its tail printed on failure
  tool=$1
  shift
  "$@" >"$WORK/$tool.log" 2>&1 || {
    say "FAIL $tool: $* failed; the log's tail:"
    tail -n 25 "$WORK/$tool.log"
    exit 1
  }
}

# --- 1. prerequisites -----------------------------------------------------------------------------------------------
MISSING_PKGS=
need_pkg() { case " $MISSING_PKGS " in *" $1 "*) ;; *) MISSING_PKGS="$MISSING_PKGS $1" ;; esac }
need_cmd() { have "$1" || need_pkg "$2"; } # command, the Ubuntu package that gives it
need_cmd cc build-essential
need_cmd c++ build-essential
need_cmd make build-essential
need_cmd cmake cmake
need_cmd pkg-config pkg-config
need_cmd zsh zsh
need_cmd git git
need_cmd curl curl
need_cmd xz xz-utils
if have python3; then
  python3 -c 'import venv, ensurepip' >/dev/null 2>&1 || need_pkg python3-venv
else
  need_pkg python3
  need_pkg python3-venv
fi
if [ "$ARCH" = amd64 ]; then # Blender's runtime libraries: the Dockerfile's amd64 apt list
  LDCONFIG=$(command -v ldconfig || echo /sbin/ldconfig)
  LIBS=$("$LDCONFIG" -p 2>/dev/null)
  for pair in libgl1:libGL.so.1 libegl1:libEGL.so.1 libxi6:libXi.so.6 libxrender1:libXrender.so.1 \
    libxkbcommon0:libxkbcommon.so.0 libxxf86vm1:libXxf86vm.so.1 libxfixes3:libXfixes.so.3 libsm6:libSM.so.6 \
    libx11-6:libX11.so.6 libxext6:libXext.so.6; do
    case $LIBS in *"${pair#*:} "*) ;; *) need_pkg "${pair%%:*}" ;; esac
  done
fi
NEED_CMDS=
[ -z "$MISSING_PKGS" ] || NEED_CMDS="sudo apt-get install -y$MISSING_PKGS"
if ! { [ -d "$PRIVATE_TMP" ] && [ -n "$(find "$PRIVATE_TMP" -maxdepth 0 -perm -0002)" ]; }; then
  NEED_CMDS="${NEED_CMDS:+$NEED_CMDS && }sudo mkdir -p $PRIVATE_TMP && sudo chmod 1777 $PRIVATE_TMP"
fi
if [ -n "$NEED_CMDS" ]; then
  say "NEED: run in your own WSL window: $NEED_CMDS"
  exit 2
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/moonlight-wsl.XXXXXX") || die setup "no temp folder under ${TMPDIR:-/tmp}"
trap 'rm -rf "$WORK"' EXIT
trap 'exit 130' INT TERM
mkdir -p "$BIN" "$STATE" "$STAMPS"

# --- 2. the tools ---------------------------------------------------------------------------------------------------
install_rust() {
  if have rustc && have cargo && reports rustc "rustc $RUST_TOOLCHAIN "; then
    say "PASS rust $RUST_TOOLCHAIN (already)"
    return
  fi
  if have rustup; then
    run_logged rust rustup toolchain install "$RUST_TOOLCHAIN" --profile minimal -c rustfmt -c clippy
    run_logged rust rustup default "$RUST_TOOLCHAIN"
  else
    fetch "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/$RT/rustup-init" "$WORK/rustup-init" \
      "$RUSTUP_SHA" sha256 || die rust "rustup-init download or sha check failed"
    chmod +x "$WORK/rustup-init"
    run_logged rust "$WORK/rustup-init" -y --no-modify-path --profile minimal --default-toolchain "$RUST_TOOLCHAIN" \
      -c rustfmt -c clippy
  fi
  reports rustc "rustc $RUST_TOOLCHAIN " || die rust "rustc does not report $RUST_TOOLCHAIN after the install"
  say "PASS rust $RUST_TOOLCHAIN"
}

install_luau() { # luau has no version flag: a stamp records the tag that was built
  if have luau && have luau-analyze && [ "$(cat "$STATE/luau" 2>/dev/null)" = "$LUAU_VERSION" ]; then
    say "PASS luau $LUAU_VERSION (already)"
    return
  fi
  say "INFO building luau $LUAU_VERSION from source (several minutes)"
  fetch "https://github.com/luau-lang/luau/archive/refs/tags/${LUAU_VERSION}.tar.gz" "$WORK/luau.tgz" \
    "$LUAU_SHA256" sha256 || die luau "download or sha check failed"
  mkdir "$WORK/luau-src" && tar xzf "$WORK/luau.tgz" -C "$WORK/luau-src" --strip-components=1 || die luau "extract failed"
  run_logged luau cmake -S "$WORK/luau-src" -B "$WORK/luau-build" -DCMAKE_BUILD_TYPE=Release -DLUAU_BUILD_TESTS=OFF \
    -DLUAU_BUILD_WEB=OFF
  run_logged luau cmake --build "$WORK/luau-build" --target Luau.Repl.CLI Luau.Analyze.CLI -j "$(nproc)"
  install -m 755 "$WORK/luau-build/luau" "$WORK/luau-build/luau-analyze" "$BIN/" || die luau "install failed"
  echo 'print("ok")' >"$WORK/probe.luau"
  [ "$("$BIN/luau" "$WORK/probe.luau" 2>&1)" = ok ] || die luau "the built luau does not run a script"
  "$BIN/luau-analyze" "$WORK/probe.luau" >/dev/null 2>&1 || die luau "the built luau-analyze does not analyze a script"
  echo "$LUAU_VERSION" >"$STATE/luau"
  say "PASS luau $LUAU_VERSION"
}

install_zip() { # tool, version, url, sha256, the binary's path inside the zip
  if reports "$1" "$2"; then
    say "PASS $1 $2 (already)"
    return
  fi
  fetch "$3" "$WORK/$1.zip" "$4" sha256 || die "$1" "download or sha check failed ($3)"
  python3 -I -m zipfile -e "$WORK/$1.zip" "$WORK/$1-x" || die "$1" "extract failed"
  install -m 755 "$WORK/$1-x/$5" "$BIN/$1" || die "$1" "install failed"
  reports "$BIN/$1" "$2" || die "$1" "the installed binary does not report $2"
  say "PASS $1 $2"
}

install_gh() {
  if reports gh "gh version $GH_VERSION"; then
    say "PASS gh $GH_VERSION (already)"
    return
  fi
  dir=gh_${GH_VERSION}_linux_$GH_ARCH
  fetch "https://github.com/cli/cli/releases/download/v${GH_VERSION}/$dir.tar.gz" "$WORK/gh.tgz" "$GH_SHA" sha256 \
    || die gh "download or sha check failed"
  mkdir "$WORK/gh-x" && tar xzf "$WORK/gh.tgz" -C "$WORK/gh-x" || die gh "extract failed"
  install -m 755 "$WORK/gh-x/$dir/bin/gh" "$BIN/gh" || die gh "install failed"
  reports "$BIN/gh" "gh version $GH_VERSION" || die gh "the installed binary does not report $GH_VERSION"
  say "PASS gh $GH_VERSION"
}

install_jq() {
  if reports jq "jq-$JQ_VERSION"; then
    say "PASS jq $JQ_VERSION (already)"
    return
  fi
  fetch "https://github.com/jqlang/jq/releases/download/jq-${JQ_VERSION}/jq-linux-$ARCH" "$WORK/jq" "$JQ_SHA" sha256 \
    || die jq "download or sha check failed"
  install -m 755 "$WORK/jq" "$BIN/jq" || die jq "install failed"
  reports "$BIN/jq" "jq-$JQ_VERSION" || die jq "the installed binary does not report $JQ_VERSION"
  say "PASS jq $JQ_VERSION"
}

install_ffmpeg() { # ffmpeg and ffprobe from BtbN's static build; they take -version, not --version
  if reports ffmpeg "$FFMPEG_VERSION" -version && reports ffprobe "$FFMPEG_VERSION" -version; then
    say "PASS ffmpeg $FFMPEG_VERSION (already)"
    return
  fi
  if [ "$ARCH" = amd64 ]; then archive=$FFMPEG_ARCHIVE_AMD64 sum=$FFMPEG_SHA256_AMD64; else archive=$FFMPEG_ARCHIVE_ARM64 sum=$FFMPEG_SHA256_ARM64; fi
  fetch "https://github.com/BtbN/FFmpeg-Builds/releases/download/${FFMPEG_RELEASE}/$archive" "$WORK/ffmpeg.tar.xz" \
    "$sum" sha256 || die ffmpeg "download or sha check failed"
  mkdir "$WORK/ffmpeg-x" && tar xJf "$WORK/ffmpeg.tar.xz" -C "$WORK/ffmpeg-x" --strip-components=1 || die ffmpeg "extract failed"
  install -m 755 "$WORK/ffmpeg-x/bin/ffmpeg" "$WORK/ffmpeg-x/bin/ffprobe" "$BIN/" || die ffmpeg "install failed"
  reports "$BIN/ffmpeg" "$FFMPEG_VERSION" -version && reports "$BIN/ffprobe" "$FFMPEG_VERSION" -version \
    || die ffmpeg "the installed binaries do not report $FFMPEG_VERSION"
  say "PASS ffmpeg $FFMPEG_VERSION"
}

install_selene() {
  if reports selene "selene $SELENE_VERSION"; then
    say "PASS selene $SELENE_VERSION (already)"
    return
  fi
  say "INFO building selene $SELENE_VERSION from source (several minutes)"
  run_logged selene cargo install --locked --root "$LOCAL" --git "$SELENE_GIT" --rev "$SELENE_REV" selene
  reports "$BIN/selene" "selene $SELENE_VERSION" || die selene "the built binary does not report $SELENE_VERSION"
  say "PASS selene $SELENE_VERSION"
}

install_blender() {
  if [ "$ARCH" != amd64 ]; then
    say "SKIP blender: no official Linux arm64 build; the host's Blender does the mesh exports"
    return
  fi
  if reports "$BLENDER_DIR/blender" "Blender $BLENDER_VERSION"; then
    BLENDER_BIN=$BLENDER_DIR/blender
    say "PASS blender $BLENDER_VERSION (already)"
    return
  fi
  if have blender && reports blender "Blender $BLENDER_VERSION"; then
    BLENDER_BIN=$(command -v blender)
    say "PASS blender $BLENDER_VERSION (already)"
    return
  fi
  say "INFO downloading Blender $BLENDER_VERSION (a few hundred MB)"
  fetch "https://download.blender.org/release/Blender${BLENDER_VERSION%.*}/blender-${BLENDER_VERSION}-linux-x64.tar.xz" \
    "$WORK/blender.tar.xz" "$BLENDER_SHA256" sha256 || die blender "download or sha check failed"
  rm -rf "$BLENDER_DIR.part"
  mkdir -p "$BLENDER_DIR.part" && tar xJf "$WORK/blender.tar.xz" -C "$BLENDER_DIR.part" --strip-components=1 \
    || die blender "extract failed"
  rm -rf "$BLENDER_DIR"
  mv "$BLENDER_DIR.part" "$BLENDER_DIR" || die blender "install failed"
  reports "$BLENDER_DIR/blender" "Blender $BLENDER_VERSION" \
    || die blender "the installed Blender does not report $BLENDER_VERSION (a missing runtime library?)"
  BLENDER_BIN=$BLENDER_DIR/blender
  say "PASS blender $BLENDER_VERSION"
}

install_venv() {
  want="$NUMPY_VERSION $MATPLOTLIB_VERSION $PILLOW_VERSION"
  probe='from importlib.metadata import version as v; print(v("numpy"), v("matplotlib"), v("pillow"))'
  if [ -x "$VENV/bin/python" ] && [ "$("$VENV/bin/python" -I -c "$probe" 2>/dev/null)" = "$want" ]; then
    say "PASS python-venv numpy $NUMPY_VERSION matplotlib $MATPLOTLIB_VERSION Pillow $PILLOW_VERSION (already)"
    return
  fi
  python3 -m venv "$VENV" || die python-venv "python3 -m venv failed"
  run_logged python-venv "$VENV/bin/pip" install --no-cache-dir "numpy==$NUMPY_VERSION" \
    "matplotlib==$MATPLOTLIB_VERSION" "Pillow==$PILLOW_VERSION"
  [ "$("$VENV/bin/python" -I -c "$probe" 2>/dev/null)" = "$want" ] || die python-venv "the installed versions are not $want"
  say "PASS python-venv numpy $NUMPY_VERSION matplotlib $MATPLOTLIB_VERSION Pillow $PILLOW_VERSION"
}

. "$HERE/path-tools.sh" || exit 1
install_bin() { # stamp name, a binary it installs, cargo install arguments (the entrypoint's way: one stamp per install)
  stamp=$1 bin=$2
  shift 2
  TREE=$(install_key "$REPO" "$stamp") || die "$stamp" "cannot fingerprint install inputs"
  short=$(printf '%.12s' "$TREE")
  if [ "$(cat "$STAMPS/$stamp" 2>/dev/null)" = "$TREE" ] && outputs_present "$stamp" "$bin"; then
    say "PASS $stamp tools/rs@$short (already)"
    return
  fi
  say "INFO installing $stamp from tools/rs (a cold build takes minutes)"
  (cd "$REPO/tools/rs" && run_logged "$stamp" cargo install --locked "$@") || exit 1
  outputs_present "$stamp" "$bin" || die "$stamp" "missing PATH binary after installation"
  echo "$TREE" >"$STAMPS/$stamp"
  say "PASS $stamp tools/rs@$short"
}
install_path_tools() {
  install_bin mjob mwait --path mjob --bin mwait --bin mtargets
  install_bin mstatus mstatus --path mstatus
  install_bin msizes msizes --path msizes
  install_bin mcheck mcheck --path mcheck
}

install_rust
install_luau
install_zip luau-lsp "$LUAU_LSP_VERSION" \
  "https://github.com/JohnnyMorganz/luau-lsp/releases/download/${LUAU_LSP_VERSION}/luau-lsp-linux-$LSP_ARCH.zip" \
  "$LSP_SHA" luau-lsp
install_zip rojo "$ROJO_VERSION" \
  "https://github.com/rojo-rbx/rojo/releases/download/v${ROJO_VERSION}/rojo-${ROJO_VERSION}-linux-$ROJO_ARCH.zip" \
  "$ROJO_SHA" rojo
install_zip stylua "$STYLUA_VERSION" \
  "https://github.com/JohnnyMorganz/StyLua/releases/download/v${STYLUA_VERSION}/stylua-linux-$STYLUA_ARCH.zip" \
  "$STYLUA_SHA" stylua
install_gh
install_jq
install_ffmpeg
install_selene
install_blender
install_venv
install_path_tools

# --- 3. the profile block ---------------------------------------------------------------------------------------------
# BEGIN profile functions
# Locate one block and its single optional blank separator. Copy the surrounding
# lines directly so even a missing final newline survives the refresh.
profile_ranges() {
  LC_ALL=C awk -v begin="$PROFILE_BEGIN" -v end="$PROFILE_END" '
    function reject(reason) { print reason; bad = 1; exit 1 }
    { sub(/\r$/, "") }
    $0 == begin {
      if (last) reject("repeated block")
      if (first) reject("nested opening marker")
      first = NR
    }
    $0 == end {
      if (!first || last) reject("unexpected closing marker")
      last = NR
    }
    last && NR == last + 1 && !separator && $0 == "" { separator = 1 }
    END {
      if (bad) exit 1
      if (first && !last) reject("unterminated block")
      print first ? first - 1 : 0, last + separator, NR
    }' "$1"
}

render_profile() { # source, prefix line count, last managed line, total lines
  cat "$WORK/profile.block" || return 1
  if [ "$2" -gt 0 ] || [ "$3" -lt "$4" ]; then
    printf '\n' || return 1
    if [ "$2" -gt 0 ]; then head -n "$2" "$1" || return 1; fi
    if [ "$3" -lt "$4" ]; then tail -n "+$(($3 + 1))" "$1" || return 1; fi
  fi
}

prepare_profile() { # source, same-directory temporary
  if [ -L "$1" ] || { [ -e "$1" ] && [ ! -f "$1" ]; }; then
    profile_error "unsafe file type"
  fi
  ranges="0 0 0"
  if [ -f "$1" ]; then
    ranges=$(profile_ranges "$1") || profile_error "${ranges:-cannot read markers}"
  fi
  # The scanner returns exactly three whitespace-separated line numbers.
  render_profile "$1" $ranges >"$2" || profile_error "cannot write temporary"
  if [ -f "$1" ]; then
    mode=$(stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1") || profile_error "cannot read mode"
    chmod "$mode" "$2" || profile_error "cannot preserve mode"
  fi
}

profile_error() {
  printf 'FAIL profile: %s: %s; replaced: %s\n' "$target" "$1" "$replaced" >&2
  exit 1
}

write_profiles() ( # isolate cleanup from the installer's WORK trap
  first_tmp= second_tmp= replaced=none target=$1
  trap 'if [ -n "$first_tmp" ]; then rm -f "$first_tmp"; fi
        if [ -n "$second_tmp" ]; then rm -f "$second_tmp"; fi' EXIT
  trap 'profile_error interrupted' HUP INT TERM
  first_tmp=$(mktemp "$1.XXXXXX") || profile_error "cannot create temporary"
  prepare_profile "$1" "$first_tmp"
  target=$2
  second_tmp=$(mktemp "$2.XXXXXX") || profile_error "cannot create temporary"
  prepare_profile "$2" "$second_tmp"

  # Each rename is atomic. A failure on the second leaves the first installed.
  target=$1
  mv -f "$first_tmp" "$1" || profile_error "cannot replace"
  first_tmp= replaced=$1 target=$2
  mv -f "$second_tmp" "$2" || profile_error "cannot replace"
  second_tmp=
)
# END profile functions

blender_export=
if [ -n "$BLENDER_BIN" ]; then
  case $BLENDER_BIN in "$HOME"/*) b="\$HOME${BLENDER_BIN#"$HOME"}" ;; *) b=$BLENDER_BIN ;; esac
  blender_export="export TABLEMESHES_BLENDER=\"$b\"
"
fi
printf '%s\n' "$PROFILE_BEGIN" \
  "# written by docker/wsl-setup.sh; rerun it to refresh" \
  "export MOONLIGHT_ROOT='$MOONLIGHT_ROOT'" \
  'for d in "$HOME/.local/share/moonlight/venv/bin" "$HOME/.cargo/bin" "$HOME/.local/bin"; do' \
  '  case ":$PATH:" in *":$d:"*) ;; *) PATH="$d:$PATH" ;; esac' \
  'done' 'export PATH' "$blender_export$PROFILE_END" >"$WORK/profile.block" || die profile "cannot prepare block; replaced: none"
write_profiles "$HOME/.profile" "$HOME/.bashrc" || exit 1
say "PASS profile"

# --- 4. the check -----------------------------------------------------------------------------------------------------
if [ "$CHECK" = 1 ]; then
  PATH=$VENV/bin:$PATH
  MOONLIGHT_ROOT=$MOONLIGHT_ROOT
  export PATH MOONLIGHT_ROOT
  [ -z "$BLENDER_BIN" ] || export TABLEMESHES_BLENDER=$BLENDER_BIN
  cd "$REPO" || die check "cannot enter $REPO"
  tools/rs/bin/run_suites --only no_absolute_paths >"$WORK/suite.log" 2>&1
  grep -qF 'DONE 1 passed, 0 failed' "$WORK/suite.log" || {
    say "FAIL suite no_absolute_paths: no 'DONE 1 passed, 0 failed' line; the log's tail:"
    tail -n 25 "$WORK/suite.log"
    exit 1
  }
  say "PASS suite no_absolute_paths"
  tools/rs/bin/code_quality >"$WORK/gate.log" 2>&1
  [ "$(tail -n 1 "$WORK/gate.log")" = "ALL PASS" ] || {
    say "FAIL code_quality: the last line is not 'ALL PASS'; the log's tail:"
    tail -n 25 "$WORK/gate.log"
    exit 1
  }
  say "PASS code_quality"
fi
say "wsl-setup: ALL PASS"
