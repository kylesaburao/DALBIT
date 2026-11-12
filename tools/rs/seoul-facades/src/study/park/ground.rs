//! The park's ground (html lines 1169 to 1197): the forecourts between the garden and the legs with the lift-lobby doors,
//! the plan's lawns, stone terraces, paving, stairs and oak deck, the lift lobby on the garden's core, and the
//! reflecting pool with its rims, landing and stepping stones.

use super::data::Park;
use super::{GROUND, HALF, PY, SIDES, box_w, gbox, site, truthy};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;

/// A `T.boxW` with literal arguments on the forecourts (html lines 1171 to 1175): its site, its material and its x, y, z,
/// w, h and d, the x mirrored to each side and the y above the ledge.
type Literal = (u32, Mat, [f64; 6]);

/// The forecourt's boxes on the +x side, in the study's order (html lines 1171 to 1175): the paving, the lift doors'
/// dark frame and two hanji leaves, the oak canopy and its light line.
const FORECOURT: [Literal; 6] = [
    (site::FORECOURT, Mat::Pave, [135.0, 0.2, 0.0, 54.0, 0.4, 216.0]),
    (site::LOBBY_DOOR, Mat::Dark, [161.4, 11.0, 0.0, 2.0, 22.0, 40.0]),
    (site::DOOR_LEAVES, Mat::Hanji, [160.2, 9.5, -8.5, 0.5, 18.0, 15.0]),
    (site::DOOR_LEAVES, Mat::Hanji, [160.2, 9.5, 8.5, 0.5, 18.0, 15.0]),
    (site::DOOR_CANOPY, Mat::Oak, [154.0, 23.5, 0.0, 16.0, 1.4, 46.0]),
    (site::CANOPY_LINE, Mat::Line, [146.2, 22.9, 0.0, 0.6, 0.6, 46.0]),
];
/// The forecourt bollards' count either side of the axis (html line 1176, `i = -2 .. 2`).
const BOLLARD_REACH: i32 = 2;
/// Their spacing along z (html line 1176, `i * 44`).
const BOLLARD_STEP: f64 = 44.0;
/// The bollard and its light on the +x side, x, y, w, h and d (html line 1176), each at z = `i * BOLLARD_STEP`.
const BOLLARD_POST: [f64; 5] = [112.0, 1.5, 0.6, 2.6, 0.6];
const BOLLARD_LIGHT: [f64; 5] = [112.0, 3.1, 0.9, 0.6, 0.9];

/// A lawn's rise over its bed's height (html line 1178, `b[4] + 0.3`).
const BED_RISE: f64 = 0.3;
/// A path's rise over its height (html line 1180, `p[4] + 0.25`).
const PAVING_RISE: f64 = 0.25;
/// A stair's top: its base plus this share of its rise (html line 1181, `s[4] + s[5] * 0.5`).
const STAIR_SHARE: f64 = 0.5;

/// The lift lobby's top (html line 1185).
const CORE_TOP: f64 = 20.0;
/// The light line's reach past the core, and its plan z (html line 1186).
const CORE_LINE_OUT: f64 = 0.4;
const CORE_LINE_Z: [f64; 2] = [19.2, 19.8];
/// The giwa eave's reach past the core, and its plan z (html line 1187).
const CORE_EAVE_OUT: f64 = 3.0;
const CORE_EAVE_Z: [f64; 2] = [20.0, 21.6];
/// The glass front's plan x, depth inside the core's y0 face and plan z (html line 1188).
const CORE_GLASS_X: [f64; 2] = [61.0, 75.0];
const CORE_GLASS_DEPTH: f64 = 0.5;
const CORE_GLASS_Z: [f64; 2] = [0.3, 12.0];
/// The oak canopy's plan x, depth inside the core's y0 face and plan z (html line 1189).
const CORE_CANOPY_X: [f64; 2] = [59.0, 77.0];
const CORE_CANOPY_DEPTH: f64 = 6.0;
const CORE_CANOPY_Z: [f64; 2] = [13.0, 14.0];

/// The pool bed's top, which the water and the stepping stones start from (html lines 1192, 1193 and 1197).
const POOL_BED_TOP: f64 = 0.15;
/// The landing's top (html line 1196).
const LANDING_TOP: f64 = 1.05;
/// The stepping stones' top (html line 1197).
const STONE_TOP: f64 = 1.0;

/// The forecourts either side, with the lift-lobby doors (html lines 1170 to 1177).
pub(super) fn forecourts(t: &mut Tower) -> Result<()> {
    for sd in SIDES {
        for (at, mat, [x, y, z, w, h, d]) in FORECOURT {
            box_w(t, at, mat, sd * x, PY + y, z, w, h, d)?;
        }
        for i in -BOLLARD_REACH..=BOLLARD_REACH {
            let z = f64::from(i) * BOLLARD_STEP;
            for (mat, [x, y, w, h, d]) in [(Mat::Dark, BOLLARD_POST), (Mat::Line, BOLLARD_LIGHT)] {
                box_w(t, site::FORECOURT_BOLLARDS, mat, sd * x, PY + y, z, w, h, d)?;
            }
        }
    }
    Ok(())
}

