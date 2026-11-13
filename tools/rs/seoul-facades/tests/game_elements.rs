//! L7's elements on a synthetic tower: every piece in exactly one element, ids stable and well formed, the envelope and
//! decor rule on one piece of each family, slices and details apart, slots and ids one to one, the lift paths the
//! `Lifts` table writes resolving in the model tree, a tower's container written before its elements by
//! `seoul_core`'s page assembly whatever order they come in, and every Model's parent an earlier row of the page (the
//! Luau builder parents each Model as it reads it). Run: `cargo test -p seoul-facades --test game_elements`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};

use seoul_core::assemble::Assembly;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::{ElementWriter, Ref, Stream, Target};
use seoul_facades::FacadeError;
use seoul_facades::game::elements::classify;
use seoul_facades::game::elements::{
    ElementError, ElementMap, Floor, Kind, Slot, StreamMode, lift_path, model_name, write_models, write_run_model,
};
use seoul_facades::game::fitout::{MODEL_PREFIX, Stop};
use seoul_facades::game::park::{DECOR, WALK_FLAGS};
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper, Mat, ShowRole};
use seoul_facades::study::park::site as park_site;
use seoul_facades::study::rooms::faces::GlassTex;
use seoul_facades::study::{GlassFaces, GlassSide, PieceTag, Prim, Tagged, Tower};

/// The committed Towers page, whose `Lifts` table holds today's lift paths.
const TOWERS_PAGE: &str = concat!(
    env!("CARGO_MANIFEST_DIR"),
    "/../../../studio/context/SeoulPlanTowers.luau"
);
/// A `Lifts` row's path field as the page writes it.
const PATH_FIELD: &str = "path = \"";
/// Characters no element Model name may hold (`docs/detail-notes/64/luau-folder-audit.md`), with the paths' dot.
const FORBIDDEN: [char; 4] = ['/', '|', '\n', '.'];
/// A character no element Model name may start with.
const FORBIDDEN_FIRST: char = '(';
/// The `seoul_core` section and node kind the tests write elements under ([`ElementId::rows_id`]; the run names its
/// own).
const ROWS_SECTION: &str = "towers";
/// See [`ROWS_SECTION`].
const ROWS_KIND: &str = "facade";

/// A tag.
fn tag(builder: Builder, helper: Helper, site: u32, call: u32) -> PieceTag {
    PieceTag {
        builder,
        helper,
        site,
        call,
    }
}

/// A unit box's matrix translated to `p` and scaled by 2.
fn at(p: [f64; 3]) -> [f64; 16] {
    let mut m = [0.0; 16];
    m[0] = 2.0;
    m[5] = 2.0;
    m[10] = 2.0;
    m[12] = p[0];
    m[13] = p[1];
    m[14] = p[2];
    m[15] = 1.0;
    m
}

/// A square outline of half-side `h` about the axis.
fn square(h: f64) -> Vec<[f64; 2]> {
    vec![[-h, -h], [h, -h], [h, h], [-h, h]]
}

/// A glass prism over `outline` from `y0` to `y1`.
fn glass(outline: &[[f64; 2]], y0: f64, y1: f64, tag: PieceTag) -> Prim {
    let face = GlassSide {
        tex: GlassTex::Glass0,
        uo: 0.0,
        us: 1.0,
        vo: 0.0,
        run: 0.0,
    };
    Prim::Prism {
        mat: Mat::Glass,
        tag,
        pb: outline.to_vec(),
        pt: outline.to_vec(),
        y0,
        y1,
        // A glass prism draws no caps (its sides carry texture coordinates).
        caps: false,
        glass: Some(GlassFaces {
            sides: vec![face; outline.len()],
        }),
    }
}

/// The synthetic tower's named pieces.
mod piece {
    use super::*;

