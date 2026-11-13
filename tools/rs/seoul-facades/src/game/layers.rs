//! The detail pass's layers: how a detail part's face leaves a plane it shares with a different finish, in one
//! placement and no second look (the "No z-fighting" rule, `docs/ops/rules.md` "Construction architecture" point 6).
//!
//! Every detail part has a [`DetailLayer`], its class's place in the one table here. Where a face of a part lies in
//! one plane with an overlapping face of a different finish (the set-back's predicate, `planar::coplanar::face_overlap`
//! at `Kit.Detail.COPLANAR_TOL` over its sliver) of a fixed row, or of a detail part of a lower layer, the face
//! steps back behind that plane, once, by a whole number of sets (`Kit.Detail.COPLANAR_SET`):
//!
//! - **The stack that stands there.** The fixed rows have stepped already, each by its own count of sets
//!   (`lower::set_back`, whose count follows the chain of finishes in a plane and has no bound in the code), so
//!   behind the shared plane other fixed faces can stand, a set or more back. [`place`] reads them where they are:
//!   every different-finish fixed face that overlaps the part's face moved straight back, by the set-wide slots its
//!   plane lies in. The stack is those slots from the shared plane back, as far as they keep within the table's
//!   length ([`DetailLayer::TOP`]) of one another; its last slot is `m`.
//! - **The step.** The face steps `m` plus its layer's number of sets. No fixed face of a different finish lies in
//!   the `TOP` slots past `m`, so no layer's face lands in one, and two detail faces that leave one stack land in
//!   their own layers' slots.
//!
//! A face that shares no plane stays where its package put it. Nothing is moved twice: [`place`] ends by asserting
//! that no detail face shares a plane with a different finish ([`LAYER_CLASH`], an error that should never fire; a
//! package keeps its parts out of other finishes' solids, which the layers do not do). A step that would leave a part
//! under the part limit is an error (`LowerError::Thin`), as the set-back's is.
//!
//! **As the check reads them.** Every part, a detail part's and a fixed row's alike, is read as `towers.coplanar`
//! reads it (`keep::peers::shaped`): a wedge as its wedge, a Cylinder as the box of its length and least cross size, a
//! Ball as the cube of its size, so the rule is as strict as the check. A round part's step keeps it round: a
//! Cylinder's end steps along its axis; its side steps by narrowing it, both cross sizes, with its axis moving half
//! the step; a Ball narrows whole, its centre moving half the step. A shared face the check never counts is left as it
//! is: a lawn's underside with another part's foot on it (`checks::coplanar::buried`). A detail part that is a wedge
//! is an error ([`LAYER_WEDGE`]): its sloped face has no axis to step along, and no package makes one.
//!
//! **A declared seat** ([`Seat`], [`place_seated`]; `docs/ops/rules.md` "Construction architecture" point 3): a package
//! may declare the plane its parts stand on, a floor's top. A part's face that lies in that plane and faces into it is
//! on the floor, hidden, so it neither steps nor counts in the assertion. [`place`] declares none.

use geom::frame::{Frame, RowAngles};
use geom::solid::Polyhedron;
use geom::solid::polyhedron::NORMAL_DOT;
use geom::{Aabb3, Mat3, Vec3};
use planar::coplanar::face_overlap;
use planar::sliver_area;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use spatial::Grid3;

use crate::checks::coplanar::buried;
use crate::keep::column::INDEX_CELL;
use crate::keep::peers::shaped;
use crate::lower::error::{LowerError, Result};
use crate::lower::limits::{EPS, MIN_THICKNESS};
use crate::lower::row::PartRow;
use crate::lower::solid::Solid;
use crate::lower::{Coplanar, Placed};
use crate::study::PieceTag;

/// Why [`place`] fails when a detail face still shares a plane with a different finish.
pub const LAYER_CLASH: &str = "a detail part's face lies in a plane with a different finish after its layer's step";
/// Why [`place`] fails on a detail part that is a wedge (module doc).
pub const LAYER_WEDGE: &str = "a detail part is a wedge, whose sloped face the layers cannot step";
/// A box's two ends along an axis, as signs.
const ENDS: [f64; 2] = [-1.0, 1.0];
/// Half: a half size, a half step.
const HALF: f64 = 2.0;

