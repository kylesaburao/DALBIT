//! The bays between a face's piers (html lines 667 to 683): the fin's gap, the corners' ajasal screens and the main
//! faces' loggias in the top zone, and the fine verticals a few bays per zone carry.

use std::collections::BTreeMap;

use super::course::NO_ANGLE;
use super::shaft::{Course, FINE_SPACING, Face, HALF, TOP_ZONE};
use super::sites;
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::fbox::fbox;
use crate::study::jsmath::js_round;
use crate::study::pieces::{aja_cell, loggia};
use crate::study::rng::Lcg;

/// The bay that carries a corner's ajasal or a main face's loggia (html lines 670 and 677, `j === 1`).
const SCREEN_BAY: usize = 1;
/// The bay width past which a corner's ajasal takes two columns (html line 671, `> 40`).
const AJASAL_TWO_COLS_OVER: f64 = 40.0;
/// The ajasal's columns: one, or two in a wide bay (html line 671).
const AJASAL_COLS: [usize; 2] = [1, 2];
/// The ajasal's margin across the bay, and the hanji's (html lines 671 and 672, `ub - ua - 2`).
const AJASAL_MARGIN: f64 = 2.0;
/// The ajasal's and hanji's clearance in the course's height (html lines 671 and 672, `h - 30`).
const AJASAL_CLEAR: f64 = 30.0;
/// The ajasal's rows (html lines 671 and 673, `/ 3`, `r < 3`).
const AJASAL_ROWS: usize = 3;
/// The odds a corner's ajasal has hanji behind it (html line 672, `rnd() < 0.7`).
const HANJI_ODDS: f64 = 0.7;
/// The hanji's place in front of the recess (html line 672, `-rec + 0.8`).
const HANJI_D: f64 = 0.8;
/// The hanji's depth (html line 672, `0.5`).
const HANJI_T: f64 = 0.5;
/// The ajasal's inset from the bay's start (html line 674, `ua + 1`).
const AJASAL_INSET: f64 = 1.0;
/// The ajasal's lift over the course's start (html line 674, `ya + 15`).
const AJASAL_FOOT: f64 = 15.0;
/// The ajasal's place in front of the recess (html line 674, `-rec + 3.5`).
const AJASAL_D: f64 = 3.5;
/// The ajasal's bar width (html line 674, `1.3`).
pub const AJASAL_BW: f64 = 1.3;
/// The ajasal's bar depth (html line 674, `2.5`).
pub const AJASAL_BT: f64 = 2.5;
/// The loggia's top, below the course's (html line 677, `y1 - 3`).
const LOGGIA_TOP_DROP: f64 = 3.0;
/// The odds a bay has fine verticals (html line 679, `rnd() < 0.22`).
const FINE_ODDS: f64 = 0.22;
/// The fine verticals' spacing factors, one picked per bay that has them (html line 679, `[1, 1.5]`).
const FINE_FACTORS: [f64; 2] = [1.0, 1.5];
/// A bay with plain glass (html line 679, `: 0`).
const PLAIN: f64 = 0.0;
/// The fine verticals' place in front of the recess (html line 682, `-rec + 2.5`).
const FINE_D: f64 = 2.5;
/// The fine verticals' width (html line 682, `0.9`).
pub const FINE_W: f64 = 0.9;
/// The fine verticals' depth (html line 682, `4`).
pub const FINE_T: f64 = 4.0;
/// The separator in a bay's key (html line 678, `'-'`).
const KEY_SEP: &str = "-";
/// The suffix of a fin bay's key (html line 678, `'f'`).
const KEY_FIN: &str = "f";

/// The study's `FD` (html line 644): each bay's fine verticals factor ([`PLAIN`] for none), drawn the first time its key
/// comes up and kept for the courses above in the same zone. Keyed as the study keys it, `<edge>-<bay>-<zone>[f]`.
#[derive(Debug, Default)]
pub struct FineBays(BTreeMap<String, f64>);

