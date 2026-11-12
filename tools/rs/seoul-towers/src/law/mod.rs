//! Each tower's form law: how its module builds its form about a centre for a bearing (`build_form` /
//! `form_at`), and its collar's heights. [`FormLaw`] is the form node's law input, one variant per tower module.

pub mod gust;
pub mod needle;
pub mod skygate;

use crate::form_query::Form;
use geom::Vec2;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::frames::Frames;
use serde::{Deserialize, Serialize};

use crate::error::Result;
use gust::GustLaw;
use needle::NeedleLaw;
use skygate::SkyGateLaw;

/// A tower's form law.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub enum FormLaw {
    /// `seoul_tower_needle`.
    Needle(NeedleLaw),
    /// `seoul_tower_gust`.
    Gust(GustLaw),
    /// `seoul_tower_skygate`.
    SkyGate(SkyGateLaw),
}

/// What the laws read from the plan's context.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LawContext {
    /// The plan frame (`M_PER_STUD`, the root).
    pub frame: Frames,
    /// context_plan's `GROUND_Z` (the street's world height).
    pub ground_z: f64,
    /// Plan's `Z_DECK_BOT` (MOONLIGHT's deck bottom above its datum).
    pub z_deck_bot: f64,
    /// The arrival's plan direction, `seoul_towers_drum_line.archive_dir(ctx, dims.ARRIVAL[1])`.
    pub arrival_dir_deg: f64,
}

impl FormLaw {
    /// The law of `key`'s module in `cx`.
    #[must_use]
    pub fn of(key: TowerKey, cx: &LawContext) -> Self {
        match key {
            TowerKey::Needle => Self::Needle(NeedleLaw::new(cx.frame.m_per_stud)),
            TowerKey::Gust => Self::Gust(GustLaw::new(cx.frame.m_per_stud, cx.ground_z, cx.z_deck_bot)),
            TowerKey::SkyGate => Self::SkyGate(SkyGateLaw::new(&cx.frame, cx.arrival_dir_deg)),
        }
    }

    /// The tower this law builds.
    #[must_use]
    pub fn key(&self) -> TowerKey {
        match self {
            Self::Needle(_) => TowerKey::Needle,
            Self::Gust(_) => TowerKey::Gust,
            Self::SkyGate(_) => TowerKey::SkyGate,
        }
    }

    /// The form about `centre`, turned for `bearing_deg`.
    pub fn form_at(&self, centre: Vec2, bearing_deg: f64) -> Result<Form> {
        match self {
            Self::Needle(law) => law.form_at(centre, bearing_deg),
            Self::Gust(law) => law.form_at(centre, bearing_deg),
            Self::SkyGate(law) => law.form_at(centre, bearing_deg),
        }
    }

    /// The collar's (z0, z1) (`TowerSpec.collar`).
    #[must_use]
    pub fn collar(&self) -> (f64, f64) {
        match self {
            Self::Needle(law) => law.collar(),
            Self::Gust(law) => law.collar(),
            Self::SkyGate(law) => law.collar(),
        }
    }
}
