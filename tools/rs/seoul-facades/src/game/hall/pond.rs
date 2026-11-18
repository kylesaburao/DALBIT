//! The pond's lights (brief 79 item 15): `Kit.Hall.Pond.Count` warm point lights (`Kit.Light.GardenPond`, lit at
//! night with the garden's kinds by `Kit.Atmosphere.DayNight`) on a ring over the pond's water, so the pond reads at
//! night. The ring stands about the table's one water piece's centre, `Kit.Hall.Pond.Radius` from it, between the
//! island and the rim, at the water's top plus `Kit.Hall.Pond.Lift`, the only design gap. Its first light sits half a
//! step (half of 360 degrees over the count) round from J's x axis, so no light lies over a stepping stone on the two
//! lattice lines that cross the pond.
//!
//! Each light hangs on a carrier of the package's own, the park's ([`CARRIER`], [`CARRIER_FINISH`],
//! [`CARRIER_FLAGS`]): an invisible, non-colliding, shadowless cube of the crate's thinnest part, centred on its ring
//! point, a part of the water's element after its markers ([`Source::Pond`]), asserted clear of the keep-outs the
//! water reads. A point light has no face.

use std::f64::consts::TAU;

use geom::Vec3;
use seoul_core::facts::tower_key::TowerKey;

use super::keep::{self, Reader};
use super::keys::{ClassId, LightKind};
use super::lights::kit_light;
use super::status::{Status, status};
use super::table::HallTable;
use super::{HallInputs, HallPart, Lights, Source, element_of_key, frame};
use crate::game::ceiling::finish;
use crate::game::layers::DetailLayer;
use crate::game::light_face::kit_face;
use crate::game::park::lights::{CARRIER, CARRIER_FINISH, CARRIER_FLAGS};
use crate::game::park::solids::Local;
use crate::{FacadeError, Result};

/// The pond lights' Kit.Light kind (`Kit.Light.GardenPond`).
pub const POND_KIND: &str = "GardenPond";
/// Why [`ring`] fails: the table has no one water piece.
pub const NO_WATER: &str = "the hall table has no one built water piece for the pond's lights";
/// Why [`ring`] fails: `Kit.Hall.Pond.Count` is not a whole number of lights.
pub const NOT_A_COUNT: &str = "Kit.Hall.Pond.Count is not a whole number of at least one";
/// The carriers' layer: the invisible parts' place in the hall's ranking, with the Seats.
const LAYER: DetailLayer = DetailLayer::HallSeat;
/// Half: a half size, and the ring's half-step phase.
const HALF: f64 = 0.5;
/// A table piece's size index up (along, up, across).
const UP: usize = 1;

/// The ring's Kit values (`Kit.Hall.Pond`), read with the hall's detail values.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PondValues {
    /// `Count`: the lights on the ring.
    pub count: f64,
    /// `Radius`: the ring's radius about the water's centre.
    pub radius: f64,
    /// `Lift`: the lights' height over the water's top.
    pub lift: f64,
}

/// The table's one water piece's row in its pieces.
pub fn water(t: &HallTable) -> Result<usize> {
    let mut found = t.pieces.iter().enumerate().filter(|(_, p)| p.class == ClassId::Water);
    match (found.next(), found.next()) {
        (Some((row, _)), None) => Ok(row),
        _ => Err(FacadeError::Junction(NO_WATER)),
    }
}

/// The ring's points, J's frame (module doc).
pub fn ring(t: &HallTable, v: &PondValues) -> Result<Vec<Vec3>> {
    if v.count < 1.0 || v.count.fract() != 0.0 {
        return Err(FacadeError::Junction(NOT_A_COUNT));
    }
    let w = &t.pieces[water(t)?];
    let [x, y, z] = w.centre;
    let top = y + w.size[UP] * HALF + v.lift;
    let step = TAU / v.count;
    Ok((0_u32..)
        .map(f64::from)
        .take_while(|k| *k < v.count)
        .map(|k| {
            let (s, c) = ((k + HALF) * step).sin_cos();
            Vec3::new(x + v.radius * c, top, z + v.radius * s)
        })
        .collect())
}

/// The ring's carriers on `tower` by the inputs' placement and values (`inputs.detail.pond`), as parts of the water's
/// element, and their lights, appended to `parts` and `lights`; each light's `part` is its carrier's index among its
/// element's parts in `parts`, which hold every part before the hall's detail.
pub fn add(
    t: &HallTable,
    inputs: &HallInputs<'_>,
    tower: TowerKey,
    parts: &mut Vec<HallPart>,
    lights: &mut Lights,
) -> Result<()> {
    let (place, v, tol) = (inputs.place, &inputs.detail.pond, inputs.coplanar.tol);
    let row = water(t)?;
    let piece = &t.pieces[row];
    let Status::Built(package) = status(piece.class, piece.key) else {
        return Err(FacadeError::Junction(NO_WATER));
    };
    let element = element_of_key(tower, piece.key)?;
    let fin = finish(CARRIER_FINISH)?;
    for (k, at) in ring(t, v)?.into_iter().enumerate() {
        let h = CARRIER * HALF;
        let local = Local::upright([at.x - h, at.y - h, at.z - h], [at.x + h, at.y + h, at.z + h]);
        keep::clear(&local, Reader::Class(package), &t.keep, tol)?;
        let solid = frame::local(place, &local);
        let index = parts.iter().filter(|p| p.element == element).count();
        let face = kit_face(LightKind::GardenPond, &solid, solid.centre)?;
        lights
            .entry(element)
            .or_default()
            .push(kit_light(LightKind::GardenPond, index, solid.centre, face));
        parts.push(HallPart {
            element,
            local,
            solid,
            finish: fin.clone(),
            layer: LAYER,
            flags: CARRIER_FLAGS,
            source: Source::Pond(k),
        });
    }
    Ok(())
}
