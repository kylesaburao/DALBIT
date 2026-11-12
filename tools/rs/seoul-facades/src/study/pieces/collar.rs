//! Ports the base collar (html lines 420 to 473) and the seal (506 to 510): `collarGlass`, the hall's glass with the
//! junction bay set back; `collar`, the stone base collar to 130, 25 proud, with its plinth, slab, eave, oak band,
//! piers and X accents, stopping toward the stadium (its drum face is [`super::stop::collar_stop`]); and `seal`, a
//! tower's seal: its frame in the tower's signature metal, its red block and a white grid standing in for its strokes.

use crate::Result;
use crate::names::{Helper, Mat, StudyTower};
use crate::study::Tower;
use crate::study::fbox::fbox;
use crate::study::jsmath::{js_hypot, js_round};
use crate::study::pieces::bars::grid_bars;
use crate::study::pieces::profiles::{eave_prof, lip_prof};
use crate::study::pieces::stop::collar_stop;
use crate::study::poly::{Edge, EdgeTag, Poly, edges, fpt};
use crate::study::prism::{PrismOpt, glass_face, uvv};
use crate::study::quad::{P3, Uvs, quad};
use crate::study::ring::Profile;
use crate::study::rng::Lcg;
use crate::study::site::{SiteData, StadiumBay, clip_hp, stadium_bay};

/// The collar's glass's foot (html line 421, `y0 = 0`), also the plinth's.
const GLASS_FOOT: f64 = 0.0;
/// The collar's glass's top (html line 421, `y1 = 110`), also the slab's and the eave's height.
const GLASS_TOP: f64 = 110.0;
/// The stone plinth's top (html line 455).
const PLINTH_TOP: f64 = 12.0;
/// The stone slab's foot (html line 456); its top is [`GLASS_TOP`].
const SLAB_FOOT: f64 = 88.0;
/// The eave's projection, thickness, lift, extra and reach in (html line 457, `eaveProf(10, 20, 15, 10, 30)`).
const EAVE: [f64; 5] = [10.0, 20.0, 15.0, 10.0, 30.0];
/// The eave's and lip's lift length (html lines 457 and 458).
const EAVE_LIFT_LEN: f64 = 80.0;
/// The oak band's height (html line 459).
const OAK_Y: f64 = 91.0;
/// The oak band's projection (html line 459, `1.2`).
const OAK_OUT: f64 = 1.2;
/// The oak band's height (html line 459, `15`).
const OAK_H: f64 = 15.0;
/// The oak band's lift length: none (html line 459).
const OAK_LIFT_LEN: f64 = 0.0;
/// A main side's bay length (html line 461, `f.L / 75`).
const BAY: f64 = 75.0;
/// The fewest bays on a main side, and the one bay of every other side (html line 461).
const MIN_BAYS: f64 = 1.0;
/// A pier's centre height, distance out, width, height and depth (html lines 463 and 477).
pub(super) const PIER: [f64; 5] = [50.0, 12.5, 20.0, 76.0, 25.0];
/// A pier's half width: the glass's runs end inside the jamb piers (html line 432, `bay.r0 - 10`).
const PIER_HALF: f64 = 10.0;
/// A bay's X's span short of the bay (html lines 466 and 489, `f.L / n - 24`).
pub(super) const X_SHORT: f64 = 24.0;
/// The X's height (html lines 466 and 489, `72`).
pub(super) const X_H: f64 = 72.0;
/// A bay's middle, in bays (html lines 466 and 489, `j + 0.5`).
pub(super) const BAY_MID: f64 = 0.5;
/// The X's centre height (html lines 467 to 470 and 490 to 493).
pub(super) const X_Y: f64 = 50.0;
/// The bronze X's distance out, width and depth (html lines 467 and 468).
const X_BRONZE: [f64; 3] = [10.0, 3.4, 3.0];
/// The light X's distance out, width, length short of the bronze's and depth (html lines 469 and 470).
const X_LINE: [f64; 4] = [11.8, 1.4, 6.0, 0.8];
/// The clip behind the glass line past the recess (html lines 452 and 453, `-rec - 0.5`) and in front of the face
/// (`-0.5`).
const CLIP_SET: f64 = 0.5;
/// A polygon's fewest points to draw (html line 454, `P.length > 2`).
const MIN_POINTS: usize = 3;
/// The seal's frame's size over the seal's (html line 507, `s * 1.1`).
const SEAL_FRAME: f64 = 1.1;
/// The seal's frame's depth (html line 507).
const SEAL_FRAME_T: f64 = 2.0;
/// The seal's block's distance out past its frame (html line 508, `d + 1.2`).
const SEAL_OUT: f64 = 1.2;
/// The seal's block's depth (html line 508).
const SEAL_T: f64 = 1.4;
/// The white grid's half extent, a share of the seal (html line 509, `s * 0.36`).
const GRID_HALF: f64 = 0.36;
/// The white grid's cell, a share of the seal (html line 509, `s * 0.24`).
const GRID_CELL: f64 = 0.24;
/// The white grid's distance out past the frame (html line 509, `d + 2.2`).
const GRID_OUT: f64 = 2.2;
/// The white grid's bar width, a share of the seal (html line 509, `s * 0.05`).
const GRID_BW: f64 = 0.05;
/// The white grid's bar depth (html line 509).
const GRID_BT: f64 = 0.6;

