//! The junction's checks on its built rows (b7's design, `docs/detail-notes/66/facade-detail.md` section 12, redoing
//! section 8's on what the package builds): GUST as the port builds it, lowered with the switch on, and
//! `game::junction::junction` run on it with the switch on, the building's plate and the lowered rows as its fixed
//! rows, as the run gives them.
//!
//! - **The rows are the table's** (section 5's class counts): each element holds its key's built pieces of the table,
//!   in table order, each row of its class's finish and its piece's shape; no other element has a row.
//! - **No overlap** of two solids of different finishes outside section 6's accepted list ([`OVERLAP_ACCEPTED`]), over
//!   the new rows and the fixed set, J's own study rows as the crate builds them (mullions, the mid ring and its line
//!   with their mitre wedges, the braces and their lines, the roof posts: [`STUDY_SITES`]). Upright cylinders are
//!   tested as cylinders (`geom::gjk::proximity`), every other part by separating axes as its box.
//! - **No same-way coplanar faces** of different finishes outside the accepted list ([`COPLANAR_ACCEPTED`]), each part
//!   read as `towers.coplanar` reads it (`planar::coplanar::face_overlap` over its sliver), with its rule for hidden
//!   faces: a face facing down in the slab's plane, held by its element's declared slab seat
//!   (`game::junction::seats`, `checks::coplanar::seated`), stands on the slab and shows nowhere (b6's ruling: the
//!   kerbs' and shoes' undersides meet at lattice slivers of touching edges).
//! - **Nothing inside the plate** or the sitting steps outside it (`keep::plate`, the keep-out `junction` itself is
//!   given).
//! - **Each collar seated**: every grid point of a corner collar's footprint stands on stone (a drum, kerb or return).
//! - **Each corner closed**: no grid point inside a corner of J, within the kerb's depth of both its faces, is open
//!   slab: a part stands over it below the kerb's top.
//!
//! The one tolerance is section 6's, `Kit.Detail.COPLANAR_TOL`: two faces within it of one plane are in it, so solids
//! meeting within it touch and do not overlap, and a point within it of a solid is on it. The grid is the checks'
//! (`checks::grid::GRID`).
//!
//! Run: `cargo test -p seoul-facades --test game_junction_checks` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod ground_support;
mod support;

use std::collections::{BTreeMap, BTreeSet};
use std::sync::OnceLock;

use geom::gjk::{Proximity, proximity};
use geom::sat::overlap_solids;
use geom::solid::{Cylinder, Face};
use geom::{Frame, RowAngles, Solid, Vec2};
use ground_support::{Built, built, repo};
use kit::Kit;
use planar::coplanar::face_overlap;
use planar::sliver_area;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Shape;
use seoul_facades::checks::coplanar::seated;
use seoul_facades::checks::grid::GRID;
use seoul_facades::checks::{LIST_MAX, row_solid};
use seoul_facades::game::GameOut;
use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::ground::check::is_junction_glow;
use seoul_facades::game::junction::keys::{ClassId, JunctionKey, PieceShape};
use seoul_facades::game::junction::table::{Piece, table};
use seoul_facades::game::junction::{JunctionInputs, Switch, element_of_key, junction, seats};
use seoul_facades::game::layers::Seat;
use seoul_facades::keep::Junction;
use seoul_facades::keep::column::INDEX_CELL;
use seoul_facades::keep::plate::PlateValues;
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::{Coplanar, Lowered, PartRow, lower_switched};
use seoul_facades::names::{Builder, ElementId, Mat};
use seoul_facades::study::gust::sites::junction as sites;
use seoul_facades::study::{PieceTag, Prim};
use spatial::Grid3;

