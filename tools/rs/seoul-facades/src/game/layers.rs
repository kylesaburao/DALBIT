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
//!   plane lies in. The stack is those slots from the shared plane back, as far as they keep within the ranking's
//!   length ([`DetailLayer::TOP`] by default, below) of one another; its last slot is `m`.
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
//! **Declared seats** ([`Seat`], [`place_seated`]; `docs/ops/rules.md` "Construction architecture" point 3): a package
//! may declare the planes its parts stand on, a slab's top and a floor's on it. A part's face that lies in one of them
//! and faces into it is on that floor, hidden, so it neither steps nor counts in the assertion. [`place`] declares
//! none.
//!
//! **A placing's own ranking** ([`place_ranked`]). Why: the step is a whole number of sets, the layer's number, so the
//! later a class stands in one long table the further its faces step; the hall's classes (brief 66, gust-hall's
//! design), appended after the facade's, would step 27 sets and more (over half a stud), deeper than a lawn, a course
//! or the hall floor is thick. A layer's number only has to order the classes that meet in one placing, and the classes
//! of different packages never do: each package is placed against the earlier packages' rows as fixed rows, which the
//! stack reads where they stand. So a caller may pass its own ranking, an ordered list of the layers it places: a face
//! steps its layer's place there plus one, the stack's window is the list's length (so the guarantee above holds
//! against the same list), and a part whose layer the list lacks is an error ([`LAYER_UNRANKED`]). The default ranking
//! is [`DetailLayer::ALL`], with [`DetailLayer::TOP`] its length, so every package that passes none places exactly as
//! before. The hall's layers are in the one class table but not in the default ranking: the hall ranks them itself.
//!
//! **Declared joints** ([`place_joined`]; `docs/ops/rules.md` "Construction architecture" point 3): a caller may say
//! which part each part stands on, where the two butt face to face in one plane, as a planting's stacked discs do. A
//! step of either face of such a joint moves the other face with it, by the same distance the same way, so the two
//! stay butted: when a disc's top steps back from a plane it shares with another finish, the cap standing on it grows
//! down to the disc's new top, and when the cap's foot steps up, the disc grows up to it. Each part's other faces stay
//! where its own steps put them. Without joints, as [`place_ranked`] places, a step that moves a face carrying a part
//! leaves that part behind, floating.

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
/// Why [`place_ranked`] fails on a part whose layer its ranking lacks.
pub const LAYER_UNRANKED: &str = "a detail part's layer is not in its placing's ranking";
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
    /// `hall`: the hall floor's slabs (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallFloor,
    /// `hall`: stone: courses, beds' edges, the pond's rim, island and stones, benches, the tower's stone (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallCourse,
    /// `hall`: a lawn, a planted bed or the pond's floor (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallBed,
    /// `hall`: the pond's water (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallWater,
    /// `hall`: a column's band (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallColumn,
    /// `hall`: a column's metal ring (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallRing,
    /// `hall`: a deck's steel frame (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallDeck,
    /// `hall`: oak boards, treads, landings, the maru and the pyeongsang (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallBoard,
    /// `hall`: a hanger rod (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallRod,
    /// `hall`: clear glass: a guard pane, the lift shaft's glass and door leaves (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallGuard,
    /// `hall`: a guard rail (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallRail,
    /// `hall`: steel: the lift's posts, rings and cabs, a sill, jamb, bollard, uplight or lantern cap (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallFrame,
    /// `hall`: a lit panel: a cab's ceiling, a lantern, a bollard's lamp (`docs/detail-notes/66/hall-park.md` section 9; ranked in the hall's own order).
    HallGlow,
    /// `hall`: an invisible Seat on a bench or a cushion, which is a `Seat` class of its own (ranked in the hall's own
    /// order).
    HallSeat,
    /// `hall`'s detail: an inset joint in the paving, a course or the kerb border (ranked in the hall detail's own
    /// order, `game::hall::detail::RANKING`).
    HallJoint,
    /// `hall`'s detail: a planted bed's edge stone set down to the bed's foot (ranked in the hall detail's own order).
    HallEdging,
    /// `hall`'s detail: a steel fixing: a glass guard's shoe, a hanger rod's foot or head plate (ranked in the hall
    /// detail's own order).
    HallFixing,
    /// `hall`'s detail: a stair nosing (ranked in the hall detail's own order).
    HallNosing,
}

