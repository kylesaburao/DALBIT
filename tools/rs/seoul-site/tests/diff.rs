//! The per-element diff report (`seoul_site::diff`) on the committed Site page: the page against itself has no
//! change; a part moved under MOVE_TOL isn't listed, one moved over it is moved, a dropped part removed and an extra
//! one added; a block split in two changes the raw basis only (the join is on); a change in a cause's box carries the
//! cause's name (a lawn strip across the north-east stair's y band, far from its head, the stair's lawn case), one in the former ACCEPT group goes there, and any other is UNEXPLAINED. Every built side is the page
//! with one edit, so no Site build runs. Run with `cargo test -p seoul-site --test diff`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::path::Path;
use std::sync::OnceLock;

use geom::Milli;
use plandiff::csv::CSV_HEADER;
use plandiff::{ChangeKind, Counts, MOVE_TOL};
use seoul_core::decode::{DecodedSection, read_section};
use seoul_core::rows::{Part, Shape};
use seoul_site::diff::{
    Causes, FORMER_ACCEPT, NE_STAIR_INPUT, NE_STAIR_LAWN, RAMP_NORTH_END, SiteDiff, UNEXPLAINED, element_of, parts_of,
    report,
};
use seoul_site::names::ids::NE_STAIR;
use seoul_site::names::rows::family;
use seoul_site::oracle::{OracleKey, PAGES, PageOracle, SECTION, key_of};

/// A District joint for the cause boxes (the tests' boxes only need some growth).
const JOINT: f64 = 0.1;
/// Studs: a move well past MOVE_TOL.
const FAR: f64 = 40.0;

fn repo() -> &'static Path {
    static REPO: OnceLock<std::path::PathBuf> = OnceLock::new();
    REPO.get_or_init(|| Path::new(env!("CARGO_MANIFEST_DIR")).join("../../.."))
}

fn page() -> &'static DecodedSection {
    static PAGE: OnceLock<DecodedSection> = OnceLock::new();
    PAGE.get_or_init(|| read_section(&repo().join(PAGES), SECTION).unwrap())
}

fn run(built: &DecodedSection, causes: &Causes) -> SiteDiff {
    report(page(), built, causes).unwrap()
}

fn totals(d: &SiteDiff) -> Counts {
    Counts::of(d.diff.elements.iter().flat_map(|e| e.changes()))
}

/// The page with part `i` moved by `dx` along x.
fn moved(i: usize, dx: f64) -> DecodedSection {
    let mut s = page().clone();
    let c = &mut s.rows.parts[i].centre[0];
    *c = Milli::from_f64(c.to_f64() + dx).unwrap();
    s
}

/// The page against itself.
fn same() -> &'static SiteDiff {
    static SAME: OnceLock<SiteDiff> = OnceLock::new();
    SAME.get_or_init(|| run(page(), &Causes::new(JOINT, None)))
}

/// The first part `pick` takes whose element joins nothing on the page, so a small edit changes only that part.
fn alone(pick: impl Fn(&Part, &OracleKey) -> bool) -> usize {
    let rows = &page().rows;
    let unjoined: BTreeSet<&str> = same()
        .diff
        .elements
        .iter()
        .filter(|e| e.joined_parts == Some(e.parts))
        .map(|e| e.element.as_str())
        .collect();
    rows.parts
        .iter()
        .position(|p| key_of(rows, p).is_some_and(|k| unjoined.contains(element_of(&k).as_str()) && pick(p, &k)))
        .unwrap()
}

/// A plain unturned block away from the north-east stair head.
fn plain() -> usize {
    alone(|p, k| p.shape == Shape::Box && p.angles.iter().all(|a| a.to_f64() == 0.0) && k.placement != NE_STAIR.name)
}

#[test]
fn the_page_against_itself_has_no_change_and_every_part_and_piece_is_compared() {
    let o = PageOracle::load(repo()).unwrap();
    assert_eq!(parts_of(page()).unwrap().len(), o.part_count() + o.pieces().len());
    let d = same();
    assert_eq!(totals(d).total(), 0);
    assert!(d.text().starts_with(&format!("site diff: {UNEXPLAINED} 0 changes\n")));
    assert_eq!(d.csv(), format!("{CSV_HEADER}\n"));
}