/// A detail part's class, in the order the classes leave a shared plane: a later one steps further back. Two parts
/// of different finish in one class never share a plane (the classes are drawn so, and [`place`] asserts it); each
/// package's parts are placed against the earlier packages' rows as fixed rows, so classes of different packages
/// never meet in one placing.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum DetailLayer {
    /// `glazing`: a blind.
    Blind,
    /// `glazing`: a room's silhouette.
    Silhouette,
    /// `glazing`: a loggia balcony's infill, fascia or door frame.
    Loggia,
    /// `glazing`: a louvre stile.
    Stile,
    /// `glazing`: a blade range's sill.
    Sill,
    /// `glazing`: a course joint's closer.
    Closer,
    /// `glazing`: a frame's transom.
    Transom,
    /// `garden_fit` and `trim`: an inset strip of the joint finish (`game::strips`): stone courses, paving, deck and
    /// border joints, the masses' joint bands. One finish, and the thinnest class, so it steps least.
    JointStrip,
    /// `garden_fit`: the stone facing on a raised lawn's side.
    Facing,
    /// `garden_fit`: a kerb or a coping on a lawn's edge, a pool's rim or a planter's top.
    Kerb,
    /// `garden_fit`: a fitting: the jeongja's timber, lanterns, tea set and cushions, guard and balustrade posts, the
    /// seating wall, the telescopes and plates, nosings and step lights, the benches' legs and backs, the tables'
    /// pedestals and bands.
    Fitting,
    /// `garden_fit`: a Seat, set flush in what it is sat on.
    Seat,
    /// `garden_fit`: planting: rock pieces, moss pads, soil and the trees' extra limbs and lobes.
    Planting,
    /// `garden_fit`: a green shrub, standing in a tree's soil ring or a planter's soil (a terrace's shrubs are Balls,
    /// which share no plane, whatever their finish).
    Shrub,
    /// `garden_fit`: a flowering understorey shrub, which may overlap a green one under the next tree.
    Bloom,
    /// `garden_fit`: a bamboo culm's node ring.
    NodeRing,
    /// `trim`: a rafter end.
    RafterEnd,
    /// `trim`: a tile ridge roll.
    Roll,
    /// `trim`: a soffit rib.
    Rib,
    /// `trim`: an edge strip under the lintel.
    LintelStrip,
    /// `junction`: a pane of the junction's glazing (b7's facade design, `docs/detail-notes/66/facade-detail.md`
    /// section 6).
    FacadePane,
    /// `junction`: a steel frame member: a sub-mullion, transom, head, bead, closer, shoe, cap, collar or cove lip.
    FacadeFrame,
    /// `junction`: the stone kerb, its returns and the corner drums.
    FacadeKerb,
    /// `junction`: oak: the inner and corner posts and the court's ceiling members.
    FacadeTimber,
    /// `junction`: a node: a brace's gusset or pin, a roof post's shoe or cap.
    FacadeNode,
    /// `junction`: a recessed light line: the cove and the ceiling's glow strips.
    FacadeCove,
}

impl DetailLayer {
    /// The table: every layer, nearest the shared plane first.
    pub const ALL: [DetailLayer; 26] = [
        DetailLayer::Blind,
        DetailLayer::Silhouette,
        DetailLayer::Loggia,
        DetailLayer::Stile,
        DetailLayer::Sill,
        DetailLayer::Closer,
        DetailLayer::Transom,
        DetailLayer::JointStrip,
        DetailLayer::Facing,
        DetailLayer::Kerb,
        DetailLayer::Fitting,
        DetailLayer::Seat,
        DetailLayer::Planting,
        DetailLayer::Shrub,
        DetailLayer::Bloom,
        DetailLayer::NodeRing,
        DetailLayer::RafterEnd,
        DetailLayer::Roll,
        DetailLayer::Rib,
        DetailLayer::LintelStrip,
        DetailLayer::FacadePane,
        DetailLayer::FacadeFrame,
        DetailLayer::FacadeKerb,
        DetailLayer::FacadeTimber,
        DetailLayer::FacadeNode,
        DetailLayer::FacadeCove,
    ];
    /// The last layer's number: the table's length.
    pub const TOP: i64 = Self::ALL.len() as i64;

    /// Its number: the sets its face steps past the stack that stands in a shared plane, from 1.
    pub const fn sets(self) -> i64 {
        self as i64 + 1
    }
}

/// A part as the rule reads it: its solid as `towers.coplanar` reads it (`keep::peers::shaped`: a wedge a wedge, a
/// Cylinder the box of its length and least cross size, a Ball the cube of its size, any other part its box), its
/// piece, its finish, and its layer (`None` for a fixed row).
#[derive(Clone)]
struct Read<'a> {
    poly: Polyhedron,
    tag: PieceTag,
    finish: &'a FinishKey,
    layer: Option<DetailLayer>,
}

/// The solid of a part of `shape` with frame `frame` and sizes `size`, as `towers.coplanar` reads it.
fn checked(shape: Shape, frame: Frame, size: [f64; 3]) -> Option<Polyhedron> {
    shaped(shape, frame, size).ok()?.polyhedron().ok()
}

