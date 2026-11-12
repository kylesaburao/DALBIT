//! Whole-page parity (package S8a): the Stage A Site run's written page, decoded as the held Python page is
//! (`oracle::PageOracle`), against that page (`oracle::STAGE_A_PAGE`) at page precision, key by key (Meta plus
//! family, as multisets), the Pieces in order and the tables after the rows. The page is written under the test's own
//! target folder, never over the committed page. Every key that differs is pinned with its counts and its cause
//! (s8-notes, rust-site.md section 9):
//!
//! - **Page-rounded inputs** (one-step): a row a lattice step off its page twin (S1's 3-place Below and District
//!   values: the lawn's strips, a few plaza courses, `yard_needle`, the goods-lift kerbs' 34.199 against 34.2).
//! - **The ramp's north end**: the Python's unrounded ramp tipped its kerb's rail into 24 posts where the build lays 5
//!   (S6), all on one line along the ramp's north edge.
//! - **A chunk-boundary join**: the Python split the east rail's brass line across two chunk models, where the build's
//!   one element joins it into one row of the same extent.
//! - **The north-east stair's input**: the committed page was laid on a north-east stair opening 2 west and 1 south of
//!   Below's. The run on that opening ([`site_run::build_on_page_stair`]) leaves only the causes above, so every row
//!   the real run differs by beyond it is the stair's.
//!
//! Run: `cargo test -p seoul-site --test page`.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

#[path = "support/site_run.rs"]
mod site_run;

use std::collections::{BTreeMap, BTreeSet};
use std::path::Path;

use geom::Milli;
use seoul_core::finishes::Finishes;
use seoul_site::names::rows::finish::{F_BRASS, F_BRONZE};
use seoul_site::names::rows::{family, key, role};
use seoul_site::oracle::{OracleKey, OracleRow, PAGES, PageOracle, RowDiff, compare};
use seoul_site::section::SiteBuild;
use seoul_site::section::page::{page, write};

/// A row a lattice step off another: its centre and angles within this many steps, ...
const STEP_CENTRE: i64 = 1;
/// ... its size within this many (the 3-place inputs' rounding reaches a size through both ends).
const STEP_SIZE: i64 = 2;

