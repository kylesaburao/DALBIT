//! The report's lines: their words by tier and exception, their order, the tally, the summary and the exit code.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use checks::{CheckId, Counts, ElementId, Outcome, Report, TierTable, Verdict};

const TABLE: &str = "\
tool.b.gap warning
tool.a.overlap blocking
except tool.a.overlap e.2 e.9  # accepted
except tool.b.gap e.1 e.3  # accepted
";

fn out(check: &str, element: &str, passed: bool, message: &str) -> Outcome {
    Outcome::new(
        CheckId::new(check).unwrap(),
        ElementId::new(element).unwrap(),
        passed,
        message,
    )
    .unwrap()
}

fn between(check: &str, a: &str, b: &str, passed: bool, message: &str) -> Outcome {
    let (a, b) = (ElementId::new(a).unwrap(), ElementId::new(b).unwrap());
    Outcome::between(CheckId::new(check).unwrap(), a, b, passed, message).unwrap()
}

#[test]
fn lines_words_order_tally_and_summary() {
    let table = TierTable::parse(TABLE).unwrap();
    let mut report = Report::new(&table);
    report.add(out("tool.c.unlisted", "e.5", false, "1.25 studs short"));
    report.add(between("tool.a.overlap", "e.9", "e.2", false, "0.4 deep"));
    report.add(out("tool.b.gap", "e.7", false, "gap 0.3"));
    report.add(between("tool.a.overlap", "e.3", "e.4", false, "0.2 deep"));
    report.add(out("tool.a.overlap", "e.1", true, "clear by 2"));
    report.gated("fall limit: 3 below it").unwrap();
    report.add(out("tool.c.unlisted", "e.4", false, "2 studs short"));
    report.add(out("tool.a.overlap", "e.3", false, "0.1 deep"));
    report.add(between("tool.b.gap", "e.3", "e.1", false, "excepted though warning"));
    report.info("parts 120").unwrap();
    report.add(out("tool.c.unlisted", "e.4", false, "second on the same element"));
    report.add(out("tool.b.gap", "e.6", true, "gap 0"));
    assert_eq!(
        report.lines(),
        vec![
            "GATED fall limit: 3 below it",
            "INFO parts 120",
            "PASS tool.a.overlap e.1: clear by 2",
            "FAIL tool.a.overlap e.3: 0.1 deep",
            "FAIL tool.a.overlap e.3 e.4: 0.2 deep",
            "EXCEPTED tool.a.overlap e.9 e.2: 0.4 deep",
            "EXCEPTED tool.b.gap e.3 e.1: excepted though warning",
            "PASS tool.b.gap e.6: gap 0",
            "WARN tool.b.gap e.7: gap 0.3",
            "FAIL tool.c.unlisted e.4: 2 studs short",
            "FAIL tool.c.unlisted e.4: second on the same element",
            "FAIL tool.c.unlisted e.5: 1.25 studs short",
            "3 tool.c.unlisted",
            "2 tool.a.overlap",
            "blocking FAIL 5, WARN 1, PASS 2",
        ]
    );
    assert_eq!(
        report.counts(),
        Counts {
            blocking_fail: 5,
            warn: 1,
            pass: 2,
            excepted: 2
        }
    );
    assert_eq!(report.exit_code(), 1);
    let mut written = Vec::new();
    report.write_to(&mut written).unwrap();
    assert_eq!(String::from_utf8(written).unwrap(), report.lines().join("\n") + "\n");
}

#[test]
fn order_does_not_depend_on_adding_order() {
    let table = TierTable::parse(TABLE).unwrap();
    let outcomes = [
        out("tool.z.last", "a.1", false, "x"),
        out("tool.a.overlap", "b.2", true, "y"),
        between("tool.a.overlap", "b.2", "c.1", false, "z"),
        out("tool.a.overlap", "a.9", false, "w"),
        out("tool.a.overlap", "a.9", true, "w"),
        out("tool.a.overlap", "a.9", false, "v"),
        out("tool.a.overlap", "a.9", false, "w"),
    ];
    let mut forward = Report::new(&table);
    let mut backward = Report::new(&table);
    outcomes.iter().cloned().for_each(|o| forward.add(o));
    outcomes.iter().rev().cloned().for_each(|o| backward.add(o));
    assert_eq!(forward.lines(), backward.lines());
    let same_element: Vec<String> = forward.lines().into_iter().filter(|l| l.contains(" a.9:")).collect();
    assert_eq!(
        same_element,
        vec![
            "FAIL tool.a.overlap a.9: v",
            "FAIL tool.a.overlap a.9: w",
            "FAIL tool.a.overlap a.9: w",
            "PASS tool.a.overlap a.9: w",
        ]
    );
}

#[test]
fn tally_ties_sort_by_check_id() {
    let table = TierTable::default();
    let mut report = Report::new(&table);
    for check in ["tool.y.b", "tool.x.a", "tool.y.b", "tool.x.a", "tool.w.c"] {
        report.add(out(check, "e.1", false, "short"));
    }
    let tally: Vec<String> = report.tally().into_iter().map(|(n, c)| format!("{n} {c}")).collect();
    assert_eq!(tally, vec!["2 tool.x.a", "2 tool.y.b", "1 tool.w.c"]);
}

#[test]
fn exit_code_is_one_only_on_a_blocking_fail() {
    let table = TierTable::parse(TABLE).unwrap();
    let mut report = Report::new(&table);
    assert_eq!(report.exit_code(), 0);
    assert_eq!(report.lines(), vec!["blocking FAIL 0, WARN 0, PASS 0"]);
    report.add(out("tool.a.overlap", "e.1", true, "ok"));
    report.add(out("tool.b.gap", "e.1", false, "a warning"));
    report.add(between("tool.a.overlap", "e.2", "e.9", false, "excepted"));
    report.gated("held").unwrap();
    assert_eq!(report.exit_code(), 0);
    assert_eq!(report.lines().last().unwrap(), "blocking FAIL 0, WARN 1, PASS 1");
    report.add(between("tool.b.gap", "e.1", "e.2", false, "warning tier, not excepted"));
    assert_eq!(report.exit_code(), 0);
    report.add(out("tool.unlisted.check", "e.1", false, "default tier"));
    assert_eq!(report.exit_code(), 1);
    assert!(report.lines().contains(&"1 tool.unlisted.check".to_string()));
}

#[test]
fn verdicts() {
    let table = TierTable::parse(TABLE).unwrap();
    let report = Report::new(&table);
    assert_eq!(report.verdict(&out("tool.b.gap", "e.1", true, "")), Verdict::Pass);
    assert_eq!(report.verdict(&out("tool.b.gap", "e.1", false, "")), Verdict::Warn);
    assert_eq!(report.verdict(&out("tool.a.overlap", "e.2", false, "")), Verdict::Fail);
    assert_eq!(
        report.verdict(&between("tool.a.overlap", "e.2", "e.9", false, "")),
        Verdict::Excepted
    );
    // A passing excepted pair is a plain PASS.
    assert_eq!(
        report.verdict(&between("tool.a.overlap", "e.2", "e.9", true, "")),
        Verdict::Pass
    );
}

#[test]
fn line_breaks_are_refused() {
    let check = CheckId::new("tool.a.b").unwrap();
    let element = ElementId::new("e.1").unwrap();
    assert!(Outcome::new(check, element, true, "two\nlines").is_err());
    let table = TierTable::default();
    let mut report = Report::new(&table);
    assert!(report.info("a\rb").is_err());
    assert!(report.gated("a\nb").is_err());
    assert_eq!(report.lines(), vec!["blocking FAIL 0, WARN 0, PASS 0"]);
}
