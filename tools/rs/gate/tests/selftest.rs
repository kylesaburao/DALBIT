//! The self-test's cases pass, and `--self-test` prints exactly `selftest.expected`: the Python gate's `--self-test`
//! output with the ratchet's cases against a base commit in place of its baseline-entry cases, with luau-lsp installed
//! (its live batch case prints a different line without it, so the comparison needs it).

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::process::Command;

use gate::out::{Out, text};
use gate::proc::System;

/// The `--self-test` stdout.
const EXPECTED: &str = include_str!("selftest.expected");
/// The checker the live batch case runs.
const ANALYZE_TOOL: &str = "luau-lsp";
/// Its version flag, a cheap run that tells whether it is installed.
const VERSION_FLAG: &str = "--version";

#[test]
fn self_test_passes_and_prints_the_expected_lines() {
    let repo = support::real_repo();
    let (out, stdout, _) = Out::buffers();
    let code = gate::selftest::self_test(&System, &repo, &out);
    let printed = text(&stdout);
    assert_eq!(code, 0, "{printed}");
    assert!(printed.ends_with(" 0 failed\n"), "{printed}");
    match Command::new(ANALYZE_TOOL).arg(VERSION_FLAG).output() {
        Ok(run) if run.status.success() => assert_eq!(printed, EXPECTED),
        _ => eprintln!("SKIP: {ANALYZE_TOOL} isn't installed, so the live batch case differs"),
    }
}
