//! The move's junction (`game::junction`, brief 66) on GUST as the port builds it (its fixture's `seedStart`, placed on
//! its site), lowered as the run lowers it (the element map with the show's runs, the chamfer lines cut at Kit's
//! sample) with the switch off and on: off, the warm junction prism is lowered hollow; on, it is replaced by
//! `JunctionGlazing` and writes no row, every other piece keeps its rows, and only J's mullions move. The package
//! makes no row off and with the switch on needs the building's plate; on, it makes every built row of the table
//! (section 5's counts by key, each key its own element), each with its class's finish, flags and layer, and each its
//! table row through `game::junction::frame`, standing on the slab's declared seat, whose faces `towers.coplanar` hides
//! and no other; and no lit room or window detail stands in J's band (brief 66 answer 23). The show is safe: with the
//! switch on no row of a show run's element changes (GUST's junction roof lip, html 841, and its chamfer lines, html
//! 777) and the package writes none there. The ground level reads the switch too: on, the warm prism is no hollow study
//! prism, and the junction storey keeps its reserved volume.
//!
//! **The hall's switch** (`game::hall::HALL`): with the hall off the package's output is byte for byte today's (its
//! digest, taken before the hall's changes); with it on, the N and S bays lose the rows the hall's balcony openings cut
//! and take its sub-mullions, last in their elements, and the ceiling hangs the lights its east columns take out no
//! more.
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

use std::collections::{BTreeMap, BTreeSet};
use std::sync::OnceLock;

use ::checks::Outcome;
use geom::Vec3;
use geom::lattice::MILLI;
use ground_support::{Built, built, places, repo, storey};
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::FacadeError;
use seoul_facades::checks::coplanar::{COUNT_TEXTURED_SAME_FINISH, Looks, coplanar_seated};
use seoul_facades::checks::{Values, element as check_element};
use seoul_facades::game::elements::{ElementMap, Slot, model_name};
use seoul_facades::game::glazing::glazed as window_detail;
use seoul_facades::game::ground::check::{corners, is_junction_glow};
use seoul_facades::game::rooms::rooms;
use seoul_facades::game::{DetailInputs, GameOut};

use seoul_facades::game::ground::{Ground, Inputs, JUNCTION, StudyChange, layout_switched};
use seoul_facades::game::hall::keys::{ClassId as HallClass, HallKey};
use seoul_facades::game::hall::table::table as hall_table;
use seoul_facades::game::junction::keys::{ClassId, Face, Group, JunctionKey, Phase};
use seoul_facades::game::junction::table::{Piece, table};
use seoul_facades::game::junction::{
    Ctx, ELEMENT_KIND, ELEMENT_T, JunctionInputs, NO_PLATE, Package, Switch, frame, group_b, junction, seats,
    table_parts,
};
use seoul_facades::game::show::{ShowKit, ShowOut, ShowRole, chamfer_sample, show_sampled};
use seoul_facades::keep::Junction;
use seoul_facades::keep::plate::PlateValues;
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::solid::Solid;
use seoul_facades::lower::{Coplanar, Family, GameObject, Lowered, MapOutcome, PartRow, lower_switched};
use seoul_facades::names::{Builder, ElementId, Helper, Mat};
use seoul_facades::study::PieceTag;
use seoul_facades::study::gust::sites::junction as sites;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::rooms::lit_textures;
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

/// GUST's junction under the move: the package's output with the switch on, against every row the lowering made.
fn glazed() -> &'static GameOut {
    static GLAZED: OnceLock<GameOut> = OnceLock::new();
    GLAZED.get_or_init(|| {
        let g = gust();
        let plate = plate();
        let fixed: Vec<_> = lowered(Switch::On).rows.values().flatten().collect();
        let element_of = |tag: &PieceTag| g.map.element_of(tag);
        junction(&inputs(Switch::On, &element_of, &fixed, Some(&plate))).unwrap()
    })
}

/// The building's plate, Kit's.
fn plate() -> Junction {
    let kit = Kit::load(&repo()).unwrap();
    PlateValues::read(&kit).unwrap().0.keep_out()
}

