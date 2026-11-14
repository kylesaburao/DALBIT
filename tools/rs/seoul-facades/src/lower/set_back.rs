//! The coplanar set-back (brief 64 item 28; `towers.coplanar`, the "No z-fighting" rule): where two lowered parts of
//! different finish have faces in one plane that overlap (the check's predicate, `planar::coplanar::face_overlap` at
//! `Kit.Detail.COPLANAR_TOL` over its sliver, tested both ways), one of them steps that face back behind the plane by
//! `Kit.Detail.COPLANAR_SET`: flush to the eye, out of the check.
//!
//! - **Which yields:** the part reaching deeper behind the shared plane (its extent along the face's inward normal)
//!   steps back, so a thin piece lying on another's face keeps its face, as Kit's set-back has a decorative piece stand
//!   proud of the face it lies on (an oak strip set in concrete keeps its face; the concrete steps back); a glass
//!   panel's end, its full height behind a slab's soffit, steps back off the soffit. At equal depth the finish whose
//!   key sorts later yields.
//! - **How far:** a yielding face steps past every face it yields to, as each stands once stepped: its floor is one set
//!   more than the most any of them steps (a row already made counts as unstepped). From the floor it takes the first
//!   whole number of sets where no fixed row of another finish has an overlapping face in its plane (the same
//!   predicate, read on the part stepped there): rows already made have stepped in their own lowering, so such a face
//!   can stand a set or more behind the shared plane. Every finish in one plane ends in its own plane.
//! - **How:** a face square to one of the part's axes moves by shortening the part along that axis (its far face
//!   stays); a wedge's sloped face moves with the whole wedge. A round part keeps its shape (the check reads it by its
//!   box, `crate::keep::peers::shaped`): a Ball shrinks by the set every way, and a Cylinder's side shrinks its
//!   diameter, each with its far side staying.
//!
//! One pass over the tower's parts as placed, before they become rows; parts of one finish never move for each other.
//! A game package placing its parts against rows already made ([`set_back_against`]: the lit rooms against the lowered
//! glass and slabs) takes the same rule among its own parts, and its parts always yield to those rows. Each face's step
//! is worked out once, in the order of the faces it yields to, from where every part stands before any moves; the pass
//! ends by asserting that no stepped face lies in a plane with an overlapping face of a fixed row of another finish
//! ([`SET_BACK_CLASH`], an error that should never fire). No stepped part ends thinner than the study's thinnest part
//! ([`MIN_THICKNESS`]) unless it was already.

use std::cmp::Ordering;
use std::collections::BTreeMap;

use cache::{Fingerprint, FingerprintBuilder};
use geom::frame::{Frame, RowAngles};
use geom::solid::polyhedron::NORMAL_DOT;
use geom::solid::{Block, Face, Polyhedron, Wedge};
use geom::{Mat3, Vec3};
use kit::Kit;
use planar::coplanar::face_overlap;
use planar::sliver_area;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use spatial::Grid3;

use crate::keep::column::INDEX_CELL;
use crate::lower::error::{LowerError, Result};
use crate::lower::limits::MIN_THICKNESS;
use crate::lower::row::PartRow;
use crate::lower::solid::Solid;
use crate::names::ElementId;
use crate::study::PieceTag;

/// A Ball's sizes, all three its diameter.
const BALL_SIZES: [usize; 3] = [0, 1, 2];
/// A Cylinder's axis (local `u`, its length) and its two sizes across (its diameter).
const CYL_AXIS: usize = 0;
const CYL_ACROSS: [usize; 2] = [1, 2];

/// Why [`set_back_against`] fails when a stepped face still lies in a plane with a fixed row of a different finish.
pub const SET_BACK_CLASH: &str = "a stepped face lies in a plane with a fixed row of a different finish";

/// The fingerprint domain of the set-back's Kit values.
const DOMAIN: &str = "seoul-facades.lower.set-back";

/// The set-back's Kit values, studs.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Coplanar {
    /// `Kit.Detail.COPLANAR_TOL`: two faces this near one plane are in it.
    pub tol: f64,
    /// `Kit.Detail.COPLANAR_SET`: how far a yielding face steps back.
    pub set: f64,
}

impl Coplanar {
    /// Reads them from `kit`, with the fingerprint of their text.
    pub fn read(kit: &Kit) -> std::result::Result<(Self, Fingerprint), kit::KitError> {
        let values = Self {
            tol: kit.number(&COPLANAR_TOL_PATH)?,
            set: kit.number(&COPLANAR_SET_PATH)?,
        };
        let fingerprint = FingerprintBuilder::new(DOMAIN)
            .fingerprint(&kit.fingerprint(&COPLANAR_TOL_PATH)?)
            .fingerprint(&kit.fingerprint(&COPLANAR_SET_PATH)?)
            .finish();
        Ok((values, fingerprint))
    }
}

