//! Offline container and WSL setup contracts. Run with cargo test -p mbridge --test setup.
#![allow(clippy::unwrap_used)]

use std::path::Path;
use std::process::Command;

fn fixture(name: &str, script: &str) {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    let helper = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../../docker/path-tools.sh");
    let out = Command::new("sh")
        .current_dir(&dir)
        .env("HOME", &dir)
        .env_remove("CLAUDE_CONFIG_DIR")
        .env("CARGO_NET_OFFLINE", "true")
        .args(["-eu", "-c", script, "fixture"])
        .arg(helper)
        .output()
        .unwrap();
    assert!(out.status.success(), "{out:?}");
}

#[test]
fn port_changes_preserve_custom_commands() {
    fixture(
        "bridge",
        r#"
. "$1"
claude() {
  case $2 in
    get) test -f .claude.json ;;
    remove) mv .claude.json previous ;;
    add) printf '{"mcpServers":{"Roblox_Studio":{"command":"mbridge","args":["connect","%s"]}}}\n' "$9" > .claude.json ;;
  esac
}
register_bridge 1001
register_bridge 1002
grep -q 'internal:1002' .claude.json
echo '{"mcpServers":{"Roblox_Studio":{"command":"custom"}}}' > .claude.json
register_bridge 1003
grep -q custom .claude.json
"#,
    );
}

#[test]
fn fingerprint_tracks_local_dependencies_and_ignores_test_fixtures() {
    fixture(
        "install",
        r#"
. "$1"
mkdir -p tools/rs/example/src tools/rs/common/src tools/rs/common/tests
cd tools/rs
printf '[workspace]\nmembers=["example","common"]\nresolver="2"\n' > Cargo.toml
for crate in example common; do
  printf '[package]\nname="%s"\nversion="0.1.0"\n' "$crate" > "$crate/Cargo.toml"
  touch "$crate/src/lib.rs"
done
printf '[dependencies]\ncommon={path="../common"}\n' >> example/Cargo.toml
cargo generate-lockfile
cd ../..
key=$(install_key "$PWD" example)
test -n "$key"
echo fixture > tools/rs/common/tests/data
test "$key" = "$(install_key "$PWD" example)"
echo '// edit' > tools/rs/common/src/lib.rs
test "$key" != "$(install_key "$PWD" example)"
PATH=$PWD
mwait() { :; }
if outputs_present mjob mwait; then exit 1; fi
mtargets() { :; }
outputs_present mjob mwait
"#,
    );
}