/// The table's study classes and the html lines of the crate's rows of each (`game_junction.rs`'s frame proof ties
/// them one to one): the fixed set.
const STUDY_SITES: [(ClassId, &[u32]); 6] = [
    (ClassId::FxMullion, &[sites::MULLIONS]),
    (ClassId::FxRing, &[sites::FLOOR]),
    (ClassId::FxRingLine, &[sites::FLOOR_LINE]),
    (ClassId::FxBrace, &[sites::X_BAR_A, sites::X_BAR_B]),
    (ClassId::FxBraceLine, &[sites::X_LINE_A, sites::X_LINE_B]),
    (ClassId::FxPost, &[sites::POSTS]),
];

/// Section 6's accepted overlaps of different finishes: the corner drums over the corner mullions' feet (item 1) and
/// the kerb joints sunk in their kerbs, the doorways' in their kerb stubs (item 3). Item 2, the roof post shoes in
/// block 2's band, is no pair here: the band is not of the fixed set.
const OVERLAP_ACCEPTED: [(ClassId, ClassId); 3] = [
    (ClassId::Drum, ClassId::FxMullion),
    (ClassId::KerbJoint, ClassId::Kerb),
    (ClassId::DoorKerbJoint, ClassId::DoorKerb),
];
/// Section 6's accepted same-way coplanar faces: the drums' and corner mullions' undersides on the slab.
const COPLANAR_ACCEPTED: [(ClassId, ClassId); 1] = [(ClassId::Drum, ClassId::FxMullion)];
/// The stone a collar stands on (section 8): a drum, a kerb or a return.
const STONE: [ClassId; 3] = [ClassId::Drum, ClassId::Kerb, ClassId::KerbReturn];
/// The table's constants the corner check reads: the slab's top, the kerb's top and the kerb's court-side depth.
const K_FOOT: &str = "FOOT";
const K_KERB_TOP: &str = "KERB_Y1";
const K_KERB_DEPTH: &str = "KERB_D0";
/// Half: a half size.
const HALF: f64 = 2.0;

/// GUST built once, with its element map and coplanar values as the run makes them.
struct Gust {
    b: Built,
    map: ElementMap,
    coplanar: Coplanar,
    kit: Kit,
}

fn gust() -> &'static Gust {
    static GUST: OnceLock<Gust> = OnceLock::new();
    GUST.get_or_init(|| {
        let b = built(TowerKey::Gust);
        let kit = Kit::load(&repo()).unwrap();
        let mut map = ElementMap::of(b.place.tower, &b.t, &b.t.prims).unwrap();
        let shown = seoul_facades::game::show::ShowKit {
            roles: seoul_facades::game::show::ShowRole::ALL,
            chamfer_sample: chamfer(&kit),
        };
        let show = seoul_facades::game::show::show_sampled(&b.t, &b.t.prims, &b.place, &shown).unwrap();
        map.assign_runs(&show).unwrap();
        let coplanar = Coplanar::read(&kit).unwrap().0;
        Gust { b, map, coplanar, kit }
    })
}

/// Kit's chamfer sample.
fn chamfer(kit: &Kit) -> f64 {
    seoul_facades::game::show::chamfer_sample(&seoul_towerkit::values::face_kit(kit).unwrap())
}

/// GUST lowered with the switch on, as the run lowers it.
fn lowered() -> &'static Lowered {
    static ON: OnceLock<Lowered> = OnceLock::new();
    ON.get_or_init(|| {
        let g = gust();
        lower_switched(
            &g.b.t,
            &g.b.t.prims,
            &g.b.place,
            &|mat: Mat| finish(mat, g.b.place.tower),
            &|tag: &PieceTag| g.map.element_of(tag),
            &[],
            g.coplanar,
            Some(chamfer(&g.kit)),
            &[],
            &[],
            Switch::On,
        )
        .unwrap()
    })
}

/// The building's plate, the junction's keep-out under the move.
fn plate() -> &'static Junction {
    static PLATE: OnceLock<Junction> = OnceLock::new();
    PLATE.get_or_init(|| PlateValues::read(&gust().kit).unwrap().0.keep_out())
}

/// GUST's warm junction prism.
fn glow() -> &'static Prim {
    gust().b.t.prims.iter().find(|p| is_junction_glow(p)).unwrap()
}

