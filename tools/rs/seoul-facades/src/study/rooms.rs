//! Ports `litCells` (html lines 1064 to 1076, which `litTexture` at line 1077 calls) and the three `litTexture` calls
//! (`LIT`, lines 1094 to 1098): the lit-room cell grids, each cell lit or not with its tone and its blind, which draw
//! from the random sequence before any tower. Its oracle is `tests/fixtures/rooms.json`. [`faces`] maps the grids onto
//! the glass faces.

pub mod faces;

use super::jsmath::js_pow;
use super::rng::Lcg;

/// A grid's rows and columns (html line 1065, `var N = 256`).
pub const N: usize = 256;
/// The chance that a lit cell's right neighbour is lit too (html line 1069, `rnd() < 0.55`).
const RUN_ON: f64 = 0.55;
/// The power on a row's draw for its chance to start a lit run (html line 1067, `Math.pow(rnd(), 2.2)`).
const ROW_POWER: f64 = 2.2;
/// The power on a cell's draw for its tone (html line 1071, `Math.pow(rnd(), 1.6)`).
const TONE_POWER: f64 = 1.6;
/// The chance a lit cell has a blind (html line 1072, `rnd() < 0.35`).
const BLIND_CHANCE: f64 = 0.35;
/// The least blind, in a cell's pixels (html line 1072, `2 + ...`).
const BLIND_MIN: u8 = 2;
/// The number of blind depths above the least (html line 1072, `Math.floor(rnd() * 3)`).
const BLIND_DEPTHS: f64 = 3.0;

/// One `litTexture` call's arguments: the row chance's base and span, and the tones (html lines 1095 to 1097).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LitSpec {
    /// The least chance a row starts a lit run.
    pub base: f64,
    /// The chance's range above `base`.
    pub span: f64,
    /// The tones a lit cell takes, as the study's hex colours.
    pub tones: [&'static str; 5],
}

/// The three calls, busier and warmer low down, sparser and paler toward the top (html lines 1094 to 1098).
pub const LIT: [LitSpec; 3] = [
    LitSpec {
        base: 0.04,
        span: 0.44,
        tones: ["#ffc27a", "#ffd49c", "#f0a85e", "#9a6e40", "#e6c8a0"],
    },
    LitSpec {
        base: 0.03,
        span: 0.34,
        tones: ["#ffc884", "#ffdcae", "#f2b26a", "#9a6e40", "#cfd6e2"],
    },
    LitSpec {
        base: 0.02,
        span: 0.25,
        tones: ["#ffd9a8", "#fff0d8", "#cfd6e2", "#8a7458", "#e2e8f2"],
    },
];

/// A lit cell.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Room {
    /// Its tone, an index into its grid's [`LitSpec::tones`].
    pub tone: usize,
    /// Its blind, in the cell's pixels: 0 for none, else 2 to 4.
    pub blind: u8,
}

/// One texture's cells, row-major: row `r` and column `c` as `litTexture` draws them.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RoomGrid {
    /// [`N`] x [`N`] cells, each `None` when unlit.
    pub cells: Vec<Option<Room>>,
}

impl RoomGrid {
    /// The cell at row `r`, column `c`, or `None` when unlit or outside the grid.
    pub fn get(&self, r: usize, c: usize) -> Option<Room> {
        if c >= N {
            return None;
        }
        self.cells.get(r * N + c).copied().flatten()
    }
}

/// `litCells(base, span, nTones)`'s cells, drawing from `rng`.
fn lit_texture(rng: &mut Lcg, spec: &LitSpec) -> RoomGrid {
    let tones = spec.tones.len() as f64;
    let mut cells = Vec::with_capacity(N * N);
    for _ in 0..N {
        let row_p = spec.base + spec.span * js_pow(rng.rnd(), ROW_POWER);
        let mut on = false;
        for _ in 0..N {
            on = if on { rng.rnd() < RUN_ON } else { rng.rnd() < row_p };
            if !on {
                cells.push(None);
                continue;
            }
            let tone = (js_pow(rng.rnd(), TONE_POWER) * tones).floor() as usize;
            let blind = if rng.rnd() < BLIND_CHANCE {
                BLIND_MIN + (rng.rnd() * BLIND_DEPTHS).floor() as u8
            } else {
                0
            };
            cells.push(Some(Room { tone, blind }));
        }
    }
    RoomGrid { cells }
}

/// The three `litTexture` calls' `litCells` in order ([`LIT`]), drawing from `rng` (the study's first draws).
pub fn lit_textures(rng: &mut Lcg) -> [RoomGrid; 3] {
    LIT.map(|spec| lit_texture(rng, &spec))
}
