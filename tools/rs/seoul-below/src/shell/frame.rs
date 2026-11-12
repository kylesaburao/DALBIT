//! `seoul_below_kit.Frame` (a record's local frame: origin (cx, cy), u along its yaw, v to u's left, z its floor, every
//! height relative to it) and the writer it places parts through: [`Sink`], an [`ElementWriter`] with the kit's id
//! minting (`_Ids`), which numbers each role from a seed so the rebuilt rows carry the committed house ids.

use std::collections::BTreeMap;

use geom::Vec3;
use geom::pymath::{degrees, hypot, radians};
use seoul_core::rows::house::house_id;
use seoul_core::rows::{ElementWriter, PartSpec, Ref, Shape};

use crate::error::{Result, rule};
use crate::names::kit::GROUP;

/// A part's look: its finish, flags, Meta row and model.
#[derive(Clone, Debug)]
pub struct Look<'a> {
    /// The finish key.
    pub finish: &'a str,
    /// The flags.
    pub flags: &'a str,
    /// The element's Meta row.
    pub meta: u32,
    /// The model.
    pub model: &'a Ref,
}

/// `Frame(cx, cy, z, yaw)`.
#[derive(Clone, Copy, Debug)]
pub struct Frame {
    /// The origin's x.
    pub cx: f64,
    /// The origin's y.
    pub cy: f64,
    /// The floor.
    pub z: f64,
    /// The yaw, degrees.
    pub a: f64,
    c: f64,
    s: f64,
}

impl Frame {
    /// A frame at (cx, cy), floor z, turned yaw.
    #[must_use]
    pub fn new(cx: f64, cy: f64, z: f64, yaw: f64) -> Self {
        let r = radians(yaw);
        Self {
            cx,
            cy,
            z,
            a: yaw,
            c: r.cos(),
            s: r.sin(),
        }
    }

    /// `pt(u, v)`: the plan point.
    #[must_use]
    pub fn pt(&self, u: f64, v: f64) -> (f64, f64) {
        (self.cx + u * self.c - v * self.s, self.cy + u * self.s + v * self.c)
    }

    /// `yaw(a)`.
    #[must_use]
    pub fn yaw(&self, a: f64) -> f64 {
        self.a + a
    }

    /// `sub_frame(f, u, v, yaw)` with its floor raised `dz` (`door`'s `g.z = f.z + z`).
    #[must_use]
    pub fn sub(&self, u: f64, v: f64, yaw: f64, dz: f64) -> Self {
        let (x, y) = self.pt(u, v);
        Self::new(x, y, self.z + dz, self.yaw(yaw))
    }

    /// `run(u0, v0, u1, v1)`: the length, the local yaw and the midpoint.
    #[must_use]
    pub fn run(u0: f64, v0: f64, u1: f64, v1: f64) -> (f64, f64, (f64, f64)) {
        let (du, dv) = (u1 - u0, v1 - v0);
        (hypot(du, dv), degrees(dv.atan2(du)), ((u0 + u1) / 2.0, (v0 + v1) / 2.0))
    }

    /// `along(u0, v0, u1, v1, s, o)`: s along the run and o to its left.
    #[must_use]
    pub fn along(u0: f64, v0: f64, u1: f64, v1: f64, s: f64, o: f64) -> (f64, f64) {
        let (_, a, _) = Self::run(u0, v0, u1, v1);
        let r = radians(a);
        let (c, sn) = (r.cos(), r.sin());
        (u0 + s * c - o * sn, v0 + s * sn + o * c)
    }
}

/// A box, wedge or cylinder in a frame: centre (u, v), from z0 up, sized (su, sv, sz), turned yaw within the frame.
#[derive(Clone, Copy, Debug)]
pub struct Place {
    /// u.
    pub u: f64,
    /// v.
    pub v: f64,
    /// The foot, over the frame's floor.
    pub z0: f64,
    /// Size along its own x.
    pub su: f64,
    /// Along its own y.
    pub sv: f64,
    /// Up.
    pub sz: f64,
    /// Its yaw in the frame.
    pub yaw: f64,
    /// Pitch.
    pub pitch: f64,
}

impl Place {
    /// A place with no yaw or pitch.
    #[must_use]
    pub fn at(u: f64, v: f64, z0: f64, su: f64, sv: f64, sz: f64) -> Self {
        Self {
            u,
            v,
            z0,
            su,
            sv,
            sz,
            yaw: 0.0,
            pitch: 0.0,
        }
    }

