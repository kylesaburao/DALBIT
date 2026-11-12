//! A spine's parts in its frame (`seoul_roof_spines`' "parts in the frame"): a [`PartSolid`] is a box or wedge row's
//! shape and its (centre, size, angles); [`box_solid`] and [`wedge_solid`] find the angles the rows' transform needs;
//! [`piece_solids`] writes a plumb-cut piece as a box and up to two wedges filling its plumb ends.

use geom::pymath::{degrees, dist};
use geom::{Vec2, Vec3};
use seoul_core::rows::Shape;

use crate::spines::consts::EPS;
use crate::spines::layout::Spine;
use crate::spines::pieces::Piece;

/// A part to write: its shape and its row's centre, size `(sx, sy, sz)` and angles `(yaw, pitch, roll)` in degrees.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PartSolid {
    /// Box or wedge.
    pub shape: Shape,
    /// The centre.
    pub centre: Vec3,
    /// The size.
    pub size: Vec3,
    /// Yaw, pitch and roll.
    pub angles: [f64; 3],
}

/// A (t, z) profile triangle, its right angle at the first point.
pub type Tri = (Vec2, Vec2, Vec2);

fn sub3(a: Vec3, b: Vec3) -> Vec3 {
    Vec3::new(a.x - b.x, a.y - b.y, a.z - b.z)
}

