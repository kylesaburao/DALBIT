//! The warm light line under a beam's lengths (`seoul_roof_edges._strips`): unbroken, its strips meeting at one vertex
//! per station half the line's depth under both lengths. Each strip stops where the joints gate reads its end met: on
//! a bend it reads as straight on, on the bisector plane through the vertex; on a corner, on its end plane through the
//! gate's inner corner (`joint::turn::backs`), a glow wedge and pads closing the opening (`joint::mitre::closers`, on
//! the strips as the plan holds them, rounded).

use geom::Vec3;
use seoul_core::ElementId;
use seoul_core::consts::RoofDims;
use seoul_core::rows::value::{Ref, Shape as RowShape};
use seoul_core::rows::writer::{ElementWriter, PartSpec};

use crate::edges::consts::EdgeKit;
use crate::edges::error::{EdgesError, Result};
use crate::edges::frames::Wedge;
use crate::edges::vecs::{dist, dot, unit, up_of};
use crate::joint::Section;
use crate::joint::bar::Bar;
use crate::joint::mitre::{Shape, closers, first_way};
use crate::joint::turn::{TurnPiece, backs};
use crate::names::{ids, kinds};

/// The light strip's section.
fn section() -> Section {
    Section {
        w: RoofDims::EDGE_LIGHT_W,
        h: RoofDims::EDGE_LIGHT_T,
    }
}

/// `_half(u, d)`: a strip along u, its section's half extent along d (the member's frame, roll 0).
fn half(u: Vec3, d: Vec3) -> Result<f64> {
    let up = up_of(u)?;
    Ok(RoofDims::EDGE_LIGHT_W / 2.0 * dot(u.cross(up), d).abs() + RoofDims::EDGE_LIGHT_T / 2.0 * dot(up, d).abs())
}

/// `_straight_on(a, b)`: whether the joints gate reads two strips meeting at an angle as one straight run (Kit's joint
/// lines: the section's half width in the bend's plane times the bend's sine within `JOINT_TOL` (1 + its cosine)).
fn straight_on(a: Vec3, b: Vec3, kit: &EdgeKit) -> Result<bool> {
    let nb = a.cross(b);
    let sn = dot(nb, nb).sqrt();
    if sn < seoul_roofshell::consts::EPS {
        return Ok(true);
    }
    let n = nb * (1.0 / sn);
    let h = half(a, n.cross(a))?.max(half(b, n.cross(b))?);
    Ok(h * sn <= kit.joint_tol * (1.0 + dot(a, b).abs()))
}

/// `_strip_box`: a strip as the joints gate reads it (a member: roll 0, `EDGE_LIGHT_W` across, `EDGE_LIGHT_T` up).
fn strip_box(ab: [Vec3; 2]) -> Result<Bar> {
    let [a, b] = ab;
    let u = unit(b - a, "a light strip")?;
    Ok(Bar::part(
        (a + b) * 0.5,
        u,
        up_of(u)?,
        dist(a, b),
        RoofDims::EDGE_LIGHT_W,
        RoofDims::EDGE_LIGHT_T,
    ))
}

/// `_strip_read`: a strip as the plan holds it (written as a member, its numbers on the lattice), as the gate reads it.
fn strip_read(ab: [Vec3; 2], scratch: &ElementId) -> Result<Bar> {
    let mut w = ElementWriter::new(scratch.clone());
    let finish = crate::edges::emit::palette(RoofDims::GLOW);
    let spec = PartSpec {
        shape: RowShape::Box,
        centre: Vec3::ZERO,
        size: Vec3::ZERO,
        angles: [0.0; 3],
        finish: &finish,
        meta: 0,
        flags: "",
        model: Ref::None,
    };
    let i = w.member(ab[0], ab[1], RoofDims::EDGE_LIGHT_W, RoofDims::EDGE_LIGHT_T, &spec)?;
    let rows = w.finish();
    let part = usize::try_from(i)
        .ok()
        .and_then(|i| rows.parts.get(i.wrapping_sub(1)))
        .ok_or(EdgesError::ZeroLength("a strip's row"))?;
    Ok(Bar::from_part(part)?)
}

