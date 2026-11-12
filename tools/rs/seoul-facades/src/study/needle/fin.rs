//! A main face's buttress fin over one course (html lines 732 to 759): a wedge of fin (a tapered stone prism with black
//! nose edges, light lines and black insets round an oak strip), black glass down each flank with a steel rib, black
//! joints where it meets the shaft, and a giwa eave where it passes a pagoda tier. The wedge, the flanks and the joints
//! are shared with the drum-side fin's foot (`foot`).

use super::course::NO_ANGLE;
use super::shaft::{Course, HALF, proj, side};
use super::sites::{self, WedgeSites};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::fbox::fbox;
use crate::study::jsmath::js_hypot;
use crate::study::poly::{Edge, Poly, fpt};
use crate::study::prism::PrismOpt;
use crate::study::quad::quad;
use crate::study::rng::Lcg;

/// A capped prism with no texture (`T.prism(mat, pb, pt, y0, y1)` with no options).
pub const SOLID: PrismOpt = PrismOpt { uv: None, caps: true };
/// The fin's least reach out from the face (html lines 686 and 733, `Math.max(0.5, ...)`).
const REACH_MIN: f64 = 0.5;
/// Half the fin's width (html lines 686 and 734, `f.L / 2 - 60`, `+ 60`).
const HALF_W: f64 = 60.0;
/// How far the fin's prism starts behind the face (html lines 690, 691, 736 and 737, `-12`).
const BACK: f64 = -12.0;
/// The wedge's nose strips in the study's order (html lines 739 to 745; the foot's 693 to 699): the nose edges
/// (`u0 + 4`, `u1 - 4`; `dm + 0.5`; 8.6 wide, 1.6 deep), the lines (`u0 + 17`, `u1 - 17`; `dm + 0.7`; 2 by 1.2), the
/// black insets (`f.L / 2 - 25`, `+ 25`; `dm + 0.4`; 12 by 0.8) and the oak (`f.L / 2`; `dm + 0.4`; 26 by 0.8).
const STRIPS: [Strip; 7] = [
    Strip {
        at: At::Near(4.0),
        proud: 0.5,
        w: 8.6,
        th: 1.6,
        mat: Mat::SigDark,
    },
    Strip {
        at: At::Far(-4.0),
        proud: 0.5,
        w: 8.6,
        th: 1.6,
        mat: Mat::SigDark,
    },
    Strip {
        at: At::Near(17.0),
        proud: 0.7,
        w: 2.0,
        th: 1.2,
        mat: Mat::Line,
    },
    Strip {
        at: At::Far(-17.0),
        proud: 0.7,
        w: 2.0,
        th: 1.2,
        mat: Mat::Line,
    },
    Strip {
        at: At::Mid(-25.0),
        proud: 0.4,
        w: 12.0,
        th: 0.8,
        mat: Mat::GlassBox,
    },
    Strip {
        at: At::Mid(25.0),
        proud: 0.4,
        w: 12.0,
        th: 0.8,
        mat: Mat::GlassBox,
    },
    Strip {
        at: At::Mid(0.0),
        proud: 0.4,
        w: 26.0,
        th: 0.8,
        mat: Mat::Oak,
    },
];
/// The flanks' offset out past the fin's sides (html lines 702 and 746, `- 0.7`, `+ 0.7`).
const FLANK_OUT: f64 = 0.7;
/// Where a flank's glass starts out from the face, and its least reach (html lines 703 and 747 to 749, `18`).
const FLANK_FROM: f64 = 18.0;
/// How far a flank's glass stops short of the fin's reach (html lines 703 and 747, `dB - 24`, `dT - 24`).
const FLANK_SHORT: f64 = 24.0;
/// The reach under which the buttress fin's flank has no glass (html line 748, `da < 30`).
const FLANK_MIN: f64 = 30.0;
/// The rib's lift over the wedge's foot (html lines 705 and 751, `+ 2.5`).
const RIB_RISE: f64 = 2.5;
/// The rib's width (html lines 705 and 751, `2.8`).
const RIB_W: f64 = 2.8;
/// The rib's height (html lines 705 and 751, `5`).
const RIB_H: f64 = 5.0;
/// The rib's depth past the glass's run (html lines 705 and 751, `da - 18 + 4`).
const RIB_EXTRA: f64 = 4.0;
/// The joints' offset out past the fin's sides (html lines 714, 715, 728, 729, 753 and 754, `- 4`, `+ 4`).
const JOINT_OUT: f64 = 4.0;
/// The joints' place out from the face (the same lines, `2.2`).
const JOINT_D: f64 = 2.2;
/// The joints' width and depth (the same lines, `6`).
const JOINT_W: f64 = 6.0;
/// How far above a pagoda tier the fin must reach to carry an eave (html line 755, `roofs[k] + 40`).
const EAVE_CLEAR: f64 = 40.0;
/// The eave's reach past the fin's (html line 756, `dOut(roofs[k]) + 20`).
const EAVE_PAST: f64 = 20.0;
/// The eave's lift over the roof (html line 757, `roofs[k] + 15`).
const EAVE_RISE: f64 = 15.0;
/// The eave's width (html line 757, `160`).
const EAVE_W: f64 = 160.0;
/// The eave's height (html line 757, `30`).
const EAVE_H: f64 = 30.0;