/// The package's rows with the switch on, and each table key's element.
struct Glazed {
    out: GameOut,
    elements: BTreeMap<JunctionKey, ElementId>,
}

fn glazed() -> &'static Glazed {
    static GLAZED: OnceLock<Glazed> = OnceLock::new();
    GLAZED.get_or_init(|| {
        let g = gust();
        let fixed: Vec<&PartRow> = lowered().rows.values().flatten().collect();
        let element_of = |tag: &PieceTag| g.map.element_of(tag);
        let inputs = JunctionInputs {
            switch: Switch::On,
            t: &g.b.t,
            place: &g.b.place,
            element_of: &element_of,
            fixed: &fixed,
            plate: Some(plate()),
            coplanar: g.coplanar,
            hall: Switch::Off,
        };
        let out = junction(&inputs).unwrap();
        let elements = table()
            .unwrap()
            .built_for(Switch::Off)
            .unwrap()
            .map(|p| (p.key, element_of_key(g.b.place.tower, p.key).unwrap()))
            .collect();
        Glazed { out, elements }
    })
}

/// A part the checks read: its class, its element, its row, whether it is an upright cylinder and whether the package made it.
struct Item {
    class: ClassId,
    element: ElementId,
    row: PartRow,
    upright: bool,
    new: bool,
}

impl Item {
    /// Its solid: an upright cylinder as its cylinder, any other part as `towers.coplanar` reads it (a cylinder as its
    /// box).
    fn solid(&self) -> Solid {
        if self.upright {
            let [yaw, pitch, roll] = self.row.angles;
            let frame = Frame::from_row(self.row.centre, RowAngles { yaw, pitch, roll });
            Solid::Cylinder(Cylinder::from_row(frame, self.row.size).unwrap())
        } else {
            row_solid(&self.row).unwrap()
        }
    }

    /// A name for a message.
    fn name(&self) -> String {
        let c = self.row.centre;
        format!("{} at ({:.2}, {:.2}, {:.2})", self.class, c.x, c.y, c.z)
    }
}

/// The table's built pieces of each key, in table order.
fn pieces_by_key() -> BTreeMap<JunctionKey, Vec<&'static Piece>> {
    let mut by_key: BTreeMap<JunctionKey, Vec<&Piece>> = BTreeMap::new();
    for p in table().unwrap().built_for(Switch::Off).unwrap() {
        by_key.entry(p.key).or_default().push(p);
    }
    by_key
}

/// A row's shape for a piece's.
fn row_shape(shape: PieceShape) -> Shape {
    match shape {
        PieceShape::Box => Shape::Box,
        PieceShape::CylY | PieceShape::CylN => Shape::Cyl,
    }
}

/// The package's rows as items, each with its table piece's class (the rows are the table's, in table order: the
/// first check). Fails while the package makes no rows.
fn new_items() -> Vec<Item> {
    let g = glazed();
    let mut items = Vec::new();
    for (key, pieces) in pieces_by_key() {
        let id = g.elements[&key];
        let rows = g.out.rows.get(&id).map_or(&[][..], Vec::as_slice);
        assert_eq!(
            rows.len(),
            pieces.len(),
            "{key} ({id}): its rows, the table's built pieces"
        );
        items.extend(rows.iter().zip(pieces).map(|(r, p)| Item {
            class: p.class,
            element: id,
            row: r.part.clone(),
            upright: p.shape == PieceShape::CylY,
            new: true,
        }));
    }
    items
}

/// The fixed set: J's study rows as the crate builds them with the switch on, wedges included.
fn fixed_items() -> Vec<Item> {
    let mut items = Vec::new();
    let rows = lowered()
        .rows
        .iter()
        .flat_map(|(e, rs)| rs.iter().map(move |r| (*e, r)));
    for (element, r) in rows.filter(|(_, r)| r.tag.builder == Builder::Gust) {
        if let Some((class, _)) = STUDY_SITES.iter().find(|(_, lines)| lines.contains(&r.tag.site)) {
            items.push(Item {
                class: *class,
                element,
                row: r.clone(),
                upright: false,
                new: false,
            });
        }
    }
    items
}