impl DetailLayer {
    /// The default order: every layer but the hall's, nearest the shared plane first. A placing that passes no order
    /// of its own ([`place_ranked`]) ranks its layers here.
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
    /// The last layer's number in the default order: its length.
    pub const TOP: i64 = Self::ALL.len() as i64;

    /// Its number in the default order ([`Self::ALL`], [`Self::sets_in`]): the sets its face steps past the stack that
    /// stands in a shared plane, from 1; `None` for a layer the default order lacks (the hall's, which rank themselves).
    #[must_use]
    pub fn sets(self) -> Option<i64> {
        self.sets_in(&Self::ALL)
    }

    /// Its number in `order`: one past its place there, `None` when `order` lacks it.
    #[must_use]
    pub fn sets_in(self, order: &[DetailLayer]) -> Option<i64> {
        let at = order.iter().position(|l| *l == self)?;
        i64::try_from(at).ok().map(|at| at + 1)
    }
}

/// A part as the rule reads it: its solid as `towers.coplanar` reads it (`keep::peers::shaped`: a wedge a wedge, a
/// Cylinder the box of its length and least cross size, a Ball the cube of its size, any other part its box), its
/// piece, its finish, and its layer's number in the placing's order (`None` for a fixed row).
#[derive(Clone)]
struct Read<'a> {
    poly: Polyhedron,
    tag: PieceTag,
    finish: &'a FinishKey,
    layer: Option<i64>,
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
        Shape::Cyl | Shape::Ring if k != 0 => vec![1, 2],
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