/// The package's inputs on GUST.
fn inputs<'a>(
    switch: Switch,
    element_of: &'a dyn Fn(&PieceTag) -> ElementId,
    fixed: &'a [&'a PartRow],
    plate: Option<&'a Junction>,
) -> JunctionInputs<'a> {
    let g = gust();
    JunctionInputs {
        switch,
        t: &g.b.t,
        place: &g.b.place,
        element_of,
        fixed,
        plate,
        coplanar: g.coplanar,
        hall: Switch::Off,
    }
}

/// Each key's rows, b7's section 5 with the doorways in: a chamfer's bays lose the 15 rows its doorway replaces.
const KEY_ROWS: [(Group, Face, usize); 32] = [
    (Group::Bay, Face::N, 423),
    (Group::Bay, Face::S, 423),
    (Group::Bay, Face::E, 309),
    (Group::Bay, Face::W, 309),
    (Group::Bay, Face::NE, 66),
    (Group::Bay, Face::NW, 66),
    (Group::Bay, Face::SW, 66),
    (Group::Bay, Face::SE, 66),
    (Group::Braces, Face::N, 18),
    (Group::Braces, Face::S, 18),
    (Group::Braces, Face::E, 18),
    (Group::Braces, Face::W, 18),
    (Group::Posts, Face::N, 14),
    (Group::Posts, Face::S, 14),
    (Group::Posts, Face::E, 10),
    (Group::Posts, Face::W, 10),
    (Group::Posts, Face::NE, 4),
    (Group::Posts, Face::NW, 4),
    (Group::Posts, Face::SW, 4),
    (Group::Posts, Face::SE, 4),
    (Group::Ceiling, Face::N, 100),
    (Group::Ceiling, Face::S, 71),
    (Group::Ceiling, Face::W, 155),
    (Group::Ceiling, Face::E, 65),
    (Group::Ceiling, Face::NE, 6),
    (Group::Ceiling, Face::NW, 5),
    (Group::Ceiling, Face::SW, 5),
    (Group::Ceiling, Face::SE, 5),
    (Group::Door, Face::NE, NE_DOOR),
    (Group::Door, Face::NW, 50),
    (Group::Door, Face::SW, 50),
    (Group::Door, Face::SE, 50),
];
/// The NE doorway's rows: its tree's side stops short (option (c), section 9).
const NE_DOOR: usize = 49;
/// Every row: 2,336 built now and 139 net for the doorways (section 0 item 6).
const ALL_ROWS: usize = 2_475;

/// A key's element as the module doc gives it.
fn element(group: Group, face: Face) -> ElementId {
    ElementId::new(
        TowerKey::Gust,
        ELEMENT_KIND,
        group_b(group),
        u32::try_from(face.edge()).unwrap(),
        ELEMENT_T,
    )
}

/// The sha256 of the package's output with the hall off as the junction made it before the hall's changes (b6's
/// junction at 0493386fd), over its `Debug` text: every element's rows, the bay elements among them, and its lights,
/// each light's face blank as that junction left it.
const TODAYS_DIGEST: &str = "092bcea0f154c31506228fcb70e715d13ac2da3f01dec07b64a5be98b195176b";

/// Catches any change to today's junction while the hall is off: with the hall off, the package's output is byte for
/// byte today's ([`TODAYS_DIGEST`]). Each light's face is blanked before the digest: `game::light_face` now aims
/// every kit light's face from its host's lowered frame, so faces legitimately differ from b6's, and the digest stays
/// anchored there to keep proving the hall is switch-gated (nothing else moves with the hall off). `game_light_faces`
/// pins the faces.
#[test]
fn with_the_hall_off_the_output_is_todays() {
    let mut out = glazed().clone();
    for light in out.lights.values_mut().flatten() {
        light.face.clear();
    }
    assert_eq!(support::sha256_hex(format!("{out:?}").as_bytes()), TODAYS_DIGEST);
}