/// The checks' tolerance: `Kit.Detail.COPLANAR_TOL` (module doc).
fn tol() -> f64 {
    gust().coplanar.tol
}

/// Whether `pair`'s classes are on `list`, either way round.
fn accepted(list: &[(ClassId, ClassId)], a: ClassId, b: ClassId) -> bool {
    list.iter().any(|(x, y)| (*x, *y) == (a, b) || (*x, *y) == (b, a))
}

/// Every pair of items of different finishes, at least one new, whose boxes grown by the tolerance meet.
fn pairs(items: &[Item]) -> Vec<(usize, usize)> {
    let mut grid = Grid3::new(INDEX_CELL).unwrap();
    for (i, item) in items.iter().enumerate() {
        grid.insert(i, item.solid().aabb().unwrap().expand(tol()).unwrap())
            .unwrap();
    }
    grid.pairs()
        .into_iter()
        .filter(|(i, j)| {
            let (a, b) = (&items[*i], &items[*j]);
            a.row.finish != b.row.finish && (a.new || b.new)
        })
        .collect()
}

/// Whether two solids overlap deeper than the tolerance: by separating axes when both are flat-faced, else by their
/// exact proximity.
fn overlap(a: &Solid, b: &Solid) -> bool {
    if a.is_exact_polyhedron() && b.is_exact_polyhedron() {
        return overlap_solids(a, b, tol()).unwrap().is_some();
    }
    matches!(proximity(a, b).unwrap(), Proximity::Overlapping(p) if p.depth > tol())
}

/// Asserts `found` is empty, listing the first few.
fn none(what: &str, found: &[String]) {
    let shown: Vec<&String> = found.iter().take(LIST_MAX).collect();
    assert!(found.is_empty(), "{} {what}: {shown:#?}", found.len());
}

/// Every item: the package's rows and the fixed set.
fn items() -> &'static [Item] {
    static ITEMS: OnceLock<Vec<Item>> = OnceLock::new();
    ITEMS.get_or_init(|| {
        let mut items = new_items();
        items.extend(fixed_items());
        items
    })
}

/// Section 5: each element holds its key's built pieces, in table order, each row of its class's finish and its
/// piece's shape; the package writes no other element.
#[test]
fn the_rows_are_the_tables_built_pieces() {
    let g = glazed();
    let t = table().unwrap();
    let keys = pieces_by_key();
    let written: BTreeSet<ElementId> = g.out.rows.keys().copied().collect();
    let expected: BTreeSet<ElementId> = keys.keys().map(|k| g.elements[k]).collect();
    assert_eq!(written, expected, "the package's elements, one a key");
    for (key, pieces) in &keys {
        let rows = &g.out.rows[&g.elements[key]];
        assert_eq!(rows.len(), pieces.len(), "{key}: its rows");
        for (i, (r, p)) in rows.iter().zip(pieces).enumerate() {
            let class = t.class(p.class).unwrap();
            assert_eq!(r.part.finish, class.finish, "{key} row {i}: a {}'s finish", p.class);
            assert_eq!(r.part.shape, row_shape(p.shape), "{key} row {i}: a {}'s shape", p.class);
        }
    }
}

/// No two solids of different finishes overlap, outside section 6's accepted list.
#[test]
fn no_different_finishes_overlap() {
    let items = items();
    let solids: Vec<Solid> = items.iter().map(Item::solid).collect();
    let found: Vec<String> = pairs(items)
        .into_iter()
        .filter(|(i, j)| !accepted(&OVERLAP_ACCEPTED, items[*i].class, items[*j].class))
        .filter(|(i, j)| overlap(&solids[*i], &solids[*j]))
        .map(|(i, j)| format!("{} in {}", items[i].name(), items[j].name()))
        .collect();
    none("overlaps of different finishes", &found);
}

