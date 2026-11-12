//! The Seoul plan's checked-in tier table (`tables/seoul.tiers`, brief 62) loads: every id valid and listed once, and
//! the counts per tier match the user's check review after its two tweaks, the corrections and the director's rulings,
//! and its accepted exceptions are the director's.
//! The table and this test move to the seoul crate once it exists.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use checks::{CheckId, ElementId, Error, Outcome, Report, Tier, TierTable};

/// The table, beside this crate's sources.
const TABLE: &str = "tables/seoul.tiers";

/// The review's draft tiers (`docs/detail-notes/62/check-review.md`): 166 block, 366 warn, 211 retire, 743 rows.
const REVIEW_BLOCKING: usize = 166;
const REVIEW_WARNING: usize = 366;
const REVIEW_RETIRED: usize = 211;
/// Retire to block: the reviewer's 43 firm rows, the 8 traffic and boutique judgement rows the director ruled block,
/// the 9 retire rows that guard a visible failure (note 3) and the 4 row-consistency rows (note 5).
const RETIRE_TO_BLOCKING: usize = 43 + 8 + 9 + 4;
/// Retire to warn: the 3 judgement rows the director ruled warn (fixture-ids-unique, fixture-ref-built, edges-tags).
const RETIRE_TO_WARNING: usize = 3;
/// Warn to block: the 9 runtime-schema warn rows (note 4).
const WARNING_TO_BLOCKING: usize = 9;
/// Block to warn: tweak 2's 15 per-chunk caps and 4 per-section budgets.
const BLOCKING_TO_WARNING: usize = 15 + 4;
/// The 3 duplicate pairs merged into one check each, all retired.
const MERGED: usize = 3;
/// The whole-place part cap the review had no row for, added blocking.
const ADDED_BLOCKING: usize = 1;
/// The director's rulings on the open rows (2026-11-11): riser-access-faces-centre, crown_reserved_names,
/// built-id-once and street_lamp_slots retire to block; sky-lift-row warns to block; sign_middle_dot warns to retire.
const RULING_RETIRE_TO_BLOCKING: usize = 4;
const RULING_WARNING_TO_BLOCKING: usize = 1;
const RULING_WARNING_TO_RETIRED: usize = 1;
/// The Rust Roof's edits (`docs/detail-notes/62/rust-roof.md` sections 7 and 10): height-probes blocks to warn
/// (decision 14), flags-brass added blocking (ruling 8), rib-fill-edge and curb-rising warn to retired (ruling 8: they
/// can't fire).
const ROOF_BLOCKING_TO_WARNING: usize = 1;
const ROOF_ADDED_BLOCKING: usize = 1;
const ROOF_WARNING_TO_RETIRED: usize = 2;
/// The Rust Towers checks (`docs/detail-notes/64/rust-facades.md` section 9), added blocking: clear-stadium-envelope,
/// study-map, interface-parity, junction-roofed, lift-paths, coplanar, walks and guards, and ground-intrusion (the
/// director's ruling D on brief 64's ground level).
const TOWERS_ADDED_BLOCKING: usize = 9;
/// The junction seat's and the hall's checks (brief 64 items 30.1 and 34, the director's request on review finding 6),
/// added blocking: towers.joint-floor, towers.route-exit-hall, towers.route-street-hall, towers.service-doors and
/// towers.shaft-floors.
const TOWERS_JOINT_ADDED_BLOCKING: usize = 5;
/// The accepted exceptions: the director's ruling C on brief 64's Towers checks, `towers.clear-stadium-envelope`'s six
/// lines on today's landing pieces (item 27: NeckGlass and NeckRoof on every tower); and ruling 4 on item 28,
/// `towers.coplanar`'s three element pairs the one round of source fixes leaves (NEEDLE's collar and detail posts on the
/// street).
const EXCEPTIONS: usize = 6 + 3;
/// The fin holes' and the curb's checks, retired with them (`docs/detail-notes/62/rust-roof.md` decision 1, section
/// 11): curb-rows and curb-over-roof block to retired; curb-overlap, curb-box-left-out, out-of-fins, fin-holes and
/// Towers' warn_roof_fins_left_out warn to retired.
const FINS_BLOCKING_TO_RETIRED: usize = 2;
const FINS_WARNING_TO_RETIRED: usize = 5;
/// The Rust Production's and Stadium's new rows (`docs/detail-notes/62/rust-production-stadium.md` section 7), added
/// blocking: stadium.door_gate_point, stadium.door_leaves, core.show-data-identical and
/// production.portal-under-rig-top.
const PS_ADDED_BLOCKING: usize = 4;

