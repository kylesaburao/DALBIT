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

#[path = "support/site_view.rs"]
mod site_view;

use std::collections::BTreeMap;

use geom::Milli;
use kit::Kit;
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
/// A page number's lattice steps per stud.
const MILLI_PER_STUD: f64 = 1000.0;
/// A rounded input moves a part's centre or angle by at most this many lattice steps, and its size by twice it (both
/// ends).
const ROUNDING_STEPS: i64 = 1;

/// The rules of the view, with the repo's Kit.Detail values.
fn rules_of(s: &SiteView) -> Rules {
    let kit = Kit::load(&repo()).unwrap();
    Rules::new(
        &s.facts.district,
        kit.number(&COPLANAR_SET_PATH).unwrap(),
        kit.number(&BRASS_LINE_PATH).unwrap(),
    )
}

/// A role's parts keyed by their Meta and family (the oracle's key, read from each part's own Meta and model), and
/// each of those parts' signs (its row and the sign's cells past the part).
#[derive(Debug, Default, PartialEq)]
struct Keyed {
    rows: BTreeMap<OracleKey, Vec<OracleRow>>,
    signs: Vec<(OracleRow, Vec<Cell>)>,
}

/// The parts of `e` whose Meta is the house role `role`'s.
fn keyed(e: &ElementRows, role: &str) -> Keyed {
    let mut out = Keyed::default();
    let mut by_index = BTreeMap::new();
    let at = |i: u32| usize::try_from(i).ok().and_then(|i| i.checked_sub(1));
    for (i, p) in e.parts.iter().enumerate() {
        let meta = at(p.meta).and_then(|m| e.meta.get(m)).unwrap();
        if meta.component != role || meta.source_id != house_source(role) {
            continue;
        }
        let Ref::Local(m) = &p.model else {
            panic!("a {role} part with no model of its own");
        };
        let k = OracleKey {
            source_id: meta.source_id.clone(),
            component: meta.component.clone(),
            placement: meta.placement.clone(),
            family: family_of(&e.models[at(*m).unwrap()].name).to_owned(),
        };
        let row = OracleRow::from(p);
        out.rows.entry(k).or_default().push(row.clone());
        by_index.insert(u32::try_from(i + 1).unwrap(), row);
    }
    for list in out.rows.values_mut() {
        list.sort();
    }
    for r in e.rows(RowKey::Signs) {
        if let Some(Cell::Ref(Ref::Local(i))) = r.first()
            && let Some(row) = by_index.get(i)
        {
            out.signs.push((row.clone(), r[1..].to_vec()));
        }
    }
    out.signs.sort();
    out
}

/// The committed Site page's rows.
fn page_rows() -> ElementRows {
    read_section(&repo().join(PAGES), SECTION).unwrap().rows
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

/// Whether `inner` lies wholly inside the box `outer` (plan corners and z range).
fn within(inner: &OracleRow, outer: &Part) -> bool {
    let (c, s, a) = (outer.centre_f64(), outer.size_f64(), outer.angles_f64()[0].to_radians());
    let ic = inner.centre.map(Milli::to_f64);
    let is = inner.size.map(Milli::to_f64);
    let ia = inner.angles[0].to_f64().to_radians();
    let slack = 1.0 / MILLI_PER_STUD;
    let corners = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)].map(|(su, sv)| {
        let (u, v) = (su * is[0] / 2.0, sv * is[1] / 2.0);
        (ic[0] + u * ia.cos() - v * ia.sin(), ic[1] + u * ia.sin() + v * ia.cos())
    });
    let plan = corners.iter().all(|(x, y)| {
        let (dx, dy) = (x - c[0], y - c[1]);
        let (u, v) = (dx * a.cos() + dy * a.sin(), -dx * a.sin() + dy * a.cos());
        u.abs() <= s[0] / 2.0 + slack && v.abs() <= s[1] / 2.0 + slack
    });
    plan && c[2] - s[2] / 2.0 <= ic[2] - is[2] / 2.0 + slack && ic[2] + is[2] / 2.0 <= c[2] + s[2] / 2.0 + slack
}

/// Whether two rows differ by at most a rounded input's move ([`ROUNDING_STEPS`]) and agree on the rest.
fn rounded(a: &OracleRow, b: &OracleRow) -> bool {
    let near = |x: &[Milli; 3], y: &[Milli; 3], steps: i64| (0..3).all(|i| (x[i].0 - y[i].0).abs() <= steps);
    a.shape == b.shape
        && a.finish == b.finish
        && a.flags == b.flags
        && near(&a.centre, &b.centre, ROUNDING_STEPS)
        && near(&a.size, &b.size, 2 * ROUNDING_STEPS)
        && near(&a.angles, &b.angles, ROUNDING_STEPS)
}

/// What a role's comparison found.
#[derive(Debug, Default)]
struct Classes {
    same: usize,
    rounded: usize,
    hidden: usize,
    unexplained: Vec<String>,
}

/// The role's keys, rows and signs on the page against the build's, each difference classed (module doc).
fn check(page: &ElementRows, role: &str, built: &ElementRows) -> Classes {
    let (p, b) = (keyed(page, role), keyed(built, role));
    let others: Vec<&Part> = page
        .parts
        .iter()
        .filter(|q| page.meta[q.meta as usize - 1].component != role)
        .collect();
    let mut keys: Vec<&OracleKey> = p.rows.keys().chain(b.rows.keys()).collect();
    keys.sort();
    keys.dedup();
    let mut out = Classes::default();
    for k in keys {
        let pr = p.rows.get(k).map_or(&[][..], Vec::as_slice);
        let br = b.rows.get(k).map_or(&[][..], Vec::as_slice);
        let d = compare(pr, br);
        println!(
            "{role} {}/{}: page {}, built {}, same {}",
            k.placement,
            k.family,
            pr.len(),
            br.len(),
            d.same
        );
        out.same += d.same;
        let mut extra = d.extra.clone();
        for m in &d.missing {
            match extra.iter().position(|e| rounded(m, e)) {
                Some(i) => {
                    extra.remove(i);
                    out.rounded += 1;
                }
                None => out
                    .unexplained
                    .push(format!("{role} {}/{} missing {m:?}", k.placement, k.family)),
            }
        }
        for e in extra {
            if others.iter().any(|q| within(&e, q)) {
                out.hidden += 1;
            } else {
                out.unexplained
                    .push(format!("{role} {}/{} extra {e:?}", k.placement, k.family));
            }
        }
    }
    if p.signs != b.signs {
        out.unexplained.push(format!("{role}: signs differ"));
    }
    println!(
        "{role}: same {}, rounded {}, hidden across elements {}, unexplained {}",
        out.same,
        out.rounded,
        out.hidden,
        out.unexplained.len()
    );
    out
}

fn assert_explained(all: &[Classes]) {
    let bad: Vec<&String> = all.iter().flat_map(|c| &c.unexplained).collect();
    assert!(
        bad.is_empty(),
        "{} unexplained:\n{}",
        bad.len(),
        bad.iter().take(20).map(|s| s.as_str()).collect::<Vec<_>>().join("\n")
    );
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
