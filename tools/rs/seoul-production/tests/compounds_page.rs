//! The compounds against Production's committed page (package PR1), at page precision: the compound index places every
//! member with the plinth the Python's moved re-scan finds; each compound's `Compounds` row (its riser included) equals
//! the page's; each riser's well clears its floor's cabinet and base-plate keep-outs, and the fence feet it reaches
//! into are pinned (the keep-outs' clash agreeing with the plan reach on every item); and every part, Meta, model and
//! Gates row of each `Compound%02d` element equals the page's (the house ids numbered on from the compounds before it).
//!
//! `cargo test -p seoul-production --release --test compounds_page`
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use datum::Datum;
use geom::pymath::dist_312;
use geom::{Milli, Vec2};
use keepout::place::clash;
use luaupage::{Map, Value};
use seoul_core::archive::{Archive, Object};
use seoul_core::decode::read_section;
use seoul_core::element::ElementRows;
use seoul_core::facts::PeerSection;
use seoul_core::facts::peers::{RigBar, RigBox};
use seoul_core::facts::production::{
    ArrayModule, Cabinet, CabinetKind, CompoundRow, Gate, Ladder, Pylon, PylonArray, RiserBox,
};
use seoul_core::finishes::Finishes;
use seoul_core::peers::{At, PageTree};
use seoul_core::rows::{Cell, Ref, RowKey};
use seoul_core::{ElementId, Frames};
use seoul_production::compound_index::{CompoundObjects, compound_index, compounds, mid, moved, nearest_plinth};
use seoul_production::compounds::detail::{FIT_TOL, role};
use seoul_production::compounds::floor::{FloorKind, FloorOut, compound_floor};
use seoul_production::compounds::ladder::{AVATAR_H, BALUSTRADE_H, HouseValues};
use seoul_production::compounds::rows::{compound_id, compound_rows, house_use};
use seoul_production::compounds::writer::HouseSerial;
use seoul_production::names::rows::compound_placement;
use seoul_production::risers::{RiserArchive, riser, well_solid};

/// Production's committed pages, under the repo.
const PAGES: &str = "studio/context";
/// The compounds.
const COMPOUNDS: u32 = 8;
/// The `Compounds` table's key.
const KEY: &str = "Compounds";

/// The parts whose centre may differ from the page by up to [`LIBM_CENTRE_TOL`] off macOS: (compound, part index,
/// sourceId). Each is a guard post on the rail's midpoint, an exact half-milli tie (x = 1781.7135). The frozen Python
/// wrote the page on the Mac, where `cos(radians(64.0016063842326))` (`compounds::plan::unit`) is Apple libm's
/// 3fdc0ddc291b9532; glibc gives 3fdc0ddc291b9531, the correctly rounded value (the exact cosine lies 0.44 ulp above
/// it). The post's x is then 409bd6da9fbe76c9 on the Mac, rounding to 1781.714, and 409bd6da9fbe76c8 under glibc,
/// rounding to 1781.713. No tie rule reproduces the Mac's rounding across the page's other near-ties, so the page stays
/// the Mac's and other targets allow these two parts' centres the one milli.
const LIBM_TIE_PARTS: [(u32, usize, &str); 2] = [
    (5, 531, "production.safety_guard.009"),
    (5, 536, "production.safety_guard.010"),
];
/// The most a [`LIBM_TIE_PARTS`] centre may differ from the page off macOS, in thousandths: one lattice step.
const LIBM_CENTRE_TOL: i64 = 1;

/// Whether a part's centre agrees with the page's: exactly, or (off macOS, for a [`LIBM_TIE_PARTS`] part) within
/// [`LIBM_CENTRE_TOL`] on each axis.
fn centre_agrees(n: u32, k: usize, source_id: &str, got: [Milli; 3], want: [Milli; 3]) -> bool {
    if got == want {
        return true;
    }
    let tie_part = LIBM_TIE_PARTS.contains(&(n, k, source_id));
    !cfg!(target_os = "macos") && tie_part && got.iter().zip(&want).all(|(g, w)| (g.0 - w.0).abs() <= LIBM_CENTRE_TOL)
}

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

struct World {
    archive: Archive,
    frames: Frames,
    house: HouseValues,
}

