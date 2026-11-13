//! The Towers keep-outs (the plan's section 9; `docs/ops/rules.md` "Construction architecture" point 1): every volume a
//! tower element must clear, reserved before any tower element, read from the peer sections' committed pages and from
//! the inputs other packages give. [`reserve`] gives [`KeepOuts`]: a `keepout::Registry` of every class, the stadium's
//! volume ([`Stadium`]) and the rig's solids with their clearances ([`RigSolid`]).
//!
//! | Class | From | Grown by |
//! |---|---|---|
//! | `stadium-drum-wall` | the drum's outer line (`seoul_towers::drum_line::outer_line`), street to the drum's top | 0 ([`CONTACT`]); the check's tolerance is `Kit.Detail.COPLANAR_SET` |
//! | `stadium-roof-skin` | the Roof page's rows | 0; as above |
//! | `stadium-rig-clearance` | Production's rings and fixtures (page), the rig envelopes (input) | `RING_CLEAR`, `FIXTURE_CLEAR`, `BEAM_GAP` ([`rig`]) |
//! | `interface-band` | G2's rows (input) | 0; touching within `Kit.Detail.JOINT_TOL` |
//! | `junction` | GUST's junction storey ([`Junction`]); under the move (`game::junction::GLAZING` on) the building's plate in it and the sitting steps outside it ([`plate`]) | 0 |
//! | `lift-core`, `below-heads`, `walk` | the lobbies and cores, the landings below, the walks' headroom (inputs, sized by their owners) | 0 |
//!
//! The drum and roof keep-outs are the volume's solids for placement; the stadium check measures the whole volume,
//! the bowl under the roof included, by [`Stadium::depth_in`].
//!
//! - [`peers`]: the pages read; [`stadium`]: the volume; [`rig`]: the rig's solids; [`column`]: vertical lines
//!   through indexed solids; [`plate`]: the building's plate as the junction keep-out under the move; [`error`]:
//!   [`KeepError`].

pub mod column;
pub mod error;
pub mod peers;
pub mod plate;
pub mod rig;
pub mod stadium;

use geom::solid::Prism;
use geom::{Solid, Vec2};
use graph::NodeId;
use keepout::{Clearance, KeepOut, KeepOutClass, Registry};
use seoul_core::consts::RoofDims;
use seoul_core::facts::HousedRange;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::facts::tower_key::TowerKey;
use seoul_towers::drum_line::offset;

pub use error::{KeepError, Result};
pub use peers::PeerPages;
pub use rig::RigSolid;
pub use stadium::Stadium;

use crate::keep::column::INDEX_CELL;
use crate::keep::rig::{envelope_solids, fixture_solid, ring_solids};
use crate::lower::KeepOutClass as Class;

/// The clearance name of a keep-out grown by nothing: the volume itself, cleared at the check's tolerance.
pub const CONTACT: &str = "CONTACT";
/// GUST's junction storey's floor, studs above the street (brief 64, the user's "Full 92": 2,000 to 2,092).
pub const JUNCTION_FLOOR: f64 = 2000.0;
/// The junction storey's top (brief 64, "Full 92").
pub const JUNCTION_TOP: f64 = 2092.0;
/// How far the junction storey's footprint lies inside block 2's outline (the plan's section 9, b6's answer 9 to C1).
pub const JUNCTION_INSET: f64 = 30.0;

/// Every keep-out owner's first segments: `seoul.towers.<class>.<part>`.
const OWNER_ROOT: &str = "seoul.towers";

/// GUST's junction storey: its footprint (block 2's outline inset [`JUNCTION_INSET`], plan) from [`JUNCTION_FLOOR`]
/// to [`JUNCTION_TOP`]; under the move, the building's plate in it grown by the sitting steps
/// ([`plate::PlateValues::keep_out`]).
#[derive(Clone, Debug, PartialEq)]
pub struct Junction {
    /// The footprint, convex and counter-clockwise.
    pub outline: Vec<Vec2>,
    /// The floor.
    pub z0: f64,
    /// The top.
    pub z1: f64,
    /// The volumes it grows by beside its footprint (under the move, the sitting steps); none for the storey.
    pub growth: Vec<Growth>,
}

/// A volume the junction keep-out grows by beside its footprint: a footprint from a floor to a top.
#[derive(Clone, Debug, PartialEq)]
pub struct Growth {
    /// The footprint, convex and counter-clockwise.
    pub outline: Vec<Vec2>,
    /// The floor.
    pub z0: f64,
    /// The top.
    pub z1: f64,
}

impl Junction {
    /// The storey on block 2's plan outline `block2` (convex, counter-clockwise).
    pub fn of_block(block2: &[Vec2]) -> Result<Self> {
        Ok(Self {
            outline: offset(block2, -JUNCTION_INSET)?,
            z0: JUNCTION_FLOOR,
            z1: JUNCTION_TOP,
            growth: Vec::new(),
        })
    }

