//! NEEDLE's top (html lines 997 to 1021): the pagoda crown's three stone tiers, each under a roof stone, with piers and
//! brackets, a hanji screen behind two ajasal cells, fine verticals and a tree per face; the finial's two octagons; then
//! the base collar.

use super::bays::{AJASAL_BT, AJASAL_BW, FINE_T, FINE_W};
use super::course::NO_ANGLE;
use super::fin::SOLID;
use super::shaft::{HALF, NO_TURN, RECESS};
use super::sites;
use crate::Result;
use crate::names::{Mat, StudyTower};
use crate::study::Tower;
use crate::study::fbox::fbox;
use crate::study::jsmath::js_round;
use crate::study::pieces::{aja_cell, band, bracket, collar, collar_seat};
use crate::study::poly::{Edge, Offset, Poly, chamfer_rect, edges, fpt, offset};
use crate::study::prism::PrismOpt;
use crate::study::rng::Lcg;
use crate::study::site::{SiteData, StadiumBay};

/// The crown's tiers, each `[side, foot, top]` (html line 998).
const TIERS: [[f64; 3]; 3] = [
    [470.0, 3000.0, 3100.0],
    [400.0, 3100.0, 3200.0],
    [320.0, 3200.0, 3290.0],
];
/// The crown's and finial's chamfer share: an even octagon (html lines 999 and 1018, `0.2929`).
const OCTAGON: f64 = 0.2929;
/// The roof stone's drop below the tier's top (html line 999, `rt = y1 - 20`).
const ROOF_DROP: f64 = 20.0;
/// The glass's recess (html line 999, `offset(poly, -8)`).
const GLASS_RECESS: f64 = 8.0;
/// The plinth's height (html lines 1000, 1001 and 1005, `y0 + 10`).
const PLINTH_H: f64 = 10.0;
/// The glass's texture offset (html line 1000, `{ uv: 0.55 }`).
const GLASS_UV: f64 = 0.55;
/// The roof stone's foot below the roof level (html lines 1000, 1002 and 1005, `rt - 14`).
const ROOF_FOOT: f64 = 14.0;
/// The roof stone's top above the roof level (html line 1002, `rt + 19`).
const ROOF_TOP: f64 = 19.0;
/// The band's eave projection (html line 1003, `40`).
const BAND_P: f64 = 40.0;
/// The band's thickness (html line 1003, `20`).
const BAND_T: f64 = 20.0;
/// The band's corner lift (html line 1003, `30`).
const BAND_LIFT: f64 = 30.0;
/// The band's extra projection at the corners (html line 1003, `20`).
const BAND_EXTRA: f64 = 20.0;
/// The band's lift length (html line 1003, `100`).
const BAND_LEN: f64 = 100.0;
/// How far the band reaches in (html line 1003, `2`).
const BAND_INN: f64 = 2.0;
/// The face's spans between piers (html line 1006, `j <= 3`, `f.L * j / 3`), and its thirds (line 1007).
const SPANS: usize = 3;
/// The piers' place in from the face (html line 1006, `-4.5`).
const PIER_D: f64 = -4.5;
/// The piers' width (html line 1006, `12`).
const PIER_W: f64 = 12.0;
/// The piers' depth (html line 1006, `9`).
const PIER_T: f64 = 9.0;
/// The brackets' scale (html line 1006, `1`).
const BRACKET_SCALE: f64 = 1.0;
/// The middle third's bounds: the third points (html line 1007, `f.L / 3`, `2 * f.L / 3`).
const MIDDLE_THIRDS: [f64; 2] = [1.0, 2.0];
/// The screen's inset from the third points, and the fine runs' (html lines 1007 and 1011, `+ 7`, `- 7`).
const SCREEN_INSET: f64 = 7.0;
/// The hanji's place in from the face (html line 1008, `-7`).
const HANJI_D: f64 = -7.0;
/// The screen's trim in the plinth-to-roof height (html lines 1008 to 1010, `yb - ya - 4`).
const SCREEN_TRIM: f64 = 4.0;
/// The hanji's depth (html line 1008, `0.5`).
const HANJI_T: f64 = 0.5;
/// The ajasal's lift over the plinth (html lines 1009 and 1010, `ya + 2`).
const AJASAL_RISE: f64 = 2.0;
/// The ajasal's place in from the face (html lines 1009 and 1010, `-4`).
const AJASAL_D: f64 = -4.0;
/// The ajasal cells: the lower, then the upper (html lines 1009 and 1010, `ya + 2`, `ya + 2 + (yb - ya - 4) / 2`).
const AJASAL_CELLS: [f64; 2] = [0.0, 1.0];
/// The fine runs' margin at the face's ends (html line 1011, `6`, `f.L - 6`).
const FINE_EDGE: f64 = 6.0;
/// The fine verticals' spacing (html line 1012, `/ 5`).
const FINE_SPACING: f64 = 5.0;
/// The fine verticals' place in from the face (html line 1013, `-5.5`).
const FINE_D: f64 = -5.5;
/// The tree's distance out from the face (html line 1015, `16`).
const TREE_OUT: f64 = 16.0;
/// The tree's lift over the tier's top (html line 1015, `y1 + 1`).
const TREE_RISE: f64 = 1.0;
/// The tree's radius (html line 1015, `6`).
const TREE_R: f64 = 6.0;
/// The finial's side (html line 1018, `o1`).
const FINIAL_SIDE: f64 = 140.0;
/// The finial ring's side (html line 1018, `o2`).
const FINIAL_RING_SIDE: f64 = 170.0;
/// The finial's foot and top (html line 1019).
const FINIAL_Y: [f64; 2] = [3290.0, 3333.0];
/// The finial ring's foot and top (html line 1020).
const FINIAL_RING_Y: [f64; 2] = [3305.0, 3314.0];