    pub fn pier() -> PieceTag {
        tag(Builder::Gust, Helper::Inline, 784, 0)
    }
    pub fn lattice() -> PieceTag {
        tag(Builder::Gust, Helper::DiagBars, 779, 0)
    }
    pub fn hanji() -> PieceTag {
        tag(Builder::Gust, Helper::Inline, 778, 0)
    }
    pub fn collar_pier() -> PieceTag {
        tag(Builder::Gust, Helper::Collar, 860, 0)
    }
    pub fn collar_glass() -> PieceTag {
        tag(Builder::Gust, Helper::Collar, 860, 1)
    }
    pub fn junction_bar() -> PieceTag {
        tag(Builder::Gust, Helper::Inline, 854, 0)
    }
    pub fn seal() -> PieceTag {
        tag(Builder::Gust, Helper::Seal, 862, 0)
    }
    pub fn seal_grid() -> PieceTag {
        tag(Builder::Gust, Helper::Seal, 862, 1)
    }
    pub fn glass_a0() -> PieceTag {
        tag(Builder::Gust, Helper::GlassSlices, 766, 0)
    }
    pub fn glass_a1() -> PieceTag {
        tag(Builder::Gust, Helper::GlassSlices, 766, 1)
    }
    pub fn glass_b0() -> PieceTag {
        tag(Builder::Gust, Helper::GlassSlices, 766, 2)
    }
    pub fn soffit() -> PieceTag {
        tag(Builder::Gust, Helper::Inline, 826, 0)
    }
    pub fn eave() -> PieceTag {
        tag(Builder::Gust, Helper::Band, 825, 0)
    }
    pub fn lip() -> PieceTag {
        tag(Builder::Gust, Helper::LipProf, 771, 0)
    }
    pub fn flank() -> PieceTag {
        tag(Builder::Needle, Helper::Inline, 978, 0)
    }
    pub fn fin() -> PieceTag {
        tag(Builder::Needle, Helper::Inline, 963, 0)
    }
    pub fn tree() -> PieceTag {
        tag(Builder::Needle, Helper::Tree, 990, 0)
    }
    pub fn terrace_tree() -> PieceTag {
        tag(Builder::Gust, Helper::PlantTerrace, 833, 0)
    }
    pub fn deck() -> PieceTag {
        tag(Builder::Gate, Helper::Inline, 1048, 0)
    }
    pub fn forecourt() -> PieceTag {
        tag(Builder::Park, Helper::Inline, 1171, 0)
    }
    pub fn guard() -> PieceTag {
        tag(Builder::Park, Helper::Inline, 1239, 0)
    }
    pub fn pavilion() -> PieceTag {
        tag(Builder::Park, Helper::Inline, 1207, 0)
    }
    pub fn planting() -> PieceTag {
        tag(Builder::Park, Helper::Inline, 1224, 0)
    }
}