/// The oak band's section (html line 459's closure): a flat strip, whatever the lift.
fn oak_band() -> Profile {
    Box::new(|_| [[0.0, 0.0], [OAK_OUT, 0.0], [OAK_OUT, OAK_H], [0.0, OAK_H]])
}

/// The quad from plan point `a` to `b`, from the glass's foot to its top.
fn upright(a: [f64; 2], b: [f64; 2]) -> [P3; 4] {
    [
        [a[0], GLASS_FOOT, a[1]],
        [b[0], GLASS_FOOT, b[1]],
        [b[0], GLASS_TOP, b[1]],
        [a[0], GLASS_TOP, a[1]],
    ]
}

/// `collarGlass(T, poly, bay, rec)`: the hall's glass round `poly` as `prism('glass', poly, poly, 0, 110, { uv: 0.9 })`
/// draws it (four draws per side), the drum face in three runs with the junction bay set back `rec`.
pub fn collar_glass(t: &mut Tower, rng: &mut Lcg, poly: &Poly, bay: &StadiumBay, rec: f64) -> Result<()> {
    t.within(Helper::CollarGlass, |t| {
        let (pts, fs) = (&poly.pts, edges(poly));
        let n = pts.len();
        let mut run = 0.0;
        t.tb(Mat::Glass);
        for i in 0..n {
            let j = (i + 1) % n;
            let l = js_hypot(&[pts[j][0] - pts[i][0], pts[j][1] - pts[i][1]]);
            let (key, uo, us, vo) = glass_face(rng, GLASS_TOP);
            let uvs = |s0: f64, s1: f64| -> Uvs {
                let (v0, v1) = (GLASS_FOOT * uvv() + vo, GLASS_TOP * uvv() + vo);
                [
                    [uo + (run + s0) * us, v0],
                    [uo + (run + s1) * us, v0],
                    [uo + (run + s1) * us, v1],
                    [uo + (run + s0) * us, v1],
                ]
            };
            if i == bay.i {
                let f = &fs[i];
                let runs = [
                    [0.0, bay.r0 - PIER_HALF, 0.0],
                    [bay.r0 - PIER_HALF, bay.r1 + PIER_HALF, -rec],
                    [bay.r1 + PIER_HALF, l, 0.0],
                ];
                for [s0, s1, d] in runs {
                    let [p0, p1, p2, p3] = upright(fpt(f, s0, d), fpt(f, s1, d));
                    quad(t, key, p0, p1, p2, p3, Some(uvs(s0, s1)))?;
                }
            } else {
                let [p0, p1, p2, p3] = upright(pts[i], pts[j]);
                quad(t, key, p0, p1, p2, p3, Some(uvs(0.0, l)))?;
            }
            run += l;
        }
        Ok(())
    })
}

/// A half-plane on the drum face (`collar`'s `hp`): `u <= c` (`Along(1.0, c)`), `u >= c` (`Along(-1.0, c)`), `d <= c`
/// (`Out(1.0, c)`) or `d >= c` (`Out(-1.0, c)`).
#[derive(Clone, Copy)]
enum Half {
    /// Along the face: the sign and the bound.
    Along(f64, f64),
    /// Out from the face: the sign and the bound.
    Out(f64, f64),
}

/// `hp(P, du, dd, c)`: `p` clipped to the half-plane on the drum face `bf`.
fn hp(p: &Poly, bf: &Edge, half: Half) -> Poly {
    match half {
        Half::Along(du, c) => {
            let q = fpt(bf, c, 0.0);
            clip_hp(p, q[0], q[1], bf.e[0] * du, bf.e[1] * du)
        }
        Half::Out(dd, c) => {
            let q = fpt(bf, 0.0, c);
            clip_hp(p, q[0], q[1], bf.n[0] * dd, bf.n[1] * dd)
        }
    }
}

