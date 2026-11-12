//! A white show strip as its builder places it ([`StripFact`], `seoul_stadium_wall_strips.Strip` with its run): the
//! wall's and forks' nodes export them, and the show-run nodes write each run in sample order.

use geom::Vec3;
use serde::{Deserialize, Serialize};

/// A writer box's arguments (`seoul_stadium_drum.BoxArgs`, `seoul_stadium_drum.py:92`): plan studs and degrees.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct BoxArgs {
    /// `cx, cy, cz`.
    pub centre: Vec3,
    /// `sx, sy, sz`.
    pub size: Vec3,
    /// `yaw, pitch, roll`.
    pub angles: [f64; 3],
}

/// A strip's place in its run (`Strip.key`, `seoul_stadium_wall_strips.py:45-47`): clockwise degrees from the run's
/// start, then its centre's z, then its builder's order at one place.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct StripKey {
    /// The clockwise place.
    pub place: f64,
    /// The z.
    pub z: f64,
    /// The builder's order.
    pub sub: u32,
}

/// One strip (`Strips.add` and `add_arch`, `seoul_stadium_wall_strips.py:85-97`): its role (a show-run role name),
/// its run's number (a drum sector, or 1 for the arch's one run), its key and its box.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct StripFact {
    /// The role.
    pub role: String,
    /// The run's number, from 1.
    pub run: u32,
    /// Its place in the run.
    pub key: StripKey,
    /// Its box (`Strip.box`).
    pub box_args: BoxArgs,
}

/// A node's strips.
pub type Strips = Vec<StripFact>;
