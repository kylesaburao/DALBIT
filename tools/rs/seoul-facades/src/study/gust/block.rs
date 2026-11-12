//! One GUST block (html lines 534 to 606): the top block's giwa slab, the glass in slices, the tiers, the plant bands'
//! louvres, the top block's crown, the joint band and soffit, the band's brackets, the terrace's green edge and its
//! trees.

use super::blocks::{JUNCTION_UNDER, PLANT_BAND, Planned, TOP_BLOCK, TOP_SLAB, levels};
use super::tier::{self, Tier};
use super::{HALVE, SOLID, at, face_box};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::jsmath::js_round;
use crate::study::pieces::{band, bracket, diag_bars, glass_slices, louvres, plant_terrace};
use crate::study::poly::{Edge, EdgeTag, F, Offset, Poly, edges, offset, stack};
use crate::study::rng::Lcg;

/// The louvres run the whole face from its start (html line 588, `0, f.L`).
const LOUVRE_U0: f64 = 0.0;
/// The crown attic's inset from the outline (html line 590, `offset(poly, -1)`).
const CROWN_INSET: f64 = -1.0;
/// The crown's hanji on each main face: its height over the plant band's foot, depth, share of the face, height and
/// thickness (html line 594).
const CROWN_HANJI_Y: f64 = 42.0;
const CROWN_HANJI_D: f64 = -0.6;
const CROWN_HANJI_SHARE: f64 = 0.6;
const CROWN_HANJI_H: f64 = 18.0;
const CROWN_HANJI_T: f64 = 0.5;
/// The crown's bitsal: its ends as shares of the face, its foot and top over the plant band's foot, spacing, depth,
/// bar width and bar thickness (html line 595).
const CROWN_BITSAL_U0: f64 = 0.2;
const CROWN_BITSAL_U1: f64 = 0.8;
const CROWN_BITSAL_Y0: f64 = 33.0;
const CROWN_BITSAL_Y1: f64 = 51.0;
const CROWN_BITSAL_SP: f64 = 7.0;
const CROWN_BITSAL_D: f64 = 0.6;
const CROWN_BITSAL_BW: f64 = 1.2;
const CROWN_BITSAL_BT: f64 = 1.5;
/// The joint band's eave: projection, thickness, corner lift, extra projection, corner-lift length and reach inside
/// past the recess (html line 598, `22, 30, 25, 25, 120, rec + 1`).
const BAND_P: f64 = 22.0;
const BAND_T: f64 = 30.0;
const BAND_LIFT: f64 = 25.0;
const BAND_EXTRA: f64 = 25.0;
const BAND_LIFT_LEN: f64 = 120.0;
const BAND_INN: f64 = 1.0;
/// The soffit slab's half-thickness about the block's top; the terrace's trees stand on it (html lines 599 and 606).
const SOFFIT_HALF: f64 = 1.0;
/// The band's brackets on each main face: the least count, the pitch and the end margin (html lines 602 and 603).
const BRACKET_MIN: f64 = 2.0;
const BRACKET_PITCH: f64 = 64.0;
const BRACKET_END: f64 = 6.0;
/// The band's brackets' scale (html line 603).
const BRACKET_SCALE: f64 = 1.0;
/// The terrace's green edge on each main face: height over the top, depth out, share of the face, height and
/// thickness (html line 604).
const GREEN_Y: f64 = 2.5;
const GREEN_D: f64 = 8.0;
const GREEN_SHARE: f64 = 0.7;
const GREEN_H: f64 = 3.0;
const GREEN_T: f64 = 6.0;
/// The trees each terrace aims for (html line 606).
const TERRACE_TREES: u32 = 46;

/// The block's sites: the html line of each drawing call.
const SITE_TOP_SLAB: u32 = 537;
const SITE_GLASS: u32 = 539;
const SITE_LOUVRES: u32 = 588;
const SITE_CROWN: u32 = 591;
const SITE_CROWN_HANJI: u32 = 594;
const SITE_CROWN_BITSAL: u32 = 595;
const SITE_BAND: u32 = 598;
const SITE_SOFFIT: u32 = 599;
const SITE_BRACKETS: u32 = 603;
const SITE_GREEN: u32 = 604;
const SITE_TERRACE: u32 = 606;

