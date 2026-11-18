//! The junction's shared surface (`game::junction`, brief 66): the table (`data/junction_pieces.json`) loads and
//! checks; its class map gives every class built a layer and flags and the study's none, each class's finish is a
//! `Kit.SeoulTowers.Finish` entry whose look is the table's; the clear finish is Kit's, the table's and no see-through
//! material (F8); a doorway replaces only chamfer bay rows, and the hall (`game::hall::HALL` on) cuts only main-face
//! ones, refusing a listed row the table no longer holds; every light is a `kit:Soffit` on a ceiling strip, a kind Kit
//! holds, 64 with the hall off and 61 with it on; every element key reads back as written; and every built row's solid (`game::junction::frame::solid`, on
//! GUST's site) is a part the limits allow, a cylinder lying along its axis. The frame proof is `game_junction.rs`'s.
//!
//! Run: `cargo test -p seoul-facades --test game_junction_table` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::PathBuf;

use geom::Vec3;
use kit::{Key, Kit, Value};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::swatch::SEE_THROUGH;
use seoul_facades::FacadeError;
use seoul_facades::game::hall::table::table as hall_table;
use seoul_facades::game::junction::Switch;
use seoul_facades::game::junction::classes::LAYERS;
use seoul_facades::game::junction::finish::{CLEAR_GLASS, clear_glass_look};
use seoul_facades::game::junction::frame::{axes, solid, vector};
use seoul_facades::game::junction::keys::{ClassId, Face, Group, JunctionKey, Phase, PieceShape};
use seoul_facades::game::junction::lights::{SOFFIT_KIND, soffit, soffit_class};
use seoul_facades::game::junction::table::{DATA_FILE, parse, table};
use seoul_facades::game::layers::DetailLayer;
use seoul_facades::game::light_face::FACES;
use seoul_facades::lower::{PartRow, Placement};
use seoul_facades::names::{Builder, Helper, StudyTower};
use seoul_facades::study::PieceTag;
use seoul_facades::study::gust::sites::junction as sites;
use seoul_facades::study::site::SiteData;

/// Kit's light table.
const LIGHT: &str = "Light";
/// A swatch's material and colour items.
const MATERIAL_ITEM: i64 = 1;
const COLOUR_ITEM: i64 = 2;

fn repo() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn kit() -> Kit {
    Kit::load(&repo()).unwrap()
}

#[test]
fn the_class_map_gives_built_classes_a_layer_and_flags() {
    let t = table().unwrap();
    for c in &t.classes {
        let fixed = c.phase == Phase::Fixed;
        assert_eq!(c.layer.is_none(), fixed, "{}: a layer only off the study", c.id);
        assert_eq!(c.flags.is_none(), fixed, "{}: flags only off the study", c.id);
        assert!(c.flags.is_none_or(|f| !f.seat), "{}: no Seat", c.id);
        assert!(!c.shapes.is_empty(), "{}: its rows' shapes", c.id);
    }
    let layer = |id| t.class(id).unwrap().layer;
    assert_eq!(layer(ClassId::KerbJoint), Some(DetailLayer::JointStrip));
    assert_eq!(layer(ClassId::DoorKerbJoint), Some(DetailLayer::JointStrip));
    for (_, l) in LAYERS.iter().filter(|(_, l)| *l != DetailLayer::JointStrip) {
        assert!(t.classes.iter().any(|c| c.layer == Some(*l)), "{l:?} has a class");
    }
    let shapes = |id| t.class(id).unwrap().shapes.clone();
    assert_eq!(
        shapes(ClassId::Stub),
        [PieceShape::Box, PieceShape::CylY],
        "a stub is square or round"
    );
    assert_eq!(shapes(ClassId::Pin), [PieceShape::CylN]);
    assert_eq!(shapes(ClassId::Pane), [PieceShape::Box]);
}

#[test]
fn every_finish_is_kits_and_looks_as_the_table_draws_it() {
    let t = table().unwrap();
    let kit = kit();
    for c in &t.classes {
        let Ok(Value::Table(swatch)) = kit.value(&c.finish.path()) else {
            panic!("{}: {} is no Kit swatch", c.id, c.finish);
        };
        let drawn = &t.fin[&c.entry];
        let Some(Value::Enum(material)) = swatch.get(&Key::Index(MATERIAL_ITEM)) else {
            panic!("{}: {}'s material", c.id, c.entry);
        };
        let Some(Value::Color3(colour)) = swatch.get(&Key::Index(COLOUR_ITEM)) else {
            panic!("{}: {}'s colour", c.id, c.entry);
        };
        assert_eq!(material.name, drawn.material, "{}: {}'s material", c.id, c.entry);
        assert_eq!(colour.to_rgb8(), Some(drawn.colour), "{}: {}'s colour", c.id, c.entry);
    }
}