/// The crown, the finial and the base collar round `base` on the site `data` (html lines 998 to 1021); returns the
/// collar's bay (`T.collarBay`).
pub fn draw_top(t: &mut Tower, rng: &mut Lcg, data: &SiteData, base: &Poly) -> Result<StadiumBay> {
    for tier in TIERS {
        draw_tier(t, rng, tier)?;
    }
    let o1 = chamfer_rect(FINIAL_SIDE, FINIAL_SIDE, OCTAGON, NO_TURN);
    let o2 = chamfer_rect(FINIAL_RING_SIDE, FINIAL_RING_SIDE, OCTAGON, NO_TURN);
    t.cursor.set_site(sites::FINIAL);
    t.prism(rng, Mat::SigAbronze, &o1, &o1, FINIAL_Y[0], FINIAL_Y[1], SOLID)?;
    t.cursor.set_site(sites::FINIAL_RING);
    t.prism(
        rng,
        Mat::SigAbronze,
        &o2,
        &o2,
        FINIAL_RING_Y[0],
        FINIAL_RING_Y[1],
        SOLID,
    )?;
    t.cursor.set_site(sites::COLLAR);
    let bay = collar(t, rng, data, base, StudyTower::Needle, RECESS[0])?;
    t.cursor.set_site(sites::SEAT);
    t.collar_seat = Some(collar_seat(t, rng, data, base, StudyTower::Needle, RECESS[0], &bay)?);
    Ok(bay)
}

