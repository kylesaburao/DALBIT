//! The move's junction (`game::junction`, brief 66) on GUST as the port builds it (its fixture's `seedStart`, placed on
//! its site), lowered as the run lowers it (the element map with the show's runs, the chamfer lines cut at Kit's
//! sample) with the switch off and on: off, the warm junction prism is lowered hollow; on, it is replaced by
//! `JunctionGlazing` and writes no row, every other piece keeps its rows, and only J's mullions move. The package
//! makes no row off, none on (no class makes a part yet), and with the switch on needs the building's plate. The show
//! is safe: with the switch on no row of a show run's element changes (GUST's junction roof lip, html 841, and its
//! chamfer lines, html 777) and the package writes none there. The ground level reads the switch too: on, the warm
//! prism is no hollow study prism, and the junction storey keeps its reserved volume.
//!
//! **The frame proof:** with the switch on, the table's 134 study rows (`game::junction::table`, phase `fixed`) taken
//! to the plan through `game::junction::frame` are tiled by the crate's own lowered boxes of those study pieces within
//! a lattice step: one box a row, but the mid ring's and its line's chamfer faces, cut in two, and the ring line's
//! boxes, which run past the table's ends into the crate's corner mitres.
//!
//! Run: `cargo test -p seoul-facades --test game_junction` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod ground_support;
mod support;

use std::sync::OnceLock;

use geom::Vec3;
use geom::lattice::MILLI;
use ground_support::{Built, built, places, repo, storey};
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Shape;
use seoul_facades::FacadeError;
use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::ground::check::{corners, is_junction_glow};

use seoul_facades::game::ground::{Ground, Inputs, JUNCTION, StudyChange, layout_switched};
use seoul_facades::game::junction::keys::{ClassId, Phase};
use seoul_facades::game::junction::table::table;
use seoul_facades::game::junction::{JunctionInputs, NO_PLATE, Switch, frame, junction};
use seoul_facades::game::show::{ShowKit, ShowOut, ShowRole, chamfer_sample, show_sampled};
use seoul_facades::keep::plate::PlateValues;
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::solid::Solid;
use seoul_facades::lower::{Coplanar, Family, GameObject, Lowered, MapOutcome, PartRow, lower_switched};
use seoul_facades::names::{Builder, Helper, Mat};
use seoul_facades::study::PieceTag;
use seoul_facades::study::gust::sites::junction as sites;
use seoul_towerkit::values::face_kit;

/// GUST built once, with its show and element map as the run makes them.
struct Gust {
    b: Built,
    show: ShowOut,
    map: ElementMap,
    coplanar: Coplanar,
}

fn gust() -> &'static Gust {
    static GUST: OnceLock<Gust> = OnceLock::new();
    GUST.get_or_init(|| {
        let b = built(TowerKey::Gust);
        let kit = Kit::load(&repo()).unwrap();
        let shown = ShowKit {
            roles: ShowRole::ALL,
            chamfer_sample: chamfer_sample(&face_kit(&kit).unwrap()),
        };
        let show = show_sampled(&b.t, &b.t.prims, &b.place, &shown).unwrap();
        let mut map = ElementMap::of(b.place.tower, &b.t, &b.t.prims).unwrap();
        map.assign_runs(&show).unwrap();
        let coplanar = Coplanar::read(&kit).unwrap().0;
        Gust { b, show, map, coplanar }
    })
}

/// GUST lowered with the switch `glazing`, once each.
fn lowered(glazing: Switch) -> &'static Lowered {
    static OFF: OnceLock<Lowered> = OnceLock::new();
    static ON: OnceLock<Lowered> = OnceLock::new();
    let cell = if glazing.is_on() { &ON } else { &OFF };
    cell.get_or_init(|| {
        let g = gust();
        let kit = Kit::load(&repo()).unwrap();
        let sample = chamfer_sample(&face_kit(&kit).unwrap());
        lower_switched(
            &g.b.t,
            &g.b.t.prims,
            &g.b.place,
            &|mat: Mat| finish(mat, g.b.place.tower),
            &|tag: &PieceTag| g.map.element_of(tag),
            &[],
            g.coplanar,
            Some(sample),
            &[],
            &[],
            glazing,
        )
        .unwrap()
    })
}

/// The warm junction prism's tag.
fn glow_tag() -> PieceTag {
    gust().b.t.prims.iter().find(|p| is_junction_glow(p)).unwrap().tag()
}