fn world() -> World {
    let datum = Datum::load(&repo()).unwrap();
    World {
        archive: Archive::load(&repo()).unwrap(),
        frames: Frames::load(&repo()).unwrap(),
        house: HouseValues {
            avatar_h: datum.plan().value(AVATAR_H).unwrap(),
            balustrade_h: datum.plan().value(BALUSTRADE_H).unwrap(),
        },
    }
}

/// Every compound's floor and riser, in order.
fn floors_and_risers(w: &World) -> Vec<(FloorOut, RiserBox)> {
    let index = compound_index(&w.archive).unwrap();
    let pick = |r: &str| w.archive.role(r);
    let (shafts, routes, stages) = (pick(role::SHAFT), pick(role::CABLE_ROUTE), pick(role::STAGE));
    let reads = RiserArchive {
        shafts: &shafts,
        routes: &routes,
        stage: stages[0],
    };
    compounds(&index)
        .into_iter()
        .map(|n| {
            let objs = CompoundObjects::from_archive(&w.frames, &index, &w.archive, n).unwrap();
            let floor = compound_floor(n, &w.frames, &objs).unwrap();
            let box_ = riser(n, &w.frames, &reads, &floor).unwrap();
            (floor, box_)
        })
        .collect()
}

// ---- the page's Compounds table ----

fn rbox(at: At<'_>, v: &Value, place: &str) -> RigBox {
    let m = at.map(v, place).unwrap();
    RigBox {
        id: at.string_at(m, "Id", place).unwrap(),
        c: at.vec3_at(m, "C", place).unwrap(),
        s: at.vec3_at(m, "S", place).unwrap(),
        yaw: at.number_at(m, "Yaw", place).unwrap(),
    }
}

fn bar(at: At<'_>, v: &Value, place: &str) -> RigBar {
    let m = at.map(v, place).unwrap();
    RigBar {
        id: at.string_at(m, "Id", place).unwrap(),
        a: at.vec3_at(m, "A", place).unwrap(),
        b: at.vec3_at(m, "B", place).unwrap(),
        w: at.number_at(m, "W", place).unwrap(),
        h: at.number_at(m, "H", place).unwrap(),
    }
}

fn get<'v>(at: At<'_>, m: &'v Map, key: &str) -> &'v Value {
    at.get(m, key, key).unwrap()
}

fn bars(at: At<'_>, m: &Map, key: &str) -> Vec<RigBar> {
    at.list_or_none(m, key, key)
        .unwrap()
        .iter()
        .map(|v| bar(at, v, key))
        .collect()
}

fn boxes(at: At<'_>, m: &Map, key: &str) -> Vec<RigBox> {
    at.list_or_none(m, key, key)
        .unwrap()
        .iter()
        .map(|v| rbox(at, v, key))
        .collect()
}

fn kind(name: &str) -> CabinetKind {
    [CabinetKind::Distribution, CabinetKind::Network, CabinetKind::Haze]
        .into_iter()
        .find(|k| k.name() == name)
        .unwrap()
}

