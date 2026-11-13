//! One compound's emission context (`_Writer`, `seoul_production_compounds.py:319-363`): the element's row writer, its
//! placement (`compound.<nn>`), the Meta of each id (`_component`: the group and role from the id, after a house
//! prefix; a detail part's component `<role>.<detail>`), the house-id serial ([`HouseSerial`], the Python's
//! section-wide serial carried in from the compounds before as a base), and the part shapes: a box, a member, an
//! archive beam and a part at a frame's local place.

use std::collections::BTreeMap;

use geom::Vec3;
use seoul_core::ElementId;
use seoul_core::element::ElementRows;
use seoul_core::facts::peers::RigBar;
use seoul_core::rows::house::house_id;
use seoul_core::rows::names::{FLAG_DECOR, FLAG_STRUCTURAL};
use seoul_core::rows::{ElementWriter, GateSpec, PartSpec, Ref, Shape, Stream};
use serde::{Deserialize, Serialize};

use crate::compounds::detail::{Mat, part};
use crate::compounds::plan::{Turn, is_plumb};
use crate::error::{ProductionError, Result};
use crate::names::rows::{HOUSE, ID_SEP, compound_placement};

/// The house ids given so far through the compounds, by (group, role): the serial `house_id` counts on
/// (`self.serial`, shared by every compound's writer in the Python). A compound's base is the sum of the uses of the
/// compounds before it ([`HouseSerial::add`]).
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct HouseSerial(BTreeMap<(String, String), u32>);

impl HouseSerial {
    /// The count of (group, role) so far.
    #[must_use]
    pub fn count(&self, group: &str, role: &str) -> u32 {
        self.0.get(&(group.to_owned(), role.to_owned())).copied().unwrap_or(0)
    }

    /// The next id of (group, role).
    pub fn next(&mut self, group: &str, role: &str) -> String {
        let n = self.0.entry((group.to_owned(), role.to_owned())).or_insert(0);
        *n += 1;
        house_id(group, role, *n)
    }

    /// This serial and `other`'s uses, summed per (group, role).
    #[must_use]
    pub fn add(&self, other: &Self) -> Self {
        let mut out = self.clone();
        for (k, n) in &other.0 {
            *out.0.entry(k.clone()).or_insert(0) += n;
        }
        out
    }
}

/// `_component`: (group, component) from an archive `<group>.<role>.<nnn>` or house `house.<group>.<role>.<nnn>` id;
/// the component the role, or `<role>.<detail>`.
pub fn component(source_id: &str, detail: Option<&str>) -> Result<(String, String)> {
    let fields: Vec<&str> = source_id.split(ID_SEP).collect();
    let pair = if fields.first() == Some(&HOUSE) {
        fields.get(1).zip(fields.get(2))
    } else {
        fields.first().zip(fields.get(1))
    };
    let (group, role) =
        pair.ok_or_else(|| ProductionError::Name(format!("{source_id:?} isn't a [house.]<group>.<role>.<nnn> id")))?;
    let component = match detail {
        None => (*role).to_owned(),
        Some(d) => format!("{role}{}{d}", part::SEP),
    };
    Ok(((*group).to_owned(), component))
}

/// What a part is: its id, its detail (none for the member's own part), its material and whether it is decor.
#[derive(Clone, Copy, Debug)]
pub struct Look<'a> {
    /// The source id.
    pub id: &'a str,
    /// The detail.
    pub detail: Option<&'a str>,
    /// The material.
    pub mat: Mat,
    /// Decor (`FLAG_DECOR` beside `FLAG_STRUCTURAL`).
    pub decor: bool,
}

impl<'a> Look<'a> {
    /// The member's own part.
    #[must_use]
    pub const fn of(id: &'a str, mat: Mat) -> Self {
        Self {
            id,
            detail: None,
            mat,
            decor: false,
        }
    }

    /// A detail part.
    #[must_use]
    pub const fn detail(id: &'a str, detail: &'a str, mat: Mat, decor: bool) -> Self {
        Self {
            id,
            detail: Some(detail),
            mat,
            decor,
        }
    }
}

/// A part at a frame's local (u, v), centre height `z`, turned with the frame plus `yaw_off`, then `pitch`.
#[derive(Clone, Copy, Debug)]
pub struct Local {
    /// The frame.
    pub frame: Turn,
    /// Along it.
    pub u: f64,
    /// Across it.
    pub v: f64,
    /// The centre's height.
    pub z: f64,
    /// The yaw past the frame's.
    pub yaw_off: f64,
    /// The pitch.
    pub pitch: f64,
}

impl Local {
    /// At (u, v, z), turned with the frame.
    #[must_use]
    pub const fn at(frame: Turn, u: f64, v: f64, z: f64) -> Self {
        Self {
            frame,
            u,
            v,
            z,
            yaw_off: 0.0,
            pitch: 0.0,
        }
    }

    /// Turned `yaw_off` past the frame.
    #[must_use]
    pub const fn yawed(self, yaw_off: f64) -> Self {
        Self { yaw_off, ..self }
    }

