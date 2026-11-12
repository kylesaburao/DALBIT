//! Package S4's fills against the committed Site page (`seoul_site::oracle`) on the real repo's [`SiteView`] (S3's
//! shared test view): the plaza's five courses, the entry's five parts and its bollards, and the lawn. Each built
//! element is compacted as its node compacts it (`Out::finish`, seoul-core's per-element compaction), each part keyed by its own Meta
//! and model family, and compared per key as a multiset at page precision, with the totem's signs. The entry is exact.
//! Every other difference must be one of the page's own:
//!
//! - **Hidden across elements.** The Python compacts the whole section, so a part inside another element's part (a
//!   tower kerb, a path pad, an exit's paving) is gone from the page; a built part the page lacks must lie wholly inside
//!   a page part of another role.
//! - **Rounded inputs.** Below's openings and the District block come from pages at 3 places, so a part may move by
//!   one lattice step.
//! - **Below's north-east stair.** The page was laid on that stair a stud south and two west of where Below's page has it now
//!   (rust-site.md section 9): the plaza and lawn are compared on Below's openings with that stair moved by the
//!   difference between the head's box and the page's frame kerbs round it.
//!
//! Prints each key's counts and each class's (`cargo test -p seoul-site --test fills_s4 -- --nocapture`).
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

#[path = "support/page_classes.rs"]
mod page_classes;
#[path = "support/site_view.rs"]
mod site_view;

use std::collections::BTreeMap;

use geom::Milli;
use kit::Kit;
use page_classes::{MILLI_PER_STUD, ROUNDING_STEPS, assert_explained, check, keyed, page_rows, rounded, within};
use pysource::PySource;
use seoul_core::decode::read_section;
use seoul_core::finishes::Finishes;
use seoul_core::rows::names::SIGN_PLATE;
use seoul_core::rows::{Cell, Part, Ref, RowKey};
use seoul_core::{ElementId, ElementRows};
use seoul_site::consts::base::kit_reads::{BRASS_LINE_PATH, COPLANAR_SET_PATH};
use seoul_site::consts::entry;
use seoul_site::facts::{Face, FillFacts, PieceRow, PlateOpening};
use seoul_site::fills::entry::paving::EntryFrame;
use seoul_site::fills::entry::{marks, paving, totem};
use seoul_site::fills::lawn::strips;
use seoul_site::fills::out::Out;
use seoul_site::fills::plaza;
use seoul_site::fills::plaza::slab::{ENTRY_PLACEMENT, LAWN_PLACEMENT, PLAZA_PLACEMENT, Rules, Slab, lay};
use seoul_site::inputs;
use seoul_site::names::ids::{self, HEADS, NE_STAIR, OPENINGS};
use seoul_site::names::kinds::{ENTRY, LAWN, PLAZA};
use seoul_site::names::rows::finish::{F_BRASS, SIGN_FONT};
use seoul_site::names::rows::{house_source, role};
use seoul_site::oracle::{OracleKey, OracleRow, PAGES, PageOracle, SECTION, compare, family_of};
use seoul_site::primaries::frame::{FrameInputs, frame};
use seoul_site::primaries::head::{head, solids};
use seoul_site::primaries::opening::opening;
use seoul_site::primaries::plate::cuts;
use seoul_site::primaries::view::{SiteView, ViewInputs};
use site_view::{footprints, repo, site_view};

/// The page's places (`seoul_plan.DIGITS`): a piece's place compares at this.
const PAGE_DIGITS: i32 = 3;

/// The rules of the view, with the repo's Kit.Detail values.
fn rules_of(s: &SiteView) -> Rules {
    let kit = Kit::load(&repo()).unwrap();
    Rules::new(
        &s.facts.district,
        kit.number(&COPLANAR_SET_PATH).unwrap(),
        kit.number(&BRASS_LINE_PATH).unwrap(),
    )
}