    /// The same, turned yaw.
    #[must_use]
    pub fn turned(self, yaw: f64) -> Self {
        Self { yaw, ..self }
    }
}

/// The writer the port writes through, with the kit's per-role id counters.
#[derive(Debug)]
pub struct Sink {
    /// The rows.
    pub w: ElementWriter,
    next: BTreeMap<&'static str, u32>,
    given: Option<u32>,
}

/// One helper call's ids (`_Ids`): its role, number and placement (the model's name).
#[derive(Clone, Debug)]
pub struct Ids {
    role: &'static str,
    n: u32,
    placement: String,
    given: Option<u32>,
}

impl Sink {
    /// A sink writing to `w`, each role numbered from its seed (the first number the rebuilt rows carry).
    #[must_use]
    pub fn new(w: ElementWriter, seeds: BTreeMap<&'static str, u32>) -> Self {
        Self {
            w,
            next: seeds,
            given: None,
        }
    }

    /// The helpers' `meta` argument: `Some(m)` makes every part of the calls that follow take Meta row m and mint
    /// nothing (`_Ids(w, role, model, m)` with m != 0); `None` mints again.
    pub fn given(&mut self, meta: Option<u32>) {
        self.given = meta;
    }

    /// `_Ids(w, role, model, meta)`: the next number of `role`, or the given Meta row ([`Sink::given`]).
    pub fn ids(&mut self, role: &'static str, placement: &str) -> Result<Ids> {
        if let Some(m) = self.given {
            return Ok(Ids {
                role,
                n: 0,
                placement: placement.to_owned(),
                given: Some(m),
            });
        }
        let n = self
            .next
            .get_mut(role)
            .ok_or_else(|| rule(format!("no seed for the role {role}")))?;
        let out = Ids {
            role,
            n: *n,
            placement: placement.to_owned(),
            given: None,
        };
        *n += 1;
        Ok(out)
    }

    /// `ids(component)`: the Meta row of `house.basement.<role>.<nnn>` for `component`, or the given one.
    pub fn meta(&mut self, ids: &Ids, component: &str) -> Result<u32> {
        if let Some(m) = ids.given {
            return Ok(m);
        }
        let sid = house_id(GROUP, ids.role, ids.n);
        Ok(self.w.meta(&sid, GROUP, component, &ids.placement)?)
    }

    /// `Frame._shape`: a part of `shape` at `p` in `f`.
    pub fn shape(&mut self, f: &Frame, shape: Shape, p: Place, look: &Look<'_>) -> Result<u32> {
        let (x, y) = f.pt(p.u, p.v);
        Ok(self.w.part(&PartSpec {
            shape,
            centre: Vec3::new(x, y, f.z + p.z0 + p.sz / 2.0),
            size: Vec3::new(p.su, p.sv, p.sz),
            angles: [f.yaw(p.yaw), p.pitch, 0.0],
            finish: look.finish,
            meta: look.meta,
            flags: look.flags,
            model: look.model.clone(),
        })?)
    }

    /// `Frame.box`.
    pub fn bx(&mut self, f: &Frame, p: Place, look: &Look<'_>) -> Result<u32> {
        self.shape(f, Shape::Box, p, look)
    }

    /// `Frame.cyl`.
    pub fn cyl(&mut self, f: &Frame, p: Place, look: &Look<'_>) -> Result<u32> {
        self.shape(f, Shape::Cyl, p, look)
    }

    /// `Frame.vcyl(w, u, v, z0, z1, d)`: an upright cylinder d across from z0 to z1.
    pub fn vcyl(
        &mut self,
        f: &Frame,
        (u, v): (f64, f64),
        (z0, z1): (f64, f64),
        d: f64,
        look: &Look<'_>,
    ) -> Result<u32> {
        let (x, y) = f.pt(u, v);
        Ok(self.w.part(&PartSpec {
            shape: Shape::Cyl,
            centre: Vec3::new(x, y, f.z + (z0 + z1) / 2.0),
            size: Vec3::new(z1 - z0, d, d),
            angles: [f.yaw(0.0), QUARTER_TURN, 0.0],
            finish: look.finish,
            meta: look.meta,
            flags: look.flags,
            model: look.model.clone(),
        })?)
    }
}

/// `vcyl`'s pitch: the cylinder's axis turned upright.
const QUARTER_TURN: f64 = 90.0;