fn cross3(a: Vec3, b: Vec3) -> Vec3 {
    Vec3::new(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

fn norm3(a: Vec3) -> f64 {
    (a.x * a.x + a.y * a.y + a.z * a.z).sqrt()
}

fn unit3(a: Vec3) -> Vec3 {
    let n = norm3(a);
    Vec3::new(a.x / n, a.y / n, a.z / n)
}

/// A plan vector in Roblox's world axes `(x, z, -y)`, the rows' transform.
fn world(p: Vec3) -> Vec3 {
    Vec3::new(p.x, p.z, -p.y)
}

/// The (yaw, pitch, roll) in degrees whose local X and Y are the world unit vectors `xw` and `yw` (`_angles`).
fn angles(xw: Vec3, yw: Vec3) -> [f64; 3] {
    let pitch = xw.y.clamp(-1.0, 1.0).asin();
    let yaw = (-xw.z).atan2(xw.x);
    let (cy, sy, cp, sp) = (yaw.cos(), yaw.sin(), pitch.cos(), pitch.sin());
    let a = Vec3::new(yw.x * cy - yw.z * sy, yw.y, yw.x * sy + yw.z * cy);
    let b = Vec3::new(a.x * cp + a.y * sp, -a.x * sp + a.y * cp, a.z);
    [degrees(yaw), degrees(pitch), degrees(b.z.atan2(b.y))]
}

/// A box centred on `c`, `sx` along the plan vector `axis`, `sz` along `up`, `sy` across (`box_solid`).
#[must_use]
pub fn box_solid(c: Vec3, axis: Vec3, up: Vec3, size: Vec3) -> PartSolid {
    PartSolid {
        shape: Shape::Box,
        centre: c,
        size,
        angles: angles(unit3(world(axis)), unit3(world(up))),
    }
}

/// A wedge whose profile is the right triangle `c, a, b` (right angle at `c`), extruded `thick` square to it
/// (`wedge_solid`).
#[must_use]
pub fn wedge_solid(c: Vec3, a: Vec3, b: Vec3, thick: f64) -> PartSolid {
    let (ca, cb) = (sub3(a, c), sub3(b, c));
    let yw = unit3(world(ca));
    let zw = unit3(world(Vec3::new(-cb.x, -cb.y, -cb.z)));
    let mid = Vec3::new(
        c.x + (ca.x + cb.x) / 2.0,
        c.y + (ca.y + cb.y) / 2.0,
        c.z + (ca.z + cb.z) / 2.0,
    );
    PartSolid {
        shape: Shape::Wedge,
        centre: mid,
        size: Vec3::new(thick, norm3(cb), norm3(ca)),
        angles: angles(cross3(yw, zw), yw),
    }
}

/// A profile triangle at `v` across, `thick` thick, as a wedge; `None` when a leg is under `coplanar_tol` (`_tri`).
#[must_use]
pub fn tri(sp: &Spine, v: f64, thick: f64, (c, a, b): Tri, coplanar_tol: f64) -> Option<PartSolid> {
    if dist(c, a).min(dist(c, b)) < coplanar_tol {
        return None;
    }
    let f = sp.frame;
    Some(wedge_solid(
        f.at(c.x, v, c.y),
        f.at(a.x, v, a.y),
        f.at(b.x, v, b.y),
        thick,
    ))
}

/// A piece's profile corners: bottom left, top left, bottom right, top right.
type Corners = (Vec2, Vec2, Vec2, Vec2);

/// A box along the slope through one corner of each plumb end, and the two triangles left at the ends (`_pitched`).
fn pitched(sp: &Spine, pc: &Piece, (bl, tl, br, tr): Corners) -> (PartSolid, [Tri; 2]) {
    let (f, run, rise) = (sp.frame, br.x - bl.x, br.y - bl.y);
    let th = rise.atan2(run);
    let d = (pc.z1 - pc.z0) * th.cos();
    let n = Vec2::new(-th.sin() * d, th.cos() * d);
    let (quad, tris) = if rise >= 0.0 {
        let (k0, k1) = (Vec2::new(tl.x - n.x, tl.y - n.y), Vec2::new(br.x + n.x, br.y + n.y));
        ([k0, br, k1, tl], [(k0, tl, bl), (k1, br, tr)])
    } else {
        let (k0, k1) = (Vec2::new(bl.x + n.x, bl.y + n.y), Vec2::new(tr.x - n.x, tr.y - n.y));
        ([bl, k1, tr, k0], [(k0, bl, tl), (k1, tr, br)])
    };
    let mid = Vec2::new((quad[0].x + quad[2].x) / 2.0, (quad[0].y + quad[2].y) / 2.0);
    let axis = Vec3::new(f.u.x * th.cos(), f.u.y * th.cos(), th.sin());
    let up = Vec3::new(-f.u.x * th.sin(), -f.u.y * th.sin(), th.cos());
    let v = (pc.v0 + pc.v1) / 2.0;
    let size = Vec3::new(dist(quad[0], quad[1]), pc.v1 - pc.v0, d);
    (box_solid(f.at(mid.x, v, mid.y), axis, up, size), tris)
}

/// A plumb box over the plumb ends' common height, and the two triangles under and over the slope (`_plumb`).
fn plumb(sp: &Spine, pc: &Piece, (bl, tl, br, tr): Corners) -> (PartSolid, [Tri; 2]) {
    let (f, rise) = (sp.frame, br.y - bl.y);
    let (lo, hi, tris) = if rise >= 0.0 {
        (
            br.y,
            tl.y,
            [(Vec2::new(tr.x, tl.y), tr, tl), (Vec2::new(bl.x, br.y), bl, br)],
        )
    } else {
        (
            bl.y,
            tr.y,
            [(Vec2::new(tl.x, tr.y), tl, tr), (Vec2::new(br.x, bl.y), br, bl)],
        )
    };
    let v = (pc.v0 + pc.v1) / 2.0;
    let c = f.at((bl.x + br.x) / 2.0, v, (lo + hi) / 2.0);
    let axis = Vec3::new(f.u.x, f.u.y, 0.0);
    let size = Vec3::new(br.x - bl.x, pc.v1 - pc.v0, hi - lo);
    (box_solid(c, axis, Vec3::new(0.0, 0.0, 1.0), size), tris)
}

/// The piece as a box and up to two wedges filling its plumb ends: the box along the slope while the piece is longer
/// than its section's shear, else plumb (`piece_solids`).
#[must_use]
pub fn piece_solids(sp: &Spine, pc: &Piece, coplanar_tol: f64) -> Vec<PartSolid> {
    let (c0, c1) = (sp.centre(pc.t0), sp.centre(pc.t1));
    let corners = (
        Vec2::new(pc.t0, c0 + pc.z0),
        Vec2::new(pc.t0, c0 + pc.z1),
        Vec2::new(pc.t1, c1 + pc.z0),
        Vec2::new(pc.t1, c1 + pc.z1),
    );
    let (bl, _, br, _) = corners;
    let th = (br.y - bl.y).atan2(br.x - bl.x);
    let (part, tris) = if pc.t1 - pc.t0 > (pc.z1 - pc.z0) * (th.sin() * th.cos()).abs() + EPS {
        pitched(sp, pc, corners)
    } else {
        plumb(sp, pc, corners)
    };
    let mut out = vec![part];
    let (v, thick) = ((pc.v0 + pc.v1) / 2.0, pc.v1 - pc.v0);
    out.extend(tris.into_iter().filter_map(|t| tri(sp, v, thick, t, coplanar_tol)));
    out
}
