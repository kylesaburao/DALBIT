//! The tier table: its format, the default tier for an unlisted check, exceptions in either order, and each error
//! with the line it names.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use checks::{CheckId, ElementId, Error, TableProblem, Tier, TierOf, TierSource, TierTable};

fn id(text: &str) -> CheckId {
    CheckId::new(text).unwrap()
}

fn el(text: &str) -> ElementId {
    ElementId::new(text).unwrap()
}

/// The line and problem of a table that must not parse.
fn error_of(text: &str) -> (usize, TableProblem) {
    match TierTable::parse(text) {
        Err(Error::Table { line, problem }) => (line, problem),
        other => panic!("expected a table error, got {other:?}"),
    }
}

const TABLE: &str = "\
# The tiers.

tool.deck.clear_of_fills blocking
tool.deck.gap   warning   # a trailing comment
except tool.deck.clear_of_fills tool.deck.run031 tool.rail.post2  # the post sits in the run's notch
except tool.other.check a.b c.d # an exception needs no tier line
";

#[test]
fn parses_tiers_and_sources() {
    let table = TierTable::parse(TABLE).unwrap();
    assert_eq!(
        table.tier_of(&id("tool.deck.clear_of_fills")).unwrap(),
        TierOf {
            tier: Tier::Blocking,
            source: TierSource::Table { line: 3 }
        }
    );
    assert_eq!(
        table.tier_of(&id("tool.deck.gap")).unwrap(),
        TierOf {
            tier: Tier::Warning,
            source: TierSource::Table { line: 4 }
        }
    );
    let listed: Vec<(String, Tier)> = table.checks().map(|(c, t)| (c.to_string(), t)).collect();
    assert_eq!(
        listed,
        vec![
            ("tool.deck.clear_of_fills".to_string(), Tier::Blocking),
            ("tool.deck.gap".to_string(), Tier::Warning)
        ]
    );
}

#[test]
fn unlisted_check_is_blocking_by_default() {
    let table = TierTable::parse(TABLE).unwrap();
    assert_eq!(
        table.tier_of(&id("tool.new.check")).unwrap(),
        TierOf {
            tier: Tier::Blocking,
            source: TierSource::Default
        }
    );
    assert_eq!(
        TierTable::parse("").unwrap().tier_of(&id("tool.x")).unwrap(),
        TierOf {
            tier: checks::DEFAULT_TIER,
            source: TierSource::Default
        }
    );
}

#[test]
fn exceptions_match_in_either_order() {
    let table = TierTable::parse(TABLE).unwrap();
    let check = id("tool.deck.clear_of_fills");
    assert!(table.is_excepted(&check, &el("tool.deck.run031"), &el("tool.rail.post2")));
    assert!(table.is_excepted(&check, &el("tool.rail.post2"), &el("tool.deck.run031")));
    assert!(!table.is_excepted(&check, &el("tool.deck.run031"), &el("tool.rail.post3")));
    assert!(!table.is_excepted(&id("tool.deck.gap"), &el("tool.deck.run031"), &el("tool.rail.post2")));
    assert!(table.is_excepted(&id("tool.other.check"), &el("c.d"), &el("a.b")));
    let all: Vec<String> = table.exceptions().map(|(c, a, b)| format!("{c} {a} {b}")).collect();
    assert_eq!(
        all,
        vec![
            "tool.deck.clear_of_fills tool.deck.run031 tool.rail.post2",
            "tool.other.check a.b c.d"
        ]
    );
}

#[test]
fn duplicate_check_names_both_lines() {
    let (line, problem) = error_of("tool.a blocking\n# x\ntool.a warning\n");
    assert_eq!((line, problem), (3, TableProblem::DuplicateCheck { first: 1 }));
}

#[test]
fn duplicate_exception_in_either_order() {
    let text = "except tool.a x.1 y.2 # one\n\nexcept tool.a y.2 x.1 # again\n";
    assert_eq!(error_of(text), (3, TableProblem::DuplicateException { first: 1 }));
    // The same pair under another check is a different exception.
    assert!(TierTable::parse("except tool.a x.1 y.2 # one\nexcept tool.b x.1 y.2 # two\n").is_ok());
}

