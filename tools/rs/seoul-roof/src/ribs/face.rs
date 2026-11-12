//! What a rib end stops at (`seoul_roof_ribs_layout.py`'s `Plane`, `Face`, `_box_solid`, `_plumb`, `Placed` and
//! `_near`): a member's inner face (with its outer face) or a rib's side face, the planes behind it and the solids an
//! end lands on. The members themselves are [`crate::ribs::members`]'s.

use geom::pymath::{dist, hypot};
use geom::{Vec2, Vec3};
use seoul_core::consts::{PyDatum, PyValue};
use seoul_roofshell::{ShellData, ShellEval};
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::joint::mitre::Shape;
use crate::joint::{at, py_max, py_min};
use crate::lattice::lines::BoundKind;
use crate::ribs::rib::{LAYOUT_PY, unit};

/// A face that is a rib's side (`KIND_RIB`, `seoul_roof_ribs_layout.py:45`).
pub const KIND_RIB: &str = "rib";
/// The crown hub's clearance round the root (`KIND_HUB`, `seoul_roof_ribs_layout.py:46`).
pub const KIND_HUB: &str = "hub";

/// The datum rows of the kinds above, for the drift test.
pub const DATUMS: &[PyDatum] = &[
    PyDatum {
        name: "KIND_RIB",
        file: LAYOUT_PY,
        line: 45,
        item: None,
        value: PyValue::Str(KIND_RIB),
    },
    PyDatum {
        name: "KIND_HUB",
        file: LAYOUT_PY,
        line: 46,
        item: None,
        value: PyValue::Str(KIND_HUB),
    },
];

/// A plane: a point on it and its unit normal, out of the solid it bounds, toward the rib.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Plane {
    /// A point on it.
    pub q: Vec3,
    /// Its unit normal.
    pub m: Vec3,
}

/// A convex solid's face planes, each normal out of it.
pub type PlaneSolid = Vec<Plane>;

/// What a face is.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum FaceKind {
    /// A member's inner face along a boundary chord (a spine, a tower edge, a mouth or a return).
    Bound(BoundKind),
    /// A first family rib's side.
    Rib,
    /// The crown hub's clearance.
    Hub,
}

impl FaceKind {
    /// The kind as the Python names it.
    #[must_use]
    pub const fn py_name(self) -> &'static str {
        match self {
            Self::Bound(k) => k.py_name(),
            Self::Rib => KIND_RIB,
            Self::Hub => KIND_HUB,
        }
    }
}

/// What a rib end stops at (`Face`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Face {
    /// Its plane.
    pub near: Plane,
    /// A member's outer face.
    pub far: Option<Plane>,
    /// What it is.
    pub kind: FaceKind,
    /// The member's index, or for a rib's side its first family rib's place in its family's lines.
    pub key: usize,
    /// More planes the end stops at (a rib's other pieces' sides, a corner's neighbouring chords).
    pub more: Vec<Plane>,
    /// The solids behind it the end lands on.
    pub solids: Vec<PlaneSolid>,
    /// A first family rib's side planes, which stand in for its built solids (design rule B6): an end stops at them
    /// whatever else the face holds.
    pub sides: Vec<Plane>,
}

impl Face {
    /// Face `self`, also stopping at `b`'s planes and solids (`_merge`).
    #[must_use]
    pub fn merged(mut self, b: &Face) -> Self {
        self.more.push(b.near);
        self.more.extend(b.more.iter().copied());
        self.solids.extend(b.solids.iter().cloned());
        self.sides.extend(b.sides.iter().copied());
        self
    }

    /// The face's planes: its own, then the more.
    #[must_use]
    pub fn planes(&self) -> Vec<Plane> {
        let mut out = vec![self.near];
        out.extend(self.more.iter().copied());
        out
    }
}

/// A box's end and side planes (`_box_solid`): the prism a rib end lands on, its top and bottom left out.
#[must_use]
pub fn box_solid(p: &Shape) -> PlaneSolid {
    let ez = p.ex.cross(p.ey);
    let mut out = Vec::with_capacity(4);
    for (a, half) in [(p.ex, p.size[0] / 2.0), (ez, p.size[1] / 2.0)] {
        for k in [1.0, -1.0] {
            out.push(Plane {
                q: at(p.c, &[(a, k * half)]),
                m: a * k,
            });
        }
    }
    out
}

/// A plumb box from plan `a` to `b`, `w` wide, its top the higher of S at its ends, `h` deep under the lower
/// (`_plumb`).
pub fn plumb(sh: &ShellData, a: Vec2, b: Vec2, w: f64, h: f64) -> Result<Shape, RoofError> {
    let (za, zb) = (sh.height(a)?, sh.height(b)?);
    let (top, bottom) = (py_max(za, zb), py_min(za, zb) - h);
    let d = unit(Vec3::new(b.x - a.x, b.y - a.y, 0.0), "a plumb member")?;
    Ok(Shape {
        c: Vec3::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, (top + bottom) / 2.0),
        ex: d,
        ey: Vec3::Z,
        size: [dist(a, b), w, top - bottom],
    })
}

/// A placed part: its plan centre, its plan reach from it and its solid (`Placed`).
#[derive(Clone, Debug, PartialEq)]
pub struct Placed {
    /// The plan centre.
    pub c: Vec2,
    /// Its plan reach.
    pub reach: f64,
    /// Its solid.
    pub solid: PlaneSolid,
}

impl Placed {
    /// A box part placed (`_placed`).
    #[must_use]
    pub fn of(p: &Shape) -> Self {
        Self {
            c: p.c.plan(),
            reach: hypot(p.size[0], p.size[1]) / 2.0,
            solid: box_solid(p),
        }
    }
}

/// The solids of the placed parts reaching within `radius` of the plan point `x` (`_near`).
#[must_use]
pub fn near(placed: &[Placed], x: Vec2, radius: f64) -> Vec<&PlaneSolid> {
    placed
        .iter()
        .filter(|p| dist(p.c, x) <= p.reach + radius)
        .map(|p| &p.solid)
        .collect()
}