#[test]
fn the_clear_finish_is_kits_the_tables_and_not_see_through() {
    let t = table().unwrap();
    let look = clear_glass_look(&kit()).unwrap();
    let drawn = &t.fin[CLEAR_GLASS];
    assert_eq!(look.material, drawn.material);
    assert_eq!(look.colour, drawn.colour);
    assert_eq!(Some(look.transparency), drawn.transparency);
    assert_eq!(Some(look.reflectance), drawn.reflectance);
    assert!(!SEE_THROUGH.contains(&look.material.as_str()), "F8");
    for id in [ClassId::Pane, ClassId::DoorPane] {
        assert_eq!(t.class(id).unwrap().entry, CLEAR_GLASS, "{id}");
    }
}

#[test]
fn a_doorway_replaces_only_chamfer_bay_rows_and_the_hall_cuts_only_main_face_ones() {
    let t = table().unwrap();
    let replaced: Vec<_> = t.pieces.iter().filter(|p| p.replaced).collect();
    assert!(!replaced.is_empty());
    for p in &replaced {
        let JunctionKey::Element { group, face } = p.key else {
            panic!("{}: a study row replaced", p.class);
        };
        assert!(group == Group::Bay && face.is_chamfer(), "{}: {}", p.class, p.key);
        assert_eq!(t.class(p.class).unwrap().phase, Phase::Now);
    }
    let not_fixed = t
        .classes
        .iter()
        .filter(|c| c.phase != Phase::Fixed)
        .map(|c| c.count)
        .sum::<usize>();
    let marks = t.hall_marks(hall_table().unwrap()).unwrap();
    let cut: Vec<_> = marks.cut.iter().map(|row| &t.pieces[*row]).collect();
    assert_eq!(cut.len(), hall_table().unwrap().facade_cut.len());
    for p in &cut {
        let JunctionKey::Element { group, face } = p.key else {
            panic!("{}: a study row cut", p.class);
        };
        assert!(group == Group::Bay && !face.is_chamfer(), "{}: {}", p.class, p.key);
        assert!(!p.replaced, "{}: replaced and cut", p.class);
    }
    assert_eq!(
        t.built_for(Switch::Off).unwrap().count(),
        not_fixed - replaced.len(),
        "built, the hall off: every row off the study but the replaced"
    );
    assert_eq!(
        t.built_for(Switch::On).unwrap().count(),
        not_fixed - replaced.len() - cut.len(),
        "built, the hall on: every row off the study but the replaced and the cut"
    );
}

/// The table's Soffit lights: b7's 64 (facade-detail.md section 4), less the three the hall's east columns would hold
/// (the user's "Remove the three", brief 66 answer 21.29).
const SOFFITS: usize = 64;
const SOFFITS_IN_COLUMNS: usize = 3;

/// Catches a hall that takes out more or fewer lights than the user's three, or takes them out with the hall off.
#[test]
fn the_hall_takes_out_three_soffits_and_only_when_on() {
    let t = table().unwrap();
    assert_eq!(t.lights_for(Switch::Off).unwrap().count(), SOFFITS);
    assert_eq!(t.lights_for(Switch::On).unwrap().count(), SOFFITS - SOFFITS_IN_COLUMNS);
}

/// Catches a cut list that drifts from the table: with the hall on, a row the hall cuts whose centre the table no
/// longer holds is refused; with it off, the hall's list is never read and the table builds as it is.
#[test]
fn a_cut_row_the_table_no_longer_holds_is_refused() {
    let text = std::fs::read_to_string(PathBuf::from(env!("CARGO_MANIFEST_DIR")).join(DATA_FILE)).unwrap();
    let cut = &hall_table().unwrap().facade_cut[0];
    let row = &table().unwrap().pieces[cut.row];
    let ([x, y, z], [sx, sy, sz]) = (row.centre, row.size);
    let from = format!(",{x},{y},{z},{sx},{sy},{sz},");
    assert_eq!(text.matches(&from).count(), 1, "{from}");
    let moved = text.replacen(&from, &format!(",{x},{},{z},{sx},{sy},{sz},", y + 1.0), 1);
    let moved = parse(&moved).unwrap();
    assert!(matches!(
        moved.hall_marks(hall_table().unwrap()),
        Err(FacadeError::Data { file: DATA_FILE, .. })
    ));
    assert_eq!(
        moved.built_for(Switch::Off).unwrap().count(),
        table().unwrap().built_for(Switch::Off).unwrap().count(),
        "the hall off reads no hall list"
    );
}