/// Catches the hall's changes leaking or missing: with the hall on, the N and S bay elements each lose the rows the
/// hall's balcony openings cut there and take the hall's sub-mullions keyed there, last in the element; every other
/// element keeps its count; and the ceiling hangs the lights the hall's east columns take out no more.
#[test]
fn with_the_hall_on_the_bays_take_its_cut_and_its_sub_mullions() {
    let g = gust();
    let plate = plate();
    let fixed: Vec<_> = lowered(Switch::On).rows.values().flatten().collect();
    let element_of = |tag: &PieceTag| g.map.element_of(tag);
    let on = junction(&JunctionInputs {
        hall: Switch::On,
        ..inputs(Switch::On, &element_of, &fixed, Some(&plate))
    })
    .unwrap();
    let (t, hall) = (table().unwrap(), hall_table().unwrap());
    let off = glazed();
    assert_eq!(on.rows.keys().collect::<Vec<_>>(), off.rows.keys().collect::<Vec<_>>());
    let sub = hall.class(HallClass::FacadeSub).unwrap();
    for (id, rows) in &off.rows {
        let key_of = |k: JunctionKey| matches!(k, JunctionKey::Element { group, face } if element(group, face) == *id);
        let cut = hall.facade_cut.iter().filter(|c| key_of(t.pieces[c.row].key)).count();
        let subs: Vec<_> = hall
            .pieces
            .iter()
            .filter(|p| p.class == HallClass::FacadeSub && matches!(p.key, HallKey::Facade(k) if key_of(k)))
            .collect();
        let made = &on.rows[id];
        assert_eq!(made.len(), rows.len() - cut + subs.len(), "{id}");
        for row in &made[made.len() - subs.len()..] {
            assert_eq!(
                (&row.part.finish, row.flags),
                (&sub.finish, sub.flags),
                "{id}: a hall sub-mullion last"
            );
        }
    }
    let count = |out: &GameOut| out.lights.values().map(Vec::len).sum::<usize>();
    assert_eq!(count(&on), count(off) - hall.lights_out.len());
}

/// Off the package makes nothing, and on it needs the plate.
#[test]
fn off_nothing_and_on_the_plate_is_needed() {
    let g = gust();
    let fixed: Vec<_> = lowered(Switch::On).rows.values().flatten().collect();
    let element_of = |tag: &PieceTag| g.map.element_of(tag);
    let off = junction(&inputs(Switch::Off, &element_of, &fixed, None)).unwrap();
    assert!(off.rows.is_empty() && off.lights.is_empty() && off.signs.is_empty());
    assert_eq!(
        junction(&inputs(Switch::On, &element_of, &fixed, None)).unwrap_err(),
        FacadeError::Junction(NO_PLATE)
    );
}

/// Catches a dropped, doubled or misfiled row and a replaced row still built: on, each key's element holds section 5's
/// count (the NE doorway 49), 2,475 in all, and no other element; each id reads back, names its own Model and is no
/// element the lowering already writes.
#[test]
fn on_each_key_holds_its_rows() {
    let out = glazed();
    let expected: BTreeMap<ElementId, usize> = KEY_ROWS.iter().map(|&(g, f, n)| (element(g, f), n)).collect();
    assert_eq!(expected.len(), KEY_ROWS.len(), "one element a key");
    let got: BTreeMap<ElementId, usize> = out.rows.iter().map(|(id, rows)| (*id, rows.len())).collect();
    assert_eq!(got, expected, "each key's rows");
    assert_eq!(got.values().sum::<usize>(), ALL_ROWS);
    assert_eq!(got[&element(Group::Door, Face::NE)], NE_DOOR);
    let lowered_ids = &lowered(Switch::On).rows;
    let mut names = BTreeSet::new();
    for id in expected.keys() {
        assert_eq!(id.to_string().parse::<ElementId>(), Ok(*id), "{id} reads back");
        assert!(
            names.insert(model_name(&Slot::of_id(id)).unwrap()),
            "{id}: its own Model"
        );
        assert!(!lowered_ids.contains_key(id), "{id}: not the lowering's");
    }
}

/// The table's built rows of `id`'s key, in the table's order.
fn table_rows(id: &ElementId) -> Vec<&'static Piece> {
    let t = table().unwrap();
    let (group, face) = KEY_ROWS
        .iter()
        .map(|&(g, f, _)| (g, f))
        .find(|&(g, f)| element(g, f) == *id)
        .unwrap();
    t.built_for(Switch::Off)
        .unwrap()
        .filter(|p| p.key == JunctionKey::Element { group, face })
        .collect()
}

