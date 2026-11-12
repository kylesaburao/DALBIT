//! The lit rooms on one glass face: where the study's lit-room texture shows its lit rectangles on a glass side face, as
//! the face's texture coordinates and the texture's sampling place them (the plan's section 6 item 1). Line numbers are
//! to the spec at main eeda0bd9d (sha256 `9f20ee01...`), whose `litCells` (line 1064) and `litTexture` (1077) split
//! the drawing that [`super::lit_textures`] ports from the painting this module maps. Its oracle is
//! `tests/fixtures/rooms_faces.json`, from `oracle/rooms_ref.js`.
//!
//! - **The face's texture coordinates** (`prism`, lines 284 to 296): at `s` studs along the bottom edge from its first
//!   point and height `y`, `u = uo + (run + s) * us` and `v = y * UVV + vo`, with `UVV` one cell per floor
//!   ([`F`](crate::study::poly::F)). `us` is the face's room width, so a cell is `1 / (N * us)` studs wide.
//! - **The texture** (`litTexture`, lines 1077 to 1092): a canvas of [`N`] x [`N`] cells of [`PX`] pixels, each lit cell
//!   painted at `x = c * px + 1`, `y = r * px + 1 + blind`, `px - 1` wide and `px - 2 - blind` high, on black.
//! - **The sampling** (lines 1089 and 1520): the texture repeats every whole unit of u and v (`RepeatWrapping`), and with
//!   `flipY` canvas pixel `(x, y)` is texture `(x / W, 1 - y / W)`, `W` the canvas side: row 0 is the top, so a cell's
//!   blind hangs from the top of its lit area and rows run downward as `y` rises.
//!
//! [`GlassFace`] is one vertical glass side face, which every glass prism draws (each passes `pb` and `pt` the same).
//! `collarGlass` (line 420) draws its junction bay as three such faces, each with the bay face's `uo`, `us` and `vo` and
//! the run at its own first point.

use super::{N, RoomGrid};
use crate::names::Mat;
use crate::study::jsmath::js_hypot;
use crate::study::prism::uvv;
use crate::{FacadeError, Result};

/// A cell's side in canvas pixels (html line 1078, `px = 8`).
const PX: f64 = 8.0;
/// A lit area's inset from its cell's left edge and from its top (or its blind's foot), in pixels (html line 1090,
/// `c * px + 1`, `r * px + 1 + blind`).
const LIT_INSET: f64 = 1.0;
/// The pixels a lit area is short of its cell's width (html line 1090, `px - 1`).
const LIT_W_SHORT: f64 = 1.0;
/// The pixels a lit area is short of its cell's height, before its blind (html line 1090, `px - 2 - blind`).
const LIT_H_SHORT: f64 = 2.0;

/// The canvas side in pixels (html line 1078, `cv.width = cv.height = N * px`).
fn canvas() -> f64 {
    N as f64 * PX
}

/// A glass face's texture: one of the three lit-room textures, the face's glass key.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, serde::Serialize, serde::Deserialize)]
pub enum GlassTex {
    /// `glass0`, over `LIT[0]`.
    Glass0,
    /// `glass1`, over `LIT[1]`.
    Glass1,
    /// `glass2`, over `LIT[2]`.
    Glass2,
}

impl GlassTex {
    /// The three, in the textures' order.
    pub const ALL: [GlassTex; 3] = [GlassTex::Glass0, GlassTex::Glass1, GlassTex::Glass2];

    /// Its index into [`super::LIT`] and the grids.
    pub const fn index(self) -> usize {
        self as usize
    }

    /// Its glass key.
    pub const fn mat(self) -> Mat {
        match self {
            GlassTex::Glass0 => Mat::Glass0,
            GlassTex::Glass1 => Mat::Glass1,
            GlassTex::Glass2 => Mat::Glass2,
        }
    }

    /// The texture of glass key `mat`, or [`FacadeError::UnknownKey`] for a key that isn't one of the three.
    pub fn from_mat(mat: Mat) -> Result<Self> {
        Self::ALL
            .into_iter()
            .find(|tex| tex.mat() == mat)
            .ok_or_else(|| FacadeError::UnknownKey {
                table: stringify!(GlassTex),
                key: mat.as_str().to_owned(),
            })
    }

    /// The texture at `index` (0 to 2), or `None`.
    pub fn from_index(index: usize) -> Option<Self> {
        Self::ALL.get(index).copied()
    }
}