/// Block A (half-side 50) has two tiers, 130 to 230 and 230 to 330; block B (half-side 40) one, 400 to 500; the collar's
/// glass wraps block A from 0 to 110.
fn synthetic() -> (Tower, Vec<Prim>) {
    let (a, b) = (square(50.0), square(40.0));
    let mut t = Tower::new();
    let mut put = |mat: Mat, tag: PieceTag, p: [f64; 3]| t.boxes.entry(mat).push(Tagged { piece: at(p), tag });
    put(Mat::Stone, piece::pier(), [50.0, 180.0, 0.0]);
    put(Mat::Bronze, piece::lattice(), [50.0, 280.0, 0.0]);
    put(Mat::Hanji, piece::hanji(), [0.0, 280.0, 49.0]);
    put(Mat::Stone, piece::collar_pier(), [0.0, 50.0, -60.0]);
    put(Mat::Bronze, piece::junction_bar(), [0.0, 360.0, 30.0]);
    put(Mat::Seal, piece::seal(), [0.0, 450.0, 41.0]);
    put(Mat::White, piece::seal_grid(), [0.0, 450.0, 42.0]);
    put(Mat::Pave, piece::deck(), [-60.0, 300.0, 0.0]);
    put(Mat::Pave, piece::forecourt(), [-135.0, 600.0, 0.0]);
    put(Mat::Bglass, piece::guard(), [0.0, 600.0, 108.2]);
    t.blobs.entry(Mat::Green).push(Tagged {
        piece: [40.0, 260.0, -40.0, 5.0, 5.0, 5.0],
        tag: piece::tree(),
    });
    t.blobs.entry(Mat::Green).push(Tagged {
        piece: [45.0, 331.0, 45.0, 5.0, 5.0, 5.0],
        tag: piece::terrace_tree(),
    });
    t.blobs.entry(Mat::Pine).push(Tagged {
        piece: [20.0, 610.0, 5.0, 5.0, 5.0, 5.0],
        tag: piece::planting(),
    });
    let ring = |y: f64, out: f64| {
        let mut c = [[0.0; 3]; 8];
        for (i, k) in c.iter_mut().enumerate() {
            *k = [out, y, if i < 4 { -10.0 } else { 10.0 }];
        }
        c
    };
    let fin = vec![[-10.0, 50.0], [10.0, 50.0], [10.0, 120.0], [-10.0, 120.0]];
    let prims = vec![
        glass(&a, 0.0, 110.0, piece::collar_glass()),
        glass(&a, 130.0, 230.0, piece::glass_a0()),
        glass(&a, 230.0, 330.0, piece::glass_a1()),
        glass(&b, 400.0, 500.0, piece::glass_b0()),
        Prim::Prism {
            mat: Mat::Soffit,
            tag: piece::soffit(),
            pb: a.clone(),
            pt: a.clone(),
            y0: 329.0,
            y1: 331.0,
            caps: true,
            glass: None,
        },
        Prim::Prism {
            mat: Mat::Stone,
            tag: piece::fin(),
            pb: fin.clone(),
            pt: fin,
            y0: 130.0,
            y1: 230.0,
            caps: true,
            glass: None,
        },
        Prim::Prism {
            mat: Mat::Oak,
            tag: piece::pavilion(),
            pb: square(5.0),
            pt: square(5.0),
            y0: 610.0,
            y1: 611.0,
            caps: true,
            glass: None,
        },
        Prim::RingSegment {
            mat: Mat::Giwa,
            tag: piece::eave(),
            corners: ring(300.0, 60.0),
            lifted: false,
        },
        Prim::RingSegment {
            mat: Mat::Line,
            tag: piece::lip(),
            corners: ring(232.0, 62.0),
            lifted: false,
        },
        Prim::Quad {
            mat: Mat::GlassBox,
            tag: piece::flank(),
            p: [
                [10.0, 150.0, 60.0],
                [10.0, 150.0, 110.0],
                [10.0, 200.0, 110.0],
                [10.0, 200.0, 60.0],
            ],
        },
    ];
    (t, prims)
}

/// Every tag of the synthetic tower: boxes, blobs and records.
fn tags(t: &Tower, prims: &[Prim]) -> Vec<PieceTag> {
    let mut out: Vec<PieceTag> = t.pieces().map(|p| p.tag).collect();
    out.extend(prims.iter().map(Prim::tag));
    out
}

fn map() -> ElementMap {
    let (t, prims) = synthetic();
    ElementMap::of(TowerKey::Gust, &t, &prims).unwrap()
}

fn slot(tag: PieceTag) -> Slot {
    map().placed(&tag).unwrap().slot
}

#[test]
fn every_piece_gets_exactly_one_element() {
    let (t, prims) = synthetic();
    let all = tags(&t, &prims);
    let distinct: BTreeSet<PieceTag> = all.iter().copied().collect();
    assert_eq!(distinct.len(), all.len(), "the synthetic tower's tags are distinct");
    let m = ElementMap::of(TowerKey::Gust, &t, &prims).unwrap();
    assert_eq!(m.all().len(), all.len());
    for tag in &all {
        let placed = m.placed(tag).unwrap();
        assert_eq!(m.element_of(tag), placed.id, "{tag:?}");
    }
    assert_eq!(m.counts().values().sum::<usize>(), all.len());
}