/// The detail parts as the rule reads them, each with its layer's number `ranks`; a wedge is an error (module doc).
fn read_parts<'a>(parts: &'a [Placed], ranks: &[i64]) -> Result<Vec<Read<'a>>> {
    parts
        .iter()
        .zip(ranks)
        .map(|(p, rank)| {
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
                layer: Some(*rank),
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
    place_seated(parts, layers, fixed, v, &[])
}

/// [`place`], with the parts standing on `seats`: a part's face in any of them, facing into it, neither steps nor counts
/// in the assertion (module doc, "A declared seat"). The layers are ranked in the default order, [`DetailLayer::ALL`].
pub fn place_seated(
    parts: &mut [Placed],
    layers: &[DetailLayer],
    fixed: &[&PartRow],
    v: Coplanar,
    seats: &[Seat],
) -> Result<()> {
    place_ranked(parts, layers, fixed, v, seats, &DetailLayer::ALL, MIN_THICKNESS)
}

/// [`place_seated`], the layers ranked in `ranking` (module doc, "A placing's own ranking"): a face steps its layer's
/// number there ([`DetailLayer::sets_in`]) past the stack, and the stack's window is the ranking's length. A part whose
/// layer the ranking lacks is an error ([`LAYER_UNRANKED`]). A step that leaves a part thinner than `min`, the
/// thinnest part its rows are built with (`PartRow::of_min`), is an error. No joint is declared.
pub fn place_ranked(
    parts: &mut [Placed],
    layers: &[DetailLayer],
    fixed: &[&PartRow],
    v: Coplanar,
    seats: &[Seat],
    ranking: &[DetailLayer],
    min: f64,
) -> Result<()> {
    place_joined(parts, layers, fixed, v, seats, ranking, min, &[])
}

/// [`place_ranked`], with each part standing on the part `stands_on` names at its index (none past its end), a
/// declared joint whose two faces step together (module doc, "Declared joints"). A joint that names no other part,
/// a part standing on itself or past the parts, or one given past the parts, is an error (`LowerError::Joint`),
/// before any face steps.
#[allow(clippy::too_many_arguments)]
pub fn place_joined(
    parts: &mut [Placed],
    layers: &[DetailLayer],
    fixed: &[&PartRow],
    v: Coplanar,
    seats: &[Seat],
    ranking: &[DetailLayer],
    min: f64,
    stands_on: &[Option<usize>],
) -> Result<()> {
    check_joints(parts, stands_on)?;
    let seated = |n: Vec3, offset: f64| seats.iter().any(|s| s.holds(n, offset, v.tol));
    let sliver = sliver_area(v.tol);
    let top = i64::try_from(ranking.len()).unwrap_or(i64::MAX);
    let ranks = parts
        .iter()
        .zip(layers)
        .map(|(p, l)| {
            l.sets_in(ranking).ok_or(LowerError::Unmapped {
                tag: p.tag,
                why: LAYER_UNRANKED,
            })
        })
        .collect::<Result<Vec<i64>>>()?;
    let fixed_reads: Vec<Read<'_>> = fixed.iter().filter_map(|r| row(r)).collect();
    // Each face's step, from where every part stands before any moves.
    let mut steps: Vec<(usize, usize, f64, f64)> = Vec::new();
    {
        let mut reads = read_parts(parts, &ranks)?;
        let own = reads.len();
        reads.extend(fixed_reads.iter().cloned());
        let grid = index(&reads, v.tol)?;
        for (i, p) in parts.iter().enumerate() {
            let layer = ranks[i];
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
                            // A face within the tolerance of the part's far face is a contact beyond it, not in its depth.
                            let back = plane - fb.offset;
                            if back < -v.tol || back > p.solid.size[k] - v.tol {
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
                        if slot > stack + top {
                            break;
                        }
                        stack = stack.max(slot);
                    }
                    steps.push((i, k, end, (stack + layer) as f64 * v.set));
                }
            }
        }
    }
    let carried = joined(parts, &steps, stands_on, v.tol);
    steps.extend(carried);
    for (i, k, end, by) in steps {
        let p = &mut parts[i];
        let left = p.solid.size[k] - by;
        if left < min && p.solid.size[k] >= min {
            return Err(LowerError::Thin { tag: p.tag, size: left });
        }
        p.solid = stepped(&p.solid, k, end, by);
    }
    // The assertion: no detail face shares a plane with a different finish.
    let mut reads = read_parts(parts, &ranks)?;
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

/// An error (`LowerError::Joint`) for the first joint of `stands_on` that names no other part of `parts`: one standing
/// on itself or past the parts, or one given past the parts. With no parts there is nothing to join or step.
fn check_joints(parts: &[Placed], stands_on: &[Option<usize>]) -> Result<()> {
    let n = parts.len();
    let bad = stands_on
        .iter()
        .enumerate()
        .find_map(|(a, b)| b.filter(|&b| a >= n || b >= n || b == a).map(|b| (a, b)));
    let Some((part, on)) = bad else {
        return Ok(());
    };
    let Some(p) = parts.get(part).or(parts.first()) else {
        return Ok(());
    };
    Err(LowerError::Joint {
        tag: p.tag,
        part,
        on,
        parts: n,
    })
}

/// The face of `solid` that faces against the outward normal `n` in the plane at `offset` along `n`, within `tol`: its
/// axis and end.
fn facing(solid: &Solid, n: Vec3, offset: f64, tol: f64) -> Option<(usize, f64)> {
    (0..solid.axes.len())
        .flat_map(|k| ENDS.map(|end| (k, end)))
        .find(|&(k, end)| {
            let m = solid.axes[k] * end;
            m.dot(n) <= -NORMAL_DOT && (m.dot(solid.centre) + solid.size[k] / HALF + offset).abs() <= tol
        })
}

