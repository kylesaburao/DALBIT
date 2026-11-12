//! The interface band in the run (G2's [`crate::ground::interface`]): each tower's band built from its placed form,
//! its joint record and its stone spec (`seoul-towers`), the stone specs reading the rig envelopes
//! (`seoul_production::nodes::rig_envelopes` on the archive). Every tower's band is built whatever the cache holds,
//! since the keep-outs read every band's solids; its rows key the tower's cache entries.

use cache::{Fingerprint, FingerprintBuilder};
use kit::Kit;
use seoul_core::archive::Archive;
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::facts::tower_key::TowerKey;
use seoul_towers::context::TowerContext;
use seoul_towers::joint::joint;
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
    /// Reads the rig envelopes from the archive at `repo` and the band's Kit values.
    pub fn read(repo: &std::path::Path, cx: &TowerContext, kit: &Kit) -> Result<Self> {
        let archive = Archive::load(repo)?;
        Ok(Self {
            rig: seoul_production::nodes::rig_envelopes(&archive, &cx.frame)?,
            kit: InterfaceKit::from_kit(kit)?,
        })
    }
}

/// `tower`'s band and the fingerprint of its rows.
pub fn band(
    tower: TowerKey,
    form: &PlacedForm,
    cx: &TowerContext,
    kit: &Kit,
    inputs: &BandInputs,
) -> Result<(InterfaceOut, Fingerprint)> {
    let record = joint(&cx.frame, tower, form, cx.lobby_top.value)?;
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
            joint: &record,
            spec: &spec,
            values: &values.value,
            kit: inputs.kit,
        },
    )?;
    let print = FingerprintBuilder::new(DOMAIN).str(&format!("{:?}", out.rows)).finish();
    Ok((out, print))
}
