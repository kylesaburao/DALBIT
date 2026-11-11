//! A kit tower's fins as the roof reads them (`seoul_roof_fin_holes.KitFins`, `_exposed` and `_hull`): each proud
//! solid of kind `Fin` holding z (NEEDLE's fins, GUST's and SKY GATE's pilasters), its footprint (its outline pushed
//! `SET` out), its exposed faces (the footprint edges holding one of the section's fin edges) and its shadow over a set
//! of heights.
//!
//! A fin's place is the same at every height: the fins are numbered in `spec.proud`'s order, each fin solid taking as
//! many places as it has outlines at its own `z0`.

use geom::Vec2;
use seoul_core::facts::stone::{Proud, ProudKind, TowerStoneSpec};

use crate::error::Result;
use crate::face::face_section;
use crate::law::{outline_count, outlines};
use crate::plan::HALVES;
use crate::stone::{ROOF_GEOM_EPS, pushed};
use crate::union::EdgeKind;

/// `seoul_roof_fin_holes.py:68` `ON_FIN`: a section edge whose middle lies this close to a fin's outline is that fin's face.
pub const ON_FIN: f64 = 1e-6;

/// A footprint face: the footprint's edge `(a, b)`.
pub type Face = (Vec2, Vec2);

/// `seoul_roof_geom._point_segment(p, a, b)`.
fn point_segment(p: Vec2, a: Vec2, b: Vec2) -> f64 {
    let e = b - a;
    let ll = e.x * e.x + e.y * e.y;
    let u = if ll < ROOF_GEOM_EPS {
        0.0
    } else {
        let t = ((p.x - a.x) * e.x + (p.y - a.y) * e.y) / ll;
        let m = if t < 1.0 { t } else { 1.0 };
        if m > 0.0 { m } else { 0.0 }
    };
    (p.x - (a.x + u * e.x)).hypot(p.y - (a.y + u * e.y))
}

/// `_exposed(outline, edges)`: the outline's edges (k: from its corner k) that hold one of the section's fin edges.
fn exposed_edges(outline: &[Vec2], mids: &[Vec2]) -> Vec<usize> {
    let n = outline.len();
    (0..n)
        .filter(|&k| {
            mids.iter()
                .any(|&m| point_segment(m, outline[k], outline[(k + 1) % n]) <= ON_FIN)
        })
        .collect()
}

/// `_hull(points)`: the convex hull of plan points, counter-clockwise, by the monotone chain from the least point
/// (x, then y); fewer than three distinct points come back sorted.
#[must_use]
pub fn hull(points: &[Vec2]) -> Vec<Vec2> {
    let mut pts = points.to_vec();
    pts.sort_by(|a, b| a.x.total_cmp(&b.x).then(a.y.total_cmp(&b.y)));
    pts.dedup_by(|a, b| a.x == b.x && a.y == b.y);
    if pts.len() < 3 {
        return pts;
    }
    let half = |seq: &mut dyn Iterator<Item = Vec2>| {
        let mut out: Vec<Vec2> = Vec::new();
        for p in seq {
            while out.len() >= 2 && (out[out.len() - 1] - out[out.len() - 2]).cross(p - out[out.len() - 2]) <= 0.0 {
                out.pop();
            }
            out.push(p);
        }
        out.pop();
        out
    };
    let mut out = half(&mut pts.iter().copied());
    out.extend(half(&mut pts.iter().rev().copied()));
    out
}

/// A kit tower's fins (`KitFins(spec)`).
#[derive(Debug)]
pub struct KitFins<'a> {
    spec: &'a TowerStoneSpec,
    /// Each fin solid with its first place.
    fins: Vec<(&'a Proud, usize)>,
}

impl<'a> KitFins<'a> {
    /// The fins of `spec`.
    #[must_use]
    pub fn new(spec: &'a TowerStoneSpec) -> Self {
        let mut fins = Vec::new();
        let mut next = 0;
        for p in spec.proud.iter().filter(|p| p.kind == ProudKind::Fin) {
            fins.push((p, next));
            next += outline_count(p);
        }
        Self { spec, fins }
    }