#[test]
fn every_light_is_a_soffit_on_a_ceiling_strip() {
    let t = table().unwrap();
    assert!(!t.lights.is_empty());
    for l in &t.lights {
        let JunctionKey::Element { group, .. } = l.key else {
            panic!("a light keyed to the study");
        };
        assert_eq!(group, Group::Ceiling, "{}", l.key);
    }
    assert!(kit().value(&[LIGHT, SOFFIT_KIND]).is_ok(), "Kit.Light.{SOFFIT_KIND}");
    let at = Vec3::new(1.0, 2.0, 3.0);
    let face = FACES[0][0];
    let light = soffit(4, at, face.to_owned());
    assert_eq!(
        (light.class, light.part, light.at, light.face.as_str()),
        (soffit_class(), 4, at, face)
    );
    assert!(light.colour.is_empty(), "Kit's colour");
    assert!(light.enabled);
}

#[test]
fn every_key_reads_back_as_written() {
    let t = table().unwrap();
    for p in &t.pieces {
        assert_eq!(JunctionKey::parse(&p.key.to_string()).unwrap(), p.key);
    }
    assert_eq!(Face::ALL.iter().filter(|f| f.is_chamfer()).count(), Face::ALL.len() / 2);
    for bad in [
        "junction.bay",
        "junction.roof.N",
        "junction.bay.X",
        "study.bay.N",
        "junction.bay.N.0",
    ] {
        assert!(JunctionKey::parse(bad).is_err(), "{bad}");
    }
}

#[test]
fn a_light_of_another_kind_is_refused() {
    let text = std::fs::read_to_string(PathBuf::from(env!("CARGO_MANIFEST_DIR")).join(DATA_FILE)).unwrap();
    assert!(parse(&text).is_ok());
    let other = text.replacen(&soffit_class(), &format!("{}x", soffit_class()), 1);
    assert!(matches!(parse(&other), Err(FacadeError::Data { file: DATA_FILE, .. })));
}

/// How near two unit directions or two sizes are to be the same.
const NEAR: f64 = 1e-9;
/// Plan up.
const UP: Vec3 = Vec3::new(0.0, 0.0, 1.0);

/// GUST's placement on its site.
fn gust_place() -> Placement {
    let site = &SiteData::load().unwrap().sites[StudyTower::Gust.as_str()];
    Placement {
        tower: TowerKey::Gust,
        centre: site.c,
        yaw_deg: site.yaw,
    }
}

/// Every built row's solid is a part the limits allow (`PartRow::of`); an upright cylinder lies along plan up, its
/// size its height then its diameter twice, and a lying one along its across axis, its size its length then its
/// diameter twice.
#[test]
fn every_built_solid_is_a_part_and_a_cylinder_lies_along_its_axis() {
    let t = table().unwrap();
    let place = gust_place();
    let tag = PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: sites::JUNCTION,
        call: 0,
    };
    let same = |a: Vec3, b: Vec3| (a - b).length() <= NEAR || (a + b).length() <= NEAR;
    let sizes = |a: [f64; 3], b: [f64; 3]| (0..3).all(|k| (a[k] - b[k]).abs() <= NEAR);
    for p in t.built_for(Switch::Off).unwrap() {
        let s = solid(&place, p);
        let class = t.class(p.class).unwrap();
        assert!(
            PartRow::of(&s, &class.finish, tag).is_ok(),
            "{} at {:?}: {:?}",
            p.class,
            p.centre,
            s.size
        );
        let [d, h, l] = p.size;
        match p.shape {
            PieceShape::Box => assert!(sizes(s.size, p.size), "{}", p.class),
            PieceShape::CylY => {
                assert!(same(s.axes[0], UP), "{}: upright", p.class);
                assert!(sizes(s.size, [h, d, d]), "{}: {:?}", p.class, s.size);
            }
            PieceShape::CylN => {
                assert!(same(s.axes[0], vector(&place, axes(p)[2])), "{}: across", p.class);
                assert!(sizes(s.size, [l, d, d]), "{}: {:?}", p.class, s.size);
            }
        }
    }
}