/// A fixed row as the rule reads it.
fn row(r: &PartRow) -> Option<Read<'_>> {
    let [yaw, pitch, roll] = r.angles;
    let frame = Frame::from_row(r.centre, RowAngles { yaw, pitch, roll });
    Some(Read {
        poly: checked(r.shape, frame, [r.size.x, r.size.y, r.size.z])?,
        tag: r.tag,
        finish: &r.finish,
        layer: None,
    })
}

/// A detail part's solid as the rule reads it.
fn solid_poly(solid: &Solid) -> Option<Polyhedron> {
    let [u, v, w] = solid.axes;
    let frame = Frame {
        position: solid.centre,
        rotation: Mat3::from_columns(u, v, w),
    };
    checked(solid.shape, frame, solid.size)
}

/// `solid` with its face on the `end` side of axis `k` moved back by `by` (module doc, "Round parts").
fn stepped(solid: &Solid, k: usize, end: f64, by: f64) -> Solid {
    let mut out = *solid;
    let round = match solid.shape {
        Shape::Ball => vec![0, 1, 2],
        Shape::Cyl if k != 0 => vec![1, 2],
        _ => vec![k],
    };
    for axis in round {
        out.size[axis] -= by;
    }
    out.centre -= solid.axes[k] * (end * by / HALF);
    out
}

/// The area the face of `a` (the part `of`) with outward normal `n` shares with a face of `b` in one plane, none
/// where the shared face is one `towers.coplanar` never counts (`checks::coplanar::buried`: a lawn's underside).
fn shared(a: &Polyhedron, of: &PieceTag, n: Vec3, b: &Read<'_>, tol: f64) -> f64 {
    let Some(fa) = a.faces().iter().find(|f| f.normal.dot(n) >= NORMAL_DOT) else {
        return 0.0;
    };
    if buried(fa, of, &b.tag) {
        return 0.0;
    }
    b.poly
        .faces()
        .iter()
        .map(|fb| face_overlap(a, fa, &b.poly, fb, tol).max(face_overlap(&b.poly, fb, a, fa, tol)))
        .fold(0.0, f64::max)
}

/// The error for a part with no solid.
fn degenerate(p: &Placed) -> LowerError {
    LowerError::Degenerate {
        tag: p.tag,
        what: "a detail part's solid",
    }
}

/// The detail parts as the rule reads them; a wedge is an error (module doc).
fn read_parts<'a>(parts: &'a [Placed], layers: &[DetailLayer]) -> Result<Vec<Read<'a>>> {
    parts
        .iter()
        .zip(layers)
        .map(|(p, layer)| {
            if p.solid.shape == Shape::Wedge {
                return Err(LowerError::Unmapped {
                    tag: p.tag,
                    why: LAYER_WEDGE,
                });
            }
            Ok(Read {
                poly: solid_poly(&p.solid).ok_or_else(|| degenerate(p))?,
                tag: p.tag,
                finish: &p.finish,
                layer: Some(*layer),
            })
        })
        .collect()
}

/// The index of `reads` by their bounds, grown by `tol`.
fn index(reads: &[Read<'_>], tol: f64) -> Result<Grid3<usize>> {
    let failed = |why: String| LowerError::Index { why };
    let mut grid = Grid3::new(INDEX_CELL).map_err(|e| failed(e.to_string()))?;
    for (i, r) in reads.iter().enumerate() {
        let bounds = r
            .poly
            .aabb()
            .and_then(|b| b.expand(tol))
            .map_err(|e| failed(e.to_string()))?;
        grid.insert(i, bounds).map_err(|e| failed(e.to_string()))?;
    }
    Ok(grid)
}

/// The reads near `bounds`.
fn near(grid: &Grid3<usize>, bounds: &Aabb3) -> Result<Vec<usize>> {
    let mut ids = grid
        .query(bounds)
        .map_err(|e| LowerError::Index { why: e.to_string() })?;
    ids.sort_unstable();
    Ok(ids)
}

/// The plane a package's parts stand on (module doc, "A declared seat"): its unit normal, pointing into what holds the
/// parts up, and its offset along it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Seat {
    /// The unit normal, into the floor.
    pub normal: Vec3,
    /// The plane's offset along the normal.
    pub offset: f64,
}

impl Seat {
    /// Whether a face with outward normal `n` at offset `offset` along it lies in the seat, within `tol`, facing into
    /// it.
    #[must_use]
    pub fn holds(&self, n: Vec3, offset: f64, tol: f64) -> bool {
        n.dot(self.normal) >= NORMAL_DOT && (offset - self.offset).abs() <= tol
    }
}