/// One glass side face as `prism` draws it (html lines 289 to 296), in the study's frame: vertical, from the bottom
/// edge `a` to `b` (plan points `[x, z]`) between heights `y0` and `y1`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct GlassFace {
    /// The bottom edge's first point, where `s` is 0.
    pub a: [f64; 2],
    /// The bottom edge's second point.
    pub b: [f64; 2],
    /// The bottom.
    pub y0: f64,
    /// The top.
    pub y1: f64,
    /// Its texture (the first draw).
    pub tex: GlassTex,
    /// The u offset (the second draw).
    pub uo: f64,
    /// The u per stud along the edge, above 0: `UVU * (0.8 + rnd() * 0.5)` (the third draw).
    pub us: f64,
    /// The v offset, a whole number of cells (the fourth draw).
    pub vo: f64,
    /// The run at `a`: the prism's bottom edge lengths before this face, in studs (in `collarGlass`'s bay, plus the
    /// segment's start along the bay face).
    pub run: f64,
}

/// One lit room on a glass face: the part of a lit cell's lit rectangle the face shows, clipped to the face.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RoomRect {
    /// The face's texture.
    pub tex: GlassTex,
    /// The tone, an index into the texture's [`super::LitSpec::tones`].
    pub tone: usize,
    /// The cell's blind in pixels (0 for none), already left out of the rectangle.
    pub blind: u8,
    /// Its extent along the bottom edge, in studs from `a`: from, to.
    pub s: [f64; 2],
    /// Its extent in height: bottom, top.
    pub y: [f64; 2],
    /// Its corners in the study's frame `[x, y, z]`: bottom at `s[0]`, bottom at `s[1]`, top at `s[1]`, top at `s[0]`
    /// (`prism`'s quad order).
    pub corners: [[f64; 3]; 4],
}

/// The lit rooms `face` shows of its texture's grid in `grids` (from [`super::lit_textures`]), each lit rectangle cut
/// by the face's edges clipped to it; a rectangle the face doesn't cover with some area is not a room. The rooms come
/// bottom row first, and along the bottom edge from `a` within a row.
pub fn face_rooms(face: &GlassFace, grids: &[RoomGrid; 3]) -> Vec<RoomRect> {
    let grid = &grids[face.tex.index()];
    let len = js_hypot(&[face.b[0] - face.a[0], face.b[1] - face.a[1]]);
    let w = canvas();
    // the face's span in canvas pixels, unwrapped: x rises along the edge, y falls as the face rises (flipY)
    let px_x = |s: f64| (face.uo + (face.run + s) * face.us) * w;
    let px_y = |y: f64| (1.0 - (y * uvv() + face.vo)) * w;
    let s_of = |x: f64| (x / w - face.uo) / face.us - face.run;
    let y_of = |py: f64| (1.0 - py / w - face.vo) / uvv();
    let cols = cell_span(px_x(0.0), px_x(len));
    let rows = cell_span(px_y(face.y1), px_y(face.y0));
    let mut out = Vec::new();
    for gr in rows.rev() {
        for gc in cols.clone() {
            let Some(room) = grid.get(wrap(gr), wrap(gc)) else {
                continue;
            };
            let (left, top) = (
                gc as f64 * PX + LIT_INSET,
                gr as f64 * PX + LIT_INSET + f64::from(room.blind),
            );
            let (right, foot) = (left + PX - LIT_W_SHORT, top + PX - LIT_H_SHORT - f64::from(room.blind));
            let s = [s_of(left).max(0.0), s_of(right).min(len)];
            let y = [y_of(foot).max(face.y0), y_of(top).min(face.y1)];
            if !(s[1] > s[0] && y[1] > y[0]) {
                continue;
            }
            let at = |s: f64, y: f64| {
                let t = s / len;
                [
                    face.a[0] + (face.b[0] - face.a[0]) * t,
                    y,
                    face.a[1] + (face.b[1] - face.a[1]) * t,
                ]
            };
            out.push(RoomRect {
                tex: face.tex,
                tone: room.tone,
                blind: room.blind,
                s,
                y,
                corners: [at(s[0], y[0]), at(s[1], y[0]), at(s[1], y[1]), at(s[0], y[1])],
            });
        }
    }
    out
}

/// The whole cells (unwrapped) a span of canvas pixels from `lo` to `hi` meets.
fn cell_span(lo: f64, hi: f64) -> std::ops::RangeInclusive<i64> {
    ((lo / PX).floor() as i64)..=((hi / PX).floor() as i64)
}

/// An unwrapped cell index's place on the grid (`RepeatWrapping`).
fn wrap(cell: i64) -> usize {
    cell.rem_euclid(N as i64) as usize
}
