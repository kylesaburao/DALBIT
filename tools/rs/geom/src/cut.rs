//! Cutting a member against keep-outs by construction: [`cut_linear`] keeps the parts of a member (a deck board, a
//! rail, a beam) outside every keep-out, along its long axis.
//!
//! The member is a [`Block`] whose long axis is its local `u` (a row's `sx`, the axis `seoul_rows.member` lays a member
//! along). Along `u`, at parameter `t` from its centre (`-sx/2 <= t <= sx/2`), its cross-section is the rectangle of
//! half-sizes `(sy/2 - s, sz/2 - s)` (each at least 0) on `(v, w)`, with `s = tol *` [`CROSS_TOL_SHARE`]. A keep-out
//! removes the open interval of `t` where that shrunk rectangle meets it.
//!
//! **The tolerance rule.** A kept piece never overlaps a keep-out deeper than `tol` under [`crate::sat::overlap`] at the
//! same `tol`, which measures overlap along one separating axis. The piece's shrunk core (the shrunk rectangle swept
//! along it) is convex and clear of the keep-out, so some SAT axis `a` separates the two, and on `a` the whole piece
//! reaches past its core by `s * (|v . a| + |w . a|)`, at most `s * sqrt(2) = tol` (the shrunk rectangle's corners lie
//! `tol` inside the member's). Ends sit on the keep-outs they meet (nothing is shrunk along `u`), and a member lying
//! flush against a keep-out, or meeting it within `s` across, isn't cut. For a convex polyhedron the set is an interval and is exact by SAT
//! on the slice: on every axis (`u`, `v`, `w`, the keep-out's face normals and the cross products of its edges with
//! `u`, `v` and `w`) the slice's span, which moves linearly with `t`, must meet the keep-out's span, so each axis gives
//! a range of `t` and the interval is their intersection. A block, wedge, prism or hull keep-out is exact; a cylinder
//! is cut by its circumscribed prism, a ball by its bounding cube and a capsule by its bounding box, each holding the
//! solid, so their cuts are conservative (never shorter).
//!
//! The kept pieces are the parts of `[-sx/2, sx/2]` outside every removed interval, each its own [`Block`]; a piece
//! shorter than `min_len` is dropped and returned in [`Cut::dropped`], never lost silently. A piece's ends sit exactly
//! on the keep-outs it meets in f64; once its block is put on the lattice an end can move by up to half a thousandth
//! of a stud (`crate::lattice`), so a check of the shipped pieces needs a tolerance at least that.
//!
//! [`cut_linear_prepared`] is the same cut against keep-outs prepared once ([`Prepared`]), reading their held bounds,
//! polyhedra and axes instead of building them per call; its results are [`cut_linear`]'s, bit for bit (it reads the
//! polyhedron's spans, never a block's projected span).
//!
//! `cut_panel` (a planar piece minus keep-outs, in its own plane) needs 2D polygon clipping and is the `planar` crate's.

use crate::error::{Result, non_negative};
use crate::prepared::Prepared;
use crate::solid::polyhedron::{AXIS_EPS, Polyhedron, add_axis};
use crate::solid::{Block, Solid};
use crate::vec::Vec3;

/// The share of `tol` the cross-section shrinks by on its width and on its height: `1 / sqrt(2)`, so the shrunk
/// rectangle's corners lie `tol` inside the member's and no axis sees the member reach more than `tol` past it (module
/// doc).
pub const CROSS_TOL_SHARE: f64 = std::f64::consts::FRAC_1_SQRT_2;

/// One kept or dropped piece: the range `[from, to]` of the member's axis parameter (from its centre, along local `u`)
/// and its block.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Piece {
    /// The start parameter.
    pub from: f64,
    /// The end parameter.
    pub to: f64,
    /// The piece as a block (the member's rotation and cross-section, `to - from` long).
    pub block: Block,
}

/// What [`cut_linear`] gives: the pieces kept, those dropped as shorter than `min_len`, and the merged removed
/// intervals, all in order along the axis.
#[derive(Clone, Debug, PartialEq)]
pub struct Cut {
    /// The pieces kept.
    pub kept: Vec<Piece>,
    /// The pieces dropped as shorter than `min_len`.
    pub dropped: Vec<Piece>,
    /// The removed intervals `(from, to)`, open, merged and in order.
    pub removed: Vec<(f64, f64)>,
}

/// The member cut against the keep-outs (module doc). An error when `min_len` or `tol` is negative or not finite, or a
/// keep-out's polyhedron can't be built.
pub fn cut_linear(member: &Block, keepouts: &[Solid], min_len: f64, tol: f64) -> Result<Cut> {
    let min_len = non_negative("cut_linear", min_len)?;
    let tol = non_negative("cut_linear", tol)?;
    let reach = member.aabb()?;
    let mut removed = Vec::new();
    for k in keepouts {
        if !k.aabb()?.intersects(&reach) {
            continue;
        }
        let poly = k.bounding_polyhedron()?;
        let axes = KeepOutAxes {
            poly: &poly,
            faces: &poly.face_axes(),
            edges: &poly.edge_directions(),
        };
        push_removed(&mut removed, member, &axes, tol);
    }
    pieces(member, merge(removed), min_len)
}

