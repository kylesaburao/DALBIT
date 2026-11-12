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
//! - **How far:** a face that yields to a face that itself yields steps back one set more, so every finish in one plane
//!   ends in its own plane.
//! - **How:** a face square to one of the part's axes moves by shortening the part along that axis (its far face
//!   stays); a wedge's sloped face moves with the whole wedge. A round part keeps its shape (the check reads it by its
//!   box, `crate::keep::peers::shaped`): a Ball shrinks by the set every way, and a Cylinder's side shrinks its
//!   diameter, each with its far side staying.
//!
//! One pass over the tower's parts as placed, before they become rows; parts of one finish never move for each other.
//! A game package placing its parts against rows already made ([`set_back_against`]: the lit rooms against the lowered
//! glass and slabs) takes the same rule among its own parts, and its parts always yield to those rows. No stepped part
//! ends thinner than the study's thinnest part ([`MIN_THICKNESS`]) unless it was already.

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

/// A placed part as the rule reads it.
fn placed_part(p: &Placed) -> Result<Part<'_>> {
    let [u, v, w] = p.solid.axes;
    let frame = Frame {
        position: p.solid.centre,
        rotation: Mat3::from_columns(u, v, w),
    };
    Ok(Part {
        poly: polyhedron(p.solid.shape, frame, p.solid.size, p.tag)?,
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

/// Every different-finish overlapping face pair among `parts`, each yielding face with the faces it yields to: a part
/// that moves always yields to a fixed one, and two fixed parts are left as they are.
fn yielding(parts: &[Part<'_>], v: Coplanar) -> Result<BTreeMap<FaceId, Vec<FaceId>>> {
    let sliver = sliver_area(v.tol);
    let index = |why: String| LowerError::Index { why };
    let mut grid = Grid3::new(INDEX_CELL).map_err(|e| index(e.to_string()))?;
    for (i, part) in parts.iter().enumerate() {
        let aabb = part
            .poly
            .aabb()
            .and_then(|b| b.expand(v.tol))
            .map_err(|e| index(e.to_string()))?;
        grid.insert(i, aabb).map_err(|e| index(e.to_string()))?;
    }
    let mut out: BTreeMap<FaceId, Vec<FaceId>> = BTreeMap::new();
    for (i, j) in grid.pairs() {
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

/// How many sets each yielding face steps back: one more than the most any face it yields to steps.
fn steps(edges: &BTreeMap<FaceId, Vec<FaceId>>) -> BTreeMap<FaceId, u32> {
    fn walk(f: FaceId, edges: &BTreeMap<FaceId, Vec<FaceId>>, memo: &mut BTreeMap<FaceId, u32>) -> u32 {
        if let Some(n) = memo.get(&f) {
            return *n;
        }
        // The order is strict (deeper, or later key at equal depth), so the walk ends.
        let n = edges.get(&f).map_or(0, |keep| {
            1 + keep.iter().map(|k| walk(*k, edges, memo)).max().unwrap_or(0)
        });
        memo.insert(f, n);
        n
    }
    let mut memo = BTreeMap::new();
    for f in edges.keys() {
        walk(*f, edges, &mut memo);
    }
    memo.retain(|_, n| *n > 0);
    memo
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
                Shape::Cyl if k != CYL_AXIS => &CYL_ACROSS,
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

/// Each yielding face's part index, outward normal and steps, over `read` (parts, then fixed rows).
fn moves(read: &[Part<'_>], v: Coplanar) -> Result<Vec<(usize, Vec3, u32)>> {
    let steps = steps(&yielding(read, v)?);
    Ok(steps
        .iter()
        .filter_map(|((i, f), n)| Some((*i, read.get(*i)?.poly.faces().get(*f)?.normal, *n)))
        .collect())
}

/// Applies the set-back to `parts` (module doc), returning how many faces stepped back.
pub fn set_back(parts: &mut [Placed], v: Coplanar) -> Result<usize> {
    set_back_against(parts, &[], v)
}

/// Applies the set-back to `parts` placed against the rows `fixed`, which never move (module doc), returning how many
/// of `parts`' faces stepped back.
pub fn set_back_against(parts: &mut [Placed], fixed: &[&PartRow], v: Coplanar) -> Result<usize> {
    let read = parts
        .iter()
        .map(placed_part)
        .chain(fixed.iter().map(|r| row_part(r, true)))
        .collect::<Result<Vec<_>>>()?;
    let moves = moves(&read, v)?;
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
    Ok(moves.len())
}