/// No two parts of different finishes have same-way faces in one plane overlapping by more than the sliver, outside
/// section 6's accepted list.
#[test]
fn no_same_way_coplanar_faces_of_different_finishes() {
    let items = items();
    let polys: Vec<_> = items
        .iter()
        .map(|i| row_solid(&i.row).unwrap().polyhedron().unwrap())
        .collect();
    let sliver = sliver_area(tol());
    let g = gust();
    let all_seats = seats(g.b.place.tower, &g.b.place, Switch::Off).unwrap();
    let found: Vec<String> = pairs(items)
        .into_iter()
        .filter(|(i, j)| !accepted(&COPLANAR_ACCEPTED, items[*i].class, items[*j].class))
        .filter(|(i, j)| {
            let (a, b) = (&polys[*i], &polys[*j]);
            let held: Vec<&Seat> = [items[*i].element, items[*j].element]
                .iter()
                .filter_map(|e| all_seats.get(e))
                .flatten()
                .collect();
            let hidden = |f: &Face| held.iter().any(|s| seated(f, s, tol()));
            a.faces()
                .iter()
                .filter(|fa| !hidden(fa))
                .any(|fa| b.faces().iter().any(|fb| face_overlap(a, fa, b, fb, tol()) > sliver))
        })
        .map(|(i, j)| format!("{} with {}", items[i].name(), items[j].name()))
        .collect();
    none("same-way coplanar faces of different finishes", &found);
}

/// No new part enters the building's plate or the sitting steps outside it.
#[test]
fn nothing_enters_the_plate() {
    let keep = plate().solids().unwrap();
    let found: Vec<String> = items()
        .iter()
        .filter(|i| i.new && keep.iter().any(|k| overlap(&i.solid(), k)))
        .map(Item::name)
        .collect();
    none("parts in the plate", &found);
}

/// Where a vertical line at the plan point `p` passes through the item, from and to (the solid grown by the tolerance),
/// or `None` when it misses.
fn span(item: &Item, p: Vec2) -> Option<(f64, f64)> {
    let r = &item.row;
    if item.upright {
        let radius = r.size.y.min(r.size.z) / HALF;
        let off = p - Vec2::new(r.centre.x, r.centre.y);
        let half = r.size.x / HALF;
        return (off.length() <= radius + tol()).then_some((r.centre.z - half, r.centre.z + half));
    }
    let poly = row_solid(r).unwrap().polyhedron().unwrap();
    let (mut lo, mut hi) = (f64::NEG_INFINITY, f64::INFINITY);
    for f in poly.faces() {
        // Inside the face: n.x p.x + n.y p.y + n.z z <= offset + tol.
        let rest = f.normal.x * p.x + f.normal.y * p.y - f.offset - tol();
        let up = f.normal.z;
        if up > 0.0 {
            hi = hi.min(-rest / up);
        } else if up < 0.0 {
            lo = lo.max(-rest / up);
        } else if rest > 0.0 {
            return None;
        }
    }
    (lo <= hi).then_some((lo, hi))
}

/// The grid points within `radius` of `centre`, the grid's origin at the centre.
fn disc(centre: Vec2, radius: f64) -> Vec<Vec2> {
    let n = (radius / GRID).floor() as i32;
    let mut out = Vec::new();
    for i in -n..=n {
        for j in -n..=n {
            let d = Vec2::new(f64::from(i), f64::from(j)) * GRID;
            if d.length() <= radius {
                out.push(centre + d);
            }
        }
    }
    out
}