/// Whether a face of `a` butts a face of `b`: the two face each other in one plane, within `tol`, and the centre of
/// `a`'s face lies on `b`'s (as a box reads it), as a cap stands on its disc. A caller reads its joints with it.
#[must_use]
pub fn butts(a: &Solid, b: &Solid, tol: f64) -> bool {
    (0..b.axes.len())
        .flat_map(|k| ENDS.map(|end| (k, end)))
        .any(|(k, end)| {
            let n = b.axes[k] * end;
            let Some((ka, ea)) = facing(a, n, n.dot(b.centre) + b.size[k] / HALF, tol) else {
                return false;
            };
            let centre = a.centre + a.axes[ka] * (ea * a.size[ka] / HALF) - b.centre;
            (0..b.axes.len())
                .filter(|m| *m != k)
                .all(|m| centre.dot(b.axes[m]).abs() <= b.size[m] / HALF + tol)
        })
}

/// The steps a declared joint's faces take with the `steps` of the faces they butt (module doc, "Declared joints"):
/// for each step of a face of a joint's part, the other part's face butting it in its plane moves the same distance
/// the same way, out of that part where the step moves into it.
fn joined(
    parts: &[Placed],
    steps: &[(usize, usize, f64, f64)],
    stands_on: &[Option<usize>],
    tol: f64,
) -> Vec<(usize, usize, f64, f64)> {
    let mut out = Vec::new();
    for (a, b) in stands_on.iter().enumerate().filter_map(|(a, b)| b.map(|b| (a, b))) {
        for &(i, k, end, by) in steps.iter().filter(|s| s.0 == a || s.0 == b) {
            let other = if i == a { b } else { a };
            let s = &parts[i].solid;
            let n = s.axes[k] * end;
            let offset = n.dot(s.centre) + s.size[k] / HALF;
            if let Some((k2, end2)) = facing(&parts[other].solid, n, offset, tol) {
                out.push((other, k2, end2, -by));
            }
        }
    }
    out
}

#[cfg(test)]
mod tests {
    //! Run: `cargo test -p seoul-facades game::layers` (from `tools/rs`).
    #![allow(clippy::unwrap_used)]

    use seoul_core::facts::tower_key::TowerKey;

    use super::*;
    use crate::lower::finish::entry_finish;
    use crate::names::{Builder, ElementId, ElementKind, Helper};

    /// Two floors, plan space (up is plan z), far enough apart that no part of one meets the other's.
    const FLOORS: [f64; 2] = [0.0, 5.0];
    /// Two finishes, so the feet sharing a floor's plane share it with a different finish.
    const FINISHES: [&str; 2] = ["TowerPave", "TowerLawn"];

    fn coplanar() -> Coplanar {
        let repo = std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..");
        Coplanar::read(&kit::Kit::load(&repo).unwrap()).unwrap().0
    }