/// The element `kind.role` that `slabs` (and `signs`, by slab index) write under `role` and `placement`, compacted.
fn built(
    kind: &str,
    role: &str,
    placement: &str,
    slabs: &[Slab],
    signs: &[(usize, &'static str, &'static str)],
) -> ElementRows {
    let mut out = Out::new(ElementId::of(ids::SECTION, kind, role).unwrap());
    let at = lay(&mut out, role, placement, slabs).unwrap();
    for &(i, face, text) in signs {
        out.writer()
            .sign(Ref::Local(at[i]), face, text, SIGN_FONT, F_BRASS, SIGN_PLATE)
            .unwrap();
    }
    let swatches = Finishes::load(&repo()).unwrap();
    out.finish(FillFacts::default(), &swatches).unwrap().rows
}

/// The repo's facts with Below's north-east stair where the page was laid on it: moved by the page's frame kerbs
/// south and west of its head (each strip's inner edge is the head's edge less a joint) against the head the builds
/// make.
fn page_inputs() -> ViewInputs {
    let repo = repo();
    let district = inputs::district::from_repo(&repo).unwrap();
    let block = inputs::district_block::from_repo(&repo).unwrap();
    let archive = inputs::archive::from_repo(&repo).unwrap();
    let mut below: Vec<PlateOpening> = inputs::openings::from_repo(&repo).unwrap();
    let fps = footprints(&repo);
    let solid = solids(&fps, &archive.columns);
    let ne = below.iter_mut().find(|o| o.key == NE_STAIR.key).unwrap();
    let now = head(ne, &solid, district.joint).unwrap();
    let kerbs = keyed(&page_rows(), role::KERB);
    // The page's kerb strip along the head's south (axis 1) or west (axis 0) side: its inner edge, nearest the head's
    // edge less a joint, among the strips running across that axis over the head.
    let inner = |axis: usize| {
        let (across, want) = (1 - axis, now.rect[axis] - district.joint);
        kerbs
            .rows
            .values()
            .flatten()
            .filter(|r| r.angles[0].0 == 0 && r.size[across].0 > r.size[axis].0)
            .filter(|r| (now.rect[across]..=now.rect[across + 2]).contains(&r.centre[across].to_f64()))
            .map(|r| r.centre[axis].to_f64() + r.size[axis].to_f64() / 2.0)
            .min_by(|a, b| (a - want).abs().total_cmp(&(b - want).abs()))
            .unwrap()
    };
    let shift = [0, 1].map(|axis| inner(axis) + district.joint - now.rect[axis]);
    for axis in [0, 1] {
        ne.rect[axis] += shift[axis];
        ne.rect[axis + 2] += shift[axis];
    }
    let along = match ne.door {
        Some(Face::W | Face::E) => shift[1],
        _ => shift[0],
    };
    ne.span = ne.span.map(|[a, b]| [a + along, b + along]);
    println!("north-east stair moved {:.3}, {:.3}", shift[0], shift[1]);
    let openings: Vec<Option<PlateOpening>> = OPENINGS
        .into_iter()
        .map(|o| opening(o, &below, &archive, &district, &block, &fps).unwrap())
        .collect();
    let heads: Vec<_> = HEADS
        .into_iter()
        .map(|h| {
            let k = OPENINGS.iter().position(|o| *o == h).unwrap();
            openings[k].as_ref().map(|o| head(o, &solid, district.joint).unwrap())
        })
        .collect();
    let built: Vec<_> = heads.iter().flatten().cloned().collect();
    let (frame, _) = frame(&FrameInputs {
        district: &district,
        block: &block,
        archive: &archive,
        openings: &below,
        footprints: &fps,
        columns: &archive.columns,
        heads: &built,
    })
    .unwrap();
    let plate = cuts(&block, &below);
    ViewInputs {
        district,
        block,
        archive,
        frame,
        plate,
        footprints: fps,
        openings,
        heads,
    }
}

#[test]
fn the_plaza_courses_match_the_page() {
    let s = SiteView::assemble(page_inputs()).unwrap();
    let rules = rules_of(&s);
    let page = page_rows();
    let mut all = Vec::new();
    for key in ids::PLAZA_COURSES {
        let (role, slabs) = plaza::layout(key, &s, &rules).unwrap();
        all.push(check(&page, role, &built(PLAZA, role, PLAZA_PLACEMENT, &slabs, &[])));
    }
    assert_explained(&all);
}