#[test]
fn a_tag_given_twice_is_an_error() {
    let (mut t, prims) = synthetic();
    t.boxes.entry(Mat::Stone).push(Tagged {
        piece: at([0.0, 150.0, 50.0]),
        tag: piece::pier(),
    });
    assert_eq!(
        ElementMap::of(TowerKey::Gust, &t, &prims),
        Err(FacadeError::Elements(ElementError::Duplicate(piece::pier())))
    );
}

#[test]
fn ids_are_stable_and_well_formed() {
    let (first, second) = (map(), map());
    assert_eq!(first, second);
    let ids: Vec<String> = first.all().values().map(|p| p.id.to_string()).collect();
    let again: Vec<String> = second.all().values().map(|p| p.id.to_string()).collect();
    assert_eq!(ids, again);
    for p in first.all().values() {
        assert_eq!(p.id.to_string().parse::<ElementId>(), Ok(p.id));
        assert_eq!(Slot::of_id(&p.id), p.slot);
        let name = model_name(&p.slot).unwrap();
        assert!(
            !name.is_empty() && !name.contains(FORBIDDEN) && !name.starts_with(FORBIDDEN_FIRST),
            "{name}"
        );
    }
}

#[test]
fn slots_follow_blocks_faces_and_tiers() {
    let s = |kind, b, f, t| Slot {
        tower: TowerKey::Gust,
        kind,
        b,
        f,
        t,
    };
    // The +x edge is block A's second (from (50, -50) to (50, 50)): face 2.
    assert_eq!(slot(piece::pier()), s(Kind::Slice, 0, 2, 0));
    assert_eq!(slot(piece::lattice()), s(Kind::Detail, 0, 2, 1));
    assert_eq!(slot(piece::hanji()), s(Kind::Detail, 0, 3, 1));
    assert_eq!(slot(piece::glass_a1()), s(Kind::Slice, 0, 0, 1));
    assert_eq!(slot(piece::glass_b0()), s(Kind::Slice, 1, 0, 0));
    assert_eq!(slot(piece::soffit()), s(Kind::Slice, 0, 0, 1));
    assert_eq!(slot(piece::collar_glass()), s(Kind::Collar, 0, 0, 0));
    assert_eq!(slot(piece::collar_pier()).kind, Kind::Collar);
    assert_eq!(slot(piece::junction_bar()).kind, Kind::Detail);
    assert_eq!(slot(piece::seal_grid()).kind, Kind::Detail);
    assert_eq!(slot(piece::seal()), s(Kind::Seal, 1, 3, 0));
    assert_eq!(slot(piece::fin()), s(Kind::Fin, 0, 3, 0));
    assert_eq!(slot(piece::terrace_tree()), s(Kind::Terrace, 0, 2, 1));
    assert_eq!(slot(piece::deck()).kind, Kind::Terrace);
    assert_eq!(slot(piece::forecourt()), s(Kind::Park, 0, 0, 0));
    assert_eq!(slot(piece::guard()), s(Kind::Park, 7, 1, 0));
    assert_eq!(slot(piece::pavilion()), s(Kind::Park, 4, 1, 0));
    assert_eq!(slot(piece::planting()), s(Kind::Park, 6, 1, 0));
}

#[test]
fn the_envelope_collides_and_the_detail_is_decor() {
    let m = map();
    let collides = |tag: PieceTag| m.flags(&tag).collide;
    // A box of each kind: a pier, a deck, a guard and the seal's block collide; lattice, hanji and the seal's grid don't.
    for envelope in [
        piece::pier(),
        piece::deck(),
        piece::guard(),
        piece::seal(),
        piece::collar_pier(),
    ] {
        assert!(collides(envelope), "{envelope:?}");
    }
    for decor in [
        piece::lattice(),
        piece::hanji(),
        piece::seal_grid(),
        piece::junction_bar(),
    ] {
        assert!(!collides(decor), "{decor:?}");
    }
    // A prism (glass, soffit, fin), a ring (the band's eave; the lip line) and a quad (the fin's glass flank).
    for envelope in [
        piece::glass_a0(),
        piece::soffit(),
        piece::fin(),
        piece::eave(),
        piece::flank(),
    ] {
        assert!(collides(envelope), "{envelope:?}");
    }
    assert!(!collides(piece::lip()));
    // Blobs (trees and plants) are decor; every study piece casts a shadow and none is a Seat.
    for decor in [piece::tree(), piece::terrace_tree(), piece::planting()] {
        assert!(!collides(decor), "{decor:?}");
    }
    assert!(m.all().values().all(|p| p.flags.shadow && !p.flags.seat));
}