#[test]
fn moves_drops_and_extras_are_listed_and_unexplained_outside_every_cause() {
    let i = plain();
    let causes = Causes::new(JOINT, None);
    assert_eq!(totals(&run(&moved(i, MOVE_TOL / 2.0), &causes)).total(), 0);
    let far = run(&moved(i, MOVE_TOL * 2.0), &causes);
    assert_eq!((totals(&far).moved, far.unexplained().len()), (1, 1));
    let mut dropped = page().clone();
    dropped.rows.parts.remove(i);
    assert_eq!(totals(&run(&dropped, &causes)).removed, 1);
    let mut extra = page().clone();
    let mut p = extra.rows.parts[i].clone();
    p.centre[2] = Milli::from_f64(p.centre[2].to_f64() + FAR).unwrap();
    extra.rows.parts.push(p);
    let d = run(&extra, &causes);
    assert_eq!((totals(&d).added, d.unexplained().len()), (1, 1));
    let key = key_of(&page().rows, &page().rows.parts[i]).unwrap();
    assert!(d.text().contains(&format!("  {}: added 1 removed 0", element_of(&key))));
}

#[test]
fn a_block_split_in_two_changes_the_raw_basis_only() {
    let i = plain();
    let mut split = page().clone();
    let whole = split.rows.parts[i].clone();
    let (cx, sx) = (whole.centre[0].to_f64(), whole.size[0].to_f64());
    let mut halves = [whole.clone(), whole];
    for (h, side) in halves.iter_mut().zip([-1.0, 1.0]) {
        h.size[0] = Milli::from_f64(sx / 2.0).unwrap();
        h.centre[0] = Milli::from_f64(cx + side * sx / 4.0).unwrap();
    }
    split.rows.parts.splice(i..=i, halves);
    let d = run(&split, &Causes::new(JOINT, None));
    assert_eq!(totals(&d).total(), 0, "joined basis");
    let raw = Counts::of(d.diff.elements.iter().flat_map(|e| e.raw.iter()));
    assert!(raw.total() > 0, "raw basis");
}

#[test]
fn a_change_in_a_cause_box_carries_its_name() {
    let rows = &page().rows;
    let head = alone(|_, k| k.placement == NE_STAIR.name);
    let d = run(&moved(head, MOVE_TOL * 2.0), &Causes::new(JOINT, None));
    let changes: Vec<_> = d.diff.elements.iter().flat_map(|e| e.changes()).collect();
    assert_eq!(changes.len(), 1);
    let names: Vec<&str> = changes[0]
        .cases
        .iter()
        .map(|&k| d.diff.options.cases[k].name.as_str())
        .collect();
    assert_eq!(names[0], NE_STAIR_INPUT);
    assert!(
        names.iter().all(|n| [NE_STAIR_INPUT, NE_STAIR_LAWN].contains(n)),
        "{names:?}"
    );
    assert!(d.unexplained().is_empty());

    // A lawn strip across the stair's y band, far west of its head, carries the lawn's case only.
    let hy = rows.parts[head].centre[1].to_f64();
    let hx = rows.parts[head].centre[0].to_f64();
    let strip = alone(|p, k| {
        k.family == family::LAWN
            && (p.centre[1].to_f64() - hy).abs() < FAR / 4.0
            && p.centre[0].to_f64() < hx - FAR * 10.0
    });
    let d = run(&moved(strip, MOVE_TOL * 2.0), &Causes::new(JOINT, None));
    let c = d.diff.elements.iter().flat_map(|e| e.changes()).next().unwrap();
    let names: Vec<&str> = c.cases.iter().map(|&k| d.diff.options.cases[k].name.as_str()).collect();
    assert_eq!(names, [NE_STAIR_LAWN]);

    let i = plain();
    let [x, y] = [0, 1].map(|a| rows.parts[i].centre[a].to_f64());
    let ramp = Causes::new(JOINT, Some([x - 1.0, y - FAR, x + 1.0, y]));
    let d = run(&moved(i, MOVE_TOL * 2.0), &ramp);
    let c = d.diff.elements.iter().flat_map(|e| e.changes()).next().unwrap();
    assert_eq!(d.diff.options.cases[c.cases[0]].name, RAMP_NORTH_END);
    assert!(d.unexplained().is_empty());
}

#[test]
fn a_change_in_a_former_accept_element_goes_to_its_group() {
    let i = plain();
    let key = key_of(&page().rows, &page().rows.parts[i]).unwrap();
    let mut causes = Causes::new(JOINT, None);
    causes.former_elements.insert(element_of(&key));
    let d = run(&moved(i, MOVE_TOL * 2.0), &causes);
    let c = d.diff.elements.iter().flat_map(|e| e.changes()).next().unwrap();
    assert_eq!((c.kind, c.region), (ChangeKind::Moved, Some(0)));
    assert_eq!(d.diff.options.regions[0].name, FORMER_ACCEPT);
    assert!(d.unexplained().is_empty());
}
