//! The move's junction (`game::junction`, brief 66) on GUST as the port builds it (its fixture's `seedStart`, placed on
//! its site), lowered as the run lowers it (the element map with the show's runs, the chamfer lines cut at Kit's
//! sample) with the switch off and on: off, the warm junction prism is lowered hollow; on, it is replaced by
//! `JunctionGlazing` and writes no row, every other piece keeps its rows, and only J's mullions move. The package makes no row off, none on (no class makes a part yet), and with the switch on
//! needs the building's plate. The show is safe: with the switch on no row of a show run's element changes (GUST's
//! junction roof lip, html 841, and its chamfer lines, html 777) and the package writes none there. The clear finish (`game::junction::finish`) gives no look until the user chooses it:
//! only a test's fixture with the switch on, and never a see-through material.
//!
//! Run: `cargo test -p seoul-facades --test game_junction` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod ground_support;
mod support;

use std::sync::OnceLock;

use ground_support::{Built, built, repo};
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::swatch::SEE_THROUGH;
use seoul_core::finishes::{FinishKey, FinishSource};
use seoul_facades::FacadeError;
use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::ground::check::is_junction_glow;
use seoul_facades::game::junction::finish::{
    CLEAR_GLASS, CLEAR_GLASS_AWAITS, CLEAR_GLASS_SEE_THROUGH, ClearGlassLook, clear_glass_look,
};
use seoul_facades::game::junction::{JunctionInputs, NO_PLATE, Switch, junction};
use seoul_facades::game::planting::finish::STEEL;
use seoul_facades::game::show::{ShowKit, ShowOut, ShowRole, chamfer_sample, show_sampled};
use seoul_facades::keep::plate::PlateValues;
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::{Coplanar, Family, GameObject, Lowered, MapOutcome, PartRow, lower_switched};
use seoul_facades::names::{Builder, Helper, Mat};
use seoul_facades::study::PieceTag;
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

/// J's mullions (html 850): the one study piece whose rows the switch moves (8 rows; the one inspected stands 0.04
/// taller at its top on, 90.96 to 91.0, its foot unmoved), as `lower::set_back` steps only against what stands.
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

/// A Kit table's finishes (`K:<table>.<entry>` is `Kit[table].Finish[entry]`).
const FINISH: &str = "Finish";

/// A clear look for the tests: b7's candidate B (`docs/detail-notes/66/facade-detail.md` section 10, a draft the user
/// has not chosen), the fixture value the switch's tests stand in for Kit's entry.
fn fixture_look() -> ClearGlassLook {
    ClearGlassLook {
        material: "SmoothPlastic".to_owned(),
        colour: [169, 196, 204],
        transparency: 0.85,
        reflectance: 0.1,
    }
}

#[test]
fn the_clear_finish_awaits_the_users_look() {
    let look = fixture_look();
    let awaits = FacadeError::Junction(CLEAR_GLASS_AWAITS);
    assert_eq!(clear_glass_look(Switch::Off, None).unwrap_err(), awaits);
    assert_eq!(clear_glass_look(Switch::Off, Some(&look)).unwrap_err(), awaits);
    assert_eq!(clear_glass_look(Switch::On, None).unwrap_err(), awaits);
    assert_eq!(clear_glass_look(Switch::On, Some(&look)).unwrap(), look);
    for material in SEE_THROUGH {
        let glass = ClearGlassLook {
            material: material.to_owned(),
            ..fixture_look()
        };
        assert_eq!(
            clear_glass_look(Switch::On, Some(&glass)).unwrap_err(),
            FacadeError::Junction(CLEAR_GLASS_SEE_THROUGH)
        );
    }
    let kit = Kit::load(&repo()).unwrap();
    let in_kit = |key: &str| {
        let FinishSource::Kit { table, entry } = FinishKey::parse(key).unwrap().source else {
            panic!("{key} is a Kit key");
        };
        kit.value(&[table.as_str(), FINISH, entry.as_str()]).is_ok()
    };
    assert!(in_kit(STEEL), "{STEEL} is Kit's");
    assert!(!in_kit(CLEAR_GLASS), "Kit has no {CLEAR_GLASS} until the user's look");
}