/// A key as compared: (component, placement, family).
type Key = (String, String, String);
/// A key's names, as the tables below write them.
type KeyName = (&'static str, &'static str, &'static str);

/// One key's comparison: rows equal, pairs a lattice step apart, and the unpaired rows each side.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
struct KeyDiff {
    same: usize,
    step: usize,
    missing: Vec<OracleRow>,
    extra: Vec<OracleRow>,
}

impl KeyDiff {
    fn counts(&self) -> [usize; 4] {
        [self.same, self.step, self.missing.len(), self.extra.len()]
    }
}

/// Whether `b` is `a` a lattice step off.
fn one_step(a: &OracleRow, b: &OracleRow) -> bool {
    let near = |x: &[Milli; 3], y: &[Milli; 3], n: i64| x.iter().zip(y).all(|(p, q)| (p.0 - q.0).abs() <= n);
    a.shape == b.shape
        && a.finish == b.finish
        && a.flags == b.flags
        && near(&a.centre, &b.centre, STEP_CENTRE)
        && near(&a.angles, &b.angles, STEP_CENTRE)
        && near(&a.size, &b.size, STEP_SIZE)
}

/// A key's comparison with its one-step pairs taken out.
fn key_diff(d: RowDiff) -> KeyDiff {
    let mut out = KeyDiff {
        same: d.same,
        extra: d.extra,
        ..KeyDiff::default()
    };
    for m in d.missing {
        match out.extra.iter().position(|e| one_step(&m, e)) {
            Some(i) => {
                out.extra.remove(i);
                out.step += 1;
            }
            None => out.missing.push(m),
        }
    }
    out
}

/// Every key that differs, by (component, placement, family).
fn diffs(want: &PageOracle, got: &PageOracle) -> BTreeMap<Key, KeyDiff> {
    let keys: BTreeSet<OracleKey> = want.keys().chain(got.keys()).cloned().collect();
    keys.into_iter()
        .filter_map(|k| {
            let d = compare(want.rows(&k), got.rows(&k));
            (!d.is_equal()).then(|| ((k.component, k.placement, k.family), key_diff(d)))
        })
        .collect()
}

/// The page of `build` written under `dir` and decoded, with the held Python page.
fn both(build: &SiteBuild, dir: &str) -> (PageOracle, PageOracle) {
    let repo = site_run::repo();
    let p = page(build, &Finishes::load(&repo).unwrap()).unwrap();
    let root = Path::new(env!("CARGO_TARGET_TMPDIR")).join(dir);
    write(&root.join(PAGES), &p).unwrap();
    (
        PageOracle::load(&repo).unwrap(),
        PageOracle::read(&root.join(PAGES)).unwrap(),
    )
}

/// The tables after the rows and the Pieces are the page's; the written page keys every part.
fn assert_extras(want: &PageOracle, got: &PageOracle) {
    assert_eq!(got.pieces(), want.pieces(), "Pieces, in order");
    assert_eq!(got.lowest(), want.lowest());
    for k in [key::PIECE_KINDS, key::DISTRICT] {
        assert_eq!(got.after(k), want.after(k), "{k}");
    }
    assert!(got.unkeyed().is_empty());
}

fn k(component: &str, placement: &str, fam: &str) -> Key {
    (component.to_owned(), placement.to_owned(), fam.to_owned())
}

/// The keys that differ only by one-step rows on the page's stair (key, pairs).
const STEP_KEYS: [(&str, &str, &str, usize); 5] = [
    (role::LAWN, "grounds", family::LAWN, 35),
    (role::PATH, "yard_needle", family::PATHS, 2),
    (role::PLAZA_BED, "plaza", family::PLAZA_BED, 2),
    (role::PLAZA_PAVING, "plaza", family::PLAZA_BANDS, 1),
    (role::PLAZA_PAVING, "plaza", family::PLAZA_SLABS, 4),
];
/// The frames' kerbs on the page's stair: same, one-step (the goods lift's), missing, extra.
const KERBS_ON_PAGE_STAIR: [usize; 4] = [365, 2, 26, 6];
/// The ramp's north end: the page's posts, the build's.
const RAMP_POSTS: (usize, usize) = (24, 5);
/// The east rail's brass line: the page's two rows, the build's one.
const RAIL_JOIN: (usize, usize) = (2, 1);

#[test]
fn on_the_page_s_stair_every_difference_is_a_listed_cause() {
    let b = site_run::build_on_page_stair();
    let (want, got) = both(b, "seoul-site-page-stair");
    assert_extras(&want, &got);
    let mut d = diffs(&want, &got);
    for (c, p, f, n) in STEP_KEYS {
        let kd = d.remove(&k(c, p, f)).unwrap();
        assert_eq!((kd.step, kd.missing.len(), kd.extra.len()), (n, 0, 0), "{c} {p} {f}");
    }
    let kerbs = d.remove(&k(role::KERB, "site", family::KERBS)).unwrap();
    assert!(d.is_empty(), "{:?}", d.keys().collect::<Vec<_>>());
    assert_eq!(kerbs.counts(), KERBS_ON_PAGE_STAIR);
    let of = |rows: &[OracleRow], f: &str| -> Vec<OracleRow> {
        rows.iter().filter(|r| r.finish.as_str() == f).cloned().collect()
    };
    let (posts_page, posts_built) = (of(&kerbs.missing, F_BRONZE), of(&kerbs.extra, F_BRONZE));
    assert_eq!((posts_page.len(), posts_built.len()), RAMP_POSTS);
    let ramp = b.site_view().unwrap().ramp;
    for r in posts_page.iter().chain(&posts_built) {
        assert_eq!(
            r.centre[1], posts_page[0].centre[1],
            "every post on the ramp's north line"
        );
        let x = r.centre[0].to_f64();
        assert!(ramp[0] <= x && x <= ramp[2], "post at x {x} off the ramp {ramp:?}");
    }
    let (line_page, line_built) = (of(&kerbs.missing, F_BRASS), of(&kerbs.extra, F_BRASS));
    assert_eq!((line_page.len(), line_built.len()), RAIL_JOIN);
    let ends = |r: &OracleRow| {
        let (c, h) = (r.centre[1].0, r.size[1].0 / 2);
        (c - h, c + h)
    };
    let (lo, hi) = line_page
        .iter()
        .map(ends)
        .fold((i64::MAX, i64::MIN), |(a, b), (c, d)| (a.min(c), b.max(d)));
    assert_eq!(ends(&line_built[0]), (lo, hi), "the joined line spans the page's two");
}

/// The real run's counts per key that differs: same, one-step, missing, extra.
const REAL: [(KeyName, [usize; 4]); 8] = [
    ((role::KERB, "site", family::KERBS), [361, 2, 30, 10]),
    ((role::LAWN, "grounds", family::LAWN), [414, 26, 14, 14]),
    ((role::PATH, "yard_needle", family::PATHS), [60, 2, 0, 0]),
    ((role::PLAZA_BED, "plaza", family::PLAZA_BED), [230, 0, 19, 21]),
    ((role::PLAZA_PAVING, "plaza", family::PLAZA_BANDS), [287, 0, 3, 4]),
    ((role::PLAZA_PAVING, "plaza", family::PLAZA_SLABS), [1200, 0, 12, 14]),
    ((role::SERVICE_HEAD, NE_STAIR, family::DOOR), [0, 0, 1, 1]),
    ((role::SERVICE_HEAD, NE_STAIR, family::SERVICE), [0, 0, 13, 13]),
];
/// The north-east stair's head (its Meta placement, the opening's name).
const NE_STAIR: &str = "North-east service stair";

#[test]
fn on_below_s_stair_the_page_differs_by_the_listed_causes_and_the_stair() {
    let (want, got) = both(site_run::build(), "seoul-site-page");
    assert_extras(&want, &got);
    let d = diffs(&want, &got);
    let counts: Vec<(Key, [usize; 4])> = d.iter().map(|(k, v)| (k.clone(), v.counts())).collect();
    let pinned: Vec<(Key, [usize; 4])> = REAL.iter().map(|((c, p, f), n)| (k(c, p, f), *n)).collect();
    assert_eq!(counts, pinned);
    assert_eq!(want.part_count(), 6161);
    assert_eq!(got.part_count(), 6146);
}