    /// Its volume: its footprint's prism, then each growth's.
    pub fn solids(&self) -> Result<Vec<Solid>> {
        std::iter::once((&self.outline, self.z0, self.z1))
            .chain(self.growth.iter().map(|g| (&g.outline, g.z0, g.z1)))
            .map(|(outline, z0, z1)| Ok(Solid::Prism(Prism::new(outline, z0, z1)?)))
            .collect()
    }
}

/// What the keep-outs are reserved from besides the pages: the inputs other packages give.
#[derive(Clone, Copy, Debug, Default)]
pub struct Inputs<'a> {
    /// The drum's outer line (`seoul_towers::drum_line::outer_line`), counter-clockwise.
    pub drum: &'a [Vec2],
    /// The rig envelopes (`seoul_production.rig_envelopes`).
    pub envelopes: &'a [RigEnvelope],
    /// Each housed column's tower and ranges (none housed after towerfix2, b3's call).
    pub housed: &'a [(TowerKey, HousedRange)],
    /// G2's interface band rows.
    pub interface_band: &'a [Solid],
    /// GUST's junction storey.
    pub junction: Option<&'a Junction>,
    /// The lift lobbies and cores.
    pub lift_cores: &'a [Solid],
    /// The landings below.
    pub below_heads: &'a [Solid],
    /// The walks' headroom.
    pub walks: &'a [Solid],
    /// The joint spans, where the stadium's wall is the glazed closure ([`stadium::JointSpan`]).
    pub spans: &'a [stadium::JointSpan],
}

/// The reserved keep-outs.
#[derive(Clone, Debug)]
pub struct KeepOuts {
    /// Every keep-out, indexed.
    pub registry: Registry,
    /// The stadium's volume.
    pub stadium: Stadium,
    /// The rig's solids, in the order of their keep-outs (owner [`rig_owner`], index the position).
    pub rig: Vec<RigSolid>,
}

impl KeepOuts {
    /// The rig solid of a `stadium-rig-clearance` keep-out's index.
    #[must_use]
    pub fn rig_solid(&self, index: usize) -> Option<&RigSolid> {
        self.rig.get(index)
    }
}

/// A class's `keepout` name.
pub fn class(c: Class) -> Result<KeepOutClass> {
    Ok(KeepOutClass::new(c.as_str())?)
}

/// The owner of a class's keep-outs: `seoul.towers.<class>.all`.
pub fn owner(c: Class) -> Result<NodeId> {
    Ok(NodeId::new(format!("{OWNER_ROOT}.{}.all", c.as_str()))?)
}

/// The owner of the rig's keep-outs.
pub fn rig_owner() -> Result<NodeId> {
    owner(Class::StadiumRigClearance)
}

/// Every keep-out (module doc), reserved from the pages and the inputs. An error when a solid can't be made or grown.
pub fn reserve(peers: &PeerPages, inputs: &Inputs<'_>) -> Result<KeepOuts> {
    let contact = Clearance::new(CONTACT, 0.0)?;
    let plain = |c: Class, solids: &[Solid]| -> Result<Vec<KeepOut>> {
        let (o, k) = (owner(c)?, class(c)?);
        solids
            .iter()
            .map(|s| Ok(KeepOut::inflated(o.clone(), k.clone(), s, contact.clone())?))
            .collect()
    };
    let street = RoofDims::STREET_Z;
    let drum = Solid::Prism(Prism::new(inputs.drum, street, peers.drum_top)?);
    let mut rig = Vec::new();
    for ring in &peers.rings {
        rig.extend(ring_solids(ring)?);
    }
    for e in inputs.envelopes {
        rig.extend(envelope_solids(e, inputs.housed)?);
    }
    for f in &peers.fixtures {
        rig.push(fixture_solid(f)?);
    }
    let (rig_o, rig_k) = (rig_owner()?, class(Class::StadiumRigClearance)?);
    let rig_keep = rig
        .iter()
        .map(|r| {
            let need = Clearance::new(r.need_name, r.need)?;
            Ok(KeepOut::inflated(rig_o.clone(), rig_k.clone(), &r.solid, need)?)
        })
        .collect::<Result<Vec<_>>>()?;
    let junction = inputs.junction.map(Junction::solids).transpose()?.unwrap_or_default();
    let lists = [
        plain(Class::StadiumDrumWall, std::slice::from_ref(&drum))?,
        plain(Class::StadiumRoofSkin, &peers.roof)?,
        rig_keep,
        plain(Class::InterfaceBand, inputs.interface_band)?,
        plain(Class::Junction, junction.as_slice())?,
        plain(Class::LiftCore, inputs.lift_cores)?,
        plain(Class::BelowHeads, inputs.below_heads)?,
        plain(Class::Walk, inputs.walks)?,
    ];
    Ok(KeepOuts {
        registry: Registry::from_lists(&lists, INDEX_CELL)?,
        stadium: Stadium::new(inputs.drum.to_vec(), &peers.roof, peers.drum_top, street)?.with_spans(inputs.spans),
        rig,
    })
}
