//! Ports `ceilingArt` (html lines 1243 to 1266): the Sky Garden's ceiling painting on the lintel's underside, a 240 x 240
//! grid of tiles in the painting's 13-colour palette, from the study's `CEIL` run-length data (line 1157, cut to
//! `data/ceil.rle`), on one double-sided plane under the lintel (wave 1, package F7).
//!
//! The study paints the tiles into a canvas and maps it onto two triangles; the port returns the grid itself, the
//! palette and the plane's placement and texture mapping as a [`CeilingGrid`]. The run-length data is decoded when the
//! crate compiles, so a file that doesn't fill the grid is a build error and [`ceiling_art`] cannot fail.

/// Tiles per side (html line 1248, `N = 240`).
pub const N: usize = 240;
/// The plane's studs per tile (html line 1259, `S = 1.3`).
pub const STUDS_PER_TILE: f64 = 1.3;
/// The plane's height (html line 1259, `Y = 2556.6`): just under the lintel's glass underside.
pub const PLANE_Y: f64 = 2556.6;
/// The plan coordinate the plane centres on (html line 1260, `120 - q`): the middle of the 240-tile plan.
const PLAN_CENTRE: f64 = 120.0;
/// The plane's two triangles' corners in plan tiles (html line 1260), each as a share of [`N`]: (0, 0), (N, 0), (N, N),
/// then (0, 0), (N, N), (0, N).
const CORNER_SHARES: [[f64; 2]; 6] = [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 0.0], [1.0, 1.0], [0.0, 1.0]];
/// Halves the plan's side for the plane's centre.
const HALF: f64 = 2.0;
/// The world direction in which `u` (plan x) grows (html line 1260: `z = (120 - x) * S`).
pub const U_DIR: [f64; 3] = [0.0, 0.0, -1.0];
/// The world direction in which `v` (plan y) grows (html line 1260: `x = (120 - y) * S`).
pub const V_DIR: [f64; 3] = [-1.0, 0.0, 0.0];
/// The faint seams (html line 1256): every `SEAM_EVERY` tiles from the tenth, along both axes, over a tile's leading edge.
pub const SEAM_EVERY: usize = 10;
/// The seams' black, as an alpha over the tiles (html line 1255, `rgba(0,0,0,0.09)`).
pub const SEAM_ALPHA: f64 = 0.09;
/// A seam's width in tiles (html line 1256): one canvas pixel of a tile's `px = 3` (line 1248).
pub const SEAM_WIDTH: f64 = 1.0 / 3.0;

/// The palette's size: `a` to `m` (html lines 1246 and 1247).
pub const PALETTE_LEN: usize = 13;
/// The paper (html line 1244).
const PAPER: [f64; 3] = [222.0, 225.0, 228.0];
/// The ink (html line 1244, `K`).
const INK: [f64; 3] = [30.0, 32.0, 42.0];
/// The moon (html line 1244).
const MOON: [f64; 3] = [238.0, 206.0, 128.0];
/// The six ink washes' shares of ink over paper (html line 1246, `mix(paper, K, s)`).
const INK_SHARES: [f64; 6] = [0.17, 0.32, 0.47, 0.62, 0.77, 0.92];
/// Indigo (html line 1247).
const INDIGO: [f64; 3] = [152.0, 176.0, 200.0];
/// Ochre (html line 1247).
const OCHRE: [f64; 3] = [208.0, 171.0, 114.0];
/// The halo's share of moon over paper (html line 1247, `mix(paper, moon, 0.55)`).
const HALO_SHARE: f64 = 0.55;
/// The seal's red (html line 1247).
const SEAL: [f64; 3] = [165.0, 75.0, 60.0];
/// The pavilion's brown (html line 1247).
const PAVILION: [f64; 3] = [149.0, 103.0, 72.0];

/// The palette (`pal`, html lines 1246 and 1247): paper, six ink washes, indigo, ochre, moon, halo, seal and pavilion, as
/// the study computes them (unrounded; the canvas fills `Math.round` of each channel, line 1252).
pub const PALETTE: [[f64; 3]; PALETTE_LEN] = [
    PAPER,
    mix(PAPER, INK, INK_SHARES[0]),
    mix(PAPER, INK, INK_SHARES[1]),
    mix(PAPER, INK, INK_SHARES[2]),
    mix(PAPER, INK, INK_SHARES[3]),
    mix(PAPER, INK, INK_SHARES[4]),
    mix(PAPER, INK, INK_SHARES[5]),
    INDIGO,
    OCHRE,
    MOON,
    mix(PAPER, MOON, HALO_SHARE),
    SEAL,
    PAVILION,
];

/// The run-length data (the spec's `var CEIL`).
const CEIL: &str = include_str!("../../data/ceil.rle");
/// The grid's tile count.
const CELLS: usize = N * N;
/// The cut-out letter (html line 1251, `'.'`): a hole in the source plan, painted as paper.
const CUTOUT: u8 = b'.';
/// The first palette letter (html line 1251, `charCodeAt(0) - 97`).
const FIRST: u8 = b'a';
/// The last palette letter (html line 1249's pattern, `[a-m.]`).
const LAST: u8 = b'm';
/// The decimal base of a run's count (html line 1251, `+m[1]`).
const DECIMAL: usize = 10;