/// `collar(T, poly, key, rec)`: the base collar round `poly`, stopping toward the stadium on `key`'s site, with the
/// tower's recess `rec`; returns the bay (the study's `T.collarBay`). Draws 4 times per side of `poly`, for its glass.
pub fn collar(
    t: &mut Tower,
    rng: &mut Lcg,
    data: &SiteData,
    poly: &Poly,
    key: StudyTower,
    rec: f64,
) -> Result<StadiumBay> {
    t.within(Helper::Collar, |t| {
        let bay = stadium_bay(data, key, poly)?;
        let fs = edges(poly);
        let bf = fs[bay.i];
        collar_glass(t, rng, poly, &bay, rec)?;
        let o = &bay.o;
        let behind = hp(
            &hp(o, &bf, Half::Out(-1.0, -rec - CLIP_SET)),
            &bf,
            Half::Out(1.0, -CLIP_SET),
        );
        let front = hp(o, &bf, Half::Out(-1.0, -CLIP_SET));
        let parts: Vec<Poly> = [
            hp(o, &bf, Half::Out(1.0, -rec - CLIP_SET)),
            hp(&behind, &bf, Half::Along(1.0, bay.r0 - PIER_HALF)),
            hp(&behind, &bf, Half::Along(-1.0, bay.r1 + PIER_HALF)),
            hp(&front, &bf, Half::Along(1.0, bay.ur0)),
            hp(&front, &bf, Half::Along(-1.0, bay.ur1)),
        ]
        .into_iter()
        .filter(|p| p.pts.len() >= MIN_POINTS)
        .collect();
        for p in &parts {
            t.prism(rng, Mat::Stone, p, p, GLASS_FOOT, PLINTH_TOP, PrismOpt::default())?;
        }
        for p in &parts {
            t.prism(rng, Mat::Stone, p, p, SLAB_FOOT, GLASS_TOP, PrismOpt::default())?;
        }
        let r = &bay.ring;
        let [p, th, lift, extra, inn] = EAVE;
        t.ring(
            Mat::Giwa,
            r,
            GLASS_TOP,
            &eave_prof(p, th, lift, extra, inn),
            EAVE_LIFT_LEN,
        )?;
        t.ring(Mat::Line, r, GLASS_TOP, &lip_prof(p, th, lift, extra), EAVE_LIFT_LEN)?;
        t.ring(Mat::Oak, r, OAK_Y, &oak_band(), OAK_LIFT_LEN)?;
        for f in &fs {
            if f.i == bay.i {
                collar_stop(t, f, &bay, rec)?;
            } else {
                collar_side(t, f)?;
            }
        }
        Ok(bay)
    })
}

/// One side of the collar away from the stadium (html lines 461 to 471): its piers and, on a main side, its X accents.
fn collar_side(t: &mut Tower, f: &Edge) -> Result<()> {
    let main = f.tag == EdgeTag::Main;
    let n = if main {
        MIN_BAYS.max(js_round(f.l / BAY))
    } else {
        MIN_BAYS
    };
    let [pier_y, pier_d, pier_w, pier_h, pier_t] = PIER;
    let mut j = 0.0;
    while j <= n {
        fbox(
            t,
            Mat::Stone,
            f,
            f.l * j / n,
            pier_y,
            pier_d,
            pier_w,
            pier_h,
            pier_t,
            0.0,
            0.0,
            0.0,
        )?;
        j += 1.0;
    }
    if !main {
        return Ok(());
    }
    let [xb_d, xb_w, xb_t] = X_BRONZE;
    let [xl_d, xl_w, xl_short, xl_t] = X_LINE;
    let mut j = 0.0;
    while j < n {
        let wb = f.l / n - X_SHORT;
        let um = f.l * (j + BAY_MID) / n;
        let (a, len) = (wb.atan2(X_H), js_hypot(&[wb, X_H]));
        fbox(t, Mat::Bronze, f, um, X_Y, xb_d, xb_w, len, xb_t, 0.0, a, 0.0)?;
        fbox(t, Mat::Bronze, f, um, X_Y, xb_d, xb_w, len, xb_t, 0.0, -a, 0.0)?;
        fbox(t, Mat::Line, f, um, X_Y, xl_d, xl_w, len - xl_short, xl_t, 0.0, a, 0.0)?;
        fbox(t, Mat::Line, f, um, X_Y, xl_d, xl_w, len - xl_short, xl_t, 0.0, -a, 0.0)?;
        j += 1.0;
    }
    Ok(())
}

/// `seal(T, f, u, y, d, s)`: a seal `s` square centred `u` along `f` at `y`, `d` out.
pub fn seal(t: &mut Tower, f: &Edge, u: f64, y: f64, d: f64, s: f64) -> Result<()> {
    t.within(Helper::Seal, |t| {
        let frame = s * SEAL_FRAME;
        fbox(t, Mat::SigBronze, f, u, y, d, frame, frame, SEAL_FRAME_T, 0.0, 0.0, 0.0)?;
        fbox(t, Mat::Seal, f, u, y, d + SEAL_OUT, s, s, SEAL_T, 0.0, 0.0, 0.0)?;
        let half = s * GRID_HALF;
        let (cell, bw) = (s * GRID_CELL, s * GRID_BW);
        grid_bars(
            t,
            Mat::White,
            f,
            u - half,
            u + half,
            y - half,
            y + half,
            cell,
            d + GRID_OUT,
            bw,
            GRID_BT,
        )
    })
}