#[test]
fn on_the_warm_prism_is_replaced_and_writes_no_row() {
    let glow = glow_tag();
    let rows_of = |l: &Lowered| l.rows.values().flatten().filter(|r| r.tag == glow).count();
    assert!(
        rows_of(lowered(Switch::Off)) > 0,
        "off, the warm prism is lowered hollow"
    );
    assert_eq!(rows_of(lowered(Switch::On)), 0, "on, the warm prism writes no row");
    let off = &lowered(Switch::Off).report;
    let on = &lowered(Switch::On).report;
    assert!(!off.families.contains_key(&Family::JunctionGlow));
    let line = &on.families[&Family::JunctionGlow];
    assert_eq!(line.outcome, MapOutcome::Replaced(GameObject::JunctionGlazing));
    assert_eq!((line.pieces, line.parts), (1, 0));
    assert_eq!(off.families[&Family::Hollow].pieces, 1);
    assert!(!on.families.contains_key(&Family::Hollow));
}

/// J's mullions (html 850): the one study piece whose rows the switch moves. Off, 8 of the 54 stand 0.04 short at the
/// top or foot (one at both), 90.96 or 90.92 tall: `lower::set_back` orders a mullion's end and the warm panel's in one
/// plane by depth with an exact compare, both 91 deep, so float noise from the turned frames, not the "equal depth:
/// the later finish key yields" rule, decides it, and those 8 yield to a panel face that itself yields (two sets). On,
/// the panels are gone and every mullion is 91 tall, as the table has it (the frame proof).
const MULLIONS: u32 = 850;

/// On, every other piece keeps its rows: the same pieces' rows in every element, in order, and only the mullions'
/// moved ([`MULLIONS`]).
#[test]
fn on_every_other_piece_keeps_its_rows() {
    let glow = glow_tag();
    let (off, on) = (lowered(Switch::Off), lowered(Switch::On));
    let mut moved = Vec::new();
    for (id, rows) in &off.rows {
        let kept: Vec<&PartRow> = rows.iter().filter(|r| r.tag != glow).collect();
        let now: Vec<&PartRow> = on.rows.get(id).map_or(&[][..], Vec::as_slice).iter().collect();
        let tags = |v: &[&PartRow]| v.iter().map(|r| r.tag).collect::<Vec<_>>();
        assert_eq!(tags(&kept), tags(&now), "{id}: the same pieces' rows, in order");
        moved.extend(kept.iter().zip(&now).filter(|(a, b)| a != b).map(|(a, _)| a.tag));
    }
    assert!(on.rows.keys().all(|id| off.rows.contains_key(id)), "on adds no element");
    assert!(!moved.is_empty(), "the mullions move with the warm panels gone");
    for tag in moved {
        assert_eq!(
            (tag.builder, tag.helper, tag.site),
            (Builder::Gust, Helper::Inline, MULLIONS),
            "{tag:?}"
        );
    }
}

#[test]
fn the_package_makes_no_row_yet() {
    let g = gust();
    let kit = Kit::load(&repo()).unwrap();
    let plate = PlateValues::read(&kit).unwrap().0.keep_out();
    let fixed: Vec<_> = lowered(Switch::On).rows.values().flatten().collect();
    let element_of = |tag: &PieceTag| g.map.element_of(tag);
    let inputs = |switch, plate| JunctionInputs {
        switch,
        t: &g.b.t,
        place: &g.b.place,
        element_of: &element_of,
        fixed: &fixed,
        plate,
        coplanar: g.coplanar,
    };
    let off = junction(&inputs(Switch::Off, None)).unwrap();
    assert!(off.rows.is_empty() && off.lights.is_empty() && off.signs.is_empty());
    let on = junction(&inputs(Switch::On, Some(&plate))).unwrap();
    assert!(on.rows.is_empty() && on.lights.is_empty() && on.signs.is_empty());
    assert_eq!(
        junction(&inputs(Switch::On, None)).unwrap_err(),
        FacadeError::Junction(NO_PLATE)
    );
}

/// GUST's junction roof lip (`game::show::play`'s `JUNCTION_LIP`): `T.ring('line', ...)` at html 841.
const JUNCTION_LIP: u32 = 841;

