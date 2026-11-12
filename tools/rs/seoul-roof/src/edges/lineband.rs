//! The return's light line as one band (`seoul_roof_edges_return.line_band` and `LineBand`): the value SKY GATE's
//! bearers read to keep the line and its fills running through their channels.

use geom::{Vec2, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::facts::LineBand;

use crate::edges::arrival::Return;
use crate::edges::error::{EdgesError, Result};
use crate::edges::frames::Wedge;
use crate::edges::vecs::{dist, dot, plan0, unit};

/// The return's light line as one band (`LineBand`): its centre line's ends at its underside, its underside height,
/// half its width and its depth, each grown to hold the fills at E.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Band {
    /// The centre line's start.
    pub a: Vec3,
    /// Its end.
    pub b: Vec3,
    /// The underside.
    pub under: f64,
    /// Half the width.
    pub half_w: f64,
    /// The depth.
    pub depth: f64,
}

impl Band {
    /// The fact the Towers read: the band's plan rectangle (`seoul_towers_roof_brace._band_row`'s corners, CCW), its
    /// underside and its top (the underside plus the depth, as the brace reads it).
    pub fn fact(&self) -> Result<LineBand> {
        let d = self.b.plan() - self.a.plan();
        let ln = d.x.hypot(d.y);
        if ln <= 0.0 {
            return Err(EdgesError::ZeroLength("the return's light band"));
        }
        let side = Vec2::new(-d.y / ln * self.half_w, d.x / ln * self.half_w);
        let (a, b) = (self.a.plan(), self.b.plan());
        Ok(LineBand {
            polygon: vec![a + side, a - side, b - side, b + side],
            z: self.under,
            top: self.under + self.depth,
        })
    }
}

/// `wedge_points`: a glow wedge's or pad's six corners, its triangle on either face, thick apart.
pub fn wedge_points(wd: &Wedge) -> Result<Vec<Vec3>> {
    let across = unit((wd.u - wd.r).cross(wd.f - wd.r), "a wedge's face")?;
    let mut out = Vec::with_capacity(6);
    for q in [wd.r, wd.u, wd.f] {
        for s in [-1.0, 1.0] {
            out.push(q + across * (s * wd.thick / 2.0));
        }
    }
    Ok(out)
}

/// `line_band`: the return's light line as one band, from its first strip's start to its last strip's end, run on
/// past either end, widened and lowered as far as its fills reach.
pub fn line_band(ret: &Return) -> Result<Band> {
    let (Some(first), Some(last)) = (ret.strips.first(), ret.strips.last()) else {
        return Err(EdgesError::ZeroLength("the return's light line"));
    };
    let (a, b) = (first[0], last[1]);
    let half = RoofDims::EDGE_LIGHT_T / 2.0;
    let u = unit(Vec3::new(b.x - a.x, b.y - a.y, 0.0), "the return's light line")?;
    let side = Vec3::new(-u.y, u.x, 0.0);
    let mut pts = Vec::new();
    for wd in &ret.fills {
        pts.extend(wedge_points(wd)?.into_iter().map(|q| q - a));
    }
    let mut s0: f64 = 0.0;
    let mut s1 = dist(plan0(a), plan0(b));
    let mut half_w = RoofDims::EDGE_LIGHT_W / 2.0;
    let mut under = a.z.min(b.z) - half;
    let mut top = a.z.max(b.z) + half;
    for q in &pts {
        let along = dot(*q, u);
        s0 = s0.min(along);
        s1 = s1.max(along);
        half_w = half_w.max(dot(*q, side).abs());
        under = under.min(a.z + q.z);
        top = top.max(a.z + q.z);
    }
    Ok(Band {
        a: Vec3::new(a.x + u.x * s0, a.y + u.y * s0, a.z - half),
        b: Vec3::new(a.x + u.x * s1, a.y + u.y * s1, b.z - half),
        under,
        half_w,
        depth: top - under,
    })
}
