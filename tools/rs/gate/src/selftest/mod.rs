//! `--self-test`, ported from code_quality_test.py's `self_test` with its fixtures and line formats, so it prints
//! the Python's lines: the counters, the ratchet, the strict check, attribution, the lock's inheritance, mirror
//! targets, and the batch with its fallbacks and one live luau-lsp batch. `cargo test` runs the same cases.

pub mod batch;
pub mod cases;
mod fake;

use std::path::Path;

use crate::analyze::analyze_target;
use crate::analyze::attrib::{Target, analyze_count};
use crate::counts::{count_any_casts, count_literals, is_strict};
use crate::out::Out;
use crate::proc::Runner;
use crate::py::repr::Py;
use crate::record::Analyzed;
use cases::{
    SELF_TEST_ANALYZE, SELF_TEST_ANALYZE_ABS, SELF_TEST_ANALYZE_PATH, SELF_TEST_ANY, SELF_TEST_COUNTS,
    SELF_TEST_LOCK_HELD, SELF_TEST_STRICT, SELF_TEST_TARGET,
};

/// `PASS` or `FAIL`.
pub fn verdict(ok: bool) -> &'static str {
    if ok { "PASS" } else { "FAIL" }
}

/// A list of strings as Python's `repr` shows it.
pub fn repr_lines(lines: &[&str]) -> String {
    Py::List(lines.iter().map(|l| Py::str(l)).collect()).repr()
}

/// An analyze record as Python's `str` shows it.
pub fn show(record: &Analyzed) -> String {
    record.to_value().py_str()
}

/// Prints every case's line as it runs (the batch section's NOTE lines among them, as in the Python); the cases
/// and the failures.
pub fn run_cases(runner: &dyn Runner, repo: &Path, out: &Out) -> (usize, usize) {
    let mut failed = 0;
    let mut total = 0;
    let mut check = |ok: bool, line: String| {
        total += 1;
        failed += usize::from(!ok);
        out.line(&line);
    };
    for (src, want) in SELF_TEST_COUNTS {
        let got = count_literals(src);
        let tail = if got == want {
            String::new()
        } else {
            format!(" (counted {got})")
        };
        check(
            got == want,
            format!("{} count {want} {}{tail}", verdict(got == want), Py::str(src).repr()),
        );
    }
    for (src, want) in SELF_TEST_ANY {
        let got = count_any_casts(src);
        let tail = if got == want {
            String::new()
        } else {
            format!(" (counted {got})")
        };
        check(
            got == want,
            format!(
                "{} any_casts {want} {}{tail}",
                verdict(got == want),
                Py::str(src).repr()
            ),
        );
    }
    for (name, ok) in cases::ratchet_cases() {
        check(ok, format!("{} ratchet {name}", verdict(ok)));
    }
    for (raw, want) in SELF_TEST_STRICT {
        let ok = is_strict(raw) == want;
        let shown = Py::Bool(want).to_str();
        check(
            ok,
            format!("{} strict {shown} {}", verdict(ok), Py::Bytes(raw.to_vec()).repr()),
        );
    }
    let target = Target {
        path: SELF_TEST_ANALYZE_PATH.to_owned(),
        absolute: SELF_TEST_ANALYZE_ABS.to_owned(),
    };
    for (analyzed, want) in SELF_TEST_ANALYZE {
        let got = analyze_count(analyzed, &target);
        let ok = got == want;
        let tail = if ok {
            String::new()
        } else {
            format!(" (counted {})", show(&got))
        };
        check(
            ok,
            format!("{} analyze {} {}{tail}", verdict(ok), show(&want), repr_lines(analyzed)),
        );
    }
    for (environ, want) in SELF_TEST_LOCK_HELD {
        let got = common::machine_lock::held_by_ancestor(|name| {
            environ
                .iter()
                .find(|(k, _)| *k == name)
                .map(|(_, v)| std::ffi::OsString::from(v))
        });
        let shown = Py::Dict(environ.iter().map(|(k, v)| (Py::str(k), Py::str(v))).collect()).repr();
        check(
            got == want,
            format!(
                "{} lock held by ancestor {} {shown}",
                verdict(got == want),
                Py::Bool(want).to_str()
            ),
        );
    }
    for (args, want) in SELF_TEST_TARGET {
        let got = analyze_target(args.0, args.1, args.2, args.3);
        let pair = |t: (&str, &str)| Py::Tuple(vec![Py::str(t.0), Py::str(t.1)]).repr();
        let ok = got.path == want.0 && got.absolute == want.1;
        let shown_args = Py::Tuple(vec![Py::str(args.0), Py::str(args.1), Py::str(args.2), Py::str(args.3)]).repr();
        let tail = if ok {
            String::new()
        } else {
            format!(" (got {})", pair((&got.path, &got.absolute)))
        };
        check(
            ok,
            format!("{} analyze target {} {shown_args}{tail}", verdict(ok), pair(want)),
        );
    }
    let mirror = Target {
        path: SELF_TEST_TARGET[1].1.0.to_owned(),
        absolute: SELF_TEST_TARGET[1].1.1.to_owned(),
    };
    let mirror_lines = [
        format!("{} [game/S/M]:3:1-4: (W0) TypeError: x", mirror.absolute),
        format!("{}:4:1: (W0) LocalShadow: x", mirror.path),
        "studio/s/Shared/M.luau:5:1: (W0) TypeError: Unknown require: unsupported path".to_owned(),
    ];
    let refs: Vec<&str> = mirror_lines.iter().map(String::as_str).collect();
    let ok = analyze_count(&refs, &mirror) == Analyzed::Count(2);
    check(
        ok,
        format!(
            "{} analyze a mirror counts its real file's lines, mapped and unmapped",
            verdict(ok)
        ),
    );
    let (batch_total, batch_failed) = batch::self_test_batch(runner, repo, out);
    (total + batch_total, failed + batch_failed)
}

/// Runs the self-test, printing each line and the totals (Python's `self_test`); the exit code.
pub fn self_test(runner: &dyn Runner, repo: &Path, out: &Out) -> i32 {
    let (total, failed) = run_cases(runner, repo, out);
    out.line(&format!("{} passed, {failed} failed", total - failed));
    i32::from(failed > 0)
}