#[test]
fn malformed_lines_name_their_line() {
    assert!(matches!(error_of("tool.a\n"), (1, TableProblem::Malformed(_))));
    assert!(matches!(
        error_of("\n\ntool.a blocking extra\n"),
        (3, TableProblem::Malformed(_))
    ));
    assert!(matches!(
        error_of("tool.a blocking\nexcept tool.a x.1 # why\n"),
        (2, TableProblem::Malformed(_))
    ));
    assert_eq!(
        error_of("tool.a Blocking\n"),
        (1, TableProblem::UnknownTier("Blocking".to_string()))
    );
    assert_eq!(
        error_of("tool.a fatal\n"),
        (1, TableProblem::UnknownTier("fatal".to_string()))
    );
    assert!(matches!(error_of("Tool.A blocking\n"), (1, TableProblem::BadId(_))));
    assert!(matches!(error_of("toolonly warning\n"), (1, TableProblem::BadId(_))));
    assert!(matches!(
        error_of("except tool.a x:1 y.2 # why\n"),
        (1, TableProblem::BadId(_))
    ));
    assert_eq!(error_of("except tool.a x.1 y.2\n"), (1, TableProblem::MissingReason));
    assert_eq!(
        error_of("except tool.a x.1 y.2 #   \n"),
        (1, TableProblem::MissingReason)
    );
    assert_eq!(error_of("except tool.a x.1 x.1 # why\n"), (1, TableProblem::SelfPair));
}

#[test]
fn error_text_names_the_line() {
    let err = TierTable::parse("tool.a blocking\ntool.a warning\n").unwrap_err();
    assert_eq!(
        err.to_string(),
        "tier table line 2: the check is already listed on line 1"
    );
}

#[test]
fn load_reads_a_file_and_names_a_missing_one() {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("checks_table_load");
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("tiers.txt");
    std::fs::write(&path, TABLE).unwrap();
    assert_eq!(
        TierTable::load(&path)
            .unwrap()
            .tier_of(&id("tool.deck.gap"))
            .unwrap()
            .tier,
        Tier::Warning
    );
    let missing = dir.join("missing.txt");
    assert!(matches!(TierTable::load(&missing), Err(Error::Read { path, .. }) if path == missing));
}

#[test]
fn retired_checks_have_no_tier() {
    let text = "tool.a-b blocking\ntool.old.check retired  # always passed\n";
    let table = TierTable::parse(text).unwrap();
    let old = id("tool.old.check");
    assert_eq!(table.retired_line(&old), Some(2));
    assert_eq!(table.retired_line(&id("tool.a-b")), None);
    assert!(matches!(table.tier_of(&old), Err(Error::Retired { check, line: 2 }) if check == old));
    let retired: Vec<String> = table.retired().map(ToString::to_string).collect();
    assert_eq!(retired, vec!["tool.old.check"]);
    let listed: Vec<String> = table.checks().map(|(c, _)| c.to_string()).collect();
    assert_eq!(listed, vec!["tool.a-b"]);
    assert_eq!(
        table.tier_of(&old).unwrap_err().to_string(),
        "check tool.old.check is retired on tier table line 2 and is never reported"
    );
}

#[test]
fn a_check_is_listed_once_whether_tiered_or_retired() {
    assert_eq!(
        error_of("tool.a retired\ntool.a warning\n"),
        (2, TableProblem::DuplicateCheck { first: 1 })
    );
    assert_eq!(
        error_of("tool.a blocking\n\ntool.a retired\n"),
        (3, TableProblem::DuplicateCheck { first: 1 })
    );
    assert_eq!(
        error_of("tool.a retired\ntool.a retired\n"),
        (2, TableProblem::DuplicateCheck { first: 1 })
    );
    assert_eq!(
        error_of("tool.a Retired\n"),
        (1, TableProblem::UnknownTier("Retired".to_string()))
    );
}

#[test]
fn a_retired_check_has_no_exceptions() {
    // The exception names its own line, whether it comes before or after the retired line.
    let after = "tool.a retired\nexcept tool.b x.1 y.2 # fine\nexcept tool.a x.1 y.2 # dead\n";
    assert_eq!(error_of(after), (3, TableProblem::ExceptsRetired { retired: 1 }));
    let before = "except tool.a x.1 y.2 # dead\nexcept tool.a x.3 y.4 # dead too\ntool.a retired\n";
    assert_eq!(error_of(before), (1, TableProblem::ExceptsRetired { retired: 3 }));
}
