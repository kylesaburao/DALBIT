//! A sky terrace's furniture (html lines 1058 to 1072): the tables with their stools, umbrellas over the even tables of
//! odd terraces, and the pergola on even terraces.

use super::terrace::{CENTRED, SIDES, TERRACE_SHORT};
use super::{HALVE, at, face_box};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::poly::{Edge, fpt};

/// The tables: five, spread over the width at a share, set in at two depths by turns (html line 1059, `um + W * (q / 4
/// - 0.5) * 0.62, td = 30 + (q % 2) * 32`).
pub(super) const TABLES: u32 = 5;
const TABLE_SPANS: f64 = 4.0;
const TABLE_SPREAD: f64 = 0.62;
const TABLE_D: f64 = 30.0;
const TABLE_D_STEP: f64 = 32.0;
/// Every other one, by turns (`% 2`): tables at the back, umbrellas over the even tables of odd terraces, pergolas on
/// even terraces (html lines 1059, 1063 and 1069).
pub(super) const TURNS: u32 = 2;
/// The table's leg and top (html line 1060, `ty + 4.2, td, 1, 3.2, 1`, `ty + 6, td, 7, 0.6, 7`).
const LEG_Y: f64 = 4.2;
const LEG_W: f64 = 1.0;
const LEG_H: f64 = 3.2;
const TOP_Y: f64 = 6.0;
const TOP_W: f64 = 7.0;
const TOP_H: f64 = 0.6;
/// The stools, round the table: their offset, rise, width and height (html lines 1061 and 1062).
const STOOL_OFF: f64 = 6.0;
const STOOL_Y: f64 = 3.7;
const STOOL_W: f64 = 2.4;
const STOOL_H: f64 = 2.2;
/// The umbrella's pole and canopy (html lines 1064 and 1065, `ty + 10.5, td, 0.6, 16, 0.6`, `ty + 18, ..., 9, 1.5,
/// 9`).
const POLE_Y: f64 = 10.5;
const POLE_W: f64 = 0.6;
const POLE_H: f64 = 16.0;
const CANOPY_Y: f64 = 18.0;
const CANOPY_R: f64 = 9.0;
const CANOPY_H: f64 = 1.5;
/// The pergola's posts: their offset from the middle, rise, two depths out and section and height (html line 1070).
const POST_U: f64 = 52.0;
const POST_Y: f64 = 10.0;
const POST_DS: [f64; 2] = [22.0, 72.0];
const POST_W: f64 = 1.8;
const POST_H: f64 = 15.0;
/// The pergola's beams: their rise, length and section (html line 1071, `ty + 17.6, ..., 110, 1.6, 1.8`).
const BEAM_Y: f64 = 17.6;
const BEAM_W: f64 = 110.0;
const BEAM_H: f64 = 1.6;
const BEAM_T: f64 = 1.8;
/// The pergola's slats: eleven, spaced along the beams, their rise, depth out, section and length (html line 1072,
/// `um + q * 10, ty + 19, 47, 1.2, 1.2, 60`).
const SLAT_REACH: i32 = 5;
const SLAT_STEP: f64 = 10.0;
const SLAT_Y: f64 = 19.0;
const SLAT_D: f64 = 47.0;
const SLAT_W: f64 = 1.2;
const SLAT_L: f64 = 60.0;
/// The html lines of the tables' and the pergola's drawing calls.
const SITE_TABLE: u32 = 1060;
const SITE_SIDE_STOOLS: u32 = 1061;
const SITE_END_STOOLS: u32 = 1062;
const SITE_POLE: u32 = 1064;
const SITE_CANOPY: u32 = 1065;
const SITE_POST: u32 = 1070;
const SITE_BEAM: u32 = 1071;
const SITE_SLAT: u32 = 1072;

/// Table `q` of terrace `tn` at `ty` on `f` (html lines 1059 to 1066): its leg and top, four stools, and on the even
/// tables of odd terraces an umbrella.
pub(super) fn table(t: &mut Tower, f: &Edge, ty: f64, tn: u32, q: u32) -> Result<()> {
    let w = f.l - TERRACE_SHORT;
    let um = f.l / HALVE;
    let tu = um + w * (f64::from(q) / TABLE_SPANS - CENTRED) * TABLE_SPREAD;
    let td = TABLE_D + f64::from(q % TURNS) * TABLE_D_STEP;
    face_box(t, SITE_TABLE, Mat::Dark, f, [tu, ty + LEG_Y, td], [LEG_W, LEG_H, LEG_W])?;
    face_box(t, SITE_TABLE, Mat::Oak, f, [tu, ty + TOP_Y, td], [TOP_W, TOP_H, TOP_W])?;
    let stool = [STOOL_W, STOOL_H, STOOL_W];
    face_box(
        t,
        SITE_SIDE_STOOLS,
        Mat::Oak,
        f,
        [tu - STOOL_OFF, ty + STOOL_Y, td],
        stool,
    )?;
    face_box(
        t,
        SITE_SIDE_STOOLS,
        Mat::Oak,
        f,
        [tu + STOOL_OFF, ty + STOOL_Y, td],
        stool,
    )?;
    face_box(
        t,
        SITE_END_STOOLS,
        Mat::Oak,
        f,
        [tu, ty + STOOL_Y, td - STOOL_OFF],
        stool,
    )?;
    face_box(
        t,
        SITE_END_STOOLS,
        Mat::Oak,
        f,
        [tu, ty + STOOL_Y, td + STOOL_OFF],
        stool,
    )?;
    if tn % TURNS == 1 && q.is_multiple_of(TURNS) {
        face_box(
            t,
            SITE_POLE,
            Mat::Dark,
            f,
            [tu, ty + POLE_Y, td],
            [POLE_W, POLE_H, POLE_W],
        )?;
        let up = fpt(f, tu, td);
        at(t, SITE_CANOPY);
        t.blob(Mat::Canopy, up[0], ty + CANOPY_Y, up[1], CANOPY_R, CANOPY_H, CANOPY_R)?;
    }
    Ok(())
}

/// The pergola on terrace `ty` on `f` (html lines 1070 to 1072): four posts, two beams and the slats.
pub(super) fn pergola(t: &mut Tower, f: &Edge, ty: f64) -> Result<()> {
    let um = f.l / HALVE;
    for su in SIDES {
        for pd in POST_DS {
            face_box(
                t,
                SITE_POST,
                Mat::Oak,
                f,
                [um + su * POST_U, ty + POST_Y, pd],
                [POST_W, POST_H, POST_W],
            )?;
        }
    }
    for pd in POST_DS {
        face_box(
            t,
            SITE_BEAM,
            Mat::Oak,
            f,
            [um, ty + BEAM_Y, pd],
            [BEAM_W, BEAM_H, BEAM_T],
        )?;
    }
    for q in -SLAT_REACH..=SLAT_REACH {
        face_box(
            t,
            SITE_SLAT,
            Mat::Oak,
            f,
            [um + f64::from(q) * SLAT_STEP, ty + SLAT_Y, SLAT_D],
            [SLAT_W, SLAT_W, SLAT_L],
        )?;
    }
    Ok(())
}
