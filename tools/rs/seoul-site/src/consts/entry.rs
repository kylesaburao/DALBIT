//! `studio/context/seoul_landscape_entry.py`'s values ([`ENTRY_PY`]): the wordmark's glyph cells and strokes
//! ([`LATIN`], [`HANGUL`], [`WORDMARK`]), the totem's lines ([`TOTEM_LINES`]) and the multiples its layout is written
//! in.

use seoul_core::facts::tower_key::TowerKey;

use crate::consts::{PyNumber, py};

/// The file.
pub const ENTRY_PY: &str = "studio/context/seoul_landscape_entry.py";

/// `LATIN_W` (`seoul_landscape_entry.py:121`): a Latin glyph's cell width, glyph units.
pub const LATIN_W: f64 = 4.0;
/// `LATIN_H` (`seoul_landscape_entry.py:121`): its height.
pub const LATIN_H: f64 = 6.0;
/// `HANGUL_W` (`seoul_landscape_entry.py:121`): a Hangul glyph's square cell.
pub const HANGUL_W: f64 = 8.0;
/// `GLYPH_GAP` (`seoul_landscape_entry.py:121`): the gap between glyphs, glyph units.
pub const GLYPH_GAP: f64 = 1.5;

/// The values, for the drift test.
pub const NUMBERS: [PyNumber; 4] = [
    py("LATIN_W", 121, LATIN_W),
    py("LATIN_H", 121, LATIN_H),
    py("HANGUL_W", 121, HANGUL_W),
    py("GLYPH_GAP", 121, GLYPH_GAP),
];

/// The wordmark plate's margin round the glyphs and between their rows, in glyph units (`pad = 2 * u`,
/// `seoul_landscape_entry.py:134`).
pub const PLATE_PAD_GLYPHS: f64 = 2.0;
/// The margins the plate's depth holds: before, between and after the two rows (`3 * pad`,
/// `seoul_landscape_entry.py:136`).
pub const PLATE_PADS: f64 = 3.0;
/// The margins the plate's width holds, one each side (`2 * pad`, `seoul_landscape_entry.py:135`).
pub const PLATE_SIDE_PADS: f64 = 2.0;
/// The wordmark plate's set-in from the paving's start, in grid cells (`x0 + GRID / 2`,
/// `seoul_landscape_entry.py:137`).
pub const PLATE_SET_IN_GRIDS: f64 = 0.5;
/// The totem's set-in from the paving's start, in grid cells (`x0 + GRID + ...`, `seoul_landscape_entry.py:172`).
pub const TOTEM_SET_IN_GRIDS: f64 = 1.0;
/// A turn, degrees (`relative`, `seoul_landscape_entry.py:163`: `(bearing - view + 540) % 360 - 180`).
pub const TURN_DEG: f64 = 360.0;
/// Half a turn, degrees.
pub const HALF_TURN_DEG: f64 = 180.0;
/// `relative`'s shift before the wrap, a turn and a half, degrees.
pub const WRAP_SHIFT_DEG: f64 = 540.0;

/// A stroke, `((x0, y0), (x1, y1))` in glyph units on its cell, y up.
pub type Stroke = ((f64, f64), (f64, f64));

/// The Latin glyphs' strokes (`LATIN`, `seoul_landscape_entry.py:92`), on a [`LATIN_W`] x [`LATIN_H`] cell.
pub const LATIN: [(char, &[Stroke]); 7] = [
    (
        'C',
        &[
            ((4.0, 6.0), (0.0, 6.0)),
            ((0.0, 6.0), (0.0, 0.0)),
            ((0.0, 0.0), (4.0, 0.0)),
        ],
    ),
    (
        'O',
        &[
            ((0.0, 0.0), (4.0, 0.0)),
            ((4.0, 0.0), (4.0, 6.0)),
            ((4.0, 6.0), (0.0, 6.0)),
            ((0.0, 6.0), (0.0, 0.0)),
        ],
    ),
    (
        'N',
        &[
            ((0.0, 0.0), (0.0, 6.0)),
            ((0.0, 6.0), (4.0, 0.0)),
            ((4.0, 0.0), (4.0, 6.0)),
        ],
    ),
    ('V', &[((0.0, 6.0), (2.0, 0.0)), ((2.0, 0.0), (4.0, 6.0))]),
    (
        'E',
        &[
            ((4.0, 6.0), (0.0, 6.0)),
            ((0.0, 6.0), (0.0, 0.0)),
            ((0.0, 0.0), (4.0, 0.0)),
            ((0.0, 3.0), (3.0, 3.0)),
        ],
    ),
    (
        'R',
        &[
            ((0.0, 0.0), (0.0, 6.0)),
            ((0.0, 6.0), (4.0, 6.0)),
            ((4.0, 6.0), (4.0, 3.0)),
            ((4.0, 3.0), (0.0, 3.0)),
            ((1.5, 3.0), (4.0, 0.0)),
        ],
    ),
    (
        'G',
        &[
            ((4.0, 6.0), (0.0, 6.0)),
            ((0.0, 6.0), (0.0, 0.0)),
            ((0.0, 0.0), (4.0, 0.0)),
            ((4.0, 0.0), (4.0, 3.0)),
            ((4.0, 3.0), (2.0, 3.0)),
        ],
    ),
];