/// Show safety: with the switch on, every show run's element (the junction roof lip's among them, and the chamfer
/// lines') holds the same rows as with it off, and the package writes nothing there.
#[test]
fn on_no_show_row_changes() {
    let g = gust();
    let (off, on) = (lowered(Switch::Off), lowered(Switch::On));
    for role in ShowRole::ALL {
        assert!(g.show.runs.iter().any(|r| r.role == *role), "GUST has {role:?} runs");
    }
    let lip = g
        .show
        .runs
        .iter()
        .find(|r| {
            r.parts
                .iter()
                .any(|p| p.tag.helper == Helper::Inline && p.tag.site == JUNCTION_LIP)
        })
        .expect("a run plays the junction roof lip");
    assert!(!off.rows[&lip.element].is_empty(), "{}: the lip's rows", lip.id);
    for run in &g.show.runs {
        let rows = off.rows.get(&run.element).map_or(0, Vec::len);
        assert_eq!(
            rows,
            run.parts.len(),
            "{}: the lowering writes the run's parts in its element",
            run.id
        );
        assert_eq!(
            off.rows.get(&run.element),
            on.rows.get(&run.element),
            "{}: its rows",
            run.id
        );
    }
    let kit = Kit::load(&repo()).unwrap();
    let plate = PlateValues::read(&kit).unwrap().0.keep_out();
    let fixed: Vec<_> = on.rows.values().flatten().collect();
    let element_of = |tag: &PieceTag| g.map.element_of(tag);
    let glazed = junction(&JunctionInputs {
        switch: Switch::On,
        t: &g.b.t,
        place: &g.b.place,
        element_of: &element_of,
        fixed: &fixed,
        plate: Some(&plate),
        coplanar: g.coplanar,
    })
    .unwrap();
    for run in &g.show.runs {
        assert!(
            !glazed.rows.contains_key(&run.element),
            "{}: the package writes no row",
            run.id
        );
    }
}

/// The table's study classes and the html lines of the crate's rows of each (the table's class names).
const STUDY_SITES: [(ClassId, &[u32]); 6] = [
    (ClassId::FxMullion, &[sites::MULLIONS]),
    (ClassId::FxRing, &[sites::FLOOR]),
    (ClassId::FxRingLine, &[sites::FLOOR_LINE]),
    (ClassId::FxBrace, &[sites::X_BAR_A, sites::X_BAR_B]),
    (ClassId::FxBraceLine, &[sites::X_LINE_A, sites::X_LINE_B]),
    (ClassId::FxPost, &[sites::POSTS]),
];

/// One step of the page's lattice.
const LATTICE: f64 = 1.0 / MILLI as f64;
/// Half: a half size.
const HALF: f64 = 2.0;

/// Where `points` reach along each of the solid `s`'s axes, from its centre: (least, most) per axis.
fn reach(s: &Solid, points: &[Vec3]) -> [(f64, f64); 3] {
    s.axes.map(|a| {
        points
            .iter()
            .map(|p| (*p - s.centre).dot(a))
            .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), d| (lo.min(d), hi.max(d)))
    })
}

/// The crate's rows of one table row: the crate boxes in its section (each spans the row's whole section, within a
/// lattice step) that lie along it, if their spans cover it end to end without a gap. Each lies within its length too,
/// unless the row is `mitred`, where a box may run on past an end into its mitre.
fn tiles(row: &Solid, boxes: &[Vec<Vec3>], mitred: bool) -> Option<usize> {
    let half = row.size.map(|x| x / HALF);
    let section = |r: &[(f64, f64); 3]| {
        (1..3).all(|k| (r[k].0 + half[k]).abs() <= LATTICE && (r[k].1 - half[k]).abs() <= LATTICE)
    };
    let along = |r: &[(f64, f64); 3]| {
        let within = r[0].0 >= -half[0] - LATTICE && r[0].1 <= half[0] + LATTICE;
        let meets = r[0].0 < half[0] && r[0].1 > -half[0];
        if mitred { meets } else { within }
    };
    let inside: Vec<[(f64, f64); 3]> = boxes
        .iter()
        .map(|b| reach(row, b))
        .filter(|r| section(r) && along(r))
        .collect();
    let mut spans: Vec<(f64, f64)> = inside.iter().map(|r| r[0]).collect();
    spans.sort_by(|a, b| a.0.total_cmp(&b.0));
    let mut covered = -half[0];
    for (lo, hi) in &spans {
        if *lo > covered + LATTICE {
            return None;
        }
        covered = covered.max(*hi);
    }
    (!inside.is_empty() && covered >= half[0] - LATTICE).then_some(inside.len())
}

