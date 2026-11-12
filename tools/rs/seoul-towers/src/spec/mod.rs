//! Each kit tower's stone spec (`seoul.towers.stone_spec.<Tower>` -> [`TowerStoneSpec`]): the port of each tower
//! module's `base_spec` (what `seoul_towerkit_face.tower_spec(ctx, key)` returns inside `seoul_face_cuts.placing(ctx)`,
//! where every exporter's cuts are empty), its stone part only (the design's section 3.1: no pattern, no cuts).
//!
//! - [`stone_spec`]: from the placed form (`towers.form.<T>`), the rig's envelopes (`production.rig_envelopes.all`:
//!   GUST's and SKY GATE's housed columns) and Kit; [`stone_spec_with`] from the values read ([`values`]).
//! - Per tower, under the Python's names: [`needle`] (with [`needle_fins`]), [`gust`], [`skygate`]; their shared
//!   face and pilaster helpers are [`face`]'s.
//! - [`node`]: the graph node and its values' source.
//!
//! Each tower keeps its own values: a tower reads only its own module's constants and its own Kit paths
//! ([`values::paths`]). The spec's collar is the placed form's collar heights, and its collar outlines GUST's and SKY
//! GATE's meeting outlines (the form's `collar_outline`).

pub mod face;
pub mod gust;
pub mod needle;
pub mod needle_fins;
pub mod node;
pub mod skygate;
pub mod values;

use std::cmp::Ordering;

use kit::Kit;
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::facts::stone::{Proud, ProudKind, ProudLaw, TowerStoneSpec};
use seoul_core::facts::tower_key::TowerKey;

use crate::error::{Result, TowersError};
use values::{SpecValues, TowerValues};

/// The collar as a proud solid (`EDGE_COLLAR`): the form's meeting outlines over its collar's heights (GUST's and SKY
/// GATE's `Proud(EDGE_COLLAR, collar z0, collar z1, lambda z: list(meets))`).
fn collar(form: &PlacedForm) -> Proud {
    Proud {
        kind: ProudKind::Collar,
        z0: form.collar.0,
        z1: form.collar.1,
        law: ProudLaw::Fixed(form.collar_outline.clone()),
    }
}

/// `t`'s stone spec from its placed form, the rig's envelopes and Kit.
pub fn stone_spec(t: TowerKey, form: &PlacedForm, rig: &[RigEnvelope], kit: &Kit) -> Result<TowerStoneSpec> {
    stone_spec_with(t, form, rig, &SpecValues::from_kit(t, kit)?)
}

/// `t`'s stone spec from its placed form, the rig's envelopes and the values read for it (an error when they are
/// another tower's).
pub fn stone_spec_with(
    t: TowerKey,
    form: &PlacedForm,
    rig: &[RigEnvelope],
    values: &SpecValues,
) -> Result<TowerStoneSpec> {
    let (bands, proud, zones) = match (t, &values.tower) {
        (TowerKey::Needle, TowerValues::Needle(v)) => (Vec::new(), needle::proud(form, v)?, Vec::new()),
        (TowerKey::Gust, TowerValues::Gust(v)) => {
            let mut proud = vec![collar(form)];
            proud.extend(gust::pilasters(form, rig, v)?);
            (gust::band_tops(form), proud, gust::zones(v))
        }
        (TowerKey::SkyGate, TowerValues::SkyGate(v)) => {
            let mut proud = vec![collar(form)];
            proud.extend(skygate::pilasters(form, rig, v)?);
            (skygate::band_tops(form, &values.face)?, proud, Vec::new())
        }
        (t, _) => {
            return Err(TowersError::value(format!(
                "stone_spec: {}'s values are another tower's",
                t.key()
            )));
        }
    };
    let spec = TowerStoneSpec {
        key: t,
        form: form.clone(),
        bands,
        collar: Some(form.collar),
        proud,
        zones,
        kit: values.face,
    };
    checked(&spec)?;
    Ok(spec)
}

/// The checks `seoul_towerkit_spec` makes on construction (`Proud`, `Zone` and `TowerSpec.__post_init__`): each range
/// below its top, the bands ascending, the zones ascending and apart.
fn checked(spec: &TowerStoneSpec) -> Result<()> {
    let fail = |what: String| Err(TowersError::value(format!("seoul_towerkit_spec.{what}")));
    let ranges = spec.proud.iter().map(|p| ("Proud", p.z0, p.z1));
    let ranges = ranges.chain(spec.zones.iter().map(|z| ("Zone", z.z0, z.z1)));
    for (label, z0, z1) in ranges.chain(spec.collar.map(|(z0, z1)| ("TowerSpec collar", z0, z1))) {
        // Python's `not z0 < z1`: NaN fails too.
        if z0.partial_cmp(&z1) != Some(Ordering::Less) {
            return fail(format!("{label}: z0 {z0:?} isn't below z1 {z1:?}"));
        }
    }
    if spec.bands.windows(2).any(|w| w[1] < w[0]) {
        return fail(format!("TowerSpec: bands {:?} aren't ascending", spec.bands));
    }
    if spec.zones.windows(2).any(|w| w[1].z0 < w[0].z1) {
        return fail(format!("TowerSpec: zones {:?} aren't ascending and apart", spec.zones));
    }
    Ok(())
}
