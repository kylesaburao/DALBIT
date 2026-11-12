//! The interface band in the run (G2's [`crate::ground::interface`]): each tower's band built from its placed form,
//! its joint record and its stone spec (`seoul-towers`), the stone specs reading the rig envelopes of Production's
//! committed page (its `Rig` portal read by `seoul_core::peers::tables::portal`, boxed by
//! `seoul_production::envelope::portal_envelopes`), so the pilasters follow the portal as built. Every tower's band is
//! built whatever the cache holds, since the keep-outs read every band's solids; its rows key the tower's cache
//! entries.

use cache::{Fingerprint, FingerprintBuilder};
use kit::Kit;
use seoul_core::facts::PeerSection;
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::joint::JointRecord;
use seoul_core::facts::peers::RigPortal;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::peers::{At, PageTree, tables};
use seoul_production::envelope::portal_envelopes;
use seoul_towers::context::TowerContext;
use seoul_towers::spec::stone_spec;

use crate::ground::interface::{Inputs, InterfaceKit, InterfaceOut, interface};
use crate::run::error::{Result, RunError};

/// The fingerprint domain of a band's rows.
const DOMAIN: &str = "seoul-facades.run.band";

/// What every tower's band reads besides its own form.
pub struct BandInputs {
    /// The rig envelopes.
    rig: Vec<RigEnvelope>,
    /// Kit's values the band reads.
    kit: InterfaceKit,
}

impl BandInputs {
    /// Reads the rig envelopes from Production's committed page in `pages` (`studio/context`) and the band's Kit
    /// values.
    pub fn read(pages: &std::path::Path, kit: &Kit) -> Result<Self> {
        Ok(Self {
            rig: page_rig(pages)?,
            kit: InterfaceKit::from_kit(kit)?,
        })
    }
}

/// The rig envelopes of Production's committed page in `pages`.
pub fn page_rig(pages: &std::path::Path) -> Result<Vec<RigEnvelope>> {
    Ok(portal_envelopes(&page_portal(pages)?))
}

/// The rig's portal (`Rig`) of Production's committed page in `pages`.
pub fn page_portal(pages: &std::path::Path) -> Result<RigPortal> {
    let section = PeerSection::Production;
    let tree = PageTree::read(pages, section)?;
    Ok(tables::portal(At::new(section.key()), &tree.table)?)
}

/// `tower`'s band, from its placed form and joint record `record`, and the fingerprint of its rows.
pub fn band(
    tower: TowerKey,
    (form, record): (&PlacedForm, &JointRecord),
    cx: &TowerContext,
    kit: &Kit,
    inputs: &BandInputs,
) -> Result<(InterfaceOut, Fingerprint)> {
    let spec = stone_spec(tower, form, &inputs.rig, kit)?;
    let values = cx
        .spec_values
        .get(&tower)
        .ok_or_else(|| RunError::Value(format!("no stone spec values for {}", tower.key())))?;
    let out = interface(
        tower,
        &Inputs {
            frames: &cx.frame,
            form,
            joint: record,
            spec: &spec,
            values: &values.value,
            kit: inputs.kit,
        },
    )?;
    let print = FingerprintBuilder::new(DOMAIN).str(&format!("{:?}", out.rows)).finish();
    Ok((out, print))
}
