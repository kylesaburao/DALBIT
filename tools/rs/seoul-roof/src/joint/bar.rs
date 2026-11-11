//! [`Bar`], a block as the joints gate reads it (`seoul_roof_ribs_corner.Box`), and [`Fill`], a bar or a wedge on
//! its box that fills the gate's probe points.

use geom::solid::Block;
use geom::{Frame, Mat3, Solid, Vec3};
use seoul_core::rows::geometry::corners;
use seoul_core::rows::{Part, Shape as RowShape};

use crate::joint::{JointError, Result, div, py_max, unit};

/// The corner a box's local X, Y and Z each run to from corner 0, in `seoul_rows.corners`' order (Z fastest).
const CORNER_X: usize = 4;
/// Local Y's corner.
const CORNER_Y: usize = 2;
/// The corner opposite corner 0.
const CORNER_FAR: usize = 7;
/// A box's corner count.
const BOX_CORNERS: usize = 8;

/// A block as the gate reads it: its centre, its axes (unit) and its size along each. The first axis is its run (a
/// bar's longest; a piece shorter than its section is measured on its run all the same).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Bar {
    /// The centre.
    pub c: Vec3,
    /// Its local X (the run), Y (up) and Z (`X x Y`).
    pub axes: [Vec3; 3],
    /// Its size along each axis.
    pub size: [f64; 3],
}

impl Bar {
    /// A part as the gate reads it (`box`): local X `ex` (`sx` along it), local Y `ey` (`sz`), Z = X x Y (`sy`), in
    /// `seoul_rows`' size order.
    #[must_use]
    pub fn part(c: Vec3, ex: Vec3, ey: Vec3, sx: f64, sy: f64, sz: f64) -> Self {
        Self {
            c,
            axes: [ex, ey, ex.cross(ey)],
            size: [sx, sz, sy],
        }
    }

    /// A box from its eight corners in `seoul_rows.corners`' order, its sizes along X, Z and Y (`from_corners`). An
    /// error for fewer than eight corners or a corner repeated along an axis.
    pub fn from_corners(pts: &[Vec3], sx: f64, sy: f64, sz: f64) -> Result<Self> {
        if pts.len() < BOX_CORNERS {
            return Err(JointError::NotABox(format!("{} corners", pts.len())));
        }
        let c = (pts[0] + pts[CORNER_FAR]) * 0.5;
        let ex = unit(pts[CORNER_X] - pts[0], "Bar::from_corners (X)")?;
        let ey = unit(pts[CORNER_Y] - pts[0], "Bar::from_corners (Y)")?;
        Ok(Self::part(c, ex, ey, sx, sy, sz))
    }

    /// A box row as the plan holds it, as the gate reads it (`read`): its corners by rows.md's transform, then
    /// [`Bar::from_corners`]. The part's numbers are already on the lattice (the plan's `DIGITS`). An error for a part
    /// that isn't a box.
    pub fn from_part(part: &Part) -> Result<Self> {
        if part.shape != RowShape::Box {
            return Err(JointError::NotABox(format!("a {:?} part", part.shape)));
        }
        let s = part.size_f64();
        Self::from_corners(&corners(part), s[0], s[1], s[2])
    }

    /// The run (its first axis) and half its length (`_bar`).
    #[must_use]
    pub fn run(&self) -> (Vec3, f64) {
        (self.axes[0], self.size[0] / 2.0)
    }

    /// Its half reach along `d` (`half_along`): its support along `d` from its centre.
    #[must_use]
    pub fn half_along(&self, d: Vec3) -> f64 {
        let mut sum = 0.0;
        for (a, s) in self.axes.iter().zip(self.size) {
            sum += d.dot(*a).abs() * s / 2.0;
        }
        sum
    }

    /// Kit.Joint's distance from `p` to the box (0 inside), and to the wedge on the box under its slope from top back
    /// to bottom front when `wedge` (`dist_to`).
    pub fn dist_to(&self, p: Vec3, wedge: bool) -> Result<f64> {
        let q = p - self.c;
        let loc = self.axes.map(|a| q.dot(a));
        let mut sum = 0.0;
        for (v, s) in loc.iter().zip(self.size) {
            let out = v.abs() - s / 2.0;
            let out = if out > 0.0 { out } else { 0.0 };
            sum += out * out;
        }
        let d = f64::sqrt(sum);
        if !wedge {
            return Ok(d);
        }
        let (y, z) = (self.size[1], self.size[2]);
        let slope = div(
            loc[1] * z - loc[2] * y,
            f64::sqrt(y * y + z * z),
            "Bar::dist_to (slope)",
        )?;
        Ok(py_max(d, slope))
    }

    /// Its frame for the geometry kernel: plan-local `u` its X, `v` minus its Z, `w` its Y (rows.md's axes).
    fn frame(&self) -> Frame {
        let [x, y, z] = self.axes;
        Frame {
            position: self.c,
            rotation: Mat3::from_columns(x, z * -1.0, y),
        }
    }

    /// Its size `(sx, sy, sz)` on the kernel's `(u, v, w)`.
    fn row_size(&self) -> Vec3 {
        Vec3::new(self.size[0], self.size[2], self.size[1])
    }

    /// The box as a kernel solid. An error when a size isn't positive or a value isn't finite.
    pub fn block(&self) -> Result<Solid> {
        Ok(Solid::Block(Block::new(self.frame(), self.row_size())?))
    }

    /// The bar as the plan writes it: its row (centre, sizes and angles) on the output lattice, read back as the gate
    /// reads it. An error when a size isn't positive or a value is off the lattice's range.
    pub fn on_lattice(&self) -> Result<Self> {
        let b = Block::new(self.frame(), self.row_size())?.snapped()?;
        let [u, _, w] = b.frame().axes();
        let s = b.size();
        Ok(Self::part(b.frame().position, u, w, s.x, s.y, s.z))
    }

    /// The wedge on the box (`seoul_rows`' wedge: its full face at local +Z, its slope down to the bottom edge at
    /// local -Z) as a kernel solid. An error when a size isn't positive or a value isn't finite.
    pub fn wedge(&self) -> Result<Solid> {
        Ok(Solid::Wedge(geom::solid::Wedge::new(self.frame(), self.row_size())?))
    }
}

/// A solid that fills the gate's probe points: a bar, or the wedge on its box (`Solid` in the corner module).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Fill {
    /// The box.
    pub bar: Bar,
    /// Whether it is the wedge on that box.
    pub wedge: bool,
}

impl Fill {
    /// A box.
    #[must_use]
    pub fn block(bar: Bar) -> Self {
        Self { bar, wedge: false }
    }

    /// A wedge.
    #[must_use]
    pub fn wedge(bar: Bar) -> Self {
        Self { bar, wedge: true }
    }

    /// Whether it holds `p` within `tol` (`_fills`).
    pub fn fills(&self, p: Vec3, tol: f64) -> Result<bool> {
        Ok(self.bar.dist_to(p, self.wedge)? <= tol)
    }
}
