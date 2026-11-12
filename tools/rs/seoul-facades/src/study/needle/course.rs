//! One course of NEEDLE's shaft (html lines 649 to 767): its glass, the oak spandrel ring and band at a pagoda tier, and
//! per face the piers (whole, or feathering in three steps), their brackets, the corner light lines, the bays, the plant
//! floors' louvres, the fin (on the drum side's first two courses, its foot) and the corner planting; the seal on course
//! 18.

use super::State;
use super::bays::draw_bays;
use super::fin::draw_fin;
use super::foot::{FOOT_COURSES, draw_foot};
use super::shaft::{Course, Face, HALF, PLANT_FLOORS};
use super::sites;
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::fbox::fbox;
use crate::study::pieces::{band, bracket, louvres, seal, vline};
use crate::study::poly::{Offset, fpt, offset};
use crate::study::prism::PrismOpt;
use crate::study::ring::Profile;
use crate::study::rng::Lcg;

/// The course glass's texture offset (html line 652, `{ uv: 0.4 }`).
const GLASS_UV: f64 = 0.4;
/// The spandrel ring's drop below the roof level (html line 653, `roofs[k] - 14`).
const SPANDREL_DROP: f64 = 14.0;
/// The spandrel's face, in from the plan (html line 653, `-2`).
const SPANDREL_FACE: f64 = -2.0;
/// The spandrel's height (html line 653, `13`).
const SPANDREL_H: f64 = 13.0;
/// The spandrel ring's corner lift: none (html line 653, the last `0`).
const NO_LIFT: f64 = 0.0;
/// Piers on a main face and on a chamfer, less one (html line 656, `n = main ? 4 : 3`).
const MAIN_SPANS: usize = 4;
/// See [`MAIN_SPANS`].
const CORNER_SPANS: usize = 3;
/// Half the gap the piers leave for the fin (html line 657, `< 62`).
const FIN_GAP_HALF: f64 = 62.0;
/// The feathering steps, each `[from, to, share]` of the pier's height and its width's and depth's share (html line
/// 476).
const FEATHER_STEPS: [[f64; 3]; 3] = [[0.0, 0.5, 1.0], [0.5, 0.72, 0.7], [0.72, 1.0, 0.45]];
/// The piers' brackets' scale (html line 665).
const BRACKET_SCALE: f64 = 1.3;
/// The corner light lines, in thirds of the chamfer (html line 666, `f.L / 3`, `2 * f.L / 3`).
const CORNER_LINES: [f64; 2] = [1.0, 2.0];
/// See [`CORNER_LINES`].
const THIRDS: f64 = 3.0;
/// The corner light lines' depth (html line 666, `0.7`).
const CORNER_LINE_D: f64 = 0.7;
/// The louvres' run along the face, from its start (html line 684, `0`).
const LOUVRE_FROM: f64 = 0.0;
/// The band's eave projection (html line 766, `60`).
const BAND_P: f64 = 60.0;
/// The band's thickness (html line 766, `30`).
pub const BAND_T: f64 = 30.0;
/// The band's corner lift (html line 766, `40`).
pub const BAND_LIFT: f64 = 40.0;
/// The band's extra projection at the corners (html line 766, `25`).
const BAND_EXTRA: f64 = 25.0;
/// The band's lift length (html line 766, `150`).
const BAND_LEN: f64 = 150.0;
/// How far the band reaches in past the recess (html line 766, `rec + 1`).
const BAND_INN_PAST: f64 = 1.0;
/// The course that carries the seal (html line 767, `k === 18`).
const SEAL_COURSE: usize = 18;
/// The edge the seal sits on (html line 767, `fs[6]`, facing +z).
const SEAL_EDGE: usize = 6;
/// The seal's height (html line 767, `2850`).
const SEAL_Y: f64 = 2850.0;
/// The seal's depth out from the face (html line 767, `3`).
const SEAL_D: f64 = 3.0;
/// The seal's size (html line 767, `80`).
const SEAL_S: f64 = 80.0;
/// The planter's lift over the roof (html line 761, `roofs[k] + 30 + 40 * 0.9 - 14`: the band's thickness, its corner
/// lift times the rail's share of it (`railProf`, line 349), less this drop).
const PLANTER_DROP: f64 = 14.0;
/// The rail's share of the band's corner lift (html line 349, `lift * f * 0.9`, as line 761 reads it).
const RAIL_LIFT_SHARE: f64 = 0.9;
/// The planter's depth out from the face (html line 761, `30`).
const PLANTER_OUT: f64 = 30.0;
/// The planter's length as a share of the chamfer (html line 761, `f.L * 0.5`).
const PLANTER_SHARE: f64 = 0.5;
/// The planter's height (html line 761, `4`).
const PLANTER_H: f64 = 4.0;
/// The planter's depth (html line 761, `8`).
const PLANTER_T: f64 = 8.0;
/// The corner trees: their place along the chamfer and their radius (html lines 762 and 763).
const ROOF_TREES: [(f64, f64); 2] = [(0.3, 7.0), (0.7, 8.0)];
/// The corner trees' distance out from the face (html lines 762 and 763, `26`).
const TREE_OUT: f64 = 26.0;
/// The corner trees' lift over the roof (html lines 762 and 763, `roofs[k] + 42`).
const TREE_RISE: f64 = 42.0;
/// A box with no turn (`fbox`'s yaw, lean and pitch).
pub const NO_ANGLE: f64 = 0.0;

