//! A spine's pure layout (`seoul_roof_spines.layout` and its pieces): the plan [`Frame`] from the spring to the
//! stage's centre, the centre line's (t, z) vertices and the bays cut at every record point and at most `PANEL_PITCH`
//! apart (each bay's plumb-cut layers are [`crate::spines::pieces`]'). Every value follows the Python's
//! operations in its order, so the rows match it.

use geom::pymath::hypot;
use geom::{Vec2, Vec3};
use seoul_core::facts::SpineCurve;
use seoul_core::facts::tower_key::TowerKey;
use serde::{Deserialize, Serialize};

use crate::spines::consts::{END_PLATE_T, EPS, GUSSET_T, HUB_R, MIN_BAY, PANEL_PITCH, SpineRules};
use crate::spines::error::{Result, SpineError};

/// `v` over `math.hypot` of it (`geom.unit2`, `seoul_stadium_parts._unit`).
pub(crate) fn unit2(v: Vec2) -> Vec2 {
    let n = hypot(v.x, v.y);
    Vec2::new(v.x / n, v.y / n)
}

/// A spine's plan frame: its spring, the unit plan direction to the stage's centre and its left normal.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Frame {
    /// The spring (plan).
    pub o: Vec2,
    /// Along the spine.
    pub u: Vec2,
    /// Its left normal.
    pub p: Vec2,
}

impl Frame {
    /// The point at plan `t` along, `v` across, height `z`.
    #[must_use]
    pub fn at(&self, t: f64, v: f64, z: f64) -> Vec3 {
        Vec3::new(
            self.o.x + t * self.u.x + v * self.p.x,
            self.o.y + t * self.u.y + v * self.p.y,
            z,
        )
    }

    /// A plan point's distance along.
    #[must_use]
    pub fn along(&self, q: Vec2) -> f64 {
        (q.x - self.o.x) * self.u.x + (q.y - self.o.y) * self.u.y
    }

    /// A plan point's distance across (left positive).
    #[must_use]
    pub fn off(&self, q: Vec2) -> f64 {
        (q.x - self.o.x) * self.p.x + (q.y - self.o.y) * self.p.y
    }
}

/// The section's half-sizes: the outer faces (`wh`, `hh`), inside the cladding (`wt`, `ht`) and the chords' (`wc`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Section {
    /// The width.
    pub w: f64,
    /// The depth.
    pub h: f64,
    /// Half the width.
    pub wh: f64,
    /// Half the depth.
    pub hh: f64,
    /// Half the width inside the cladding.
    pub wt: f64,
    /// Half the depth inside the cladding.
    pub ht: f64,
    /// The chords' half-width.
    pub wc: f64,
}

/// `section_of(w, h, clad)`.
#[must_use]
pub fn section_of(w: f64, h: f64, clad: f64) -> Section {
    Section {
        w,
        h,
        wh: w / 2.0,
        hh: h / 2.0,
        wt: w / 2.0 - clad,
        ht: h / 2.0 - clad,
        wc: w / 2.0 - clad - GUSSET_T,
    }
}

/// A bay: its number from 1, its plan ends and whether each end is an inner panel point (a joint band).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Bay {
    /// The number.
    pub index: u32,
    /// Its start.
    pub ta: f64,
    /// Its end.
    pub tb: f64,
    /// Whether its start is an inner panel point.
    pub inner_a: bool,
    /// Whether its end is.
    pub inner_b: bool,
}

/// One spine's layout.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Spine {
    /// The tower.
    pub tower: TowerKey,
    /// The plan frame.
    pub frame: Frame,
    /// The section.
    pub section: Section,
    /// The spring.
    pub spring: Vec3,
    /// The centre line's (t, z) vertices: the spring, then the record's points.
    pub vertices: Vec<Vec2>,
    /// The record's first point.
    pub t_edge: f64,
    /// The first bay's start.
    pub t_first: f64,
    /// The spine's end on the hub's face.
    pub t_end: f64,
    /// The stage's centre.
    pub t_root: f64,
    /// The bays.
    pub bays: Vec<Bay>,
}

impl Spine {
    /// The centre line's z at plan `t` (`centre`).
    #[must_use]
    pub fn centre(&self, t: f64) -> f64 {
        let vs = &self.vertices;
        let Some(first) = vs.first() else {
            return self.spring.z;
        };
        if t <= first.x {
            return first.y;
        }
        for w in vs.windows(2) {
            let (a, b) = (w[0], w[1]);
            if t <= b.x {
                return a.y + (b.y - a.y) * (t - a.x) / (b.x - a.x);
            }
        }
        vs.last().map_or(first.y, |v| v.y)
    }
}

/// The panel points from `t_first` to `t_end` (`_stations`).
fn stations(vertices: &[Vec2], t_first: f64, t_end: f64, tower: TowerKey) -> Result<Vec<f64>> {
    let inner: Vec<f64> = vertices
        .iter()
        .map(|v| v.x)
        .filter(|&t| t_first + EPS < t && t < t_end - EPS)
        .collect();
    if let Some(&t) = inner.iter().find(|&&t| t - t_first < MIN_BAY || t_end - t < MIN_BAY) {
        return Err(SpineError::NearEnd {
            tower,
            t,
            first: t_first,
            end: t_end,
        });
    }
    let mut out = vec![t_first];
    for t in inner.into_iter().chain([t_end]) {
        let a = out.last().copied().unwrap_or(t_first);
        let n = ((t - a) / PANEL_PITCH - EPS).ceil().max(1.0);
        for j in 1..=(n as u32) {
            out.push(a + (t - a) * f64::from(j) / n);
        }
    }
    Ok(out)
}

/// One spine's layout from its curve (`layout(curve, root, clad)`).
pub fn layout(curve: &SpineCurve, root: Vec2, clad: f64, rules: &SpineRules) -> Result<Spine> {
    let tower = curve.tower;
    let spring = curve.spring;
    let first = curve.points.first().ok_or(SpineError::ShortCurve(tower))?;
    let u = unit2(Vec2::new(root.x - spring.x, root.y - spring.y));
    let frame = Frame {
        o: spring.plan(),
        u,
        p: Vec2::new(-u.y, u.x),
    };
    for (index, p) in curve.points.iter().enumerate() {
        let off = frame.off(p.plan());
        if off.abs() > rules.joint_tol {
            return Err(SpineError::OffLine { tower, index, off });
        }
    }
    let mut vertices = vec![Vec2::new(0.0, spring.z)];
    for p in &curve.points {
        let t = frame.along(p.plan());
        if vertices.last().is_some_and(|v| t > v.x + EPS) {
            vertices.push(Vec2::new(t, p.z));
        }
    }
    let t_edge = frame.along(first.plan());
    let t_root = frame.along(root);
    let t_first = if t_edge > END_PLATE_T + EPS {
        t_edge
    } else {
        END_PLATE_T
    };
    let t_end = t_root - HUB_R;
    let st = stations(&vertices, t_first, t_end, tower)?;
    let last = st.len().saturating_sub(2);
    let bays = st
        .windows(2)
        .enumerate()
        .map(|(k, w)| Bay {
            index: u32::try_from(k + 1).unwrap_or(u32::MAX),
            ta: w[0],
            tb: w[1],
            inner_a: k > 0,
            inner_b: k < last,
        })
        .collect();
    Ok(Spine {
        tower,
        frame,
        section: section_of(curve.section.w, curve.section.h, clad),
        spring,
        vertices,
        t_edge,
        t_first,
        t_end,
        t_root,
        bays,
    })
}