/// Where a strip sits along the face: off the fin's near side, its far side, or the face's middle.
#[derive(Clone, Copy)]
enum At {
    Near(f64),
    Far(f64),
    Mid(f64),
}

/// One nose strip of a wedge: its place, its place out from the wedge's mid-depth, width, depth and material.
struct Strip {
    at: At,
    proud: f64,
    w: f64,
    th: f64,
    mat: Mat,
}

/// The fin's near and far sides along `f` (`u0`, `u1`; the foot's `a0`, `a1`).
pub fn sides(f: &Edge) -> [f64; 2] {
    [f.l / HALF - HALF_W, f.l / HALF + HALF_W]
}

/// `dOut(y)` (the foot's `dO`): the reach at `y` of a fin topping out at `ft`, over course `c`.
pub fn reach(c: &Course, ft: f64, y: f64) -> f64 {
    REACH_MIN.max(side(y) / HALF + proj(y, ft) - c.half0)
}

/// A wedge of fin from `y[0]` to `y[1]`, reaching `d[0]` at its foot and `d[1]` at its top.
pub struct Wedge {
    /// Its foot and top.
    pub y: [f64; 2],
    /// Its reach at each.
    pub d: [f64; 2],
}

/// The wedge's prism and nose strips (html lines 735 to 745; the foot's 689 to 699).
pub fn draw_wedge(t: &mut Tower, rng: &mut Lcg, f: &Edge, w: &Wedge, at: &WedgeSites) -> Result<()> {
    let ([ya, yb], [d_b, d_t]) = (w.y, w.d);
    let [u0, u1] = sides(f);
    let pb = Poly {
        pts: vec![fpt(f, u0, BACK), fpt(f, u0, d_b), fpt(f, u1, d_b), fpt(f, u1, BACK)],
        tags: Vec::new(),
    };
    let pt = Poly {
        pts: vec![fpt(f, u0, BACK), fpt(f, u0, d_t), fpt(f, u1, d_t), fpt(f, u1, BACK)],
        tags: Vec::new(),
    };
    t.cursor.set_site(at.prism);
    t.prism(rng, Mat::Stone, &pb, &pt, ya, yb, SOLID)?;
    let pit = -(d_b - d_t).atan2(yb - ya);
    let hl = js_hypot(&[d_b - d_t, yb - ya]);
    let (ym, dm) = ((ya + yb) / HALF, (d_b + d_t) / HALF);
    for (site, s) in at.strips.into_iter().zip(&STRIPS) {
        let u = match s.at {
            At::Near(off) => u0 + off,
            At::Far(off) => u1 + off,
            At::Mid(off) => f.l / HALF + off,
        };
        t.cursor.set_site(site);
        fbox(t, s.mat, f, u, ym, dm + s.proud, s.w, hl, s.th, NO_ANGLE, NO_ANGLE, pit)?;
    }
    Ok(())
}

