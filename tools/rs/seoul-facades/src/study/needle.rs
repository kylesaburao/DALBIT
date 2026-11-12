//! Ports `buildNeedle` (html lines 867 to 1023): NEEDLE's twenty courses of stone piers feathering at each pagoda tier,
//! its fins (the drum-side one stopping over the stadium's envelope on a feathered foot), crown octagons, finial, seal
//! and base collar (wave 1, package F5), in the study's order and with its every draw.
//!
//! - `shaft`: the taper, the zones, the plant floors and pagoda tiers, a course's and a face's measures.
//! - `course`: one course: glass, spandrel, piers, brackets, corner lines, louvres, planting, band and seal.
//! - `bays`: the bays between piers: ajasal, loggias and the fine verticals with their per-zone choices (`FD`).
//! - `fin`: a main face's buttress fin over one course, and the wedge, flanks and joints the foot shares.
//! - `foot`: the drum-side fin's keel and feathered foot.
//! - `crown`: the crown's tiers, the finial and the base collar.
//! - `sites`: the html line of each drawing call, for the pieces' tags.
//!
//! The study's `T.accent = 'abronze'` (line 868) is not ported: no geometry reads it, and the `sig_*` material keys
//! carry the signature metal.

mod bays;
mod course;
mod crown;
mod fin;
mod foot;
mod shaft;
pub mod sites;

use super::Tower;
use super::poly::chamfer_rect;
use super::rng::Lcg;
use super::site::{SiteData, SiteEnv, StadiumBay, stadium_bay};
use crate::Result;
use crate::names::{Builder, StudyTower};

/// The base plan's side (html line 875, `chamferRect(550, ...)`): the collar's polygon and the one the drum-side face
/// is found on.
const BASE_SIDE: f64 = 550.0;
/// The base plan's chamfer share (html line 875, `0.15`).
const BASE_SHARE: f64 = 0.15;

/// Where the drum-side fin's foot stands (the study's `T.finFoot`, which its export writes as `meta.finFoot`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FinFoot {
    /// `level`: the foot's level, 35 over the envelope's top rounded up to 5 (`yF`).
    pub level: f64,
    /// `envelopeTop`: the envelope's top under the foot's lowest tier (`et`).
    pub envelope_top: f64,
}

/// What the build carries across courses.
struct State<'a> {
    /// `FD`: the fine verticals' choices per bay and zone.
    fine: bays::FineBays,
    /// `DF`: the index of the base plan's drum-side face.
    drum_face: usize,
    /// `NE`: NEEDLE's site and the stadium's envelope.
    env: SiteEnv<'a>,
    /// `T.finFoot`, once the foot is drawn.
    foot: Option<FinFoot>,
}

/// `buildNeedle(T)`: NEEDLE drawn into `t`, drawing from `rng` (NEEDLE's start seed), on its site and the stadium's
/// envelope from `data` (the study's `SITES` and `STADIUM`). Returns the collar's bay (`T.collarBay`) and the fin's
/// foot (`T.finFoot`), which the study sets on the drum side's second course.
pub fn build_needle(t: &mut Tower, rng: &mut Lcg, data: &SiteData) -> Result<(StadiumBay, Option<FinFoot>)> {
    t.cursor.set_builder(Builder::Needle);
    let base = chamfer_rect(BASE_SIDE, BASE_SIDE, BASE_SHARE, shaft::NO_TURN);
    let mut st = State {
        fine: bays::FineBays::default(),
        drum_face: stadium_bay(data, StudyTower::Needle, &base)?.i,
        env: SiteEnv::new(data, StudyTower::Needle)?,
        foot: None,
    };
    for k in 0..shaft::COURSES {
        course::draw_course(t, rng, &mut st, k)?;
    }
    let bay = crown::draw_top(t, rng, data, &base)?;
    Ok((bay, st.foot))
}
