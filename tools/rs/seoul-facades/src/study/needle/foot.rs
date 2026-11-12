//! The drum-side fin's foot (html lines 685 to 731): on the face toward the stadium, the fin stops 35 above the envelope
//! and feathers back to the shaft in three tiers, each with a giwa drip course; below the foot its nose lies flat on the
//! shaft as a keel, down to the collar's head.

use super::course::NO_ANGLE;
use super::fin::{Wedge, draw_flank, draw_joints, draw_wedge, flanks, reach, sides};
use super::shaft::{Course, HALF};
use super::{FinFoot, sites};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::fbox::fbox;
use crate::study::pieces::vline;
use crate::study::poly::{Edge, fpt};
use crate::study::rng::Lcg;
use crate::study::site::SiteEnv;

/// The courses the foot spans: the keel alone on the first, the foot on the second (html line 685, `k < 2`).
pub const FOOT_COURSES: usize = 2;
/// The search's step along and out from the face (html line 721, `eu += 4`, `ed += 4`).
const SEARCH_STEP: f64 = 4.0;
/// The search's margin past the fin's sides (html line 721, `a0 - 4`, `a1 + 4`).
const SEARCH_PAST_SIDES: f64 = 4.0;
/// The search's depth: the lowest tier's share of the fin's reach (html line 721, `dO(y0) * 0.45`) ...
const SEARCH_REACH_SHARE: f64 = 0.45;
/// ... and a margin past it (html line 721, `+ 4`).
const SEARCH_PAST_REACH: f64 = 4.0;
/// The foot's clearance over the envelope's top (html line 722, `et + 35`).
const CLEAR: f64 = 35.0;
/// The foot's level rounds up to a multiple of this (html line 722, `Math.ceil(... / 5) * 5`).
const LEVEL_ROUND: f64 = 5.0;
/// The keel's gap under the foot (html line 724, `yF - 3`).
const KEEL_GAP: f64 = 3.0;
/// The foot's tiers (html lines 725 to 727).
const TIERS: [Tier; 3] = [
    Tier {
        from: 0.0,
        to: Some(0.28),
        share: 0.45,
        flanks: false,
    },
    Tier {
        from: 0.28,
        to: Some(0.5),
        share: 0.7,
        flanks: false,
    },
    Tier {
        from: 0.5,
        to: None,
        share: 1.0,
        flanks: true,
    },
];
/// The drip course's drop under its tier (html lines 700 and 701, `yA - 1.5`).
const DRIP_DROP: f64 = 1.5;
/// The drip's reach past the tier's, and its centre's offset (html line 700, `(dB + 3) / 2 - 0.5`).
const DRIP_PAST: f64 = 3.0;
/// See [`DRIP_PAST`].
const DRIP_BACK: f64 = 0.5;
/// The drip's width (html lines 700 and 701, `128`).
const DRIP_W: f64 = 128.0;
/// The drip's height (html line 700, `3`).
const DRIP_H: f64 = 3.0;
/// The drip's depth past the tier's reach (html line 700, `dB + 4`).
const DRIP_DEEP: f64 = 4.0;
/// The drip's light line's place out past the tier's reach (html line 701, `dB + 3.8`).
const DRIP_LINE_OUT: f64 = 3.8;
/// The drip's light line's height (html line 701, `1`).
const DRIP_LINE_H: f64 = 1.0;
/// The drip's light line's depth (html line 701, `0.6`).
const DRIP_LINE_T: f64 = 0.6;
/// The keel's stone: its place in from the face, width and depth (html line 709, `-4.5`, `124`, `15`).
const KEEL_D: f64 = -4.5;
/// See [`KEEL_D`].
const KEEL_W: f64 = 124.0;
/// See [`KEEL_D`].
const KEEL_T: f64 = 15.0;
/// The keel's nose edges' inset from the fin's sides (html lines 710 and 711, `a0 + 4`, `a1 - 4`).
const KEEL_NOSE_INSET: f64 = 4.0;
/// The keel's nose edges' and oak's place out from the face (html lines 710, 711 and 713, `3.3`).
const KEEL_FACE_OUT: f64 = 3.3;
/// The keel's nose edges' width (html lines 710 and 711, `8.6`).
const KEEL_NOSE_W: f64 = 8.6;
/// The keel's nose edges' and oak's depth (html lines 710, 711 and 713, `0.6`).
const KEEL_FACE_T: f64 = 0.6;
/// The keel's lines' inset from the fin's sides (html line 712, `a0 + 17`, `a1 - 17`).
const KEEL_LINE_INSET: f64 = 17.0;
/// The keel's lines' place out from the face (html line 712, `3.4`).
const KEEL_LINE_D: f64 = 3.4;
/// The keel's oak's width (html line 713, `26`).
const KEEL_OAK_W: f64 = 26.0;

/// One tier of the foot: its span as shares of the foot's height (`to` `None`: up to the course's top), its share of the
/// fin's reach, and whether its flanks carry the fin's black glass (`sc === 1`).
struct Tier {
    from: f64,
    to: Option<f64>,
    share: f64,
    flanks: bool,
}