/// The flanks' places along `f`, near then far.
pub fn flanks(f: &Edge) -> [f64; 2] {
    let [u0, u1] = sides(f);
    [u0 - FLANK_OUT, u1 + FLANK_OUT]
}

/// A flank's glass reach at the wedge's foot and top (`da`, `dc`).
fn flank_reach(w: &Wedge) -> [f64; 2] {
    [
        FLANK_FROM.max(w.d[0] - FLANK_SHORT),
        FLANK_FROM.max(w.d[1] - FLANK_SHORT),
    ]
}

/// One flank's black glass and steel rib at `uf` (html lines 749 to 751; the foot's 703 to 705).
pub fn draw_flank(t: &mut Tower, f: &Edge, uf: f64, w: &Wedge, at: &WedgeSites) -> Result<()> {
    let ([y0, yt], [da, dc]) = (w.y, flank_reach(w));
    let (q0, q1, q2) = (fpt(f, uf, FLANK_FROM), fpt(f, uf, da), fpt(f, uf, dc));
    t.cursor.set_site(at.flank_glass);
    quad(
        t,
        Mat::GlassBox,
        [q0[0], y0, q0[1]],
        [q1[0], y0, q1[1]],
        [q2[0], yt, q2[1]],
        [q0[0], yt, q0[1]],
        None,
    )?;
    t.cursor.set_site(at.flank_rib);
    let (y, d) = (y0 + RIB_RISE, (FLANK_FROM + da) / HALF);
    fbox(
        t,
        Mat::Dark,
        f,
        uf,
        y,
        d,
        RIB_W,
        RIB_H,
        da - FLANK_FROM + RIB_EXTRA,
        NO_ANGLE,
        NO_ANGLE,
        NO_ANGLE,
    )
}

/// The black joints where the fin meets the shaft from `ys[0]` to `ys[1]`, near then far at the sites `at` (html lines
/// 753 and 754; the keel's 714 and 715; the foot's 728 and 729).
pub fn draw_joints(t: &mut Tower, f: &Edge, ys: [f64; 2], at: [u32; 2]) -> Result<()> {
    let [u0, u1] = sides(f);
    let (ym, h) = ((ys[0] + ys[1]) / HALF, ys[1] - ys[0]);
    for (site, u) in at.into_iter().zip([u0 - JOINT_OUT, u1 + JOINT_OUT]) {
        t.cursor.set_site(site);
        fbox(
            t,
            Mat::Dark,
            f,
            u,
            ym,
            JOINT_D,
            JOINT_W,
            h,
            JOINT_W,
            NO_ANGLE,
            NO_ANGLE,
            NO_ANGLE,
        )?;
    }
    Ok(())
}

/// The buttress fin on face `f` of course `c`, topping out at `ft` (html lines 733 to 758).
pub fn draw_fin(t: &mut Tower, rng: &mut Lcg, c: &Course, f: &Edge, ft: f64) -> Result<()> {
    let (y0, yt) = (c.y0, c.y1.min(ft));
    let w = Wedge {
        y: [y0, yt],
        d: [reach(c, ft, y0), reach(c, ft, yt)],
    };
    draw_wedge(t, rng, f, &w, &sites::FIN)?;
    for uf in flanks(f) {
        if flank_reach(&w)[0] >= FLANK_MIN {
            draw_flank(t, f, uf, &w, &sites::FIN)?;
        }
    }
    draw_joints(t, f, w.y, [sites::JOINT_NEAR, sites::JOINT_FAR])?;
    if let Some(roof) = c.roof.filter(|roof| ft > roof + EAVE_CLEAR) {
        let pr = reach(c, ft, roof) + EAVE_PAST;
        t.cursor.set_site(sites::FIN_EAVE);
        let (u, y) = (f.l / HALF, roof + EAVE_RISE);
        fbox(
            t,
            Mat::Giwa,
            f,
            u,
            y,
            pr / HALF,
            EAVE_W,
            EAVE_H,
            pr,
            NO_ANGLE,
            NO_ANGLE,
            NO_ANGLE,
        )?;
    }
    Ok(())
}