/// The tiles' letters in the canvas's row-major order, decoded at compile time.
static TILES: [u8; CELLS] = decode(CEIL.as_bytes());

/// One tile of the painting.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Tile {
    /// A palette colour, by index (`a` is 0, the paper).
    Paint(u8),
    /// A cut-out in the source plan (`.`), painted as paper (palette index 0).
    Cutout,
}

impl Tile {
    /// The palette index the canvas paints it with (html line 1251).
    pub fn palette_index(self) -> usize {
        match self {
            Self::Paint(index) => usize::from(index),
            Self::Cutout => 0,
        }
    }

    /// The data's letter for it (`a` to `m`, or `.`), as the export's rows write it.
    pub fn letter(self) -> char {
        match self {
            Self::Paint(index) => char::from(FIRST + index),
            Self::Cutout => char::from(CUTOUT),
        }
    }

    /// The tile a decoded letter names ([`decode`] keeps only `a` to `m` and `.`).
    fn from_letter(letter: u8) -> Self {
        if letter == CUTOUT {
            Self::Cutout
        } else {
            Self::Paint(letter - FIRST)
        }
    }
}

/// The ceiling painting (`ceilingArt`'s mesh): the tiles, the palette and the plane they are painted on, seen from both
/// sides (html line 1262, `DoubleSide`).
#[derive(Clone, Debug, PartialEq)]
pub struct CeilingGrid {
    /// [`N`] rows of [`N`] tiles in the canvas's order: `rows[0]` is the canvas's top, plan y = N - 1 (v = 1), and each
    /// row runs from plan x = 0 (u = 0).
    pub rows: Vec<Vec<Tile>>,
    /// The palette, [`PALETTE`].
    pub palette: [[f64; 3]; PALETTE_LEN],
    /// The plane's centre, under plan (120, 120).
    pub centre: [f64; 3],
    /// The plane's side in studs (it is square).
    pub size: f64,
    /// The world direction in which `u` grows, [`U_DIR`].
    pub u_dir: [f64; 3],
    /// The world direction in which `v` grows, [`V_DIR`].
    pub v_dir: [f64; 3],
    /// The two triangles' corners, the study's `P` (html line 1260).
    pub positions: [[f64; 3]; 6],
    /// Their texture coordinates, the study's `U`.
    pub uvs: [[f64; 2]; 6],
}

/// `ceilingArt()`: the painting's tile grid and its plane.
pub fn ceiling_art() -> CeilingGrid {
    let rows = TILES
        .chunks(N)
        .map(|row| row.iter().map(|&letter| Tile::from_letter(letter)).collect())
        .collect();
    let tiles = N as f64;
    let mut positions = [[0.0; 3]; 6];
    let mut uvs = [[0.0; 2]; 6];
    for ((p, uv), share) in positions.iter_mut().zip(uvs.iter_mut()).zip(CORNER_SHARES) {
        let q = [share[0] * tiles, share[1] * tiles];
        *p = [
            (PLAN_CENTRE - q[1]) * STUDS_PER_TILE,
            PLANE_Y,
            (PLAN_CENTRE - q[0]) * STUDS_PER_TILE,
        ];
        *uv = [q[0] / tiles, q[1] / tiles];
    }
    let mid = (PLAN_CENTRE - tiles / HALF) * STUDS_PER_TILE;
    CeilingGrid {
        rows,
        palette: PALETTE,
        centre: [mid, PLANE_Y, mid],
        size: tiles * STUDS_PER_TILE,
        u_dir: U_DIR,
        v_dir: V_DIR,
        positions,
        uvs,
    }
}

/// `mix(a, b, s)` (html line 1245): `a` moved `s` of the way to `b`.
const fn mix(a: [f64; 3], b: [f64; 3], s: f64) -> [f64; 3] {
    [
        a[0] + (b[0] - a[0]) * s,
        a[1] + (b[1] - a[1]) * s,
        a[2] + (b[2] - a[2]) * s,
    ]
}

/// Decodes the runs as the study's loop does (html lines 1249 to 1254): each match of `(\d+)([a-m.])` paints its count
/// of tiles with its letter, row-major, and anything else is skipped. It runs when the crate compiles, so data that
/// doesn't fill the grid exactly fails the build.
const fn decode(rle: &[u8]) -> [u8; CELLS] {
    let mut out = [0u8; CELLS];
    let (mut pos, mut at) = (0usize, 0usize);
    while at < rle.len() {
        let start = at;
        let mut count = 0usize;
        while at < rle.len() && rle[at].is_ascii_digit() {
            count = count * DECIMAL + (rle[at] - b'0') as usize;
            at += 1;
        }
        if at == start {
            at += 1;
            continue;
        }
        if at < rle.len() && (rle[at] == CUTOUT || (rle[at] >= FIRST && rle[at] <= LAST)) {
            assert!(pos + count <= CELLS, "ceil.rle overruns the 240 x 240 grid");
            let end = pos + count;
            while pos < end {
                out[pos] = rle[at];
                pos += 1;
            }
            at += 1;
        }
    }
    assert!(pos == CELLS, "ceil.rle doesn't fill the 240 x 240 grid");
    out
}