fn page_row(at: At<'_>, v: &Value) -> CompoundRow {
    let m = at.map(v, KEY).unwrap();
    let g = at.map(get(at, m, "Gate"), "Gate").unwrap();
    let r = at.map(get(at, m, "Riser"), "Riser").unwrap();
    let p = at.map(get(at, m, "Pylon"), "Pylon").unwrap();
    let l = at.map(get(at, p, "Ladder"), "Ladder").unwrap();
    let a = at.map(get(at, p, "Array"), "Array").unwrap();
    CompoundRow {
        index: at.count_at(m, "Index", KEY).unwrap(),
        id: at.string_at(m, "Id", KEY).unwrap(),
        centre: at.vec3_at(m, "Centre", KEY).unwrap(),
        yaw: at.number_at(m, "Yaw", KEY).unwrap(),
        azimuth: at.number_at(m, "Azimuth", KEY).unwrap(),
        pad: rbox(at, get(at, m, "Pad"), "Pad"),
        plinth: rbox(at, get(at, m, "Plinth"), "Plinth"),
        fences: bars(at, m, "Fences"),
        gate: Gate {
            id: at.string_at(g, "Id", "Gate").unwrap(),
            hinge: at.vec3_at(g, "Hinge", "Gate").unwrap(),
            gap: at.number_at(g, "Gap", "Gate").unwrap(),
            width: at.number_at(g, "Width", "Gate").unwrap(),
            height: at.number_at(g, "Height", "Gate").unwrap(),
            closed_yaw: at.number_at(g, "ClosedYaw", "Gate").unwrap(),
            open_yaw: at.number_at(g, "OpenYaw", "Gate").unwrap(),
        },
        cabinets: at
            .list_or_none(m, "Cabinets", KEY)
            .unwrap()
            .iter()
            .map(|v| Cabinet {
                row: rbox(at, v, "Cabinets"),
                kind: kind(
                    &at.string_at(at.map(v, "Cabinets").unwrap(), "Kind", "Cabinets")
                        .unwrap(),
                ),
            })
            .collect(),
        riser: RiserBox {
            index: at.count_at(r, "Index", "Riser").unwrap(),
            id: at.string_at(r, "Id", "Riser").unwrap(),
            source_object_id: at.string_at(r, "SourceObjectId", "Riser").unwrap(),
            c: at.vec3_at(r, "C", "Riser").unwrap(),
            s: at.vec3_at(r, "S", "Riser").unwrap(),
            yaw: at.number_at(r, "Yaw", "Riser").unwrap(),
        },
        pylon: Pylon {
            columns: bars(at, p, "Columns"),
            horizontals: bars(at, p, "Horizontals"),
            diagonals: bars(at, p, "Diagonals"),
            cap: rbox(at, get(at, p, "Cap"), "Cap"),
            ladder: Ladder {
                stiles: bars(at, l, "Stiles"),
                rungs: bars(at, l, "Rungs"),
            },
            platforms: boxes(at, p, "Platforms"),
            guards: bars(at, p, "Guards"),
            tray: rbox(at, get(at, p, "Tray"), "Tray"),
            array: PylonArray {
                hanger: bar(at, get(at, a, "Hanger"), "Hanger"),
                suspension: bar(at, get(at, a, "Suspension"), "Suspension"),
                modules: at
                    .list_or_none(a, "Modules", "Array")
                    .unwrap()
                    .iter()
                    .map(|v| {
                        let mm = at.map(v, "Modules").unwrap();
                        ArrayModule {
                            row: rbox(at, v, "Modules"),
                            index: at.count_at(mm, "Index", "Modules").unwrap(),
                            aim: at.number_at(mm, "Aim", "Modules").unwrap(),
                        }
                    })
                    .collect(),
            },
        },
    }
}

fn page_compounds() -> Vec<CompoundRow> {
    let section = PeerSection::Production;
    let tree = PageTree::read(&repo().join(PAGES), section).unwrap();
    let at = At::new(section.key());
    at.list_or_none(&tree.table, KEY, KEY)
        .unwrap()
        .iter()
        .map(|v| page_row(at, v))
        .collect()
}

// ---- the tests ----

#[test]
fn the_index_places_each_member_as_the_moved_rescan_does() {
    let w = world();
    let index = compound_index(&w.archive).unwrap();
    assert_eq!(compounds(&index), (1..=COMPOUNDS).collect::<Vec<_>>());
    let moved_of = |o: &Object| {
        let m = index.members.iter().find(|m| m.id == o.id).unwrap();
        moved(&w.frames, o, m.shift_y)
    };
    let plinths: Vec<Object> = w.archive.role(role::PLINTH).into_iter().map(moved_of).collect();
    let refs: Vec<&Object> = plinths.iter().collect();
    for m in &index.members {
        let again = nearest_plinth(&refs, mid(&moved_of(w.archive.object(&m.id).unwrap())).unwrap()).unwrap();
        assert_eq!(again, m.compound, "{}", m.id);
    }
    let all: usize = role::PRODUCTION_ROLES.iter().map(|r| w.archive.role(r).len()).sum();
    assert_eq!(index.members.len(), all);
    println!(
        "compound index: {} members in {COMPOUNDS} compounds",
        index.members.len()
    );
}