/// The plan's lawns, stone terraces, paving, stairs and deck (html lines 1178 to 1182).
pub(super) fn plan(t: &mut Tower, g: &Park) -> Result<()> {
    for b in &g.beds {
        gbox(
            t,
            site::BEDS,
            Mat::Lawn,
            b[0],
            b[1],
            b[2],
            b[3],
            GROUND,
            b[4] + BED_RISE,
        )?;
    }
    for b in &g.bodies {
        gbox(
            t,
            site::BODIES,
            Mat::Rock,
            b[0],
            b[1],
            b[2],
            b[3],
            GROUND.max(b[4]),
            b[5],
        )?;
    }
    for p in &g.paving {
        let mat = if truthy(p[5]) { Mat::Stone } else { Mat::Pave };
        gbox(t, site::PAVING, mat, p[0], p[1], p[2], p[3], GROUND, p[4] + PAVING_RISE)?;
    }
    for s in &g.stairs {
        gbox(
            t,
            site::STAIRS,
            Mat::Pave,
            s[0],
            s[1],
            s[2],
            s[3],
            GROUND,
            s[4] + s[5] * STAIR_SHARE,
        )?;
    }
    let d = g.deck;
    gbox(t, site::DECK, Mat::Oak, d[0], d[1], d[2], d[3], GROUND, d[4])
}

/// The lift lobby on the garden's core, opening onto the axis walk (html lines 1184 to 1189).
pub(super) fn lobby(t: &mut Tower, g: &Park) -> Result<()> {
    let c = g.core;
    gbox(t, site::CORE, Mat::Stone, c[0], c[1], c[2], c[3], GROUND, CORE_TOP)?;
    let (o, [z0, z1]) = (CORE_LINE_OUT, CORE_LINE_Z);
    gbox(
        t,
        site::CORE_LINE,
        Mat::Line,
        c[0] - o,
        c[1] - o,
        c[2] + o,
        c[3] + o,
        z0,
        z1,
    )?;
    let (o, [z0, z1]) = (CORE_EAVE_OUT, CORE_EAVE_Z);
    gbox(
        t,
        site::CORE_EAVE,
        Mat::Giwa,
        c[0] - o,
        c[1] - o,
        c[2] + o,
        c[3] + o,
        z0,
        z1,
    )?;
    let ([x0, x1], [z0, z1]) = (CORE_GLASS_X, CORE_GLASS_Z);
    gbox(
        t,
        site::CORE_GLASS,
        Mat::GlassBox,
        x0,
        c[1] - CORE_GLASS_DEPTH,
        x1,
        c[1],
        z0,
        z1,
    )?;
    let ([x0, x1], [z0, z1]) = (CORE_CANOPY_X, CORE_CANOPY_Z);
    gbox(
        t,
        site::CORE_CANOPY,
        Mat::Oak,
        x0,
        c[1] - CORE_CANOPY_DEPTH,
        x1,
        c[1],
        z0,
        z1,
    )
}

/// The reflecting pool, its rims, landing and stepping stones (html lines 1190 to 1197).
pub(super) fn pool(t: &mut Tower, g: &Park) -> Result<()> {
    let (pr, pm) = (g.pool.rect, g.pool.rim);
    gbox(
        t,
        site::POOL_BED,
        Mat::Giwa,
        pr[0],
        pr[1],
        pr[2],
        pr[3],
        GROUND,
        POOL_BED_TOP,
    )?;
    for w in &g.pool.waters {
        gbox(t, site::WATER, Mat::Water, w[0], w[1], w[2], w[3], POOL_BED_TOP, pm[0])?;
    }
    let (rim, top) = (pm[1], pm[2]);
    gbox(
        t,
        site::RIMS_ALONG_X,
        Mat::Stone,
        pr[0],
        pr[1],
        pr[2],
        pr[1] + rim,
        GROUND,
        top,
    )?;
    gbox(
        t,
        site::RIMS_ALONG_X,
        Mat::Stone,
        pr[0],
        pr[3] - rim,
        pr[2],
        pr[3],
        GROUND,
        top,
    )?;
    gbox(
        t,
        site::RIMS_ALONG_Y,
        Mat::Stone,
        pr[0],
        pr[1],
        pr[0] + rim,
        pr[3],
        GROUND,
        top,
    )?;
    gbox(
        t,
        site::RIMS_ALONG_Y,
        Mat::Stone,
        pr[2] - rim,
        pr[1],
        pr[2],
        pr[3],
        GROUND,
        top,
    )?;
    let ld = g.pool.landing;
    gbox(
        t,
        site::LANDING,
        Mat::Pave,
        ld[0],
        ld[1],
        ld[2],
        ld[3],
        GROUND,
        LANDING_TOP,
    )?;
    for s in &g.stones {
        let (hw, hd) = (s[2] / HALF, s[3] / HALF);
        gbox(
            t,
            site::STONES,
            Mat::Pave,
            s[0] - hw,
            s[1] - hd,
            s[0] + hw,
            s[1] + hd,
            POOL_BED_TOP,
            STONE_TOP,
        )?;
    }
    Ok(())
}