#[test]
fn the_parks_own_pieces_take_the_parks_flags() {
    let park = |site| tag(Builder::Park, Helper::Inline, site, 0);
    // The water and the lobby's glass front don't collide, whatever their material; the stepping stones and the
    // guards do.
    for (site, mat) in [(park_site::WATER, Mat::Water), (park_site::CORE_GLASS, Mat::GlassBox)] {
        assert_eq!(classify::flags(&park(site), mat).unwrap(), DECOR, "{site}");
    }
    for (site, mat) in [(park_site::STONES, Mat::Stone), (park_site::GUARDS, Mat::Bglass)] {
        assert_eq!(classify::flags(&park(site), mat).unwrap(), WALK_FLAGS, "{site}");
    }
}

#[test]
fn persistent_elements_collide_whole_and_decor_streams_atomic() {
    let m = map();
    for p in m.all().values() {
        let mode = p.slot.kind.streaming().mode;
        if mode == StreamMode::Persistent {
            assert!(p.flags.collide, "{p:?}");
        }
        if !p.flags.collide {
            assert_eq!(mode, StreamMode::Atomic, "{p:?}");
        }
    }
}

#[test]
fn the_detail_packages_kinds_stream_atomic_in_their_own_elements() {
    for (kind, element) in [
        (Kind::Glazing, ElementKind::Glazing),
        (Kind::GardenFit, ElementKind::GardenFit),
        (Kind::Trim, ElementKind::Trim),
    ] {
        assert_eq!(kind.streaming().mode, StreamMode::Atomic, "{kind:?}");
        assert_eq!(kind.element_kind(), Some(element));
        assert_eq!(kind.as_str(), element.as_str());
    }
}

#[test]
fn the_fitout_kind_streams_atomic_in_its_own_elements() {
    assert_eq!(Kind::Fitout.streaming().mode, StreamMode::Atomic);
    assert_eq!(Kind::Fitout.element_kind(), Some(ElementKind::Fitout));
    assert_eq!(Kind::Fitout.as_str(), ElementKind::Fitout.as_str());
}

#[test]
fn rooms_take_their_glass_face() {
    let m = map();
    let id = m.rooms(&piece::glass_a1(), 2).unwrap();
    let rooms = Slot::of_id(&id);
    assert_eq!((rooms.kind, rooms.b, rooms.f, rooms.t), (Kind::Rooms, 0, 3, 1));
    assert!(matches!(
        m.rooms(&piece::glass_a1(), 4),
        Err(FacadeError::Elements(ElementError::NoGlassFace { .. }))
    ));
    // A piece that isn't glass with rooms has none: a pier, the fin's plain flank glass, a tag the tower doesn't hold.
    for none in [piece::pier(), piece::flank(), tag(Builder::Gate, Helper::Inline, 1, 0)] {
        assert!(
            matches!(
                m.rooms(&none, 0),
                Err(FacadeError::Elements(ElementError::NoGlassFace { .. }))
            ),
            "{none:?}"
        );
    }
    // The collar's glass wraps block A below its first slice: its rooms share tier 0's element of each face.
    let collar = Slot::of_id(&m.rooms(&piece::collar_glass(), 1).unwrap());
    assert_eq!((collar.kind, collar.b, collar.f, collar.t), (Kind::Rooms, 0, 2, 0));
    assert!(matches!(
        m.rooms(&piece::collar_glass(), 4),
        Err(FacadeError::Elements(ElementError::NoGlassFace { .. }))
    ));
}