/// One lowered part before it becomes a row: its element, solid, finish and piece.
#[derive(Clone, Debug, PartialEq)]
pub struct Placed {
    /// The element it goes in.
    pub element: ElementId,
    /// The solid.
    pub solid: Solid,
    /// The finish.
    pub finish: FinishKey,
    /// The study piece it lowers.
    pub tag: PieceTag,
}

/// A face of a part: the part's index and the face's index in its polyhedron.
type FaceId = (usize, usize);

/// A part the rule reads: its polyhedron and finish, and whether it stays (a row already made).
struct Part<'a> {
    /// The polyhedron.
    poly: Polyhedron,
    /// The finish.
    finish: &'a FinishKey,
    /// Whether it never moves.
    fixed: bool,
}

/// The polyhedron of a part of `shape` in `frame` with sizes `size`, as a row of it is read
/// (`crate::keep::peers::shaped`'s box or wedge).
fn polyhedron(shape: Shape, frame: Frame, size: [f64; 3], tag: PieceTag) -> Result<Polyhedron> {
    let size = Vec3::new(size[0], size[1], size[2]);
    let degenerate = |_| LowerError::Degenerate {
        tag,
        what: "a placed part's solid",
    };
    match shape {
        Shape::Wedge => Wedge::new(frame, size).and_then(|s| s.polyhedron()),
        _ => Block::new(frame, size).and_then(|s| s.polyhedron()),
    }
    .map_err(degenerate)
}

/// The polyhedron of a placed part's `solid` (the piece `tag`), as the rule reads it.
fn solid_poly(solid: &Solid, tag: PieceTag) -> Result<Polyhedron> {
    let [u, v, w] = solid.axes;
    let frame = Frame {
        position: solid.centre,
        rotation: Mat3::from_columns(u, v, w),
    };
    polyhedron(solid.shape, frame, solid.size, tag)
}

/// A placed part as the rule reads it.
fn placed_part(p: &Placed) -> Result<Part<'_>> {
    Ok(Part {
        poly: solid_poly(&p.solid, p.tag)?,
        finish: &p.finish,
        fixed: false,
    })
}

/// A row's frame.
fn row_frame(r: &PartRow) -> Frame {
    let [yaw, pitch, roll] = r.angles;
    Frame::from_row(r.centre, RowAngles { yaw, pitch, roll })
}

/// A row as the rule reads it, `fixed` or not.
fn row_part(r: &PartRow, fixed: bool) -> Result<Part<'_>> {
    Ok(Part {
        poly: polyhedron(r.shape, row_frame(r), [r.size.x, r.size.y, r.size.z], r.tag)?,
        finish: &r.finish,
        fixed,
    })
}

/// How far `poly` reaches behind `face`'s plane.
fn depth(poly: &Polyhedron, face: &Face) -> f64 {
    poly.vertices()
        .iter()
        .map(|p| face.offset - face.normal.dot(*p))
        .fold(0.0, f64::max)
}

/// Whether the face `a` (depth `da`, finish `ka`) yields to `b` (the module doc's order).
fn yields(da: f64, ka: &FinishKey, db: f64, kb: &FinishKey) -> bool {
    match da.total_cmp(&db) {
        Ordering::Greater => true,
        Ordering::Less => false,
        Ordering::Equal => ka > kb,
    }
}

/// The set-back's index error.
fn index_error(why: impl ToString) -> LowerError {
    LowerError::Index { why: why.to_string() }
}

