//! Where each tower stands (the plan's section 7): its placed form from `seoul-towers` (the tower's law placed on its
//! slid pad against the drum's joint line) and the study frame's placement from it. The study's +z faces the drum: the
//! turn about Roblox Y is the pad's bearing about the stage's root less [`YAW_FROM_BEARING`], which puts the study's +z
//! at the bearing plus 180, back toward the root (GUST 29.072, SKY GATE -209.037 and NEEDLE -90, the plan's 270).

use std::collections::BTreeMap;

use cache::{Fingerprint, FingerprintBuilder};
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::tower_key::TowerKey;
use seoul_towers::context::TowerContext;
use seoul_towers::form::{FormInputs, placed_form};
use seoul_towers::joint_line::joint_line;
use seoul_towers::law::FormLaw;

use crate::lower::Placement;
use crate::run::error::Result;

/// Degrees between a pad's bearing about the root and the study frame's turn (the plan's section 7: "bearing - 90").
pub const YAW_FROM_BEARING: f64 = 90.0;
/// The fingerprint domain of a placed form.
const FORM_DOMAIN: &str = "seoul-facades.run.form";

/// One tower's placed form and its fingerprint.
#[derive(Clone, Debug)]
pub struct Form {
    /// The form.
    pub form: PlacedForm,
    /// The fingerprint of the form as the run reads it (its encoded bytes).
    pub fingerprint: Fingerprint,
}

/// The study frame's placement of `tower` from its placed form.
pub fn placement(tower: TowerKey, form: &PlacedForm) -> Placement {
    Placement {
        tower,
        centre: [form.centre.x, form.centre.y],
        yaw_deg: form.bearing_deg - YAW_FROM_BEARING,
    }
}

/// Every tower's placed form, from the repo values `cx` holds.
pub fn forms(cx: &TowerContext) -> Result<BTreeMap<TowerKey, Form>> {
    let line = joint_line(&cx.frame, cx.coplanar_set.value);
    let laws = cx.law_context();
    let mut out = BTreeMap::new();
    for key in seoul_towers::towers::ALL {
        let law = FormLaw::of(key, &laws);
        let pad = cx.pad(key)?;
        let form = placed_form(&FormInputs {
            ctx: &cx.frame,
            line: &line,
            collar_proud: cx.collar_proud.value,
            seam_w: cx.seam_w.value,
            pad_base_m: &pad.base_m,
            law: &law,
        })?;
        let bytes = graph::encode(&form)?;
        let fingerprint = FingerprintBuilder::new(FORM_DOMAIN)
            .str(key.key())
            .bytes(bytes.as_bytes())
            .finish();
        out.insert(key, Form { form, fingerprint });
    }
    Ok(out)
}