/// Course `k` (html lines 649 to 767), with the build's state `st`.
pub fn draw_course(t: &mut Tower, rng: &mut Lcg, st: &mut State<'_>, k: usize) -> Result<()> {
    let c = Course::new(k);
    let g = offset(&c.poly, Offset::Uniform(-c.rec));
    t.cursor.set_site(sites::COURSE_GLASS);
    t.prism(
        rng,
        Mat::Glass,
        &g,
        &g,
        c.ya,
        c.y1,
        PrismOpt {
            uv: Some(GLASS_UV),
            caps: true,
        },
    )?;
    if let Some(roof) = c.roof {
        let rec = c.rec;
        let prof: Profile = Box::new(move |_| {
            [
                [-rec, 0.0],
                [SPANDREL_FACE, 0.0],
                [SPANDREL_FACE, SPANDREL_H],
                [-rec, SPANDREL_H],
            ]
        });
        t.cursor.set_site(sites::SPANDREL);
        t.ring(Mat::Oak, &c.poly, roof - SPANDREL_DROP, &prof, NO_LIFT)?;
    }
    for f in &c.fs {
        draw_face(t, rng, st, &c, &Face::new(&c, f))?;
    }
    if let Some(roof) = c.roof {
        t.cursor.set_site(sites::TIER_BAND);
        band(
            t,
            &c.poly,
            roof,
            BAND_P,
            BAND_T,
            BAND_LIFT,
            BAND_EXTRA,
            BAND_LEN,
            c.rec + BAND_INN_PAST,
        )?;
    }
    if c.k == SEAL_COURSE {
        let f = &c.fs[SEAL_EDGE];
        t.cursor.set_site(sites::SEAL);
        seal(t, f, f.l / HALF, SEAL_Y, SEAL_D, SEAL_S)?;
    }
    Ok(())
}

/// One face of a course (html lines 656 to 764).
fn draw_face(t: &mut Tower, rng: &mut Lcg, st: &mut State<'_>, c: &Course, face: &Face<'_>) -> Result<()> {
    let f = face.f;
    let n = if face.main { MAIN_SPANS } else { CORNER_SPANS };
    let us: Vec<f64> = (0..=n)
        .map(|j| f.l * j as f64 / n as f64)
        .filter(|u| !(face.fin && (u - f.l / HALF).abs() < FIN_GAP_HALF))
        .collect();
    draw_piers(t, c, face, &us)?;
    if let Some(roof) = c.roof {
        t.cursor.set_site(sites::PIER_BRACKET);
        for u in &us {
            bracket(t, f, *u, roof, BRACKET_SCALE)?;
        }
    }
    if !face.main {
        t.cursor.set_site(sites::CORNER_LINE);
        for third in CORNER_LINES {
            vline(t, f, third * f.l / THIRDS, c.ya, c.y1, CORNER_LINE_D)?;
        }
    }
    draw_bays(t, rng, &mut st.fine, c, face, &us)?;
    t.cursor.set_site(sites::LOUVRES);
    for [p0, p1] in PLANT_FLOORS {
        if p0 >= c.ya && p1 <= c.y1 {
            louvres(t, f, p0, p1, c.rec, LOUVRE_FROM, f.l)?;
        }
    }
    if let Some(ft) = face.ft.filter(|ft| c.y0 < *ft) {
        if f.i == st.drum_face && c.k < FOOT_COURSES {
            if let Some(foot) = draw_foot(t, rng, c, f, ft, &st.env)? {
                st.foot = Some(foot);
            }
        } else {
            draw_fin(t, rng, c, f, ft)?;
        }
    }
    if let Some(roof) = c.roof.filter(|_| !face.main) {
        draw_roof_planting(t, f, roof)?;
    }
    Ok(())
}

/// The piers at `us` (html lines 658 to 664): whole, or on a feathering course in three steps back.
fn draw_piers(t: &mut Tower, c: &Course, face: &Face<'_>, us: &[f64]) -> Result<()> {
    let f = face.f;
    for u in us {
        if !c.feather {
            t.cursor.set_site(sites::PIER);
            fbox(
                t,
                Mat::Stone,
                f,
                *u,
                c.yc,
                -c.t / HALF,
                c.pw,
                c.h,
                c.t,
                NO_ANGLE,
                NO_ANGLE,
                NO_ANGLE,
            )?;
            continue;
        }
        t.cursor.set_site(sites::PIER_STEP);
        for [from, to, s] in FEATHER_STEPS {
            let tt = c.t * s;
            fbox(
                t,
                Mat::Stone,
                f,
                *u,
                c.ya + c.h * (from + to) / HALF,
                -c.t + tt / HALF,
                c.pw * s,
                c.h * (to - from),
                tt,
                NO_ANGLE,
                NO_ANGLE,
                NO_ANGLE,
            )?;
        }
    }
    Ok(())
}

/// The planting on a chamfer's roof stone (html lines 760 to 764): a planter and two trees.
fn draw_roof_planting(t: &mut Tower, f: &crate::study::poly::Edge, roof: f64) -> Result<()> {
    t.cursor.set_site(sites::PLANTER);
    fbox(
        t,
        Mat::Green,
        f,
        f.l / HALF,
        roof + BAND_T + BAND_LIFT * RAIL_LIFT_SHARE - PLANTER_DROP,
        PLANTER_OUT,
        f.l * PLANTER_SHARE,
        PLANTER_H,
        PLANTER_T,
        NO_ANGLE,
        NO_ANGLE,
        NO_ANGLE,
    )?;
    for (site, (along, r)) in sites::ROOF_TREES.into_iter().zip(ROOF_TREES) {
        let [x, z] = fpt(f, f.l * along, TREE_OUT);
        t.cursor.set_site(site);
        t.tree(x, roof + TREE_RISE, z, r)?;
    }
    Ok(())
}
