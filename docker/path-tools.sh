# Shared by the image entrypoint and WSL setup. Both install from the current workspace.
# Hash the actual local package closure, including uncommitted sources. These PATH
# packages keep their production inputs in src, Cargo.toml and optional build.rs.
install_key() (
  cd "$1/tools/rs" || exit 1
  metadata=$(cargo metadata --locked --no-deps --format-version 1) || exit 1
  dirs=$(printf '%s\n' "$metadata" | jq -er --arg pkg "$2" '
    .packages as $all |
    def closure: ., (.dependencies[] | select(.path != null and .kind != "dev") |
      .path as $dir | ($all[] | select(.manifest_path == ($dir + "/Cargo.toml"))) | closure);
    [.packages[] | select(.name == $pkg) | closure | .manifest_path | sub("/Cargo.toml$"; "")] | unique[]') || exit 1
  inputs=$(rustc -vV && cargo -V && sha256sum Cargo.toml Cargo.lock &&
    printf '%s\n' "$dirs" | while IFS= read -r dir; do
      sha256sum "$dir/Cargo.toml" || exit 1
      if [ -f "$dir/build.rs" ]; then sha256sum "$dir/build.rs" || exit 1; fi
      files=$(find "$dir/src" -type f) || exit 1
      printf '%s\n' "$files" | LC_ALL=C sort | while IFS= read -r file; do sha256sum "$file" || exit 1; done || exit 1
    done) || exit 1
  printf '%s\n' "$inputs" | sha256sum | cut -d ' ' -f1
)

outputs_present() {
  command -v "$2" >/dev/null 2>&1 || return 1
  [ "$1" != mjob ] || command -v mtargets >/dev/null 2>&1
}

# Only the exact bridge command installed by the container belongs to setup.
# A local/project registration or a user customization stays untouched.
register_bridge() {
  case $1 in ""|*[!0-9]*) return 1 ;; esac
  [ "$1" -ge 1 ] && [ "$1" -le 65535 ] || return 1
  destination=host.docker.internal:$1
  previous=
  if claude mcp get Roblox_Studio >/dev/null 2>&1; then
    previous=$(jq -er '.mcpServers.Roblox_Studio |
      select(.command == "mbridge" and .args[0] == "connect" and (.args | length) == 2 and
        (.args[1] | test("^host[.]docker[.]internal:[0-9]+$")) and (.env // {}) == {} and
        (.type // "stdio") == "stdio" and ((keys - ["args","command","env","type"]) | length) == 0) |
      .args[1]' "${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json" 2>/dev/null) || {
        echo "moonlight: preserving custom or unrecognized Roblox_Studio configuration" >&2
        return 0
      }
    [ "$previous" != "$destination" ] || return 0
    claude mcp remove --scope user Roblox_Studio >/dev/null 2>&1 || return 1
  fi
  claude mcp add --scope user Roblox_Studio -- mbridge connect "$destination" >/dev/null 2>&1 && return 0
  if [ -n "$previous" ]; then
    claude mcp add --scope user Roblox_Studio -- mbridge connect "$previous" >/dev/null 2>&1 ||
      echo "moonlight: could not restore the previous Roblox_Studio registration" >&2
  fi
  return 1
}