#[test]
fn slots_and_ids_are_one_to_one() {
    let mut seen = BTreeMap::new();
    for tower in TowerKey::ALL {
        let container = Slot::container(tower);
        assert_eq!(container.id().unwrap(), ElementId::container(tower));
        assert_eq!(Slot::of_id(&ElementId::container(tower)), container);
        assert_eq!(seen.insert(container.id().unwrap(), container), None);
        for kind in Kind::ALL.iter().filter(|k| **k != Kind::Tower) {
            for b in [0, 1, u32::MAX] {
                let s = Slot {
                    tower,
                    kind: *kind,
                    b,
                    f: 3,
                    t: 2,
                };
                let id = s.id().unwrap();
                assert_eq!(Slot::of_id(&id), s);
                assert_eq!(seen.insert(id, s), None, "{s:?} and another share {id}");
            }
        }
    }
    // The container has one id: a container slot with an index is an error.
    let over = Slot {
        b: 1,
        ..Slot::container(TowerKey::Gust)
    };
    assert_eq!(over.id(), Err(FacadeError::Elements(ElementError::Container(over))));
}

#[test]
fn the_container_is_assembled_before_its_elements() {
    for tower in TowerKey::ALL {
        let container = ElementId::container(tower).rows_id(ROWS_SECTION, ROWS_KIND).unwrap();
        let mut w = ElementWriter::new(container.clone());
        write_models(&mut w, &Slot::container(tower), Ref::None, false).unwrap();
        let mut elements = vec![w.finish()];
        // A band sorts before the old `container` kind and a slice after it; both must follow their container.
        for kind in [ElementKind::Band, ElementKind::Slice] {
            let id = ElementId::new(tower, kind, 0, 1, 2);
            let mut w = ElementWriter::new(id.rows_id(ROWS_SECTION, ROWS_KIND).unwrap());
            write_models(&mut w, &Slot::of_id(&id), Ref::Foreign(container.clone(), 1), false).unwrap();
            elements.push(w.finish());
        }
        elements.reverse();
        let assembly = Assembly::new(ROWS_SECTION, elements).unwrap();
        assert_eq!(assembly.elements[0].id, container, "{tower:?}");
    }
}

#[test]
fn every_models_parent_is_an_earlier_row() {
    for tower in TowerKey::ALL {
        let container = ElementId::container(tower).rows_id(ROWS_SECTION, ROWS_KIND).unwrap();
        let mut w = ElementWriter::new(container.clone());
        write_models(&mut w, &Slot::container(tower), Ref::None, false).unwrap();
        let mut elements = vec![w.finish()];
        // One element of every kind, the fit-out's among them.
        let fitout = Stop::SkyFloor.element(tower, 0, 0);
        let ids = ElementKind::ALL
            .iter()
            .map(|kind| ElementId::new(tower, *kind, Stop::SkyFloor.index(), 0, 0));
        for id in ids {
            let mut w = ElementWriter::new(id.rows_id(ROWS_SECTION, ROWS_KIND).unwrap());
            let slot = Slot::of_id(&id);
            write_models(&mut w, &slot, Ref::Foreign(container.clone(), 1), true).unwrap();
            let name = model_name(&slot).unwrap();
            assert!(
                !name.contains(FORBIDDEN) && !name.starts_with(FORBIDDEN_FIRST),
                "{name}"
            );
            elements.push(w.finish());
        }
        for role in ShowRole::ALL {
            let run = ElementId::show_run(tower, *role, 1);
            let mut w = ElementWriter::new(run.rows_id(ROWS_SECTION, ROWS_KIND).unwrap());
            write_run_model(&mut w, &run, Ref::Foreign(container.clone(), 1)).unwrap();
            elements.push(w.finish());
        }
        elements.reverse();
        let assembly = Assembly::new(ROWS_SECTION, elements).unwrap();
        for (pos, e) in assembly.elements.iter().enumerate() {
            let first = assembly.numbering.first_model(pos);
            for (i, m) in e.models.iter().enumerate() {
                let own = first + u32::try_from(i).unwrap();
                let parent = assembly
                    .numbering
                    .resolve(pos, Target::Model, &m.parent, &m.name)
                    .unwrap();
                assert!(
                    parent < own,
                    "{}: {} under row {parent}, not earlier than {own}",
                    e.id,
                    m.name
                );
            }
        }
        // A fit-out element sorts before its stop's lobby element, so its Model sits in the container.
        let stop = Floor::SkyFloor.slot(tower).id().unwrap();
        assert!(fitout.to_string() < stop.to_string());
        let at = assembly
            .elements
            .iter()
            .find(|e| e.id == fitout.rows_id(ROWS_SECTION, ROWS_KIND).unwrap())
            .unwrap();
        assert!(at.models[0].name.starts_with(MODEL_PREFIX));
        assert_eq!(at.models[0].parent, Ref::Foreign(container.clone(), 1));
    }
}

