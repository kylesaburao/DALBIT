//! A plate's frame on S (`seoul_roof_skin._Plate`) and the ways the skin fits one: over a footprint ([`plate`]), on a
//! chain's chord between joint points ([`chord`]), turned about its centre line ([`framed`]); S's sagitta along a
//! footprint ([`sagitta`]) and a chain's joint point ([`joint_point`]).

use geom::{Vec2, Vec3};
use seoul_core::facts::shell::ShellData;
use seoul_roofshell::ShellEval;
use seoul_roofshell::plane::unit2;

use crate::error::RoofError;

/// A plate's frame: its mid-plane centre, unit axes x (along), y (up) and z (across), the plan direction it runs along
/// and the plan unit across it, its half length and S's sagitta along it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Plate {
    /// The mid-plane centre.
    pub o: Vec3,
    /// Along.
    pub x: Vec3,
    /// Up (the plate's normal).
    pub y: Vec3,
    /// Across, `x x y`.
    pub z: Vec3,
    /// The plan direction it runs along.
    pub d: Vec2,
    /// The plan unit across it.
    pub v: Vec2,
    /// Its half length.
    pub half: f64,
    /// S's sagitta along it.
    pub sag: f64,
}

/// A point in a plate's own coordinates: `x` along, `z` across.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Xz {
    /// Along.
    pub x: f64,
    /// Across.
    pub z: f64,
}

impl Xz {
    /// The point (x, z).
    #[must_use]
    pub const fn new(x: f64, z: f64) -> Self {
        Self { x, z }
    }
}

impl Plate {
    /// The mid-plane point at (px, pz).
    #[must_use]
    pub fn at(&self, p: Xz) -> Vec3 {
        self.o + self.x * p.x + self.z * p.z
    }

    /// Its plan point.
    #[must_use]
    pub fn plan(&self, p: Xz) -> Vec2 {
        self.at(p).plan()
    }

    /// The plate's (x, z) whose plan point is q.
    #[must_use]
    pub fn coords(&self, q: Vec2) -> Xz {
        let r = q - self.o.plan();
        let det = self.x.x * self.z.y - self.x.y * self.z.x;
        Xz::new(
            (r.x * self.z.y - r.y * self.z.x) / det,
            (self.x.x * r.y - self.x.y * r.x) / det,
        )
    }

    /// The plate's x of the plan point q on its line at across coordinate pz.
    #[must_use]
    pub fn plane_x(&self, q: Vec2, pz: f64) -> f64 {
        let r = q - self.o.plan() - self.z.plan() * pz;
        r.dot(self.d) / self.x.plan().dot(self.d)
    }

    /// The across half-width whose plan extent square to d is hp.
    #[must_use]
    pub fn half_across(&self, hp: f64) -> f64 {
        hp / self.z.plan().dot(self.v).abs()
    }

    /// +1 when the plan point q lies on the plate's +z side, else -1.
    #[must_use]
    pub fn side(&self, q: Vec2) -> f64 {
        if self.coords(q).z > 0.0 { 1.0 } else { -1.0 }
    }
}

/// Mean of points.
fn mean(pts: &[Vec3]) -> Vec3 {
    let n = pts.len() as f64;
    pts.iter().fold(Vec3::new(0.0, 0.0, 0.0), |s, p| s + *p) * (1.0 / n)
}

/// The normal `n` turned to point up.
fn upward(n: Vec3) -> Vec3 {
    if n.z < 0.0 { -n } else { n }
}