/// [`cut_linear`] against keep-outs prepared once (module doc): the same result, bit for bit, with each keep-out's
/// bounds, polyhedron, face axes and edge directions read from its [`Prepared`]. An error when `min_len` or `tol` is
/// negative or not finite.
pub fn cut_linear_prepared(member: &Block, keepouts: &[&Prepared], min_len: f64, tol: f64) -> Result<Cut> {
    let min_len = non_negative("cut_linear", min_len)?;
    let tol = non_negative("cut_linear", tol)?;
    let reach = member.aabb()?;
    let mut removed = Vec::new();
    for k in keepouts {
        if !k.aabb().intersects(&reach) {
            continue;
        }
        let axes = KeepOutAxes {
            poly: k.bounding_polyhedron(),
            faces: k.face_axes(),
            edges: k.edge_directions(),
        };
        push_removed(&mut removed, member, &axes, tol);
    }
    pieces(member, merge(removed), min_len)
}

/// What the cut reads of one keep-out: its bounding polyhedron (whose spans it takes), the polyhedron's face axes and
/// its edge directions.
struct KeepOutAxes<'a> {
    poly: &'a Polyhedron,
    faces: &'a [Vec3],
    edges: &'a [Vec3],
}

/// Adds the keep-out's removed interval, clamped to the member, to `removed` when it isn't empty.
fn push_removed(removed: &mut Vec<(f64, f64)>, member: &Block, k: &KeepOutAxes<'_>, tol: f64) {
    let half = member.half();
    let (lo, hi) = removed_interval(member, k, tol);
    let (lo, hi) = (lo.max(-half.x), hi.min(half.x));
    if lo < hi {
        removed.push((lo, hi));
    }
}

/// The kept and dropped pieces of the member outside the merged `removed` intervals (module doc).
fn pieces(member: &Block, removed: Vec<(f64, f64)>, min_len: f64) -> Result<Cut> {
    let half = member.half();
    let mut cut = Cut {
        kept: Vec::new(),
        dropped: Vec::new(),
        removed: removed.clone(),
    };
    let mut start = -half.x;
    let ends = removed.iter().copied().chain(std::iter::once((half.x, half.x)));
    for (lo, hi) in ends {
        if lo > start {
            let piece = piece(member, start, lo)?;
            if lo - start < min_len {
                cut.dropped.push(piece)
            } else {
                cut.kept.push(piece)
            }
        }
        start = start.max(hi);
    }
    Ok(cut)
}

/// The range of `t` where the member's shrunk cross-section meets the keep-out's polyhedron (empty when `lo >= hi`).
fn removed_interval(member: &Block, k: &KeepOutAxes<'_>, tol: f64) -> (f64, f64) {
    let [u, v, w] = member.frame().axes();
    let centre = member.frame().position;
    let half = member.half();
    let shrink = tol * CROSS_TOL_SHARE;
    let (hv, hw) = ((half.y - shrink).max(0.0), (half.z - shrink).max(0.0));
    let mut axes = vec![u, v, w];
    for &n in k.faces {
        add_axis(&mut axes, n);
    }
    for e in k.edges {
        for m in [u, v, w] {
            let c = e.cross(m);
            if c.length() > AXIS_EPS
                && let Ok(unit) = c.normalise()
            {
                add_axis(&mut axes, unit);
            }
        }
    }
    let (mut lo, mut hi) = (f64::NEG_INFINITY, f64::INFINITY);
    for a in axes {
        let (k0, k1) = k.poly.span(a);
        let (c, ua, r) = (centre.dot(a), u.dot(a), hv * v.dot(a).abs() + hw * w.dot(a).abs());
        // The slice spans [c + t ua - r, c + t ua + r]; it meets [k0, k1] when t ua lies in [k0 - c - r, k1 - c + r].
        let (low, high) = (k0 - c - r, k1 - c + r);
        if ua == 0.0 {
            if low > 0.0 || high < 0.0 {
                return (0.0, 0.0);
            }
            continue;
        }
        let (t0, t1) = if ua > 0.0 {
            (low / ua, high / ua)
        } else {
            (high / ua, low / ua)
        };
        lo = lo.max(t0);
        hi = hi.min(t1);
    }
    (lo, hi)
}

/// The intervals sorted and merged where they overlap or meet.
fn merge(mut spans: Vec<(f64, f64)>) -> Vec<(f64, f64)> {
    spans.sort_by(|a, b| a.0.total_cmp(&b.0).then(a.1.total_cmp(&b.1)));
    let mut out: Vec<(f64, f64)> = Vec::with_capacity(spans.len());
    for (lo, hi) in spans {
        match out.last_mut() {
            Some(last) if lo <= last.1 => last.1 = last.1.max(hi),
            _ => out.push((lo, hi)),
        }
    }
    out
}

/// The member's piece from `from` to `to` along its axis.
fn piece(member: &Block, from: f64, to: f64) -> Result<Piece> {
    let frame = member.frame();
    let centre = frame.point_to_world(Vec3::new(0.5 * (from + to), 0.0, 0.0));
    let size = member.size();
    let block = Block::new(frame.moved_to(centre), Vec3::new(to - from, size.y, size.z))?;
    Ok(Piece { from, to, block })
}
