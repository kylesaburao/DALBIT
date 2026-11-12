//! A crest seam's joint strip (design decision 4; the director's Q13 B, brief 62): where a course splits at a seam, a
//! thin bar along the seam's line over the course's width, in that tower's own accent metal
//! (`Kit.SeoulTowers.Finish.TowerAccentMetal<T>`), its tower's switch `Kit.SeoulTowerKit.CREST_SEAM.<T>` on. Its section
//! is the house's seam (`Kit.Detail.SEAM_W` wide and tall, the width the head joints' `JOINT_TOL` derives from); it lies
//! COPLANAR_SET over the higher of the course's plate tops at its ends and across it. With the switch off the plates
//! still split at the seam and meet with no strip.

use geom::{Frame, Solid, Vec2, Vec3};
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::tower_key::TowerKey;

use crate::error::RoofError;
use crate::skin::consts::EPS;
use crate::skin::laying::{LayOut, SeamSplit};
use crate::skin::part::{PartKind, Shape, SkinPart};
use crate::skin::seam::Seam;
use crate::skin::strip::{Line, Strip, spans};

/// What a strip reads: the strip width and the per-tower switch.
#[derive(Clone, Copy, Debug)]
pub struct CrestRules<'a> {
    /// `Kit.Detail.SEAM_W`: the strip's width and height.
    pub seam_w: f64,
    /// `COPLANAR_SET`: how far it stands over the plates.
    pub coplanar_set: f64,
    /// The towers whose switch is on.
    pub on: &'a [TowerKey],
}

/// The top of a solid along the vertical line over `q`, None when the line misses it.
fn top_at(solid: &Solid, q: Vec2) -> Result<Option<f64>, RoofError> {
    let poly = solid.polyhedron()?;
    let (mut lo, mut hi) = (f64::NEG_INFINITY, f64::INFINITY);
    for f in poly.faces() {
        let rest = f.offset - f.normal.x * q.x - f.normal.y * q.y;
        if f.normal.z > EPS {
            hi = hi.min(rest / f.normal.z);
        } else if f.normal.z < -EPS {
            lo = lo.max(rest / f.normal.z);
        } else if rest < -EPS {
            return Ok(None);
        }
    }
    Ok((lo <= hi).then_some(hi))
}

/// The highest top of any of the parts over `q`.
fn highest(solids: &[Solid], q: Vec2) -> Result<Option<f64>, RoofError> {
    let mut best: Option<f64> = None;
    for s in solids {
        if let Some(z) = top_at(s, q)? {
            best = Some(best.map_or(z, |b: f64| b.max(z)));
        }
    }
    Ok(best)
}

/// Where the seam's line crosses an edge line, as a fraction along the seam from its outer end.
fn along(seam: &Seam, l: &Line) -> Option<f64> {
    let d = seam.inner - seam.outer;
    let den = d.cross(l.e);
    (den.abs() > EPS).then(|| (l.o - seam.outer).cross(l.e) / den)
}

/// The strip's bar at one split: the seam's line across the strip's width, inside the seam's run and the domain; None
/// when that is shorter than the bar is wide or no part lies under an end.
fn bar(
    split: &SeamSplit,
    seam: &Seam,
    tower: TowerKey,
    out: &LayOut,
    on: (&Strip, &[Vec2]),
    rules: &CrestRules,
) -> Result<Option<SkinPart>, RoofError> {
    let (strip, poly) = on;
    let (Some(s0), Some(s1)) = (along(seam, &strip.edges[0]), along(seam, &strip.edges[1])) else {
        return Ok(None);
    };
    let (s0, s1) = (s0.clamp(0.0, 1.0), s1.clamp(0.0, 1.0));
    let d = seam.inner - seam.outer;
    let (a, b) = (seam.outer + d * s0, seam.outer + d * s1);
    let Ok(u) = (b - a).normalise() else {
        return Ok(None);
    };
    let inside = spans(poly, Line { o: a, e: u });
    let (Some(lo), Some(hi)) = (
        inside.iter().map(|x| x.0).reduce(f64::min),
        inside.iter().map(|x| x.1).reduce(f64::max),
    ) else {
        return Ok(None);
    };
    let len = (b - a).length();
    let (a, b) = (a + u * lo.min(len), a + u * hi.min(len));
    if (b - a).length() < rules.seam_w {
        return Ok(None);
    }
    let solids = out.parts[split.before.start..split.after.end]
        .iter()
        .map(SkinPart::solid)
        .collect::<Result<Vec<_>, _>>()?;
    let across = u.perp() * (rules.seam_w / 2.0);
    let mut z = [0.0; 2];
    for (k, q) in [a, b].into_iter().enumerate() {
        let mut most: Option<f64> = None;
        for p in [q - across, q, q + across] {
            if let Some(h) = highest(&solids, p)? {
                most = Some(most.map_or(h, |m: f64| m.max(h)));
            }
        }
        let Some(h) = most else { return Ok(None) };
        z[k] = h + rules.coplanar_set;
    }
    let (pa, pb) = (a.at_z(z[0]), b.at_z(z[1]));
    let x = pb - pa;
    let frame = Frame::from_axes(pa, x, Vec3::new(0.0, 0.0, 1.0))?;
    let up = frame.axes()[2];
    Ok(Some(SkinPart {
        kind: PartKind::CrestSeam(tower),
        shape: Shape::Box,
        centre: (pa + pb) * 0.5 + up * (rules.seam_w / 2.0),
        size: Vec3::new(x.length(), rules.seam_w, rules.seam_w),
        x_axis: x,
        y_axis: up,
        tag: strip.tag.clone(),
    }))
}

/// The joint strips over a strip's seam splits as laid over `poly` (module doc); a split whose bar has no part under an
/// end is counted in `missed`.
pub fn crest_bars(
    shell: &ShellData,
    seams: &[Seam],
    strip: &Strip,
    poly: &[Vec2],
    out: &LayOut,
    rules: &CrestRules,
    missed: &mut u32,
) -> Result<Vec<SkinPart>, RoofError> {
    let mut bars = Vec::new();
    for split in &out.splits {
        let seam = seams
            .get(split.seam)
            .ok_or(RoofError::Fact("a seam split names no seam"))?;
        let tower = shell
            .seats
            .get(seam.tower)
            .ok_or(RoofError::Fact("a crest seam's tower has no seat"))?
            .key;
        if !rules.on.contains(&tower) {
            continue;
        }
        match bar(split, seam, tower, out, (strip, poly), rules)? {
            Some(b) => bars.push(b),
            None => *missed += 1,
        }
    }
    Ok(bars)
}
