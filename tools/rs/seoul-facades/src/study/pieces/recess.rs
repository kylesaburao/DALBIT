//! Ports the study's recesses and glass (html lines 423 to 438): `louvres` (dark blades in a plant band), `loggia`
//! (recessed balconies, one per floor, each with a hanji screen half the time) and `glassSlices` (the glass in slices,
//! so no two tiers share a room pattern).

use crate::Result;
use crate::names::{Helper, Mat};
use crate::study::Tower;
use crate::study::fbox::fbox;
use crate::study::poly::{Edge, F, Poly};
use crate::study::prism::PrismOpt;
use crate::study::rng::Lcg;

/// The halving divisor (a middle, `(a + b) / 2`, and a recess's half depth, `-rec / 2`).
const HALF: f64 = 2.0;
/// The first louvre's height over the band's foot (html line 424, `ya + 2`).
const LOUVRE_FOOT: f64 = 2.0;
/// The gap the last louvre keeps under the band's head (html line 424, `yb - 1`).
const LOUVRE_HEAD: f64 = 1.0;
/// The louvres' pitch (html line 424, `y += 4`).
const LOUVRE_PITCH: f64 = 4.0;
/// A louvre's setback past its half recess (html line 424, `-rec / 2 - 0.5`).
const LOUVRE_SET: f64 = 0.5;
/// A louvre's height (html line 424).
const LOUVRE_H: f64 = 1.4;
/// A louvre's depth short of the recess (html line 424, `rec - 2`).
const LOUVRE_SHORT: f64 = 2.0;
/// The gap the last balcony keeps under the loggia's head (html line 428, `yb - 4`).
const LOGGIA_HEAD: f64 = 4.0;
/// A balcony slab's height (html line 429).
const SLAB_H: f64 = 1.6;
/// A balcony rail's height over its slab (html line 430, `y + 4.6`).
const RAIL_Y: f64 = 4.6;
/// A balcony rail's distance in (html line 430, `-0.8`).
const RAIL_IN: f64 = 0.8;
/// A balcony rail's height and depth (html line 430).
const RAIL_SIZE: f64 = 0.8;
/// The chance a balcony has a hanji screen (html line 431, `rnd() < 0.5`).
const HANJI_CHANCE: f64 = 0.5;
/// A hanji screen's centre over its slab (html line 431, `y + 7.4`).
const HANJI_Y: f64 = 7.4;
/// A hanji screen's distance out from the recess's back (html line 431, `-rec + 0.7`).
const HANJI_OUT: f64 = 0.7;
/// A hanji screen's width short of the loggia's (html line 431, `W - 2`).
const HANJI_SHORT: f64 = 2.0;
/// A hanji screen's height (html line 431).
const HANJI_H: f64 = 10.6;
/// A hanji screen's depth (html line 431).
const HANJI_T: f64 = 0.5;
/// A loggia's side posts' width (html lines 433 and 434).
const POST_W: f64 = 1.6;
/// The thinnest slice `glassSlices` draws, exclusive (html line 437, `> 0.5`).
const SLICE_MIN: f64 = 0.5;
/// The glass slices' texture u offset (html line 437, `{ uv: 0 }`).
const SLICE_UV: f64 = 0.0;

/// `louvres(T, f, ya, yb, rec, u0, u1)`: dark blades every 4 studs from `ya` to `yb` across `u0` to `u1`, in a
/// recess `rec` deep.
#[allow(clippy::too_many_arguments)]
pub fn louvres(t: &mut Tower, f: &Edge, ya: f64, yb: f64, rec: f64, u0: f64, u1: f64) -> Result<()> {
    t.within(Helper::Louvres, |t| {
        let mut y = ya + LOUVRE_FOOT;
        while y < yb - LOUVRE_HEAD {
            let d = -rec / HALF - LOUVRE_SET;
            fbox(
                t,
                Mat::Dark,
                f,
                (u0 + u1) / HALF,
                y,
                d,
                u1 - u0,
                LOUVRE_H,
                rec - LOUVRE_SHORT,
                0.0,
                0.0,
                0.0,
            )?;
            y += LOUVRE_PITCH;
        }
        Ok(())
    })
}

/// `loggia(T, f, u0, u1, ya, yb, rec)`: a balcony per floor from `ya` to `yb` across `u0` to `u1`, `rec` deep (one
/// draw per floor, for its hanji screen), then its two side posts.
#[allow(clippy::too_many_arguments)]
pub fn loggia(t: &mut Tower, rng: &mut Lcg, f: &Edge, u0: f64, u1: f64, ya: f64, yb: f64, rec: f64) -> Result<()> {
    t.within(Helper::Loggia, |t| {
        let (w, um) = (u1 - u0, (u0 + u1) / HALF);
        let mut y = ya + F;
        while y < yb - LOGGIA_HEAD {
            fbox(t, Mat::Dark, f, um, y, -rec / HALF, w, SLAB_H, rec, 0.0, 0.0, 0.0)?;
            fbox(
                t,
                Mat::Rail,
                f,
                um,
                y + RAIL_Y,
                -RAIL_IN,
                w,
                RAIL_SIZE,
                RAIL_SIZE,
                0.0,
                0.0,
                0.0,
            )?;
            if rng.rnd() < HANJI_CHANCE {
                let (hy, hd) = (y + HANJI_Y, -rec + HANJI_OUT);
                fbox(
                    t,
                    Mat::Hanji,
                    f,
                    um,
                    hy,
                    hd,
                    w - HANJI_SHORT,
                    HANJI_H,
                    HANJI_T,
                    0.0,
                    0.0,
                    0.0,
                )?;
            }
            y += F;
        }
        let ym = (ya + yb) / HALF;
        fbox(
            t,
            Mat::Dark,
            f,
            u0,
            ym,
            -rec / HALF,
            POST_W,
            yb - ya,
            rec,
            0.0,
            0.0,
            0.0,
        )?;
        fbox(
            t,
            Mat::Dark,
            f,
            u1,
            ym,
            -rec / HALF,
            POST_W,
            yb - ya,
            rec,
            0.0,
            0.0,
            0.0,
        )
    })
}

/// `glassSlices(T, g, ys)`: a glass prism of `g` between each two levels of `ys` more than half a stud apart.
pub fn glass_slices(t: &mut Tower, rng: &mut Lcg, g: &Poly, ys: &[f64]) -> Result<()> {
    t.within(Helper::GlassSlices, |t| {
        for pair in ys.windows(2) {
            if pair[1] - pair[0] > SLICE_MIN {
                let opt = PrismOpt {
                    uv: Some(SLICE_UV),
                    ..PrismOpt::default()
                };
                t.prism(rng, Mat::Glass, g, g, pair[0], pair[1], opt)?;
            }
        }
        Ok(())
    })
}
