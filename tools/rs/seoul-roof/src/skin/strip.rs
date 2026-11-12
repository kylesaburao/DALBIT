//! A strip to lay (`seoul_roof_skin._Strip`) between two edge lines, the course pencils it comes from ([`Pencil`]),
//! and the plan helpers `_spans` and `_hits`.

use std::f64::consts::PI;

use geom::Vec2;
use geom::pymath::py_remainder;
use poly::locate::point_in_polygon;
use seoul_core::facts::shell::ShellData;
use seoul_roofshell::plane::{ray_hit, unit2};
use seoul_roofshell::turn::TURN;

use crate::error::RoofError;
use crate::lattice::lines::focus;
use crate::skin::consts::{CLIP_INSET, EPS, SPLIT_DEPTH};
use crate::skin::part::{PartKind, Tag};

/// A line: its origin and unit direction.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Line {
    /// The origin.
    pub o: Vec2,
    /// The unit direction.
    pub e: Vec2,
}

impl Line {
    /// The point s along.
    #[must_use]
    pub fn at(&self, s: f64) -> Vec2 {
        self.o + self.e * s
    }
}

/// A tower's pencil (`_Pencil`): rays from its focus, ray 0 along the spine's line inward, turning `sign` into the
/// lobe `step` apart, rays `first..=last` seeing the lobe.
#[derive(Clone, Copy, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct Pencil {
    /// The focus.
    pub focus: Vec2,
    /// Ray 0's bearing.
    pub a0: f64,
    /// The way the rays turn into the lobe.
    pub sign: f64,
    /// The step between rays.
    pub step: f64,
    /// The first ray that sees the lobe.
    pub first: i64,
    /// The last.
    pub last: i64,
}

impl Pencil {
    /// Ray i's bearing (i may be fractional).
    #[must_use]
    pub fn bearing(&self, i: f64) -> f64 {
        self.a0 + self.sign * i * self.step
    }
}

/// A unit plan direction at bearing a.
#[must_use]
pub fn dir(a: f64) -> Vec2 {
    Vec2::new(a.cos(), a.sin())
}

/// `_pencil(shell, poly, tower, sign, step)`: tower's pencil at step over every bearing that sees the polygon.
pub fn pencil(shell: &ShellData, poly: &[Vec2], tower: usize, sign: f64, step: f64) -> Result<Pencil, RoofError> {
    let f = focus(shell, tower)?;
    let a0 = shell
        .seats
        .get(tower)
        .map(|s| s.truss.angle + PI)
        .ok_or(RoofError::Fact("a pencil's tower has no seat"))?;
    let offs: Vec<f64> = poly
        .iter()
        .map(|p| sign * py_remainder((p.y - f.y).atan2(p.x - f.x) - a0, TURN))
        .collect();
    let lo = offs.iter().copied().fold(f64::INFINITY, f64::min);
    let hi = offs.iter().copied().fold(f64::NEG_INFINITY, f64::max);
    // Ray indices are bounded by a turn over the step, far inside i64.
    #[allow(clippy::cast_possible_truncation)]
    let (first, last) = ((lo / step).floor() as i64, (hi / step).ceil() as i64);
    Ok(Pencil {
        focus: f,
        a0,
        sign,
        step,
        first,
        last,
    })
}

/// `_hits(o, d, pen)`: (t, j) where each ray j of the pencil crosses the line o + t d, in t order.
#[must_use]
pub fn hits(line: Line, pen: &Pencil) -> Vec<(f64, i64)> {
    let w = pen.focus - line.o;
    let d = line.e;
    let mut out = Vec::new();
    for j in pen.first..=pen.last {
        #[allow(clippy::cast_precision_loss)]
        let e = dir(pen.bearing(j as f64));
        let den = d.x * e.y - d.y * e.x;
        if den.abs() < EPS {
            continue;
        }
        let (t, s) = ((w.x * e.y - w.y * e.x) / den, (w.x * d.y - w.y * d.x) / den);
        if s > 0.0 {
            out.push((t, j));
        }
    }
    out.sort_by(|a, b| a.0.total_cmp(&b.0).then(a.1.cmp(&b.1)));
    out
}

/// `_spans(poly, o, d)`: the stretches (s0, s1), s >= 0, of the ray o + s d inside the polygon.
#[must_use]
pub fn spans(poly: &[Vec2], ray: Line) -> Vec<(f64, f64)> {
    let n = poly.len();
    let mut ss = vec![0.0];
    for k in 0..n {
        if let Some((s, _)) = ray_hit(ray.o, ray.e, poly[k], poly[(k + 1) % n])
            && s > 0.0
        {
            ss.push(s);
        }
    }
    ss.sort_by(f64::total_cmp);
    ss.dedup();
    let mut out: Vec<(f64, f64)> = Vec::new();
    for w in ss.windows(2) {
        let (s0, s1) = (w[0], w[1]);
        if s1 - s0 > EPS && point_in_polygon(poly, ray.at((s0 + s1) / 2.0)) {
            match out.last_mut() {
                Some(last) if (last.1 - s0).abs() < EPS => last.1 = s1,
                _ => out.push((s0, s1)),
            }
        }
    }
    out
}

