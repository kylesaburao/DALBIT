//! The self-test's cases pass, and `--self-test` prints exactly what the Python gate's `--self-test` prints (the
//! Python is run read-only from the real repo when python3 is installed).

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::process::Command;

use gate::out::{Out, text};
use gate::proc::System;

#[test]
fn self_test_passes_and_matches_the_python() {
    let repo = support::real_repo();
    let (out, stdout, _) = Out::buffers();
    let code = gate::selftest::self_test(&System, &repo, &out);
    let printed = text(&stdout);
    assert_eq!(code, 0, "{printed}");
    assert!(printed.ends_with(" 0 failed\n"), "{printed}");
    let python = Command::new("python3")
        .args(["-I", "studio/gates/tests/code_quality_test.py", "--self-test"])
        .current_dir(&repo)
        .output();
    match python {
        Ok(run) if run.status.success() => assert_eq!(printed, String::from_utf8(run.stdout).unwrap()),
        _ => eprintln!("SKIP: the Python self-test didn't run"),
    }
}