/// The frame proof: with the switch on, every study row of the table (phase `fixed`), placed through
/// `game::junction::frame`, is tiled by the crate's lowered boxes of its class's html lines, within a lattice step:
/// one box a row, but for the mid ring and its line, whose chamfer faces the crate cuts in two at the chamfer sample,
/// and whose sixteen corner wedges (the crate's mitres, two a face) the table leaves out. The table draws each ring's
/// face at J's face's length; the crate's ring line box runs the face at its own depth (from +3.6), so it reaches past
/// each end into its mitre. Every crate box tiles one table row. So a check of the junction's pieces against the study's (b7's section 8, redone in the package's test)
/// runs against the crate's built ring rows, wedges included, never the table's 8 ring boxes.
#[test]
fn the_tables_study_rows_are_the_crates() {
    let g = gust();
    let t = table().unwrap();
    let on = lowered(Switch::On);
    let fixed: Vec<ClassId> = t
        .classes
        .iter()
        .filter(|c| c.phase == Phase::Fixed)
        .map(|c| c.id)
        .collect();
    assert_eq!(fixed, STUDY_SITES.map(|(id, _)| id), "the table's study classes");
    for (id, lines) in STUDY_SITES {
        let crate_rows: Vec<&PartRow> = on
            .rows
            .values()
            .flatten()
            .filter(|r| r.tag.builder == Builder::Gust && lines.contains(&r.tag.site))
            .collect();
        let (boxes, mitres): (Vec<&PartRow>, Vec<&PartRow>) = crate_rows.iter().partition(|r| r.shape == Shape::Box);
        let boxes: Vec<Vec<Vec3>> = boxes.iter().map(|r| corners(r)).collect();
        let rows: Vec<Solid> = t
            .pieces
            .iter()
            .filter(|p| p.class == id)
            .map(|p| frame::solid(&g.b.place, p))
            .collect();
        let cut = MITRED.contains(&id);
        let mut tiled = 0;
        for (i, row) in rows.iter().enumerate() {
            let n = tiles(row, &boxes, cut).unwrap_or_else(|| panic!("{id} row {i}: the crate's boxes don't tile it"));
            assert!(n == 1 || cut, "{id} row {i}: {n} crate boxes");
            tiled += n;
        }
        assert_eq!(tiled, boxes.len(), "{id}: every crate box tiles a table row");
        let wedges = if cut { rows.len() * MITRES_A_FACE } else { 0 };
        assert_eq!(mitres.len(), wedges, "{id}: the crate's corner mitres");
        assert!(
            mitres.iter().all(|r| r.shape == Shape::Wedge),
            "{id}: the mitres are wedges"
        );
    }
}

/// The table's study classes the crate lowers as ring segments: each face's box with a mitre wedge at each end.
const MITRED: [ClassId; 2] = [ClassId::FxRing, ClassId::FxRingLine];
/// The mitres a ring face lowers with.
const MITRES_A_FACE: usize = 2;

/// On, GUST's ground level records no hollow warm prism (the glazing replaces it), and the junction storey keeps its
/// reserved volume, the whole storey's; off, as today.
#[test]
fn on_the_ground_level_reads_no_hollow_prism() {
    let g = gust();
    let rule = storey();
    let lobby = game_park_support::values().lobby;
    let inputs = Inputs {
        places: &places()[&TowerKey::Gust],
        lobby: &lobby,
        storey: &rule,
    };
    let ground = |switch| layout_switched(&g.b.t, &g.b.bay, &g.b.place, &inputs, switch).unwrap();
    let (off, on) = (ground(Switch::Off), ground(Switch::On));
    let hollow = |c: &&StudyChange| matches!(c, StudyChange::Hollow { .. });
    assert_eq!(off.changes.iter().filter(hollow).count(), 1, "off: the hollow prism");
    assert_eq!(on.changes.iter().filter(hollow).count(), 0, "on: none");
    let reserved = |gr: &Ground| gr.stops.iter().find(|s| s.floor == JUNCTION).cloned();
    assert!(reserved(&on).is_some(), "on: the storey's reserved volume");
    assert_eq!(reserved(&off), reserved(&on), "the same volume");
}