    /// A level box from `lo` to `hi`, plan space, of `finish`.
    fn plan_box(lo: [f64; 3], hi: [f64; 3], finish: &str) -> Placed {
        Placed {
            element: ElementId::new(TowerKey::Gust, ElementKind::Detail, 0, 0, 0),
            solid: Solid {
                shape: Shape::Box,
                centre: Vec3::new((lo[0] + hi[0]) / 2.0, (lo[1] + hi[1]) / 2.0, (lo[2] + hi[2]) / 2.0),
                axes: [Vec3::X, Vec3::Y, Vec3::Z],
                size: [hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]],
            },
            finish: entry_finish(finish),
            tag: PieceTag {
                builder: Builder::Gust,
                helper: Helper::Inline,
                site: 0,
                call: 0,
            },
        }
    }

    /// The floor at height `z`, facing down into it.
    fn floor_at(z: f64) -> Seat {
        Seat {
            normal: Vec3::new(0.0, 0.0, -1.0),
            offset: -z,
        }
    }

    /// On each floor, two parts whose feet share its plane with different finishes, and nothing else.
    fn parts() -> Vec<Placed> {
        FLOORS
            .iter()
            .enumerate()
            .flat_map(|(k, &z)| {
                let x = 10.0 * k as f64;
                [
                    plan_box([x, 0.0, z], [x + 4.0, 4.0, z + 1.0], FINISHES[0]),
                    plan_box([x + 2.0, 1.0, z], [x + 6.0, 3.0, z + 0.5], FINISHES[1]),
                ]
            })
            .collect()
    }

    /// Catches a placing that reads only its first seat: with both floors declared in one call, no foot steps; with
    /// only the first, the second floor's later foot steps and the first floor's doesn't.
    #[test]
    fn two_seats_in_one_call_hold_both_floors() {
        let v = coplanar();
        let layers = [
            DetailLayer::Blind,
            DetailLayer::Silhouette,
            DetailLayer::Blind,
            DetailLayer::Silhouette,
        ];
        let mut both = parts();
        place_seated(&mut both, &layers, &[], v, &[floor_at(FLOORS[0]), floor_at(FLOORS[1])]).unwrap();
        assert_eq!(both, parts(), "nothing steps on either floor");
        let mut first = parts();
        place_seated(&mut first, &layers, &[], v, &[floor_at(FLOORS[0])]).unwrap();
        assert_eq!(first[1].solid, parts()[1].solid, "the first floor's foot stays");
        assert_ne!(first[3].solid, parts()[3].solid, "the second floor's later foot steps");
    }

    /// Catches a contact on a part's far side counted as a stack in its depth: a part ten sets deep whose top shares a
    /// plane with one fixed row steps only its own layer when another fixed row's same-facing face lies half a
    /// tolerance short of its far face (a contact beyond it), and counts that face as a slot two tolerances short.
    #[test]
    fn a_contact_at_the_far_face_is_no_slot() {
        let v = coplanar();
        let deep = 10.0 * v.set;
        let part = || plan_box([0.0, 0.0, 0.0], [4.0, 4.0, deep], FINISHES[0]);
        // The fixed rows reach a stud down past the part, thick enough to be parts themselves.
        let shared = plan_box([1.0, 1.0, deep - 1.0], [3.0, 3.0, deep], FINISHES[1]);
        let behind = |back: f64| plan_box([1.0, 1.0, -1.0], [3.0, 3.0, deep - back], FINISHES[1]);
        let rows = |b: &Placed| [&shared, b].map(|p| PartRow::of(&p.solid, &p.finish, p.tag).unwrap());
        let layer = DetailLayer::Blind;
        let contact = rows(&behind(deep - v.tol / 2.0));
        let mut parts = [part()];
        place_seated(&mut parts, &[layer], &[&contact[0], &contact[1]], v, &[]).unwrap();
        let step = layer.sets().unwrap() as f64 * v.set;
        assert!(
            (parts[0].solid.size[2] - (deep - step)).abs() < EPS,
            "{:?}",
            parts[0].solid
        );
        let inside = rows(&behind(deep - 2.0 * v.tol));
        let mut parts = [part()];
        let err = place_seated(&mut parts, &[layer], &[&inside[0], &inside[1]], v, &[]).unwrap_err();
        assert!(matches!(err, LowerError::Thin { .. }), "{err:?}");
    }

    /// Catches a joint left behind by its bearer's step: a cap standing on a disc of its own finish, where a fixed row
    /// of another finish shares the disc's top plane beside the cap. Without the joint the disc's top steps back and
    /// the cap stays, a gap between; with it the cap's foot moves down with the disc's top, its own top where it was.
    #[test]
    fn a_declared_joint_steps_with_its_bearer() {
        let v = coplanar();
        let (disc, cap) = (
            plan_box([0.0, 0.0, 0.0], [4.0, 4.0, 1.0], FINISHES[0]),
            plan_box([1.0, 1.0, 1.0], [3.0, 3.0, 2.0], FINISHES[0]),
        );
        let beside = plan_box([3.5, 1.0, 0.5], [6.0, 3.0, 1.0], FINISHES[1]);
        let fixed = PartRow::of(&beside.solid, &beside.finish, beside.tag).unwrap();
        let layers = [DetailLayer::Blind, DetailLayer::Blind];
        let top = |p: &Placed| p.solid.centre.z + p.solid.size[2] / HALF;
        let foot = |p: &Placed| p.solid.centre.z - p.solid.size[2] / HALF;
        let mut apart = [disc.clone(), cap.clone()];
        place_seated(&mut apart, &layers, &[&fixed], v, &[]).unwrap();
        assert!(foot(&apart[1]) - top(&apart[0]) > v.tol, "without the joint, a gap");
        let mut joined = [disc, cap];
        let all = DetailLayer::ALL;
        place_joined(
            &mut joined,
            &layers,
            &[&fixed],
            v,
            &[],
            &all,
            MIN_THICKNESS,
            &[None, Some(0)],
        )
        .unwrap();
        assert!(top(&joined[0]) < 1.0 - v.tol, "the disc's top steps");
        assert!((foot(&joined[1]) - top(&joined[0])).abs() < EPS, "the cap stands on it");
        assert!((top(&joined[1]) - 2.0).abs() < EPS, "the cap's top stays");
    }

    /// Catches a joint carried only from the bearer's side: a cap standing on a disc of its own finish, where a fixed
    /// row of another finish has its underside in the cap's foot plane, over part of the foot. The foot steps up out of
    /// that plane; without the joint the disc stays, a gap between; with it the disc's top grows up to the foot (the
    /// carried half of the foot's step), the cap's top and the disc's foot where they were.
    #[test]
    fn a_declared_joint_grows_its_bearer_to_a_foot_that_steps() {
        let v = coplanar();
        let (disc, cap) = (
            plan_box([0.0, 0.0, 0.0], [4.0, 4.0, 1.0], FINISHES[0]),
            plan_box([1.0, 1.0, 1.0], [3.0, 3.0, 2.0], FINISHES[0]),
        );
        let over = plan_box([2.5, 1.0, 1.0], [5.0, 3.0, 1.5], FINISHES[1]);
        let fixed = PartRow::of(&over.solid, &over.finish, over.tag).unwrap();
        let layers = [DetailLayer::Blind, DetailLayer::Blind];
        let top = |p: &Placed| p.solid.centre.z + p.solid.size[2] / HALF;
        let foot = |p: &Placed| p.solid.centre.z - p.solid.size[2] / HALF;
        let mut apart = [disc.clone(), cap.clone()];
        place_seated(&mut apart, &layers, &[&fixed], v, &[]).unwrap();
        assert!(foot(&apart[1]) - top(&apart[0]) > v.tol, "without the joint, a gap");
        let mut joined = [disc, cap];
        let all = DetailLayer::ALL;
        place_joined(
            &mut joined,
            &layers,
            &[&fixed],
            v,
            &[],
            &all,
            MIN_THICKNESS,
            &[None, Some(0)],
        )
        .unwrap();
        assert!(top(&joined[0]) > 1.0 + v.tol, "the disc's top grows");
        assert!((foot(&joined[1]) - top(&joined[0])).abs() < EPS, "the cap stands on it");
        assert!((top(&joined[1]) - 2.0).abs() < EPS, "the cap's top stays");
        assert!(foot(&joined[0]).abs() < EPS, "the disc's foot stays");
    }

    /// Catches a joint that names no other part panicking on its index: a part standing on itself, one standing past
    /// the parts, and one given past the parts are each an error naming the joint, and nothing steps.
    #[test]
    fn a_joint_naming_no_other_part_is_an_error() {
        let v = coplanar();
        let parts = parts();
        let layers = [DetailLayer::Blind; 4];
        let all = DetailLayer::ALL;
        let n = parts.len();
        for (joints, part, on) in [
            (vec![None, Some(1)], 1, 1),
            (vec![Some(n)], 0, n),
            (vec![None; n].into_iter().chain([Some(0)]).collect(), n, 0),
        ] {
            let mut placed = parts.clone();
            let err = place_joined(&mut placed, &layers, &[], v, &[], &all, MIN_THICKNESS, &joints).unwrap_err();
            assert!(
                matches!(err, LowerError::Joint { part: p, on: o, parts: m, .. } if p == part && o == on && m == n),
                "{err:?}"
            );
            assert_eq!(placed, parts, "nothing steps");
        }
    }
}