/// `_plate(shell, a, b, c, hp)`: the plate over plan a to b, hp each side across, its mid-plane c over S along its
/// normal: the plane through S's mean over the footprint (its ends, centre and two edge midpoints), turned by the
/// secants along and across it, raised c along that plane's normal; its x-axis stands over a to b, and sag is S's
/// sagitta along it.
pub fn plate(shell: &ShellData, a: Vec2, b: Vec2, c: f64, hp: f64) -> Result<Plate, RoofError> {
    let m = (a + b) * 0.5;
    let d = unit2(b - a, "skin plate")?;
    let v = Vec2::new(-d.y, d.x);
    let (e1, e2) = (m - v * hp, m + v * hp);
    let pts = [a, b, m, e1, e2]
        .iter()
        .map(|q| shell.point(*q))
        .collect::<Result<Vec<_>, _>>()?;
    let n = upward((pts[1] - pts[0]).cross(pts[4] - pts[3]).normalise()?);
    let q = mean(&pts);
    let mid = (pts[0] + pts[1]) * 0.5;
    let sag = (pts[2] - mid).dot(n).abs();
    let over = |r: Vec2| -> Vec3 {
        let z = q.z - (n.x * (r.x - q.x) + n.y * (r.y - q.y)) / n.z;
        r.at_z(z + c / n.z)
    };
    let (pa, pb) = (over(a), over(b));
    let x = (pb - pa).normalise()?;
    Ok(Plate {
        o: (pa + pb) * 0.5,
        x,
        y: n,
        z: x.cross(n),
        d,
        v,
        half: pa.distance(pb) / 2.0,
        sag,
    })
}

/// `_sagitta(shell, a, b, hp)`: how far S's mean over the footprint from plan a to b, hp each side across, stands over
/// the chord between S at a and at b at its middle (vertical, signed).
pub fn sagitta(shell: &ShellData, a: Vec2, b: Vec2, hp: f64) -> Result<f64, RoofError> {
    let m = (a + b) * 0.5;
    let d = unit2(b - a, "skin sagitta")?;
    let pts = [
        a,
        b,
        m,
        Vec2::new(m.x + d.y * hp, m.y - d.x * hp),
        Vec2::new(m.x - d.y * hp, m.y + d.x * hp),
    ];
    let mut sum = 0.0;
    for q in pts {
        sum += shell.height(q)?;
    }
    Ok(sum / pts.len() as f64 - (shell.height(a)? + shell.height(b)?) / 2.0)
}

/// `_joint_point(shell, p, c, raise_)`: the point over plan p where a chain's plates meet: c over S along S's normal
/// there, raised `raise` more.
pub fn joint_point(shell: &ShellData, p: Vec2, c: f64, raise: f64) -> Result<Vec3, RoofError> {
    Ok(p.at_z(shell.height(p)? + c / shell.normal(p)?.z + raise))
}

/// `_chord(shell, ja, jb, hp)`: the plate whose centre line is the chord from ja to jb, hp each side across in plan,
/// turned about that line to S's secant across it at its middle.
pub fn chord(shell: &ShellData, ja: Vec3, jb: Vec3, hp: f64) -> Result<Plate, RoofError> {
    let (a, b) = (ja.plan(), jb.plan());
    let m = (a + b) * 0.5;
    let d = unit2(b - a, "skin chord")?;
    let v = Vec2::new(-d.y, d.x);
    let (e1, e2) = (shell.point(m - v * hp)?, shell.point(m + v * hp)?);
    let x = (jb - ja).normalise()?;
    let n = upward(x.cross(e2 - e1).normalise()?);
    Ok(Plate {
        o: (ja + jb) * 0.5,
        x,
        y: n,
        z: x.cross(n),
        d,
        v,
        half: ja.distance(jb) / 2.0,
        sag: sagitta(shell, a, b, 0.0)?.abs(),
    })
}

/// `_framed(pl, ja, jb, z)`: pl's plate on the centre line ja to jb, turned about it so its across axis is z.
pub fn framed(pl: &Plate, ja: Vec3, jb: Vec3, z: Vec3) -> Result<Plate, RoofError> {
    let x = (jb - ja).normalise()?;
    Ok(Plate {
        o: (ja + jb) * 0.5,
        x,
        y: z.cross(x),
        z,
        half: ja.distance(jb) / 2.0,
        ..*pl
    })
}