#[test]
fn the_lawn_matches_the_page() {
    let s = SiteView::assemble(page_inputs()).unwrap();
    let rules = rules_of(&s);
    let slabs = strips::lawn(&s, &rules).unwrap();
    let e = built(LAWN, role::LAWN, LAWN_PLACEMENT, &slabs, &[]);
    assert_explained(&[check(&page_rows(), role::LAWN, &e)]);
}

#[test]
fn the_entry_parts_equal_the_page() {
    let s = site_view(&repo());
    let rules = rules_of(&s);
    let f = EntryFrame::new(&s, &rules);
    let page = page_rows();
    let mut parts = vec![
        (role::ENTRY_PAVING, paving::paving(&f, &rules), Vec::new()),
        (role::ENTRY_BORDER, marks::borders(&f, &rules), Vec::new()),
        (role::ENTRY_AXIS, marks::axis(&f, &rules), Vec::new()),
        (role::ENTRY_INLAY, marks::wordmark(&f, &rules), Vec::new()),
    ];
    let landmarks: Vec<_> = s
        .facts
        .footprints
        .iter()
        .map(|fp| (fp.tower, fp.centroid().unwrap()))
        .collect();
    let t = totem::totem(&f, &rules, &landmarks).unwrap();
    let signs: Vec<_> = t
        .iter()
        .enumerate()
        .filter_map(|(i, p)| p.sign.map(|(face, text)| (i, face, text)))
        .collect();
    parts.push((role::ENTRY_TOTEM, t.into_iter().map(|p| p.slab).collect(), signs));
    for (role, slabs, signs) in &parts {
        let c = check(&page, role, &built(ENTRY, role, ENTRY_PLACEMENT, slabs, signs));
        assert_eq!((c.rounded, c.hidden, c.unexplained.len()), (0, 0, 0), "{role}");
    }
}

fn place(p: &PieceRow) -> [i64; 3] {
    p.at.map(|v| (geom::pymath::pyround(v, PAGE_DIGITS) * MILLI_PER_STUD).round() as i64)
}

#[test]
fn the_bollards_across_the_boulevards_end_match_the_page() {
    let s = site_view(&repo());
    let built = paving::bollards(&EntryFrame::new(&s, &rules_of(&s)));
    let o = PageOracle::load(&repo()).unwrap();
    let x = place(&built[0])[0];
    let mut page: Vec<[i64; 3]> = o
        .pieces()
        .iter()
        .filter(|p| p.kind == built[0].kind && place(p)[0] == x)
        .map(place)
        .collect();
    let mut got: Vec<[i64; 3]> = built.iter().map(place).collect();
    page.sort_unstable();
    got.sort_unstable();
    println!("bollards: page {}, built {}", page.len(), got.len());
    assert_eq!(page, got);
}

#[test]
fn the_entry_values_match_their_python() {
    let src = PySource::load(&repo(), entry::ENTRY_PY).unwrap();
    for n in &entry::NUMBERS {
        assert_eq!(src.number(n.name, &[]).unwrap(), n.value, "{}", n.name);
    }
}

#[test]
fn a_row_one_step_off_is_rounded_and_a_row_inside_another_is_within() {
    let page = page_rows();
    let k = keyed(&page, role::ENTRY_AXIS);
    let row = k.rows.values().next().unwrap()[0].clone();
    let mut moved = row.clone();
    moved.centre[0] = Milli(moved.centre[0].0 + ROUNDING_STEPS);
    assert!(rounded(&row, &moved));
    moved.centre[0] = Milli(moved.centre[0].0 + ROUNDING_STEPS);
    assert!(!rounded(&row, &moved));
    let part = page.parts.iter().find(|p| OracleRow::from(*p) == row).unwrap();
    assert!(within(&row, part));
    let mut out = row.clone();
    out.centre[2] = Milli(out.centre[2].0 + out.size[2].0);
    assert!(!within(&out, part));
}