#[test]
fn the_compounds_rows_are_the_pages() {
    let w = world();
    let page = page_compounds();
    assert_eq!(page.len(), COMPOUNDS as usize);
    let got: Vec<CompoundRow> = floors_and_risers(&w)
        .into_iter()
        .map(|(floor, r)| floor.layout.parts.with_riser(r))
        .collect();
    for (g, p) in got.iter().zip(&page) {
        assert_eq!(g.riser, p.riser, "compound {}: Riser", p.index);
        assert_eq!(g.gate, p.gate, "compound {}: Gate", p.index);
        assert_eq!(g.pylon, p.pylon, "compound {}: Pylon", p.index);
        assert_eq!(g, p, "compound {}", p.index);
    }
    let members: usize = got
        .iter()
        .map(|c| c.fences.len() + c.cabinets.len() + c.pylon.columns.len() + c.pylon.ladder.rungs.len())
        .sum();
    println!(
        "Compounds: {} rows as the page's ({members} fence, cabinet, column and rung rows among them)",
        got.len()
    );
}

/// The plan overlap of a riser's well with a floor item: the depth it reaches in across the item's nearer edge, in the
/// plinth's frame (0 when apart).
fn reach_into(floor: &FloorOut, r: &RiserBox, rect: [f64; 4]) -> f64 {
    let p = &floor.layout.parts.plinth;
    let f = seoul_production::compounds::plan::frame(p);
    let corners = seoul_production::compounds::plan::box_corners(&RigBox {
        id: r.id.clone(),
        c: r.c,
        s: r.s,
        yaw: r.yaw,
    });
    let loc: Vec<(f64, f64)> = corners.iter().map(|&q| f.to_local(q)).collect();
    let (u0, u1) = loc
        .iter()
        .fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), q| (a.min(q.0), b.max(q.0)));
    let (v0, v1) = loc
        .iter()
        .fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), q| (a.min(q.1), b.max(q.1)));
    let du = u1.min(rect[1]) - u0.max(rect[0]);
    let dv = v1.min(rect[3]) - v0.max(rect[2]);
    if du <= 0.0 || dv <= 0.0 { 0.0 } else { du.min(dv) }
}

/// The floor items a riser's well reaches into on the Python's build: (compound, kind, depth to the thousandth). The
/// riser stands against the fence's inner face, and a post's foot plate is wider than the rail, so a fence foot across
/// from the well reaches over its edge (the hatch's and the guard's `_fence_reach` meet it); none is a cabinet or a
/// base plate.
const PINNED: [(u32, FloorKind, f64); 12] = [
    (1, FloorKind::FenceFoot, 0.333),
    (2, FloorKind::FenceFoot, 0.134),
    (2, FloorKind::FenceFoot, 0.133),
    (3, FloorKind::FenceFoot, 0.133),
    (3, FloorKind::FenceFoot, 0.134),
    (4, FloorKind::FenceFoot, 0.333),
    (5, FloorKind::FenceFoot, 0.134),
    (5, FloorKind::FenceFoot, 0.133),
    (6, FloorKind::FenceFoot, 0.134),
    (6, FloorKind::FenceFoot, 0.133),
    (7, FloorKind::FenceFoot, 0.332),
    (8, FloorKind::FenceFoot, 0.3),
];

#[test]
fn each_riser_clears_its_cabinets_and_base_plates_and_the_fence_feet_are_pinned() {
    let w = world();
    let mut reached = Vec::new();
    for (floor, r) in floors_and_risers(&w) {
        let well = well_solid(&floor.layout, &r).unwrap();
        for (item, k) in floor.layout.items.iter().zip(&floor.keep_outs) {
            let d = reach_into(&floor, &r, item.rect);
            let cut = clash(&well, k.solid(), FIT_TOL).unwrap();
            assert_eq!(cut, d > FIT_TOL, "{}: {:?} reached {d}, clash {cut}", r.id, item.kind);
            if d > FIT_TOL {
                assert!(!item.kind.riser_clears(), "{}: {:?} {d}", r.id, item.kind);
                reached.push((r.index, item.kind, geom::pymath::pyround(d, 3)));
            }
        }
    }
    assert_eq!(reached, PINNED.to_vec());
    println!(
        "risers: cabinets and base plates clear; {} fence feet reached into, as pinned",
        reached.len()
    );
}

