//! The stage's facts and the values peers read: [`Interfaces`] (`seoul_stadium.interfaces`, the page's `interfaces`
//! table, `SeoulPlanStadium.luau:9805`), its DJ sets ([`DjSet`], `seoul_stadium_djsets.dj_sets`) and approaches
//! ([`DjApproach`], `approach`), the DJ sets' node fact ([`DjSets`]) and the stage's ([`StageFacts`],
//! `seoul_stadium_stage._build`'s openings). Plan studs and plan degrees.

use geom::{Vec2, Vec3};
use serde::{Deserialize, Serialize};

/// One DJ set's record (`dj_sets`' dict, `seoul_stadium_djsets.py:78-87`; keys `:46-47`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DjSet {
    /// `id`: its house id.
    pub id: String,
    /// `set`: its number, from 1.
    pub set: u32,
    /// `deg`: its archive bearing.
    pub deg: f64,
    /// `yaw`: its plan yaw.
    pub yaw: f64,
    /// `halfDeg`.
    pub half_deg: f64,
    /// `x`: its centre on the stand ring.
    pub x: f64,
    /// `y`.
    pub y: f64,
    /// `djs`: its DJs.
    pub djs: u32,
    /// `stands`: its stands on the ring, left to right as its DJs face outward.
    pub stands: Vec<Vec3>,
}

/// One stand's approach from the step-off (`approach`'s dict, `seoul_stadium_djsets.py:120-133`; keys `:49`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DjApproach {
    /// `set`.
    pub set: u32,
    /// `stand`: from 1.
    pub stand: u32,
    /// `points`: the walk.
    pub points: Vec<Vec3>,
}

/// The values peers read (`seoul_stadium.interfaces`, `seoul_stadium.py:341-372`), every key in its order.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Interfaces {
    /// `washR`.
    pub wash_r: f64,
    /// `washZ0`.
    pub wash_z0: f64,
    /// `washZ1`.
    pub wash_z1: f64,
    /// `drumTop`.
    pub drum_top: f64,
    /// `finR`.
    pub fin_r: f64,
    /// `glazingR`.
    pub glazing_r: f64,
    /// `slabBottom`.
    pub slab_bottom: f64,
    /// `deckTop`.
    pub deck_top: f64,
    /// `deckBottom`.
    pub deck_bottom: f64,
    /// `deckOpeningR`.
    pub deck_opening_r: f64,
    /// `djStandR`.
    pub dj_stand_r: f64,
    /// `stageR`.
    pub stage_r: f64,
    /// `parapetR`.
    pub parapet_r: f64,
    /// `parapetCentreR`.
    pub parapet_centre_r: f64,
    /// `parapetTop`.
    pub parapet_top: f64,
    /// `djSets`.
    pub dj_sets: Vec<DjSet>,
    /// `djWalkR0`.
    pub dj_walk_r0: f64,
    /// `djWalkR1`.
    pub dj_walk_r1: f64,
    /// `djWalkVia`.
    pub dj_walk_via: f64,
    /// `djApproach`: present with the stage's record.
    pub dj_approach: Option<Vec<DjApproach>>,
}

/// The DJ sets' fact (`stadium.dj_sets.main`): the stand ring, the sets with their stands, each set's stand bearings
/// (`stand_degs`, archive degrees) and the approaches from the stage's step-off.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DjSets {
    /// `dj_walk_r`: the stand ring's radius.
    pub walk_r: f64,
    /// `dj_sets`.
    pub sets: Vec<DjSet>,
    /// Per set, `stand_degs`.
    pub bearings: Vec<Vec<f64>>,
    /// `approach`.
    pub approach: Vec<DjApproach>,
}

/// The stage's fact (`seoul_stadium_stage._build`'s openings, `seoul_stadium_stage.py:546-560`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct StageFacts {
    /// `stair`: the stair opening's pieces, plan studs.
    pub stair: Vec<Vec<Vec2>>,
    /// `stepOff`.
    pub step_off: Vec2,
    /// `stepOffYaw`: the open side's outward plan yaw.
    pub step_off_yaw: f64,
    /// The open run of the guard (`_guard_runs`' `open_run`: `a`, `b`).
    pub open_run: [Vec2; 2],
}