/// The dotted path of model `i` of `rows`, its parents followed through `elements` (each element's models by id).
fn path_of(elements: &BTreeMap<String, Vec<(String, Ref)>>, element: &str, i: usize) -> String {
    let (name, parent) = &elements[element][i];
    let up = match parent {
        Ref::None => return format!("Workspace.DalbitSeoul.Towers.{name}"),
        Ref::Local(p) => path_of(elements, element, *p as usize - 1),
        Ref::Foreign(id, p) => path_of(elements, id.as_str(), *p as usize - 1),
    };
    format!("{up}.{name}")
}

#[test]
fn the_lift_stops_paths_resolve() {
    let mut elements: BTreeMap<String, Vec<(String, Ref)>> = BTreeMap::new();
    let mut resolved = BTreeSet::new();
    let models = |w: &ElementWriter| -> Vec<(String, Ref)> {
        w.rows()
            .models
            .iter()
            .map(|m| (m.name.clone(), m.parent.clone()))
            .collect()
    };
    for tower in TowerKey::ALL {
        let container_id = ElementId::container(tower).rows_id(ROWS_SECTION, ROWS_KIND).unwrap();
        let mut w = ElementWriter::new(container_id.clone());
        let c = write_models(&mut w, &Slot::container(tower), Ref::None, false).unwrap();
        assert_eq!(c.element, Ref::Local(1));
        assert!(c.unwritten.is_empty());
        assert_eq!(w.rows().models[0].stream, Stream::Nonatomic);
        elements.insert(container_id.as_str().to_owned(), models(&w));
        for floor in Floor::ALL {
            let id = floor
                .slot(tower)
                .id()
                .unwrap()
                .rows_id(ROWS_SECTION, ROWS_KIND)
                .unwrap();
            let mut w = ElementWriter::new(id.clone());
            let mut bare = ElementWriter::new(id.clone());
            let none = write_models(
                &mut bare,
                &floor.slot(tower),
                Ref::Foreign(container_id.clone(), 1),
                false,
            )
            .unwrap();
            assert_eq!(none.lift_lobby, None, "{floor}: a LiftLobby with no lift");
            let lobby = write_models(&mut w, &floor.slot(tower), Ref::Foreign(container_id.clone(), 1), true).unwrap();
            assert!(lobby.unwritten.is_empty());
            assert_eq!(lobby.heads.is_some(), *floor == Floor::Lobby);
            elements.insert(id.as_str().to_owned(), models(&w));
            let Some(Ref::Local(lift)) = lobby.lift_lobby else {
                panic!("{floor}: no LiftLobby");
            };
            let path = path_of(&elements, id.as_str(), lift as usize - 1);
            assert_eq!(path, lift_path(tower, *floor));
            resolved.insert(path);
        }
    }
    let page = std::fs::read_to_string(TOWERS_PAGE).unwrap();
    let today: Vec<&str> = page
        .lines()
        .filter_map(|l| {
            l.split_once(PATH_FIELD)
                .and_then(|(_, rest)| rest.split_once('"'))
                .map(|(p, _)| p)
        })
        .collect();
    assert!(!today.is_empty(), "the page has a Lifts table");
    for path in today {
        assert!(resolved.contains(path), "{path} doesn't resolve");
    }
}