    /// Pitched.
    #[must_use]
    pub const fn pitched(self, pitch: f64) -> Self {
        Self { pitch, ..self }
    }
}

/// One compound's writer.
pub struct Writer {
    w: ElementWriter,
    placement: String,
    serial: HouseSerial,
}

impl Writer {
    /// The writer of element `owner` for compound `n`, its house ids numbered on from `base`.
    #[must_use]
    pub fn new(owner: ElementId, n: u32, base: HouseSerial) -> Self {
        Self {
            w: ElementWriter::new(owner),
            placement: compound_placement(n),
            serial: base,
        }
    }

    /// A Models row.
    pub fn model(&mut self, name: &str, parent: Ref, stream: Stream) -> Result<Ref> {
        Ok(self.w.model(name, parent, stream, Vec::new(), Vec::new(), None)?)
    }

    /// The parts written into `model` so far (`rs.parts_in`).
    #[must_use]
    pub fn parts_in(&self, model: &Ref) -> usize {
        self.w.rows().parts.iter().filter(|p| p.model == *model).count()
    }

    /// `house_id`: the next house id in `parent_id`'s group and role.
    pub fn house_id(&mut self, parent_id: &str) -> Result<String> {
        let (group, role) = component(parent_id, None)?;
        Ok(self.serial.next(&group, &role))
    }

    /// `meta`.
    pub fn meta(&mut self, source_id: &str, detail: Option<&str>) -> Result<u32> {
        let (group, component) = component(source_id, detail)?;
        let placement = self.placement.clone();
        Ok(self.w.meta(source_id, &group, &component, &placement)?)
    }

    /// `_Writer.flags`: structural, decor too when `decor`.
    fn flags(decor: bool) -> String {
        if decor {
            format!("{FLAG_STRUCTURAL}{FLAG_DECOR}")
        } else {
            FLAG_STRUCTURAL.to_string()
        }
    }

    /// `box` (or `cyl` by `shape`): a part at `c`, size `s`, turned `yaw` then `pitch`.
    pub fn part(
        &mut self,
        look: Look<'_>,
        model: &Ref,
        shape: Shape,
        c: Vec3,
        s: Vec3,
        angles: [f64; 2],
    ) -> Result<u32> {
        let meta = self.meta(look.id, look.detail)?;
        let (finish, flags) = (look.mat.finish(), Self::flags(look.decor));
        Ok(self.w.part(&PartSpec {
            shape,
            centre: c,
            size: s,
            angles: [angles[0], angles[1], 0.0],
            finish: &finish,
            meta,
            flags: &flags,
            model: model.clone(),
        })?)
    }

    /// `member`: a part from `a` to `b`, `w` across and `h` up.
    #[allow(clippy::too_many_arguments)]
    pub fn member(
        &mut self,
        look: Look<'_>,
        model: &Ref,
        shape: Shape,
        a: Vec3,
        b: Vec3,
        w: f64,
        h: f64,
    ) -> Result<u32> {
        let meta = self.meta(look.id, look.detail)?;
        let (finish, flags) = (look.mat.finish(), Self::flags(look.decor));
        let spec = PartSpec {
            shape,
            centre: a,
            size: Vec3::new(w, w, h),
            angles: [0.0; 3],
            finish: &finish,
            meta,
            flags: &flags,
            model: model.clone(),
        };
        Ok(self.w.member(a, b, w, h, &spec)?)
    }

    /// `beam`: an archive beam as one part, a plumb one a box turned to `yaw` (its W along it), any other a member.
    pub fn beam(&mut self, beam: &RigBar, detail: Option<&str>, mat: Mat, model: &Ref, yaw: f64) -> Result<u32> {
        let look = Look {
            id: &beam.id,
            detail,
            mat,
            decor: false,
        };
        if is_plumb(beam) {
            let c = Vec3::new(
                (beam.a.x + beam.b.x) / 2.0,
                (beam.a.y + beam.b.y) / 2.0,
                (beam.a.z + beam.b.z) / 2.0,
            );
            let s = Vec3::new(beam.w, beam.h, (beam.b.z - beam.a.z).abs());
            return self.part(look, model, Shape::Box, c, s, [yaw, 0.0]);
        }
        self.member(look, model, Shape::Box, beam.a, beam.b, beam.w, beam.h)
    }

    /// `local`: a part at a frame's local place.
    pub fn local(&mut self, look: Look<'_>, model: &Ref, shape: Shape, at: Local, s: Vec3) -> Result<u32> {
        let (x, y) = at.frame.to_plan(at.u, at.v);
        let c = Vec3::new(x, y, at.z);
        self.part(look, model, shape, c, s, [at.frame.yaw + at.yaw_off, at.pitch])
    }

    /// `rs.gate`.
    pub fn gate(&mut self, g: &GateSpec<'_>) -> Result<u32> {
        Ok(self.w.gate(g)?)
    }

    /// The serial after this compound's ids.
    #[must_use]
    pub fn serial(&self) -> &HouseSerial {
        &self.serial
    }

    /// The rows written.
    #[must_use]
    pub fn finish(self) -> ElementRows {
        self.w.finish()
    }
}
