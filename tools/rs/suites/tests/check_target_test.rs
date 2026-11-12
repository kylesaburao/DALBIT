//! `check.sh` refuses `CARGO_TARGET_DIR` at the machine's shared build folder itself, the `SHARED_TARGET` that the
//! run_suites wrapper names: a copy of `check.sh` and of that wrapper, in a folder with no Cargo workspace, run with
//! `CARGO_TARGET_DIR` at that folder as written, with one or two trailing `/` and in its `TMP_LINK` form, exits with
//! check.sh's `REFUSED_EXIT` and prints one line, `check.sh: FAIL at target: ...`, naming the rule and the allowed
//! route; at a folder of the test's own it goes on past its target check. It catches a check whose cargo runs build in
//! the target every checkout would share, where cargo runs another checkout's build. With no holder (`bin/mhold`) and
//! no workspace in the copy's folder, a check.sh that goes on stops at its hold step, or at its select step when it
//! runs under a check's hold already, before any build.
//! Run: cargo test -p suites --test check_target_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

/// The workspace's check script, and the wrapper it reads the shared folder from, relative to the workspace.
const CHECK: &str = "check.sh";
const WRAPPER: &str = "bin/run_suites";
/// The wrapper's line naming the shared folder, and check.sh's lines naming `/tmp`'s link and folder and its refusal's
/// exit code.
const SHARED_KEY: &str = "SHARED_TARGET=";
const TMP_LINK_KEY: &str = "TMP_LINK=";
const TMP_REAL_KEY: &str = "TMP_REAL=";
const REFUSED_EXIT_KEY: &str = "REFUSED_EXIT=";
/// The refusal's line: its start, the rule it names and its allowed route.
const REFUSAL_START: &str = "check.sh: FAIL at target: CARGO_TARGET_DIR is the shared folder";
const REFUSAL_RULE: &str = "docs/BUILDER.md";
const REFUSAL_ROUTE: &str = "leave CARGO_TARGET_DIR unset for the in-tree target";
const REFUSAL_OWN: &str = "or use a folder of your own";
/// check.sh's line for a stop at its target check.
const TARGET_STOP: &str = "check.sh: FAIL at target";
/// A folder of the test's own, in the copy's folder.
const OWN_TARGET: &str = "own-target";

/// The real workspace, `tools/rs`: the parent of this crate's folder.
fn workspace() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).parent().unwrap().to_path_buf()
}

/// The value after `key` on the first line of `text` that starts with it, up to whitespace or a comment.
fn value(text: &str, key: &str) -> String {
    text.lines()
        .find_map(|line| {
            let rest = line.trim_start().strip_prefix(key)?;
            rest.split(|c: char| c.is_whitespace() || c == '#')
                .next()
                .map(str::to_owned)
        })
        .unwrap_or_else(|| panic!("no {key} line"))
}

/// Runs check.sh's copy in `root` with `target` as `CARGO_TARGET_DIR`.
fn run(root: &Path, target: &str) -> Output {
    Command::new("zsh")
        .arg(root.join(CHECK))
        .current_dir(root)
        .env("CARGO_TARGET_DIR", target)
        .output()
        .unwrap()
}

#[test]
fn the_shared_folder_itself_is_refused() {
    let root = std::env::temp_dir().join(format!("check-target-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    for file in [CHECK, WRAPPER] {
        let copy = root.join(file);
        fs::create_dir_all(copy.parent().unwrap()).unwrap();
        fs::copy(workspace().join(file), &copy).unwrap();
    }
    let check = fs::read_to_string(workspace().join(CHECK)).unwrap();
    let shared = value(&fs::read_to_string(workspace().join(WRAPPER)).unwrap(), SHARED_KEY);
    let (tmp_link, tmp_real) = (value(&check, TMP_LINK_KEY), value(&check, TMP_REAL_KEY));
    let refused_exit: i32 = value(&check, REFUSED_EXIT_KEY).parse().unwrap();
    let linked = shared.replacen(&tmp_real, &tmp_link, 1);
    assert_ne!(
        linked, shared,
        "{WRAPPER}'s SHARED_TARGET {shared} is not under {tmp_real}"
    );
    let forms = [
        shared.clone(),
        format!("{shared}/"),
        format!("{shared}//"),
        linked.clone(),
        format!("{linked}/"),
    ];
    for form in &forms {
        let out = run(&root, form);
        let stdout = String::from_utf8_lossy(&out.stdout);
        assert_eq!(
            out.status.code(),
            Some(refused_exit),
            "{CHECK} with CARGO_TARGET_DIR={form} wasn't refused: {stdout}{}",
            String::from_utf8_lossy(&out.stderr)
        );
        let lines: Vec<&str> = stdout.lines().collect();
        assert_eq!(lines.len(), 1, "{CHECK}'s refusal for {form} isn't one line: {stdout}");
        let line = lines[0];
        assert!(line.starts_with(REFUSAL_START), "{CHECK}: {line}");
        for part in [REFUSAL_RULE, REFUSAL_ROUTE, REFUSAL_OWN] {
            assert!(line.contains(part), "{CHECK}'s refusal doesn't say {part:?}: {line}");
        }
    }
    let own = root.join(OWN_TARGET);
    let out = run(&root, &own.to_string_lossy());
    let stdout = String::from_utf8_lossy(&out.stdout);
    assert!(
        !stdout.contains(TARGET_STOP),
        "{CHECK} refused a folder of its caller's own, {}: {stdout}",
        own.display()
    );
    let _ = fs::remove_dir_all(&root);
}