/// Block `k` of `blocks`; `junction` is the junction storey's outline, which block [`JUNCTION_UNDER`]'s trees keep
/// clear of (html lines 535 to 606).
pub(super) fn build(t: &mut Tower, rng: &mut Lcg, blocks: &[Planned], junction: &Poly, k: usize) -> Result<()> {
    let Planned { b, poly } = &blocks[k];
    let fs = edges(poly);
    let rec = b.rec;
    let g = offset(poly, Offset::Uniform(-rec));
    let lv = levels(b, k);
    if k == TOP_BLOCK {
        at(t, SITE_TOP_SLAB);
        t.prism(rng, Mat::Giwa, poly, poly, b.y0, b.y0 + TOP_SLAB, SOLID)?;
    }
    let st = stack(lv.yb, lv.plant_y, b.tf * F, b.mid);
    let mut ys = vec![lv.yb];
    ys.extend(st.tiers.iter().map(|tr| tr[1]));
    ys.push(lv.top);
    at(t, SITE_GLASS);
    glass_slices(t, rng, &g, &ys)?;
    for (ti, tr) in st.tiers.iter().enumerate() {
        tier::build(t, rng, b, poly, &fs, &Tier::new(*tr, k, ti))?;
    }
    let mut plants = st.plants.clone();
    plants.push([lv.plant_y, lv.plant_y + PLANT_BAND]);
    for p in &plants {
        for f in &fs {
            at(t, SITE_LOUVRES);
            louvres(t, f, p[0], p[1], rec, LOUVRE_U0, f.l)?;
        }
    }
    if k == TOP_BLOCK {
        crown(t, rng, poly, &fs, lv.plant_y, lv.band_y)?;
    }
    at(t, SITE_BAND);
    band(
        t,
        poly,
        lv.band_y,
        BAND_P,
        BAND_T,
        BAND_LIFT,
        BAND_EXTRA,
        BAND_LIFT_LEN,
        rec + BAND_INN,
    )?;
    at(t, SITE_SOFFIT);
    t.prism(
        rng,
        Mat::Soffit,
        poly,
        poly,
        lv.top - SOFFIT_HALF,
        lv.top + SOFFIT_HALF,
        SOLID,
    )?;
    for f in fs.iter().filter(|f| f.tag == EdgeTag::Main) {
        let n = BRACKET_MIN.max(js_round(f.l / BRACKET_PITCH));
        let mut j = 0.0;
        while j <= n {
            at(t, SITE_BRACKETS);
            let u = (f.l - BRACKET_END).min(BRACKET_END.max(f.l * j / n));
            bracket(t, f, u, lv.band_y, BRACKET_SCALE)?;
            j += 1.0;
        }
        if k < TOP_BLOCK {
            at(t, SITE_GREEN);
            let c = [f.l / HALVE, lv.top + GREEN_Y, GREEN_D];
            face_box(t, Mat::Green, f, c, [f.l * GREEN_SHARE, GREEN_H, GREEN_T])?;
        }
    }
    if k < TOP_BLOCK {
        let above = if k < JUNCTION_UNDER {
            &blocks[k + 1].poly
        } else {
            junction
        };
        at(t, SITE_TERRACE);
        plant_terrace(t, rng, poly, Some(above), lv.top + SOFFIT_HALF, TERRACE_TREES)?;
    }
    Ok(())
}

/// The top block's crown: a stone attic between the plant band and the band, a lit hanji screen under bitsal on each
/// main face (html lines 590 to 596).
fn crown(t: &mut Tower, rng: &mut Lcg, poly: &Poly, fs: &[Edge], plant_y: f64, band_y: f64) -> Result<()> {
    let ins = offset(poly, Offset::Uniform(CROWN_INSET));
    at(t, SITE_CROWN);
    t.prism(rng, Mat::Stone, &ins, &ins, plant_y + PLANT_BAND, band_y, SOLID)?;
    for f in fs.iter().filter(|f| f.tag == EdgeTag::Main) {
        at(t, SITE_CROWN_HANJI);
        let c = [f.l / HALVE, plant_y + CROWN_HANJI_Y, CROWN_HANJI_D];
        face_box(
            t,
            Mat::Hanji,
            f,
            c,
            [f.l * CROWN_HANJI_SHARE, CROWN_HANJI_H, CROWN_HANJI_T],
        )?;
        at(t, SITE_CROWN_BITSAL);
        let (u0, u1) = (f.l * CROWN_BITSAL_U0, f.l * CROWN_BITSAL_U1);
        let (y0, y1) = (plant_y + CROWN_BITSAL_Y0, plant_y + CROWN_BITSAL_Y1);
        let (d, bw, bt) = (CROWN_BITSAL_D, CROWN_BITSAL_BW, CROWN_BITSAL_BT);
        diag_bars(t, Mat::Bronze, f, u0, u1, y0, y1, CROWN_BITSAL_SP, d, bw, bt)?;
    }
    Ok(())
}
