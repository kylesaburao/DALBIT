//! The rig's solids and the clearance each keeps from the towers (b3's `seoul_towers_stadium_checks` on
//! `b3-needle-roof` 21c54a0e4): a ring's facets ([`ring_solids`], `RING_CLEAR`), a rig envelope's block split at its
//! housed ranges ([`envelope_solids`], b3's `rig_need`: `BEAM_GAP` for an exposed member, else `FIXTURE_CLEAR`) and a
//! fixture's bounding ball ([`fixture_solid`], `FIXTURE_CLEAR`).

use geom::frame::{Frame, RowAngles};
use geom::solid::{Ball, Block, Prism};
use geom::{Solid, Vec2, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::facts::Fixture;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{HousedRange, ZRange};

use crate::keep::error::Result;
use crate::keep::peers::{RING_PHASE, Ring};

/// The name of the clearance a ring keeps ([`RoofDims::RING_CLEAR`], `studio/context/seoul_roof_dims.py:108`).
pub const RING_CLEAR: &str = "RING_CLEAR";
/// The name of the clearance a fixture and an unexposed envelope keep ([`RoofDims::FIXTURE_CLEAR`],
/// `studio/context/seoul_roof_dims.py:109`).
pub const FIXTURE_CLEAR: &str = "FIXTURE_CLEAR";
/// The name of the clearance an exposed member's envelope keeps ([`RoofDims::BEAM_GAP`],
/// `studio/context/seoul_roof_dims.py:101`).
pub const BEAM_GAP: &str = "BEAM_GAP";

/// A rig solid with the clearance the towers keep from it.
#[derive(Clone, Debug, PartialEq)]
pub struct RigSolid {
    /// The member's Id.
    pub id: String,
    /// Its solid, not grown.
    pub solid: Solid,
    /// The clearance's name.
    pub need_name: &'static str,
    /// The clearance, studs.
    pub need: f64,
    /// The tower that houses this piece of the member (its housed range): only another tower's rows count against it.
    pub housed_by: Option<TowerKey>,
}

/// A ring's facets (b3's `ring_solids`): each the prism between its inner and outer lines over one side of its
/// polygon (the radii are the side's middle radii, so a corner lies at `r / cos(half a side's angle)`), `z_min` to
/// `z_max`, the first corner at [`RING_PHASE`].
pub fn ring_solids(ring: &Ring) -> Result<Vec<RigSolid>> {
    let seg = std::f64::consts::TAU / f64::from(ring.segments);
    let corner = |r: f64, a: f64| {
        let v = r / (seg / 2.0).cos();
        Vec2::new(ring.centre.x + v * a.cos(), ring.centre.y + v * a.sin())
    };
    (0..ring.segments)
        .map(|k| {
            let a0 = RING_PHASE.to_radians() + f64::from(k) * seg;
            let a1 = a0 + seg;
            let poly = [
                corner(ring.inner_r, a0),
                corner(ring.inner_r, a1),
                corner(ring.outer_r, a1),
                corner(ring.outer_r, a0),
            ];
            Ok(RigSolid {
                id: ring.id.clone(),
                solid: Solid::Prism(Prism::new(&poly, ring.z_min, ring.z_max)?),
                need_name: RING_CLEAR,
                need: RoofDims::RING_CLEAR,
                housed_by: None,
            })
        })
        .collect()
}

/// An envelope's block over `z0` to `z1`.
fn envelope_block(e: &RigEnvelope, z0: f64, z1: f64) -> Result<Solid> {
    let frame = Frame::from_row(
        Vec3::new(e.c.x, e.c.y, (z0 + z1) / 2.0),
        RowAngles {
            yaw: e.yaw,
            pitch: 0.0,
            roll: 0.0,
        },
    );
    Ok(Solid::Block(Block::new(frame, Vec3::new(e.s.x, e.s.y, z1 - z0))?))
}

/// An envelope's solids (b3's `_envelopes`): its block outside its housed ranges (every tower's rows count against
/// it), then one block per housed range (only another tower's rows count), each keeping b3's `rig_need`. A member b3
/// leaves out ([`RoofDims::DROPPED_RIG`]) has none. `housed` gives the tower housing each column and its ranges.
pub fn envelope_solids(e: &RigEnvelope, housed: &[(TowerKey, HousedRange)]) -> Result<Vec<RigSolid>> {
    if RoofDims::DROPPED_RIG.contains(&e.id.as_str()) {
        return Ok(Vec::new());
    }
    let (need_name, need) = if e.exposed.is_some() {
        (BEAM_GAP, RoofDims::BEAM_GAP)
    } else {
        (FIXTURE_CLEAR, RoofDims::FIXTURE_CLEAR)
    };
    let (z0, z1) = e.zrange();
    let own = housed.iter().find(|(_, h)| h.column == e.id);
    let ranges: Vec<ZRange> = own.map_or_else(Vec::new, |(_, h)| {
        h.ranges
            .iter()
            .map(|r| ZRange {
                z0: r.z0.max(z0),
                z1: r.z1.min(z1),
            })
            .filter(|r| r.z0 < r.z1)
            .collect()
    });
    let piece = |a: f64, b: f64, housed_by: Option<TowerKey>| -> Result<RigSolid> {
        Ok(RigSolid {
            id: e.id.clone(),
            solid: envelope_block(e, a, b)?,
            need_name,
            need,
            housed_by,
        })
    };
    let mut out = Vec::new();
    let mut at = z0;
    for r in &ranges {
        if r.z0 > at {
            out.push(piece(at, r.z0, None)?);
        }
        at = at.max(r.z1);
    }
    if at < z1 {
        out.push(piece(at, z1, None)?);
    }
    for r in &ranges {
        out.push(piece(r.z0, r.z1, own.map(|(t, _)| *t))?);
    }
    Ok(out)
}

/// A fixture's bounding ball (b3's `_rig`: its centre, half its size's diagonal), keeping `FIXTURE_CLEAR`.
pub fn fixture_solid(f: &Fixture) -> Result<RigSolid> {
    let reach = f.size.length() / 2.0;
    Ok(RigSolid {
        id: f.id.clone(),
        solid: Solid::Ball(Ball::new(f.position, reach)?),
        need_name: FIXTURE_CLEAR,
        need: RoofDims::FIXTURE_CLEAR,
        housed_by: None,
    })
}