/// One crown tier `[side, y0, y1]` (html lines 999 to 1016).
fn draw_tier(t: &mut Tower, rng: &mut Lcg, [side, y0, y1]: [f64; 3]) -> Result<()> {
    let poly = chamfer_rect(side, side, OCTAGON, NO_TURN);
    let fs = edges(&poly);
    let rt = y1 - ROOF_DROP;
    let g = offset(&poly, Offset::Uniform(-GLASS_RECESS));
    t.cursor.set_site(sites::CROWN_GLASS);
    let glass = PrismOpt {
        uv: Some(GLASS_UV),
        caps: true,
    };
    t.prism(rng, Mat::Glass, &g, &g, y0 + PLINTH_H, rt - ROOF_FOOT, glass)?;
    t.cursor.set_site(sites::CROWN_PLINTH);
    t.prism(rng, Mat::Stone, &poly, &poly, y0, y0 + PLINTH_H, SOLID)?;
    t.cursor.set_site(sites::CROWN_ROOF);
    t.prism(rng, Mat::Stone, &poly, &poly, rt - ROOF_FOOT, rt + ROOF_TOP, SOLID)?;
    t.cursor.set_site(sites::CROWN_BAND);
    band(t, &poly, rt, BAND_P, BAND_T, BAND_LIFT, BAND_EXTRA, BAND_LEN, BAND_INN)?;
    for f in &fs {
        draw_tier_face(t, f, [y0 + PLINTH_H, rt - ROOF_FOOT], rt, y1)?;
    }
    Ok(())
}

/// One face of a crown tier (html lines 1005 to 1015): its glass runs `[ya, yb]` under the roof level `rt`, the tier
/// tops out at `y1`.
fn draw_tier_face(t: &mut Tower, f: &Edge, [ya, yb]: [f64; 2], rt: f64, y1: f64) -> Result<()> {
    let thirds = SPANS as f64;
    t.cursor.set_site(sites::CROWN_PIER);
    for j in 0..=SPANS {
        let u = f.l * j as f64 / thirds;
        fbox(
            t,
            Mat::Stone,
            f,
            u,
            (ya + yb) / HALF,
            PIER_D,
            PIER_W,
            yb - ya,
            PIER_T,
            NO_ANGLE,
            NO_ANGLE,
            NO_ANGLE,
        )?;
        bracket(t, f, u, rt, BRACKET_SCALE)?;
    }
    let ua = MIDDLE_THIRDS[0] * f.l / thirds + SCREEN_INSET;
    let ub = MIDDLE_THIRDS[1] * f.l / thirds - SCREEN_INSET;
    let screen_h = yb - ya - SCREEN_TRIM;
    t.cursor.set_site(sites::CROWN_HANJI);
    fbox(
        t,
        Mat::Hanji,
        f,
        (ua + ub) / HALF,
        (ya + yb) / HALF,
        HANJI_D,
        ub - ua,
        screen_h,
        HANJI_T,
        NO_ANGLE,
        NO_ANGLE,
        NO_ANGLE,
    )?;
    for (site, cell) in sites::CROWN_AJASAL.into_iter().zip(AJASAL_CELLS) {
        t.cursor.set_site(site);
        let foot = ya + AJASAL_RISE + cell * (screen_h / HALF);
        aja_cell(
            t,
            Mat::Bronze,
            f,
            ua,
            foot,
            ub - ua,
            screen_h / HALF,
            AJASAL_D,
            AJASAL_BW,
            AJASAL_BT,
        )?;
    }
    t.cursor.set_site(sites::CROWN_FINE);
    let runs = [
        [FINE_EDGE, MIDDLE_THIRDS[0] * f.l / thirds - SCREEN_INSET],
        [MIDDLE_THIRDS[1] * f.l / thirds + SCREEN_INSET, f.l - FINE_EDGE],
    ];
    for [r0, r1] in runs {
        let m = js_round((r1 - r0) / FINE_SPACING);
        let mut q = 1.0;
        while q < m {
            let u = r0 + (r1 - r0) * q / m;
            fbox(
                t,
                Mat::Bronze,
                f,
                u,
                (ya + yb) / HALF,
                FINE_D,
                FINE_W,
                yb - ya,
                FINE_T,
                NO_ANGLE,
                NO_ANGLE,
                NO_ANGLE,
            )?;
            q += 1.0;
        }
    }
    let [x, z] = fpt(f, f.l / HALF, TREE_OUT);
    t.cursor.set_site(sites::CROWN_TREE);
    t.tree(x, y1 + TREE_RISE, z, TREE_R)
}