/// A part's model's name and its parent's name ("" for none), in `rows`.
fn model_path(rows: &ElementRows, model: &Ref) -> (String, String, String) {
    let Ref::Local(m) = model else {
        panic!("a part with no local model")
    };
    let row = &rows.models[*m as usize - 1];
    let parent = match &row.parent {
        Ref::Local(p) => rows.models[*p as usize - 1].name.clone(),
        _ => String::new(),
    };
    (row.name.clone(), parent, row.stream.name().to_owned())
}

#[test]
fn the_compound_models_are_the_pages() {
    let w = world();
    let page = read_section(&repo().join(PAGES), "Production").unwrap().rows;
    let finishes = Finishes::load(&repo()).unwrap();
    let mut base = HouseSerial::default();
    let mut total = 0;
    for (floor, r) in floors_and_risers(&w) {
        let parts = &floor.layout.parts;
        let n = parts.index;
        let owner = ElementId::new(compound_id(n).unwrap().as_str()).unwrap();
        let out = compound_rows(owner, parts, &r, w.house, base.clone(), &finishes).unwrap();
        let used = house_use(parts, w.house).unwrap();
        let after = base.add(&used);
        assert_eq!(out.layout, after, "compound {n}: the house serial");
        base = after;
        let rows = &out.rows;
        let placement = compound_placement(n);
        let want: Vec<(usize, &seoul_core::rows::Part)> = page
            .parts
            .iter()
            .enumerate()
            .filter(|(_, p)| p.meta > 0 && page.meta[p.meta as usize - 1].placement == placement)
            .collect();
        assert_eq!(rows.parts.len(), want.len(), "compound {n}: parts");
        for (k, (g, (_, p))) in rows.parts.iter().zip(&want).enumerate() {
            let at = format!("compound {n} part {k}");
            assert_eq!(
                rows.meta[g.meta as usize - 1],
                page.meta[p.meta as usize - 1],
                "{at}: Meta"
            );
            assert_eq!(model_path(rows, &g.model), model_path(&page, &p.model), "{at}: model");
            let meta = &rows.meta[g.meta as usize - 1];
            assert!(
                centre_agrees(n, k, &meta.source_id, g.centre, p.centre),
                "{at} ({meta:?}): centre {:?} against the page's {:?}",
                g.centre,
                p.centre
            );
            assert_eq!(
                (g.shape, g.size, g.angles, &g.finish, &g.flags),
                (p.shape, p.size, p.angles, &p.finish, &p.flags),
                "{at} ({meta:?})"
            );
        }
        let gates = rows.rows(RowKey::Gates);
        assert_eq!(gates.len(), 1, "compound {n}: one gate");
        let leaf = |cells: &[Cell], rs: &ElementRows| match &cells[0] {
            Cell::Ref(m) => model_path(rs, m),
            other => panic!("{other:?}"),
        };
        let page_gate = page
            .rows(RowKey::Gates)
            .iter()
            .find(|g| leaf(g, &page).1 == seoul_production::names::rows::compound_model(n))
            .expect("the page's gate");
        assert_eq!(
            leaf(&gates[0], rows),
            leaf(page_gate, &page),
            "compound {n}: the gate's model"
        );
        let carrier = |cells: &[Cell]| match &cells[8] {
            Cell::Ref(Ref::Local(i)) => *i as usize,
            other => panic!("{other:?}"),
        };
        assert_eq!(
            want[carrier(&gates[0]) - 1].0 + 1,
            carrier(page_gate),
            "compound {n}: the gate's carrier"
        );
        assert_eq!(gates[0][1..8], page_gate[1..8], "compound {n}: the gate's values");
        assert_eq!(gates[0][9], page_gate[9], "compound {n}: the gate's sound");
        total += rows.parts.len();
    }
    println!("{COMPOUNDS} compound models, {total} parts, as the page's");
}

#[test]
fn the_riser_and_index_tie_to_the_archive() {
    let w = world();
    for (floor, r) in floors_and_risers(&w) {
        let shaft = w.archive.object(&r.source_object_id).unwrap();
        assert_eq!(shaft.role, role::SHAFT);
        let c = floor.layout.parts.centre;
        assert!(dist_312(Vec2::new(c.x, c.y), Vec2::new(r.c.x, r.c.y)) < floor.layout.parts.plinth.s.x);
    }
}