    /// `_held(z)`: each fin holding `z`, its place and outline, in `spec.proud`'s order.
    fn held(&self, z: f64) -> Result<Vec<(usize, Vec<Vec2>)>> {
        let mut out = Vec::new();
        for &(p, first) in &self.fins {
            if p.holds(z) {
                out.extend(outlines(p, z)?.into_iter().enumerate().map(|(j, o)| (first + j, o)));
            }
        }
        Ok(out)
    }

    /// `.places(z)`: each fin holding `z`, its place.
    pub fn places(&self, z: f64) -> Result<Vec<usize>> {
        Ok(self.held(z)?.into_iter().map(|(k, _)| k).collect())
    }

    /// `.footprint(fin, z)`: the fin at that place, its footprint at `z`; `None` where it doesn't hold `z`.
    pub fn footprint(&self, fin: usize, z: f64) -> Result<Option<Vec<Vec2>>> {
        match self.held(z)?.into_iter().find(|(k, _)| *k == fin) {
            Some((_, o)) => Ok(Some(pushed(&o, self.spec.kit.set)?)),
            None => Ok(None),
        }
    }

    /// `.stone(z)`: each fin holding `z`, its stone's outline.
    pub fn stone(&self, z: f64) -> Result<Vec<Vec<Vec2>>> {
        Ok(self.held(z)?.into_iter().map(|(_, o)| o).collect())
    }

    /// `.footprints(z)`: each fin holding `z`, its outline pushed `SET` out.
    pub fn footprints(&self, z: f64) -> Result<Vec<Vec<Vec2>>> {
        self.held(z)?
            .iter()
            .map(|(_, o)| pushed(o, self.spec.kit.set))
            .collect()
    }

    /// `.exposed(z)`: each fin's exposed faces as its edge numbers: the edges holding one of the section's fin edges.
    pub fn exposed(&self, z: f64) -> Result<Vec<Vec<usize>>> {
        let stones = self.stone(z)?;
        if stones.is_empty() {
            return Ok(Vec::new());
        }
        let section = face_section(self.spec, z)?;
        let mids: Vec<Vec2> = section
            .edges
            .iter()
            .filter(|e| e.kind == EdgeKind::Fin)
            .map(|e| Vec2::new((e.a.x + e.b.x) / HALVES, (e.a.y + e.b.y) / HALVES))
            .collect();
        Ok(stones.iter().map(|o| exposed_edges(o, &mids)).collect())
    }

    /// `.faces(z)`: each fin's exposed footprint edges.
    pub fn faces(&self, z: f64) -> Result<Vec<Vec<Face>>> {
        let feet = self.footprints(z)?;
        let exposed = self.exposed(z)?;
        Ok(feet
            .iter()
            .zip(&exposed)
            .map(|(foot, ks)| ks.iter().map(|&k| (foot[k], foot[(k + 1) % foot.len()])).collect())
            .collect())
    }

    /// `.shadows(heights)`: each fin outline's footprints over the heights it holds as one convex outline, in the
    /// order the heights first meet them.
    pub fn shadows(&self, heights: &[f64]) -> Result<Vec<Vec<Vec2>>> {
        let mut held: Vec<((usize, usize), Vec<Vec2>)> = Vec::new();
        for &z in heights {
            for (i, p) in self.spec.proud.iter().enumerate() {
                if p.kind != ProudKind::Fin || !p.holds(z) {
                    continue;
                }
                for (j, o) in outlines(p, z)?.iter().enumerate() {
                    let foot = pushed(o, self.spec.kit.set)?;
                    match held.iter_mut().find(|(key, _)| *key == (i, j)) {
                        Some((_, pts)) => pts.extend(foot),
                        None => held.push(((i, j), foot)),
                    }
                }
            }
        }
        Ok(held.iter().map(|(_, pts)| hull(pts)).collect())
    }
}