/// `_as_wedge`: a corner module shape (centre, local X, local Y, size along X, Z, Y) as a right-triangle prism.
fn as_wedge(s: &Shape) -> Wedge {
    let ez = s.ex.cross(s.ey);
    let r = s.c + (s.ey * (-s.size[2] / 2.0) + ez * (s.size[1] / 2.0));
    Wedge {
        r,
        u: r + s.ey * s.size[2],
        f: r - ez * s.size[1],
        thick: s.size[0],
    }
}

/// The strips' axis ends, and each fill with the index of the station whose bend it closes.
pub type Strips = (Vec<[Vec3; 2]>, Vec<(usize, Wedge)>);

/// `_strips(axis, lengths)`: the strips' axis ends and the fills closing the corner bends, each with its station's
/// index. The line's two ends stay under the end lengths' ends, `LINE_REVEAL` in.
pub fn strips(axis: &[Vec3], lengths: &[[Vec3; 2]], kit: &EdgeKit) -> Result<Strips> {
    let d = (RoofDims::EDGE_H + RoofDims::EDGE_LIGHT_T) / 2.0;
    let reveal = kit.line_reveal();
    let us = axis
        .windows(2)
        .map(|w| unit(w[1] - w[0], "a length"))
        .collect::<Result<Vec<_>>>()?;
    let ups = us.iter().map(|&u| up_of(u)).collect::<Result<Vec<_>>>()?;
    let (Some(first), Some(last)) = (lengths.first(), lengths.last()) else {
        return Ok((Vec::new(), Vec::new()));
    };
    let mut verts = vec![first[0] - ups[0] * d + us[0] * reveal];
    for j in 1..axis.len() - 1 {
        let k = d / (1.0 + dot(ups[j - 1], ups[j]));
        verts.push(axis[j] - (ups[j - 1] + ups[j]) * k);
    }
    let (ul, uu) = (ups[ups.len() - 1], us[us.len() - 1]);
    verts.push(last[1] - ul * d - uu * reveal);
    let dirs = verts
        .windows(2)
        .map(|w| unit(w[1] - w[0], "a light strip"))
        .collect::<Result<Vec<_>>>()?;
    let mut ends: Vec<[Vec3; 2]> = verts.windows(2).map(|w| [w[0], w[1]]).collect();
    let mut corners = Vec::new();
    for j in 1..verts.len() - 1 {
        let (a, b, v) = (dirs[j - 1], dirs[j], verts[j]);
        let (pa, pb) = if straight_on(a, b, kit)? {
            let nb = unit(a + b, "a bend's bisector")?;
            (half(a, nb)? / dot(a, nb), half(b, nb)? / dot(b, nb))
        } else {
            corners.push(j);
            let (ua, ub) = (up_of(a)?, up_of(b)?);
            let pa = TurnPiece {
                t: a,
                axes: [a.cross(ua), ua],
            };
            let pb = TurnPiece {
                t: b,
                axes: [b.cross(ub), ub],
            };
            backs(&pa, dist(verts[j - 1], v), &pb, dist(v, verts[j + 1]), section())?
        };
        ends[j - 1][1] = v - a * pa;
        ends[j][0] = v + b * pb;
    }
    // The scratch writer's id is never written out: only the strips' rows, read back.
    let scratch = ElementId::of(ids::SECTION, kinds::MOUTH, ids::MAIN)?;
    let rules = kit.line_rules();
    let mut fills = Vec::new();
    for j in corners {
        let (m, n) = (strip_box(ends[j - 1])?, strip_box(ends[j])?);
        let (mw, nw) = (strip_read(ends[j - 1], &scratch)?, strip_read(ends[j], &scratch)?);
        for s in closers(&m, &n, &rules, Some((&mw, &nw)), &[], first_way)? {
            fills.push((j, as_wedge(&s)));
        }
    }
    Ok((ends, fills))
}