/// How a course strip halves (`_course_strip`'s `halves`): its pencil, rays, laps and depth.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Split {
    /// The pencil.
    pub pen: Pencil,
    /// The low ray (fractional on a half).
    pub lo: f64,
    /// The high ray.
    pub hi: f64,
    /// The laps past each ray.
    pub laps: (f64, f64),
    /// How often it has halved.
    pub depth: u32,
    /// The halves' lift step (`COPLANAR_SET`).
    pub coplanar_set: f64,
    /// The halves' meeting gap (`JOINT_GAP`).
    pub joint_gap: f64,
}

/// A strip to lay between its two edge lines: its plates' underside lift over the boards' line, the least t it starts
/// at, its tag and kind, whether it is whole (its shingles make cells), and how it halves.
#[derive(Clone, Debug, PartialEq)]
pub struct Strip {
    /// The edge lines (the clip's; the plates span them).
    pub edges: [Line; 2],
    /// The underside lift over the boards' line.
    pub lift: f64,
    /// The least t it starts at.
    pub t_min: f64,
    /// Its tag.
    pub tag: Tag,
    /// Its parts' kind.
    pub kind: PartKind,
    /// Whether it is whole (not a split half).
    pub whole: bool,
    /// How it halves, when it can.
    pub split: Option<Split>,
}

impl Strip {
    /// The centre line's origin.
    #[must_use]
    pub fn o(&self) -> Vec2 {
        (self.edges[0].o + self.edges[1].o) * 0.5
    }

    /// The centre line's direction.
    pub fn d(&self) -> Result<Vec2, RoofError> {
        Ok(unit2(self.edges[0].e + self.edges[1].e, "skin strip")?)
    }

    /// The centre line.
    pub fn centre(&self) -> Result<Line, RoofError> {
        Ok(Line {
            o: self.o(),
            e: self.d()?,
        })
    }

    /// The centre's point at t.
    pub fn point(&self, t: f64) -> Result<Vec2, RoofError> {
        Ok(self.centre()?.at(t))
    }

    /// A plan point's t on the centre line.
    pub fn t_of(&self, p: Vec2) -> Result<f64, RoofError> {
        Ok((p - self.o()).dot(self.d()?))
    }

    /// Half the plan distance between the edges at t, plus the clip's inset on both.
    pub fn half(&self, t: f64) -> Result<f64, RoofError> {
        let p = self.point(t)?;
        let sum: f64 = self.edges.iter().map(|l| l.e.cross(p - l.o).abs()).sum();
        Ok(sum / 2.0 + CLIP_INSET)
    }

    /// Its two halves (`halves()`), when it can halve.
    #[must_use]
    pub fn halves(&self) -> Option<(Self, Self)> {
        let s = self.split?;
        let mid = (s.lo + s.hi) / 2.0;
        let course = self.tag.course.unwrap_or(0);
        let step = s.coplanar_set
            * if course.rem_euclid(2) == 0 { 1.0 } else { -1.0 }
            * if s.depth % 2 == 0 { 1.0 } else { -1.0 };
        let half = |lo, hi, laps, lift| CourseStrip {
            lo,
            hi,
            laps,
            lift,
            depth: s.depth + 1,
        };
        Some((
            course_strip(
                &s,
                half(s.lo, mid, (s.laps.0, -s.joint_gap / 2.0), self.lift),
                &self.tag,
            ),
            course_strip(
                &s,
                half(mid, s.hi, (-s.joint_gap / 2.0, s.laps.1), self.lift + step),
                &self.tag,
            ),
        ))
    }
}

/// A course strip's rays, laps, lift and depth.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct CourseStrip {
    /// The low ray.
    pub lo: f64,
    /// The high ray.
    pub hi: f64,
    /// The laps past each.
    pub laps: (f64, f64),
    /// The underside lift.
    pub lift: f64,
    /// How often halved.
    pub depth: u32,
}

/// `_course_strip(pen, lo, hi, laps, lift, tag, depth)`: the strip between rays lo and hi of the pencil, laps[0]
/// wider past ray lo and laps[1] past ray hi; halved at most SPLIT_DEPTH times, each second half COPLANAR_SET off its
/// first. `base` carries the pencil and Kit values (its rays, laps and depth are replaced by `c`'s).
#[must_use]
pub fn course_strip(base: &Split, c: CourseStrip, tag: &Tag) -> Strip {
    let pen = base.pen;
    let edge = |b: f64, side: f64, lap: f64| {
        let e = dir(pen.bearing(b));
        let off = side * pen.sign * (lap - CLIP_INSET);
        Line {
            o: Vec2::new(pen.focus.x - e.y * off, pen.focus.y + e.x * off),
            e,
        }
    };
    let split = Split {
        lo: c.lo,
        hi: c.hi,
        laps: c.laps,
        depth: c.depth,
        ..*base
    };
    Strip {
        edges: [edge(c.lo, -1.0, c.laps.0), edge(c.hi, 1.0, c.laps.1)],
        lift: c.lift,
        t_min: 0.0,
        tag: tag.clone(),
        kind: PartKind::Shingle,
        whole: c.depth == 0,
        split: (c.depth < SPLIT_DEPTH).then_some(split),
    }
}
