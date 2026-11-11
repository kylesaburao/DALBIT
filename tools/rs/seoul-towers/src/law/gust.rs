//! 바람 GUST's form law (`studio/context/seoul_tower_gust.py`, brief 60 item 6): four chamfered blocks, each turned
//! `TURN_STEP` anticlockwise on the one below, block 1's long side across the bearing; block 4 from MOONLIGHT's
//! junction storey's foot (Plan's `Z_DECK_BOT` above the street) to the archive's 900 m.

use geom::Vec2;
use seoul_core::consts::stadium::DRUM_TOP;
use seoul_core::facts::form::Block;

use crate::form_query::Form;
use seoul_core::pyround;
use serde::{Deserialize, Serialize};

use crate::error::Result;
use crate::kit_form::chamfered;
use crate::place::FACADE_DIGITS;

/// `TOP_M` (`seoul_tower_gust.py`, item 4): GUST's archive top, metres.
/// Python: `seoul_tower_gust.py:155`.
pub const TOP_M: f64 = 900.0;
/// `CHAMFER`: chamfered 15%.
/// Python: `seoul_tower_gust.py:156`.
pub const CHAMFER: f64 = 0.15;
/// `TURN_STEP`: each block turns this much further, degrees anticlockwise.
/// Python: `seoul_tower_gust.py:157`.
pub const TURN_STEP: f64 = 30.0;
/// `TANGENT`: block 1's long side runs a quarter turn from the bearing.
/// Python: `seoul_tower_gust.py:158`.
pub const TANGENT: f64 = 90.0;
/// `BLOCK1_TOP`: block 1 from the street to here.
/// Python: `seoul_tower_gust.py:159`.
pub const BLOCK1_TOP: f64 = 680.0;
/// `BLOCK2_TOP`: block 2 to here.
/// Python: `seoul_tower_gust.py:160`.
pub const BLOCK2_TOP: f64 = 1340.0;
/// `SIZES`: (long, short) per block.
/// Python: `seoul_tower_gust.py:161`.
pub const SIZES: [(f64, f64); 4] = [(560.0, 430.0), (530.0, 410.0), (495.0, 385.0), (445.0, 340.0)];
/// `STREET`.
/// Python: `seoul_tower_gust.py:167`.
pub const STREET: f64 = 0.0;
/// Plan's `Z_DECK_BOT` scalar (`_P["Z_DECK_BOT"]`, context_plan's `plan_scalars`, read through the datum).
/// Python: `seoul_tower_gust.py:163`.
pub const Z_DECK_BOT: &str = "Z_DECK_BOT";
/// Block 3's turn in steps (`2 * TURN_STEP`).
/// Python: `seoul_tower_gust.py:202`.
const BLOCK3_STEPS: f64 = 2.0;
/// Block 4's turn in steps (`3 * TURN_STEP`).
/// Python: `seoul_tower_gust.py:203`.
const BLOCK4_STEPS: f64 = 3.0;

/// `BlockSpec`: one block's size, heights and turn.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct GustBlock {
    /// The long side, tangential on block 1.
    pub w: f64,
    /// The short side.
    pub d: f64,
    /// The foot.
    pub z0: f64,
    /// The top.
    pub z1: f64,
    /// Degrees anticlockwise from block 1's yaw.
    pub turn: f64,
}

/// GUST's law: its blocks (`SPEC.blocks`) and its collar's top.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct GustLaw {
    /// The four blocks, bottom up.
    pub blocks: Vec<GustBlock>,
    /// `COLLAR_TOP = _studs(dims.DRUM_TOP)` (rounded to `FACADE_DIGITS`).
    pub collar_top: f64,
}

/// `_studs(m)`: `round(m / M_PER_STUD, FACADE_DIGITS)`.
fn studs(m: f64, m_per_stud: f64) -> f64 {
    pyround(m / m_per_stud, FACADE_DIGITS)
}

impl GustLaw {
    /// The law at a frame's scale: `M_PER_STUD`, `GROUND_Z` (context_plan; the street is `-GROUND_Z` above MOONLIGHT's
    /// datum) and Plan's `Z_DECK_BOT` (the junction's foot, `JUNCTION_Z0 = _STREET + _P["Z_DECK_BOT"]`).
    #[must_use]
    pub fn new(m_per_stud: f64, ground_z: f64, z_deck_bot: f64) -> Self {
        let street = -ground_z;
        let junction_z0 = street + z_deck_bot;
        let [(w1, d1), (w2, d2), (w3, d3), (w4, d4)] = SIZES;
        let blocks = vec![
            GustBlock {
                w: w1,
                d: d1,
                z0: STREET,
                z1: BLOCK1_TOP,
                turn: 0.0,
            },
            GustBlock {
                w: w2,
                d: d2,
                z0: BLOCK1_TOP,
                z1: BLOCK2_TOP,
                turn: TURN_STEP,
            },
            GustBlock {
                w: w3,
                d: d3,
                z0: BLOCK2_TOP,
                z1: junction_z0,
                turn: BLOCK3_STEPS * TURN_STEP,
            },
            GustBlock {
                w: w4,
                d: d4,
                z0: junction_z0,
                z1: studs(TOP_M, m_per_stud),
                turn: BLOCK4_STEPS * TURN_STEP,
            },
        ];
        Self {
            blocks,
            collar_top: studs(DRUM_TOP, m_per_stud),
        }
    }

    /// `form_at(centre, bearing_deg)`: each block's `shape_of` (turned `bearing + TANGENT + turn`) as a prism.
    pub fn form_at(&self, centre: Vec2, bearing_deg: f64) -> Result<Form> {
        let blocks = self
            .blocks
            .iter()
            .map(|b| {
                let sh = chamfered(centre, b.w, b.d, CHAMFER, bearing_deg + TANGENT + b.turn)?;
                Ok(Block {
                    bottom: sh.clone(),
                    top: sh,
                    z0: b.z0,
                    z1: b.z1,
                })
            })
            .collect::<Result<Vec<_>>>()?;
        Ok(Form { blocks })
    }

    /// The collar's (z0, z1): `(STREET, SPEC.collar_top)`.
    #[must_use]
    pub fn collar(&self) -> (f64, f64) {
        (STREET, self.collar_top)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_blocks_and_the_rounded_heights() {
        let law = GustLaw::new(0.3, -2000.0, -12.0);
        assert_eq!(law.collar(), (0.0, 67.0));
        assert_eq!(law.blocks[2].z1, 1988.0);
        assert_eq!(law.blocks[3].z0, 1988.0);
        assert_eq!(law.blocks[3].z1, 3000.0);
        assert_eq!(law.blocks[3].turn, 90.0);
        let form = law.form_at(Vec2::ZERO, 0.0).unwrap();
        assert_eq!(form.blocks.len(), 4);
        assert_eq!(form.outlines_at(BLOCK1_TOP).len(), 1);
    }
}