/// The index of `parts` by their bounds, grown by `tol`.
fn index(parts: &[&Part<'_>], tol: f64) -> Result<Grid3<usize>> {
    let mut grid = Grid3::new(INDEX_CELL).map_err(index_error)?;
    for (i, part) in parts.iter().enumerate() {
        let aabb = part.poly.aabb().and_then(|b| b.expand(tol)).map_err(index_error)?;
        grid.insert(i, aabb).map_err(index_error)?;
    }
    Ok(grid)
}

/// Every different-finish overlapping face pair among `parts`, each yielding face with the faces it yields to: a part
/// that moves always yields to a fixed one, and two fixed parts are left as they are.
fn yielding(parts: &[&Part<'_>], v: Coplanar) -> Result<BTreeMap<FaceId, Vec<FaceId>>> {
    let sliver = sliver_area(v.tol);
    let mut out: BTreeMap<FaceId, Vec<FaceId>> = BTreeMap::new();
    for (i, j) in index(parts, v.tol)?.pairs() {
        let (Some(a), Some(b)) = (parts.get(i), parts.get(j)) else {
            continue;
        };
        if a.finish == b.finish || (a.fixed && b.fixed) {
            continue;
        }
        let (pa, pb) = (&a.poly, &b.poly);
        for (fi, fa) in pa.faces().iter().enumerate() {
            for (fj, fb) in pb.faces().iter().enumerate() {
                let shared = face_overlap(pa, fa, pb, fb, v.tol).max(face_overlap(pb, fb, pa, fa, v.tol));
                if shared <= sliver {
                    continue;
                }
                let a_yields = if a.fixed || b.fixed {
                    b.fixed
                } else {
                    yields(depth(pa, fa), a.finish, depth(pb, fb), b.finish)
                };
                if a_yields {
                    out.entry((i, fi)).or_default().push((j, fj));
                } else {
                    out.entry((j, fj)).or_default().push((i, fi));
                }
            }
        }
    }
    Ok(out)
}

/// Moves the face with outward unit `normal` of a part (its `shape`, `axes`, `size` and `centre`) back by `by` (the
/// module doc's "How"); a part stepped thinner than [`MIN_THICKNESS`], when it wasn't, is an error.
fn step_back(
    shape: Shape,
    axes: [Vec3; 3],
    size: &mut [f64; 3],
    centre: &mut Vec3,
    normal: Vec3,
    by: f64,
    tag: PieceTag,
) -> Result<()> {
    match axes.iter().position(|a| a.dot(normal).abs() >= NORMAL_DOT) {
        Some(k) => {
            // The sizes that shrink: a Ball's three, a Cylinder's two across for a side, else the one along the normal.
            let shrink: &[usize] = match shape {
                Shape::Ball => &BALL_SIZES,
                Shape::Cyl | Shape::Ring if k != CYL_AXIS => &CYL_ACROSS,
                _ => std::slice::from_ref(&k),
            };
            for &j in shrink {
                let left = size[j] - by;
                if left < MIN_THICKNESS && size[j] >= MIN_THICKNESS {
                    return Err(LowerError::Thin { tag, size: left });
                }
                size[j] = left;
            }
            *centre -= normal * (by / 2.0);
        }
        None => *centre -= normal * by,
    }
    Ok(())
}

/// The fixed rows as the rule reads them, with their index, and the set-back's values: what each yielding face steps
/// past (module doc, "How far").
struct Ground<'a> {
    /// The fixed rows.
    fixed: Vec<Part<'a>>,
    /// Their index by their bounds, grown by the tolerance.
    grid: Grid3<usize>,
    /// The set-back's values.
    v: Coplanar,
}

impl Ground<'_> {
    /// Whether the face of `poly` (a part of `finish`) with outward `normal` lies in one plane with an overlapping face
    /// of a fixed row of another finish (the rule's predicate). A part with no such face is an error.
    fn meets(&self, poly: &Polyhedron, normal: Vec3, finish: &FinishKey, tag: PieceTag) -> Result<bool> {
        let Some(fa) = poly.faces().iter().find(|f| f.normal.dot(normal) >= NORMAL_DOT) else {
            return Err(LowerError::Degenerate {
                tag,
                what: "a stepped part's face",
            });
        };
        let (tol, sliver) = (self.v.tol, sliver_area(self.v.tol));
        let bounds = poly.aabb().and_then(|b| b.expand(tol)).map_err(index_error)?;
        for j in self.grid.query(&bounds).map_err(index_error)? {
            let Some(o) = self.fixed.get(j).filter(|o| o.finish != finish) else {
                continue;
            };
            let pb = &o.poly;
            let shared = |fb: &Face| face_overlap(poly, fa, pb, fb, tol).max(face_overlap(pb, fb, poly, fa, tol));
            if pb.faces().iter().any(|fb| shared(fb) > sliver) {
                return Ok(true);
            }
        }
        Ok(false)
    }

    /// The first slot from `floor` (a count of sets) where `p`'s face with outward `normal`, stepped back that far as
    /// [`set_back_against`] steps it, meets no fixed row of another finish. A slot where it meets one holds that row's
    /// face, so the next candidate is one past it: the walk takes only the floor and the slots one past a fixed face, in
    /// order, and ends, as a fixed face's plane lies in at most the two slots either side of it.
    fn clear(&self, p: &Placed, normal: Vec3, floor: u32) -> Result<u32> {
        if self.fixed.is_empty() {
            return Ok(floor);
        }
        let mut slot = floor;
        loop {
            let mut s = p.solid;
            let by = f64::from(slot) * self.v.set;
            step_back(s.shape, s.axes, &mut s.size, &mut s.centre, normal, by, p.tag)?;
            if !self.meets(&solid_poly(&s, p.tag)?, normal, &p.finish, p.tag)? {
                return Ok(slot);
            }
            slot += 1;
        }
    }
}