/// The drum-side fin over course `c` (`k < 2`) on face `f`, topping out at `ft`, the site's envelope `env` (html lines
/// 686 to 730): the keel on the first course; the foot, found over the envelope, on the second.
pub fn draw_foot(
    t: &mut Tower,
    rng: &mut Lcg,
    c: &Course,
    f: &Edge,
    ft: f64,
    env: &SiteEnv<'_>,
) -> Result<Option<FinFoot>> {
    if c.k == 0 {
        draw_keel(t, f, [c.ya, c.y1])?;
        return Ok(None);
    }
    let [a0, a1] = sides(f);
    let mut et: f64 = 0.0;
    let mut eu = a0 - SEARCH_PAST_SIDES;
    while eu <= a1 + SEARCH_PAST_SIDES {
        let mut ed = 0.0;
        while ed <= reach(c, ft, c.y0) * SEARCH_REACH_SHARE + SEARCH_PAST_REACH {
            let ep = fpt(f, eu, ed);
            et = et.max(env.top(ep[0], ep[1])?);
            ed += SEARCH_STEP;
        }
        eu += SEARCH_STEP;
    }
    let y_f = ((et + CLEAR) / LEVEL_ROUND).ceil() * LEVEL_ROUND;
    let h_f = c.y1 - y_f;
    draw_keel(t, f, [c.y0, y_f - KEEL_GAP])?;
    for tier in &TIERS {
        let y_a = y_f + h_f * tier.from;
        let y_b = tier.to.map_or(c.y1, |to| y_f + h_f * to);
        draw_tier(t, rng, c, f, ft, [y_a, y_b], tier)?;
    }
    draw_joints(t, f, [y_f, c.y1], sites::FOOT_JOINTS)?;
    Ok(Some(FinFoot {
        level: y_f,
        envelope_top: et,
    }))
}

/// `seg(yA, yB, sc)`: one tier of the foot from `ys[0]` to `ys[1]` (html lines 688 to 706).
fn draw_tier(t: &mut Tower, rng: &mut Lcg, c: &Course, f: &Edge, ft: f64, ys: [f64; 2], tier: &Tier) -> Result<()> {
    let w = Wedge {
        y: ys,
        d: [reach(c, ft, ys[0]) * tier.share, reach(c, ft, ys[1]) * tier.share],
    };
    draw_wedge(t, rng, f, &w, &sites::FOOT_TIER)?;
    let (u, y, d_b) = (f.l / HALF, ys[0] - DRIP_DROP, w.d[0]);
    t.cursor.set_site(sites::FOOT_DRIP);
    let d = (d_b + DRIP_PAST) / HALF - DRIP_BACK;
    fbox(
        t,
        Mat::Giwa,
        f,
        u,
        y,
        d,
        DRIP_W,
        DRIP_H,
        d_b + DRIP_DEEP,
        NO_ANGLE,
        NO_ANGLE,
        NO_ANGLE,
    )?;
    t.cursor.set_site(sites::FOOT_DRIP_LINE);
    let d = d_b + DRIP_LINE_OUT;
    fbox(
        t,
        Mat::Line,
        f,
        u,
        y,
        d,
        DRIP_W,
        DRIP_LINE_H,
        DRIP_LINE_T,
        NO_ANGLE,
        NO_ANGLE,
        NO_ANGLE,
    )?;
    if tier.flanks {
        for uf in flanks(f) {
            draw_flank(t, f, uf, &w, &sites::FOOT_TIER)?;
        }
    }
    Ok(())
}

/// `keel(yA, yB)`: the fin's nose flat on the shaft from `ys[0]` to `ys[1]` (html lines 709 to 715).
fn draw_keel(t: &mut Tower, f: &Edge, ys: [f64; 2]) -> Result<()> {
    let [a0, a1] = sides(f);
    let [ya, yb] = ys;
    let (ym, h, mid) = ((ya + yb) / HALF, yb - ya, f.l / HALF);
    let [stone, near, far, lines, oak, joint_near, joint_far] = sites::KEEL;
    t.cursor.set_site(stone);
    fbox(
        t,
        Mat::Stone,
        f,
        mid,
        ym,
        KEEL_D,
        KEEL_W,
        h,
        KEEL_T,
        NO_ANGLE,
        NO_ANGLE,
        NO_ANGLE,
    )?;
    for (site, u) in [(near, a0 + KEEL_NOSE_INSET), (far, a1 - KEEL_NOSE_INSET)] {
        t.cursor.set_site(site);
        fbox(
            t,
            Mat::SigDark,
            f,
            u,
            ym,
            KEEL_FACE_OUT,
            KEEL_NOSE_W,
            h,
            KEEL_FACE_T,
            NO_ANGLE,
            NO_ANGLE,
            NO_ANGLE,
        )?;
    }
    t.cursor.set_site(lines);
    vline(t, f, a0 + KEEL_LINE_INSET, ya, yb, KEEL_LINE_D)?;
    vline(t, f, a1 - KEEL_LINE_INSET, ya, yb, KEEL_LINE_D)?;
    t.cursor.set_site(oak);
    fbox(
        t,
        Mat::Oak,
        f,
        mid,
        ym,
        KEEL_FACE_OUT,
        KEEL_OAK_W,
        h,
        KEEL_FACE_T,
        NO_ANGLE,
        NO_ANGLE,
        NO_ANGLE,
    )?;
    draw_joints(t, f, ys, [joint_near, joint_far])
}
