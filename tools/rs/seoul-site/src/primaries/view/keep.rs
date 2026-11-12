//! The Site's keep-outs are plan regions (design section 3): each owner's outline is carried as a prism over the
//! plate's band ([`owner_band`]: from the plate's underside to its top), whatever the owner's real height, and every
//! consumer tests the plan footprint of what it places lifted into the same band ([`plan_probe`], [`disc_probe`]). A
//! 3-D clash is then exactly the Python's plan test.

use geom::solid::{Cylinder, Prism, Solid};
use geom::{Frame, Mat3, Vec2, Vec3};
use graph::NodeId;
use keepout::{Clearance, KeepOut};
use seoul_core::{ElementId, ElementOut, ElementRows, SeoulError};

use crate::error::SiteError;
use crate::facts::District;
use crate::names::ids::SECTION;
use crate::names::keepout::{JOINT, class};

/// The plate's band, (underside, top): `road_z - ground_t` to `road_z`.
#[must_use]
pub fn owner_band(d: &District) -> (f64, f64) {
    (d.road_z - d.ground_t, d.road_z)
}

/// The owners' clearance, `JOINT` (DistrictPlan's `PLACES.D.joint_w`).
pub fn joint_clearance(d: &District) -> Result<Clearance, SiteError> {
    Ok(Clearance::new(JOINT, d.joint)?)
}

/// A convex plan polygon as a prism over the plate's band: what a consumer tests against the keep-outs.
pub fn plan_probe(footprint: &[Vec2], d: &District) -> Result<Solid, SiteError> {
    let (z0, z1) = owner_band(d);
    Ok(Solid::Prism(Prism::new(footprint, z0, z1).map_err(SeoulError::Geom)?))
}

/// A plan disc of radius `r` about `centre` as an upright cylinder over the plate's band (a drum's disc, a piece's
/// reach).
pub fn disc_probe(centre: Vec2, r: f64, d: &District) -> Result<Solid, SiteError> {
    let (z0, z1) = owner_band(d);
    let frame = Frame {
        position: Vec3::new(centre.x, centre.y, (z0 + z1) / 2.0),
        rotation: Mat3::from_columns(Vec3::Z, Vec3::X, Vec3::Y),
    };
    Ok(Solid::Cylinder(
        Cylinder::new(frame, z1 - z0, r).map_err(SeoulError::Geom)?,
    ))
}

/// `owner`'s keep-outs of class `name`: each convex plan polygon over the plate's band, grown by `clearance`.
pub fn prism_keep_outs(
    owner: &NodeId,
    name: &str,
    polys: &[Vec<Vec2>],
    d: &District,
    clearance: &Clearance,
) -> Result<Vec<KeepOut>, SiteError> {
    let c = class(name)?;
    polys
        .iter()
        .map(|p| {
            Ok(KeepOut::inflated(
                owner.clone(),
                c.clone(),
                &plan_probe(p, d)?,
                clearance.clone(),
            )?)
        })
        .collect()
}

/// A layer 2 element's output: no rows, its keep-outs and facts.
pub fn element<F>(kind: &str, key: &str, keep_outs: Vec<KeepOut>, facts: F) -> Result<ElementOut<F>, SiteError> {
    Ok(ElementOut {
        rows: ElementRows::new(ElementId::of(SECTION, kind, key)?),
        keep_outs,
        facts,
        layout: (),
    })
}