/// ㅇ, an octagon (`_O`, `seoul_landscape_entry.py:103`), moved by `(dx, dy)` (`_moved`).
const fn o_moved(dx: f64, dy: f64) -> [Stroke; 8] {
    [
        ((1.5 + dx, dy), (3.5 + dx, dy)),
        ((3.5 + dx, dy), (4.5 + dx, 1.0 + dy)),
        ((4.5 + dx, 1.0 + dy), (4.5 + dx, 2.0 + dy)),
        ((4.5 + dx, 2.0 + dy), (3.5 + dx, 3.0 + dy)),
        ((3.5 + dx, 3.0 + dy), (1.5 + dx, 3.0 + dy)),
        ((1.5 + dx, 3.0 + dy), (0.5 + dx, 2.0 + dy)),
        ((0.5 + dx, 2.0 + dy), (0.5 + dx, 1.0 + dy)),
        ((0.5 + dx, 1.0 + dy), (1.5 + dx, dy)),
    ]
}

/// 한's ㅇ (`_moved(_O, 0, 3)`).
const O_HAN: [Stroke; 8] = o_moved(0.0, 3.0);
/// 당's ㅇ (`_moved(_O, 1, 0)`).
const O_DANG: [Stroke; 8] = o_moved(1.0, 0.0);

/// 한's strokes, in the Python's order.
const HAN: [Stroke; 14] = [
    ((1.5, 8.0), (3.5, 8.0)),
    ((0.5, 6.8), (4.5, 6.8)),
    O_HAN[0],
    O_HAN[1],
    O_HAN[2],
    O_HAN[3],
    O_HAN[4],
    O_HAN[5],
    O_HAN[6],
    O_HAN[7],
    ((6.5, 2.5), (6.5, 8.0)),
    ((6.5, 5.2), (8.0, 5.2)),
    ((1.0, 2.0), (1.0, 0.0)),
    ((1.0, 0.0), (8.0, 0.0)),
];
/// 마's strokes.
const MA: [Stroke; 6] = [
    ((0.5, 7.5), (4.5, 7.5)),
    ((4.5, 7.5), (4.5, 1.0)),
    ((4.5, 1.0), (0.5, 1.0)),
    ((0.5, 1.0), (0.5, 7.5)),
    ((6.5, 0.0), (6.5, 8.0)),
    ((6.5, 4.2), (8.0, 4.2)),
];
/// 당's strokes.
const DANG: [Stroke; 13] = [
    ((4.5, 8.0), (0.5, 8.0)),
    ((0.5, 8.0), (0.5, 4.5)),
    ((0.5, 4.5), (4.5, 4.5)),
    ((6.5, 3.8), (6.5, 8.0)),
    ((6.5, 6.0), (8.0, 6.0)),
    O_DANG[0],
    O_DANG[1],
    O_DANG[2],
    O_DANG[3],
    O_DANG[4],
    O_DANG[5],
    O_DANG[6],
    O_DANG[7],
];

/// The Hangul glyphs' strokes (`HANGUL`, `seoul_landscape_entry.py:111`), on a [`HANGUL_W`] square cell.
pub const HANGUL: [(char, &[Stroke]); 3] = [('한', &HAN), ('마', &MA), ('당', &DANG)];

/// One wordmark row: its text, font, cell width and height (glyph units).
#[derive(Clone, Copy, Debug)]
pub struct WordmarkRow {
    /// The text.
    pub text: &'static str,
    /// The font's strokes by glyph.
    pub font: &'static [(char, &'static [Stroke])],
    /// A cell's width.
    pub cell_w: f64,
    /// A cell's height.
    pub cell_h: f64,
}

/// `WORDMARK` (`seoul_landscape_entry.py:124`): 한마당 over CONVERGENCE.
pub const WORDMARK: [WordmarkRow; 2] = [
    WordmarkRow {
        text: "한마당",
        font: &HANGUL,
        cell_w: HANGUL_W,
        cell_h: HANGUL_W,
    },
    WordmarkRow {
        text: "CONVERGENCE",
        font: &LATIN,
        cell_w: LATIN_W,
        cell_h: LATIN_H,
    },
];

/// One totem line: Korean, English, and the tower the name stands for (none: the venue's own, always first; the
/// Python names the tower by its landmark, `needle`, `gust`, `skyGate`).
pub type TotemLine = (&'static str, &'static str, Option<TowerKey>);

/// `TOTEM_LINES` (`seoul_landscape_entry.py:157`).
pub const TOTEM_LINES: [TotemLine; 4] = [
    ("한마당", "CONVERGENCE", None),
    ("바늘", "NEEDLE", Some(TowerKey::Needle)),
    ("바람", "GUST", Some(TowerKey::Gust)),
    ("하늘문", "SKY GATE", Some(TowerKey::SkyGate)),
];