/// Catches a row with another class's look or play: on, every row (in its element, in the table's order) has its
/// table row's class's finish and flags and the warm prism's tag, and every package's part its class's layer; every
/// built class is made by one package.
#[test]
fn on_every_row_takes_its_class_map() {
    let t = table().unwrap();
    let glow = glow_tag();
    for (id, rows) in &glazed().rows {
        let pieces = table_rows(id);
        assert_eq!(rows.len(), pieces.len(), "{id}");
        for (i, (row, piece)) in rows.iter().zip(&pieces).enumerate() {
            let class = t.class(piece.class).unwrap();
            assert_eq!(row.part.finish, class.finish, "{id} row {i}: {} finish", piece.class);
            assert_eq!(Some(row.flags), class.flags, "{id} row {i}: {} flags", piece.class);
            assert_eq!(row.part.tag, glow, "{id} row {i}: the warm prism's tag");
            assert_eq!(row.name, None, "{id} row {i}");
        }
    }
    let g = gust();
    let prim = g.b.t.prims.iter().find(|p| is_junction_glow(p)).unwrap();
    let plate = plate();
    let element_of = |tag: &PieceTag| g.map.element_of(tag);
    let inputs = inputs(Switch::On, &element_of, &[], Some(&plate));
    let ctx = Ctx {
        inputs: &inputs,
        glow: prim,
        home: g.map.element_of(&glow),
        plate: &plate,
    };
    let mut made = 0;
    for package in PACKAGES {
        for part in table_parts(&ctx, package).unwrap() {
            assert_eq!(Package::of(part.class), Some(package), "{}", part.class);
            assert_eq!(
                Some(part.layer),
                t.class(part.class).unwrap().layer,
                "{} layer",
                part.class
            );
            made += 1;
        }
    }
    assert_eq!(made, t.built_for(Switch::Off).unwrap().count(), "every built row, once");
    for c in &t.classes {
        assert_eq!(
            Package::of(c.id).is_none(),
            c.phase == Phase::Fixed,
            "{}: a package off the study",
            c.id
        );
    }
}

/// The class packages.
const PACKAGES: [Package; 6] = [
    Package::Bays,
    Package::KerbHead,
    Package::Posts,
    Package::Braces,
    Package::Ceiling,
    Package::Doorways,
];

/// Catches a row moved off the table's: on, every row is its table row's solid through `frame::solid`, its shape
/// and turn exact and its centre and size within a lattice step.
#[test]
fn on_every_row_is_its_table_row() {
    let g = gust();
    let mut off = Vec::new();
    for (id, rows) in &glazed().rows {
        for (row, piece) in rows.iter().zip(table_rows(id)) {
            let want = PartRow::of(&frame::solid(&g.b.place, piece), &row.part.finish, row.part.tag).unwrap();
            let moved = (row.part.centre - want.centre)
                .length()
                .max((row.part.size - want.size).length());
            let turned = (0..3).any(|k| (row.part.angles[k] - want.angles[k]).abs() > LATTICE);
            assert_eq!(row.part.shape, want.shape, "{id}: {} shape", piece.class);
            if moved > LATTICE || turned {
                off.push(format!("{id} {} by {moved:.4}", piece.class));
            }
        }
    }
    assert!(off.is_empty(), "{} rows off their table rows: {:#?}", off.len(), off);
}