/// Every grid point of each corner collar's footprint stands on stone: a drum, kerb or return reaches the collar's foot
/// there.
#[test]
fn each_collar_is_seated() {
    let items = items();
    let stone: Vec<&Item> = items.iter().filter(|i| STONE.contains(&i.class)).collect();
    let collars: Vec<&Item> = items.iter().filter(|i| i.class == ClassId::CornerShoe).collect();
    assert!(!collars.is_empty(), "the collars are built");
    let mut found = Vec::new();
    for collar in collars {
        let r = &collar.row;
        let foot = r.centre.z - r.size.x / HALF;
        let centre = Vec2::new(r.centre.x, r.centre.y);
        for p in disc(centre, r.size.y.min(r.size.z) / HALF) {
            let seated = stone
                .iter()
                .any(|s| span(s, p).is_some_and(|(lo, hi)| lo <= foot - tol() && hi >= foot));
            if !seated {
                found.push(format!("{} open at ({:.2}, {:.2})", collar.name(), p.x, p.y));
            }
        }
    }
    none("collar points on no stone", &found);
}

/// J's corners in plan, in its outline's order: the warm prism's outline, placed.
fn corners() -> Vec<Vec2> {
    let Prim::Prism { pb, y0, .. } = glow() else {
        panic!("the warm junction prism is a prism");
    };
    pb.iter()
        .map(|q| {
            let p = gust().b.place.point([q[0], *y0, q[1]]);
            Vec2::new(p.x, p.y)
        })
        .collect()
}

/// The unit normal of the line `a` to `b` that points toward `inside`.
fn inward(a: Vec2, b: Vec2, inside: Vec2) -> Vec2 {
    let d = b - a;
    let n = Vec2::new(-d.y, d.x).normalise().unwrap();
    if n.dot(inside - a) < 0.0 { -n } else { n }
}

/// The offset from a corner standing `along` the first normal's way and `across` the second's: the point whose
/// distances inward from the corner's two face lines are those.
fn at_depths(normals: [Vec2; 2], along: f64, across: f64) -> Vec2 {
    let [a, b] = normals;
    let det = a.cross(b);
    Vec2::new((along * b.y - across * a.y) / det, (a.x * across - b.x * along) / det)
}

/// No grid point inside a corner of J within the kerb's depth of both its faces is open slab: some part passes over it
/// between the slab's top and the kerb's top.
#[test]
fn each_corner_is_closed() {
    let t = table().unwrap();
    let (foot, kerb_top) = (t.k(K_FOOT).unwrap(), t.k(K_KERB_TOP).unwrap());
    let depth = -t.k(K_KERB_DEPTH).unwrap();
    let items = items();
    assert!(items.iter().any(|i| i.new), "the package's rows are built");
    let cs = corners();
    let n = cs.len();
    let mid = cs.iter().fold(Vec2::new(0.0, 0.0), |s, c| s + *c) * (1.0 / n as f64);
    let mut found = Vec::new();
    for (k, c) in cs.iter().enumerate() {
        let normals = [inward(cs[(k + n - 1) % n], *c, mid), inward(*c, cs[(k + 1) % n], mid)];
        let within = |p: Vec2| normals.iter().all(|nm| (0.0..=depth).contains(&nm.dot(p - *c)));
        let ends = [0.0, depth];
        let vertices: Vec<Vec2> = ends
            .iter()
            .flat_map(|a| ends.iter().map(move |b| at_depths(normals, *a, *b)))
            .collect();
        let steps = |f: fn(&Vec2) -> f64| {
            let lo = vertices.iter().map(f).fold(f64::INFINITY, f64::min);
            let hi = vertices.iter().map(f).fold(f64::NEG_INFINITY, f64::max);
            ((lo / GRID).floor() as i32)..=((hi / GRID).ceil() as i32)
        };
        for i in steps(|v| v.x) {
            for j in steps(|v| v.y) {
                let p = *c + Vec2::new(f64::from(i), f64::from(j)) * GRID;
                if !within(p) {
                    continue;
                }
                let closed = items
                    .iter()
                    .any(|it| span(it, p).is_some_and(|(lo, hi)| lo < kerb_top && hi > foot));
                if !closed {
                    found.push(format!("corner {k} open at ({:.2}, {:.2})", p.x, p.y));
                }
            }
        }
    }
    none("open slab points in J's corners", &found);
}