const EXPECTED_BLOCKING: usize = REVIEW_BLOCKING + RETIRE_TO_BLOCKING + WARNING_TO_BLOCKING - BLOCKING_TO_WARNING
    + ADDED_BLOCKING
    + RULING_RETIRE_TO_BLOCKING
    + RULING_WARNING_TO_BLOCKING
    - ROOF_BLOCKING_TO_WARNING
    + ROOF_ADDED_BLOCKING
    + TOWERS_ADDED_BLOCKING
    + TOWERS_JOINT_ADDED_BLOCKING
    + PS_ADDED_BLOCKING
    - FINS_BLOCKING_TO_RETIRED;
const EXPECTED_WARNING: usize = REVIEW_WARNING + BLOCKING_TO_WARNING + RETIRE_TO_WARNING
    - WARNING_TO_BLOCKING
    - RULING_WARNING_TO_BLOCKING
    - RULING_WARNING_TO_RETIRED
    + ROOF_BLOCKING_TO_WARNING
    - ROOF_WARNING_TO_RETIRED
    - FINS_WARNING_TO_RETIRED;
const EXPECTED_RETIRED: usize =
    REVIEW_RETIRED - RETIRE_TO_BLOCKING - RETIRE_TO_WARNING - MERGED - RULING_RETIRE_TO_BLOCKING
        + RULING_WARNING_TO_RETIRED
        + ROOF_WARNING_TO_RETIRED
        + FINS_BLOCKING_TO_RETIRED
        + FINS_WARNING_TO_RETIRED;

fn table() -> TierTable {
    TierTable::load(&Path::new(env!("CARGO_MANIFEST_DIR")).join(TABLE)).unwrap()
}

#[test]
fn counts_per_tier_match_the_review() {
    let table = table();
    let count = |tier| table.checks().filter(|&(_, t)| t == tier).count();
    let (blocking, warning, retired) = (count(Tier::Blocking), count(Tier::Warning), table.retired().count());
    println!("seoul.tiers: blocking {blocking}, warning {warning}, retired {retired}");
    assert_eq!(
        (blocking, warning, retired),
        (EXPECTED_BLOCKING, EXPECTED_WARNING, EXPECTED_RETIRED)
    );
    assert_eq!(table.exceptions().count(), EXCEPTIONS);
}

#[test]
fn the_part_cap_blocks_and_the_merged_ids_are_gone() {
    let table = table();
    let cap = CheckId::new("core.place_part_cap").unwrap();
    assert_eq!(table.tier_of(&cap).unwrap().tier, Tier::Blocking);
    assert!(table.retired_line(&cap).is_none());
    for (gone, kept) in [
        ("towers.rig_envelopes_read", "towers.rig-envelopes-read"),
        ("towers.rig_member_below_band", "towers.rig-wholly-below-lobby"),
        ("towers.lines_none", "towers.lines-none"),
    ] {
        let gone = CheckId::new(gone).unwrap();
        assert!(table.retired_line(&gone).is_none() && table.checks().all(|(c, _)| *c != gone));
        assert!(table.retired_line(&CheckId::new(kept).unwrap()).is_some());
    }
}

#[test]
fn a_retired_seoul_check_is_refused() {
    let table = table();
    let mut report = Report::new(&table);
    let outcome = Outcome::new(
        CheckId::new("site.no_galleries_note").unwrap(),
        ElementId::new("seoul.site").unwrap(),
        true,
        "gallery checks do not apply",
    )
    .unwrap();
    assert!(matches!(report.add(outcome), Err(Error::Retired { .. })));
}
