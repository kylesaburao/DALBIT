//! One SKY GATE segment (html lines 1036 to 1126): its glass in slices, each face by its kind (the opening's inner face,
//! a corner mass or leg end, or a framed face), then its band and soffit.

use super::segs::Seg;
use super::{at, frames, terrace};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::pieces::{band, glass_slices};
use crate::study::poly::{Edge, EdgeTag, F, Offset, Poly, Stack, edges, offset, stack};
use crate::study::prism::PrismOpt;
use crate::study::rng::Lcg;

/// The inner face's glass inset (html line 1037, `f.tag === 'i' ? -1.5 : -rec`).
const INNER_GLASS_INSET: f64 = 1.5;
/// The band's drop below the top (html line 1038, `top - 30`).
const BAND_DROP: f64 = 30.0;
/// The plant floors' drop below the band (html line 1038, `bandY - 28`).
const PLANT_DROP: f64 = 28.0;
/// The tiers' target height, in floors (html line 1038, `10 * F`).
const TIER_FLOORS: f64 = 10.0;
/// The band's eave projection, depth, corner lift, extra reach and lift length (html lines 1126 and 1137,
/// `band(T, poly, y, 22, 30, 25, 25, 120, inn)`), shared with the lintel's band.
pub(super) const BAND_P: f64 = 22.0;
pub(super) const BAND_T: f64 = 30.0;
pub(super) const BAND_LIFT: f64 = 25.0;
pub(super) const BAND_EXTRA: f64 = 25.0;
pub(super) const BAND_LEN: f64 = 120.0;
/// The band's reach in behind the face beyond the recess (html line 1126, `rec + 1`).
const BAND_INN_OVER_REC: f64 = 1.0;
/// The soffit's half-thickness about the top (html line 1126, `top - 1` to `top + 1`).
const SOFFIT_HALF: f64 = 1.0;

/// The html lines of the segment's own drawing calls.
const SITE_GLASS: u32 = 1039;
const SITE_BAND: u32 = 1126;

/// A segment's levels and tiers (html line 1038, with the plant floors under the band added at line 1040).
pub(super) struct Levels {
    /// The band's foot (`bandY`), the top when the segment has no band.
    pub band_y: f64,
    /// The plant floors' foot (`plantY`).
    pub plant_y: f64,
    /// The tiers, and the plant floors (`st`).
    pub st: Stack,
}

/// What a face's builder reads of its segment (html lines 1036 to 1040).
pub(super) struct SegCtx<'a> {
    /// The segment's index (`si`).
    pub si: usize,
    /// Its row in the study's `segs`.
    pub spec: &'a Seg,
    /// Its levels.
    pub levels: &'a Levels,
}

/// One segment `spec` (index `si`) on `poly` (html lines 1036 to 1126).
pub(super) fn build(t: &mut Tower, rng: &mut Lcg, si: usize, spec: &Seg, poly: &Poly) -> Result<()> {
    let fs = edges(poly);
    let (rec, top) = (spec.rec, spec.y1);
    let inset = |f: &Edge| {
        if f.tag == EdgeTag::Inner {
            -INNER_GLASS_INSET
        } else {
            -rec
        }
    };
    let g = offset(poly, Offset::ByEdge(&inset));
    let band_y = if spec.band { top - BAND_DROP } else { top };
    let plant_y = band_y - PLANT_DROP;
    let mut st = stack(spec.y0, plant_y, TIER_FLOORS * F, spec.mid);
    let ys: Vec<f64> = std::iter::once(spec.y0)
        .chain(st.tiers.iter().map(|tier| tier[1]))
        .chain(std::iter::once(top))
        .collect();
    at(t, SITE_GLASS);
    glass_slices(t, rng, &g, &ys)?;
    st.plants.push([plant_y, band_y]);
    let levels = Levels { band_y, plant_y, st };
    let ctx = SegCtx {
        si,
        spec,
        levels: &levels,
    };
    for (fi, f) in fs.iter().enumerate() {
        if f.tag == EdgeTag::Inner {
            terrace::inner_face(t, rng, spec, f)?;
        } else {
            frames::face(t, rng, &ctx, fi, f)?;
        }
    }
    if spec.band {
        at(t, SITE_BAND);
        band(
            t,
            poly,
            band_y,
            BAND_P,
            BAND_T,
            BAND_LIFT,
            BAND_EXTRA,
            BAND_LEN,
            rec + BAND_INN_OVER_REC,
        )?;
        t.prism(
            rng,
            Mat::Soffit,
            poly,
            poly,
            top - SOFFIT_HALF,
            top + SOFFIT_HALF,
            PrismOpt::default(),
        )?;
    }
    Ok(())
}
