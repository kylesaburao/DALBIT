//! The painting's spill (brief 67, the user's answer 3 "Hidden tinted lights"; `studio/Workspace.README.lua` section
//! 27 "Light"): a hidden carrier at each of the park's nine spill points, an invisible, non-colliding, shadowless cube
//! (the park lights' carrier finish and flags, `game::park::lights`) with a `Kit.Light.SkySpill` light ([`SPILL_KIND`]:
//! a spot straight down, its face Kit's), off as built, so the night glow wakes it. Each hangs
//! `Kit.Detail.SKY_SPILL_REACH` of the light's Range over the park's floor (the park frame's plate z = 0, the study's
//! 1701 datum; the park's raised lawns stand above it), under the painting's lowest tile, so the Range reaches the
//! floor. The run places them in the glow Model (`page::hooks::Hook::SkyGlow`), where the glow tints them with the
//! night panel.

use geom::Vec3;
use seoul_core::rows::Shape;
use seoul_core::rows::names::LIGHT_KIT;

use super::{TILE_SITE, finish, tag};
use crate::game::park::lights::{CARRIER, CARRIER_FINISH, CARRIER_FLAGS};
use crate::game::{GameLight, GameRow};
use crate::keep::plate::BuildingFrame;
use crate::lower::row::PartRow;
use crate::{FacadeError, Result};

/// The carriers' Kit.Light kind (`Kit.Light.SkySpill`).
pub const SPILL_KIND: &str = "SkySpill";
/// The spill's points on the park.
pub const SPILL_POINTS: usize = 9;
/// The error for a reach that isn't a share of the Range.
const REACH_SHARE: &str = "the spill's reach is not a share of its Range";
/// The error for carriers that would hang at or above the painting's lowest tile.
const ABOVE_TILES: &str = "the spill's carriers would hang above the painting's tiles";

/// Where the carriers go and what hangs them.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SpillInput<'a> {
    /// The park's frame: park-local {x, y} onto the towers' plan, its plate z = 0 the park's floor.
    pub frame: &'a BuildingFrame,
    /// The points, park-local {x, y}.
    pub points: &'a [[f64; 2]; SPILL_POINTS],
    /// `Kit.Light.SkySpill.Range`, studs.
    pub range: f64,
    /// `Kit.Detail.SKY_SPILL_REACH`, a share of the range.
    pub reach: f64,
    /// The painting's lowest tile bottom, in the towers' heights.
    pub under: f64,
}

/// The carriers and their lights (module doc): the lights' `part` indexes the carriers from `first_row` (the carriers'
/// first index in their element's rows); the carriers' tags are the painting's tile site from call `first_call`. A
/// reach outside (0, 1), or a carrier at or above the painting's lowest tile, is an error.
pub fn spill_carriers(
    s: &SpillInput<'_>,
    first_row: usize,
    first_call: usize,
) -> Result<(Vec<GameRow>, Vec<GameLight>)> {
    if !(s.reach > 0.0 && s.reach < 1.0) {
        return Err(FacadeError::Park(REACH_SHARE));
    }
    let z = s.frame.towers_z(s.range * s.reach);
    if z + CARRIER / 2.0 >= s.under {
        return Err(FacadeError::Park(ABOVE_TILES));
    }
    let fin = finish(CARRIER_FINISH)?;
    let (mut rows, mut lights) = (Vec::new(), Vec::new());
    for (k, p) in s.points.iter().enumerate() {
        let at = s.frame.site_point(p[0], p[1]);
        let centre = Vec3::new(at.x, at.y, z);
        lights.push(GameLight {
            class: format!("{LIGHT_KIT}{SPILL_KIND}"),
            part: first_row + k,
            face: String::new(),
            range: 0.0,
            angle: 0.0,
            brightness: 0.0,
            colour: String::new(),
            shadows: false,
            enabled: false,
            at: centre,
        });
        rows.push(GameRow {
            part: PartRow {
                shape: Shape::Box,
                centre,
                size: Vec3::new(CARRIER, CARRIER, CARRIER),
                angles: [0.0; 3],
                finish: fin.clone(),
                tag: tag(TILE_SITE, first_call + k)?,
            },
            flags: CARRIER_FLAGS,
            name: None,
        });
    }
    Ok((rows, lights))
}