/// The slot walk's reading: the yielding faces with the faces each yields to, `read`'s faces (the parts, then the fixed
/// rows), the parts' solids and the fixed rows.
struct Walk<'a, 'b> {
    /// Each yielding face with the faces it yields to.
    edges: &'a BTreeMap<FaceId, Vec<FaceId>>,
    /// The parts, then the fixed rows, as the rule reads them.
    read: &'a [&'a Part<'b>],
    /// The parts' solids.
    placed: &'a [Placed],
    /// The fixed rows.
    ground: &'a Ground<'b>,
}

impl Walk<'_, '_> {
    /// Face `f`'s slot (module doc, "How far"), memoised in `memo`: its floor is one more than the most any face it
    /// yields to steps (a fixed row's face, and a face that yields to none, step none), and its slot is the first clear
    /// one from there ([`Ground::clear`]).
    fn slot(&self, f: FaceId, memo: &mut BTreeMap<FaceId, u32>) -> Result<u32> {
        if let Some(n) = memo.get(&f) {
            return Ok(*n);
        }
        let Some(keep) = self.edges.get(&f) else {
            return Ok(0);
        };
        // The order is strict (deeper, or later key at equal depth), so the walk ends.
        let mut floor = 0;
        for k in keep {
            floor = floor.max(self.slot(*k, memo)?);
        }
        floor += 1;
        let (i, fi) = f;
        let n = match (
            self.placed.get(i),
            self.read.get(i).and_then(|r| r.poly.faces().get(fi)),
        ) {
            (Some(p), Some(face)) => self.ground.clear(p, face.normal, floor)?,
            _ => floor,
        };
        memo.insert(f, n);
        Ok(n)
    }

    /// Every yielding face's slot.
    fn slots(&self) -> Result<BTreeMap<FaceId, u32>> {
        let mut memo = BTreeMap::new();
        for f in self.edges.keys() {
            self.slot(*f, &mut memo)?;
        }
        Ok(memo)
    }
}

/// The assertion (module doc): no stepped face of `parts` (`moves`' part index and outward normal) lies in a plane with
/// a fixed row of another finish.
fn assert_clear(parts: &[Placed], moves: &[(usize, Vec3, u32)], ground: &Ground<'_>) -> Result<()> {
    if ground.fixed.is_empty() {
        return Ok(());
    }
    for (i, normal, _) in moves {
        let Some(p) = parts.get(*i) else {
            continue;
        };
        if ground.meets(&solid_poly(&p.solid, p.tag)?, *normal, &p.finish, p.tag)? {
            return Err(LowerError::Unmapped {
                tag: p.tag,
                why: SET_BACK_CLASH,
            });
        }
    }
    Ok(())
}

/// Applies the set-back to `parts` (module doc), returning how many faces stepped back.
pub fn set_back(parts: &mut [Placed], v: Coplanar) -> Result<usize> {
    set_back_against(parts, &[], v)
}

/// Applies the set-back to `parts` placed against the rows `fixed`, which never move (module doc), returning how many
/// of `parts`' faces stepped back.
pub fn set_back_against(parts: &mut [Placed], fixed: &[&PartRow], v: Coplanar) -> Result<usize> {
    let fixed = fixed.iter().map(|r| row_part(r, true)).collect::<Result<Vec<_>>>()?;
    let grid = index(&fixed.iter().collect::<Vec<_>>(), v.tol)?;
    let ground = Ground { fixed, grid, v };
    // Each yielding face's part index, outward normal and slot, from where every part stands before any moves.
    let moves: Vec<(usize, Vec3, u32)> = {
        let own = parts.iter().map(placed_part).collect::<Result<Vec<_>>>()?;
        let read: Vec<&Part<'_>> = own.iter().chain(&ground.fixed).collect();
        let edges = yielding(&read, v)?;
        let walk = Walk {
            edges: &edges,
            read: &read,
            placed: parts,
            ground: &ground,
        };
        walk.slots()?
            .iter()
            .filter_map(|((i, f), n)| Some((*i, read.get(*i)?.poly.faces().get(*f)?.normal, *n)))
            .collect()
    };
    for (i, normal, n) in &moves {
        if let Some(p) = parts.get_mut(*i) {
            let s = &mut p.solid;
            step_back(
                s.shape,
                s.axes,
                &mut s.size,
                &mut s.centre,
                *normal,
                f64::from(*n) * v.set,
                p.tag,
            )?;
        }
    }
    assert_clear(parts, &moves, &ground)?;
    Ok(moves.len())
}