/// Places `parts` (each a box, Cylinder or Ball, with its layer in `layers`; a wedge is an error) against the rows
/// `fixed` (module doc): every face that shares a plane with a different finish steps back once, past the stack that
/// stands there, by its layer. No seat is declared.
pub fn place(parts: &mut [Placed], layers: &[DetailLayer], fixed: &[&PartRow], v: Coplanar) -> Result<()> {
    place_seated(parts, layers, fixed, v, None)
}

/// [`place`], with the parts standing on `seat`: a part's face in it, facing into it, neither steps nor counts in the
/// assertion (module doc, "A declared seat").
pub fn place_seated(
    parts: &mut [Placed],
    layers: &[DetailLayer],
    fixed: &[&PartRow],
    v: Coplanar,
    seat: Option<Seat>,
) -> Result<()> {
    let seated = |n: Vec3, offset: f64| seat.is_some_and(|s| s.holds(n, offset, v.tol));
    let sliver = sliver_area(v.tol);
    let fixed_reads: Vec<Read<'_>> = fixed.iter().filter_map(|r| row(r)).collect();
    // Each face's step, from where every part stands before any moves.
    let mut steps: Vec<(usize, usize, f64, f64)> = Vec::new();
    {
        let mut reads = read_parts(parts, layers)?;
        let own = reads.len();
        reads.extend(fixed_reads.iter().cloned());
        let grid = index(&reads, v.tol)?;
        for (i, p) in parts.iter().enumerate() {
            let layer = layers[i];
            let bounds = reads[i].poly.aabb().map_err(|_| degenerate(p))?;
            let others = near(&grid, &bounds)?;
            for k in 0..p.solid.axes.len() {
                for end in ENDS {
                    let n = p.solid.axes[k] * end;
                    let plane = n.dot(p.solid.centre) + p.solid.size[k] / HALF;
                    if seated(n, plane) {
                        continue;
                    }
                    let mut meets = false;
                    let mut slots: Vec<i64> = Vec::new();
                    for &j in &others {
                        let o = &reads[j];
                        // A fixed row, or a detail part of a lower layer; never the part itself or its own finish.
                        let stands = j >= own || o.layer.is_some_and(|l| l < layer);
                        if j == i || !stands || o.finish == &p.finish {
                            continue;
                        }
                        for fb in o.poly.faces().iter().filter(|fb| fb.normal.dot(n) >= NORMAL_DOT) {
                            let back = plane - fb.offset;
                            if back < -v.tol || back > p.solid.size[k] - EPS {
                                continue;
                            }
                            let Some(moved) = solid_poly(&stepped(&p.solid, k, end, back.max(0.0))) else {
                                continue;
                            };
                            if shared(&moved, &p.tag, n, o, v.tol) <= sliver {
                                continue;
                            }
                            meets |= back <= v.tol;
                            // The set-wide slots a face `back` behind the plane lies in, within the tolerance.
                            let first = ((back - v.tol) / v.set - EPS).ceil().max(0.0) as i64;
                            let last = ((back + v.tol) / v.set + EPS).floor() as i64;
                            slots.extend(first..=last);
                        }
                    }
                    if !meets {
                        continue;
                    }
                    slots.sort_unstable();
                    let mut stack = 0;
                    for slot in slots {
                        if slot > stack + DetailLayer::TOP {
                            break;
                        }
                        stack = stack.max(slot);
                    }
                    steps.push((i, k, end, (stack + layer.sets()) as f64 * v.set));
                }
            }
        }
    }
    for (i, k, end, by) in steps {
        let p = &mut parts[i];
        let left = p.solid.size[k] - by;
        if left < MIN_THICKNESS && p.solid.size[k] >= MIN_THICKNESS {
            return Err(LowerError::Thin { tag: p.tag, size: left });
        }
        p.solid = stepped(&p.solid, k, end, by);
    }
    // The assertion: no detail face shares a plane with a different finish.
    let mut reads = read_parts(parts, layers)?;
    let own = reads.len();
    reads.extend(fixed_reads);
    let grid = index(&reads, v.tol)?;
    for (i, p) in parts.iter().enumerate() {
        let bounds = reads[i].poly.aabb().map_err(|_| degenerate(p))?;
        for j in near(&grid, &bounds)? {
            let o = &reads[j];
            if (j < own && j <= i) || o.finish == &p.finish {
                continue;
            }
            let clash = reads[i]
                .poly
                .faces()
                .iter()
                .filter(|fa| !seated(fa.normal, fa.offset))
                .any(|fa| shared(&reads[i].poly, &p.tag, fa.normal, o, v.tol) > sliver);
            if clash {
                return Err(LowerError::Unmapped {
                    tag: p.tag,
                    why: LAYER_CLASH,
                });
            }
        }
    }
    Ok(())
}