impl FineBays {
    /// `FD[fk]`, drawing it first if the study hasn't (html line 679): the second draw comes only when the first
    /// passes.
    fn factor(&mut self, rng: &mut Lcg, key: String) -> f64 {
        *self.0.entry(key).or_insert_with(|| {
            if rng.rnd() < FINE_ODDS {
                FINE_FACTORS[(rng.rnd() * FINE_FACTORS.len() as f64).floor() as usize]
            } else {
                PLAIN
            }
        })
    }
}

/// The bays of `face` between the piers at `us` (html lines 667 to 683).
pub fn draw_bays(
    t: &mut Tower,
    rng: &mut Lcg,
    fine: &mut FineBays,
    c: &Course,
    face: &Face<'_>,
    us: &[f64],
) -> Result<()> {
    let f = face.f;
    for (j, pair) in us.windows(2).enumerate() {
        let (ua, ub) = (pair[0] + c.pw / HALF, pair[1] - c.pw / HALF);
        if face.fin && pair[0] < f.l / HALF && pair[1] > f.l / HALF {
            continue;
        }
        if !face.main && j == SCREEN_BAY && c.z == TOP_ZONE {
            draw_ajasal(t, rng, c, face, ua, ub)?;
            continue;
        }
        if face.main && c.z == TOP_ZONE && !face.fin && j == SCREEN_BAY {
            t.cursor.set_site(sites::LOGGIA);
            loggia(t, rng, f, ua, ub, c.ya, c.y1 - LOGGIA_TOP_DROP, c.rec)?;
            continue;
        }
        let fin = if face.fin { KEY_FIN } else { "" };
        let factor = fine.factor(rng, format!("{}{KEY_SEP}{j}{KEY_SEP}{}{fin}", f.i, c.z));
        if factor == PLAIN {
            continue;
        }
        let m = js_round((ub - ua) / (FINE_SPACING[c.z] * factor));
        t.cursor.set_site(sites::FINE);
        let mut q = 1.0;
        while q < m {
            let u = ua + (ub - ua) * q / m;
            fbox(
                t,
                Mat::Bronze,
                f,
                u,
                c.yc,
                -c.rec + FINE_D,
                FINE_W,
                c.h,
                FINE_T,
                NO_ANGLE,
                NO_ANGLE,
                NO_ANGLE,
            )?;
            q += 1.0;
        }
    }
    Ok(())
}

/// A corner's ajasal screen in the top zone (html lines 671 to 675): hanji behind it on most corners, then its cells.
fn draw_ajasal(t: &mut Tower, rng: &mut Lcg, c: &Course, face: &Face<'_>, ua: f64, ub: f64) -> Result<()> {
    let f = face.f;
    let cols = AJASAL_COLS[usize::from(ub - ua > AJASAL_TWO_COLS_OVER)];
    let cw = (ub - ua - AJASAL_MARGIN) / cols as f64;
    let chh = (c.h - AJASAL_CLEAR) / AJASAL_ROWS as f64;
    if rng.rnd() < HANJI_ODDS {
        t.cursor.set_site(sites::AJASAL_HANJI);
        fbox(
            t,
            Mat::Hanji,
            f,
            (ua + ub) / HALF,
            c.yc,
            -c.rec + HANJI_D,
            ub - ua - AJASAL_MARGIN,
            c.h - AJASAL_CLEAR,
            HANJI_T,
            NO_ANGLE,
            NO_ANGLE,
            NO_ANGLE,
        )?;
    }
    t.cursor.set_site(sites::AJASAL);
    for col in 0..cols {
        for row in 0..AJASAL_ROWS {
            aja_cell(
                t,
                Mat::Bronze,
                f,
                ua + AJASAL_INSET + col as f64 * cw,
                c.ya + AJASAL_FOOT + row as f64 * chh,
                cw,
                chh,
                -c.rec + AJASAL_D,
                AJASAL_BW,
                AJASAL_BT,
            )?;
        }
    }
    Ok(())
}
