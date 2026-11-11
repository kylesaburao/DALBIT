//! A tower's placed form (`seoul.towers.form.<Tower>`): its law placed on its slid pad against the drum's joint line
//! with the collar meeting it (`seoul_towerkit_form.place_on_pad`, `MEETS_COLLAR`), the form rebuilt there by the law
//! (not the origin form moved: the floats differ), its collar's heights and its meeting outlines
//! (`meeting_outlines(form, MEETS_COLLAR)`, one per block at grade).

use geom::Vec2;
use seoul_core::consts::seat::set;
use seoul_core::facts::form::PlacedForm;
use seoul_core::frames::Frames;

use crate::error::Result;
use crate::joint_line::JointLine;
use crate::kit_form::{Meets, meeting_outlines};
use crate::law::FormLaw;
use crate::place::{PlaceEnv, archive_centre, place_on_pad};

/// `ORIGIN`: `build_form`'s centre, which `place_on_pad` translates.
/// Python: `seoul_tower_needle.py:96, seoul_tower_gust.py:169, seoul_tower_skygate.py:204`.
pub const ORIGIN: Vec2 = Vec2::ZERO;

/// What a form reads: the frame, the joint line, Kit's `COLLAR_PROUD` and `SEAM_W`, the pad's base ring (archive
/// metres) and the tower's law.
#[derive(Clone, Copy, Debug)]
pub struct FormInputs<'a> {
    /// The plan frame.
    pub ctx: &'a Frames,
    /// The drum's joint line.
    pub line: &'a JointLine,
    /// Kit's `SeoulTowerKit.COLLAR_PROUD`.
    pub collar_proud: f64,
    /// Kit's `Detail.SEAM_W`.
    pub seam_w: f64,
    /// The pad's archive mass's first ring (`rings_m[0]`).
    pub pad_base_m: &'a [[f64; 3]],
    /// The tower's law.
    pub law: &'a FormLaw,
}

/// The tower placed (module doc).
pub fn placed_form(inputs: &FormInputs<'_>) -> Result<PlacedForm> {
    let env = PlaceEnv {
        ctx: inputs.ctx,
        line: inputs.line,
        collar_proud: inputs.collar_proud,
        set: set(inputs.seam_w),
    };
    let pad = archive_centre(inputs.ctx, inputs.pad_base_m)?;
    let law = inputs.law;
    let (centre, bearing_deg) = place_on_pad(&env, pad, |b| law.form_at(ORIGIN, b), Meets::Collar)?;
    let form = law.form_at(centre, bearing_deg)?;
    let collar_outline = meeting_outlines(&form, Meets::Collar, inputs.collar_proud)?;
    Ok(PlacedForm {
        centre,
        bearing_deg,
        blocks: form.blocks,
        collar: law.collar(),
        collar_outline,
    })
}