/// Catches a face of the junction on the slab counted as flicker, or a seat that hides a face it shouldn't:
/// `towers.coplanar` over GUST's lowered rows and the junction's, each junction element standing on the slab
/// (`game::junction::seats`), passes every junction element; with no seats, the slab-standing faces (the kerbs' and
/// shoes' undersides, the drums' under the corner mullions' feet) are counted, and only junction elements fail.
#[test]
fn on_the_slab_seat_hides_only_the_faces_on_the_slab() {
    let g = gust();
    let kit = Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let tol = Values::load(&kit).unwrap().coplanar_tol;
    let parts: Vec<(ElementId, Vec<PartRow>)> = lowered(Switch::On)
        .rows
        .iter()
        .map(|(id, rows)| (*id, rows.clone()))
        .chain(
            glazed()
                .rows
                .iter()
                .map(|(id, rows)| (*id, rows.iter().map(|r| r.part.clone()).collect())),
        )
        .collect();
    let rows: Vec<(ElementId, &[PartRow])> = parts.iter().map(|(id, rows)| (*id, &rows[..])).collect();
    let seats = seats(TowerKey::Gust, &g.b.place, Switch::Off).unwrap();
    assert_eq!(seats.len(), KEY_ROWS.len(), "a seat a key");
    let junction_ids: Vec<_> = glazed().rows.keys().map(|id| check_element(id).unwrap()).collect();
    let touches = |o: &Outcome| {
        [Some(&o.element), o.partner.as_ref()]
            .into_iter()
            .flatten()
            .any(|e| junction_ids.contains(e))
    };
    let failed = |seats| -> Vec<Outcome> {
        coplanar_seated(&rows, tol, &look, COUNT_TEXTURED_SAME_FINISH, seats)
            .unwrap()
            .into_iter()
            .filter(|o| !o.passed && touches(o))
            .collect()
    };
    let seated = failed(&seats);
    assert!(seated.is_empty(), "{seated:#?}");
    let unseated = failed(&BTreeMap::new());
    assert!(!unseated.is_empty(), "with no seats the faces on the slab count");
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
    let glazed = glazed();
    assert!(!glazed.rows.is_empty(), "the package writes rows");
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

/// The table's constants for the storey's floor and roof.
const BAND: [&str; 2] = ["PLATE_Y0", "PLATE_Y1"];

/// Catches anything opaque behind J's glass (brief 66 answer 23, "Remove the blinds"): with the switch on, no lit room
/// (`game::rooms`, its panels and backings) and no window detail part (`game::glazing`: blinds, silhouettes, sills,
/// closers, louvres, loggias) of GUST's reaches into J's storey band, on any face. The band is the Building's height
/// as it stands in J (the table's plate band, the same span as Kit's decks, asserted).
#[test]
fn on_nothing_of_the_windows_stands_in_js_band() {
    let g = gust();
    let t = table().unwrap();
    let [floor, roof] = BAND.map(|k| t.k(k).unwrap());
    let building = PlateValues::read(&Kit::load(&repo()).unwrap()).unwrap().0;
    assert!(
        ((roof - floor) - (building.deck_top - building.deck_bot)).abs() <= LATTICE,
        "J's band is the Building's height (Kit.Plan.Z_DECK_BOT to Z_DECK_TOP)"
    );
    let fixed: Vec<&PartRow> = lowered(Switch::On).rows.values().flatten().collect();
    let in_band = |r: &PartRow| {
        let z = corners(r).iter().map(|p| p.z).collect::<Vec<_>>();
        let (lo, hi) = z.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), z| {
            (lo.min(*z), hi.max(*z))
        });
        hi > floor + LATTICE && lo < roof - LATTICE
    };
    let lit = rooms(
        &g.b.t.prims,
        &lit_textures(&mut Lcg::new()),
        &g.b.place,
        &|tag, side| g.map.rooms(tag, side),
        &[],
        &fixed,
        g.coplanar,
    )
    .unwrap();
    let lit_in: Vec<_> = lit.out.rows.values().flatten().filter(|r| in_band(&r.part)).collect();
    assert!(lit_in.is_empty(), "lit rooms in J's band: {lit_in:#?}");
    let inputs = DetailInputs {
        t: &g.b.t,
        place: &g.b.place,
        map: &g.map,
        fixed: &fixed,
        stops: &[],
        coplanar: g.coplanar,
        gate: None,
    };
    let windows = window_detail(&inputs).unwrap();
    assert!(!windows.parts.is_empty(), "GUST has window detail");
    let detail_in: Vec<_> = windows
        .parts
        .iter()
        .filter(|(_, p)| in_band(&PartRow::of(&p.solid, &p.finish, p.tag).unwrap()))
        .map(|(item, _)| item)
        .collect();
    assert!(detail_in.is_empty(), "window detail in J's band: {detail_in:?}");
}
