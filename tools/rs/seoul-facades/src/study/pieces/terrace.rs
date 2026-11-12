//! Ports `plantTerrace` (html lines 511 to 520): trees on the deck a setback leaves open, placed by rejection inside the
//! deck's inset and outside the keep-out round the block above (two draws per try and one per tree placed).

use crate::Result;
use crate::names::Helper;
use crate::study::Tower;
use crate::study::poly::{Offset, Poly, inside_poly, offset};
use crate::study::rng::Lcg;

/// The deck's inset from its edge (html line 514, `offset(poly, -10)`).
const DECK_INSET: f64 = -10.0;
/// The keep-out round the block above (html line 514, `offset(above, 12)`).
const ABOVE_KEEP: f64 = 12.0;
/// The tries per tree asked for (html line 515, `count * 30`).
const TRIES_PER_TREE: u32 = 30;
/// The least tree radius (html line 518, `6 + ...`).
const TREE_R_MIN: f64 = 6.0;
/// The tree radius's span above its least (html line 518, `rnd() * 6`).
const TREE_R_SPAN: f64 = 6.0;

/// `plantTerrace(T, poly, above, y, count)`: up to `count` trees at `y` on `poly`'s deck, clear of `above`.
pub fn plant_terrace(
    t: &mut Tower,
    rng: &mut Lcg,
    poly: &Poly,
    above: Option<&Poly>,
    y: f64,
    count: u32,
) -> Result<()> {
    t.within(Helper::PlantTerrace, |t| {
        let fold = |pick: fn(&[f64; 2]) -> f64, min: bool| {
            let values = poly.pts.iter().map(pick);
            if min {
                values.fold(f64::INFINITY, f64::min)
            } else {
                values.fold(f64::NEG_INFINITY, f64::max)
            }
        };
        let (x0, x1) = (fold(|p| p[0], true), fold(|p| p[0], false));
        let (z0, z1) = (fold(|p| p[1], true), fold(|p| p[1], false));
        let inner = offset(poly, Offset::Uniform(DECK_INSET));
        let keep = above.map(|above| offset(above, Offset::Uniform(ABOVE_KEEP)));
        let (tries, mut placed) = (count.saturating_mul(TRIES_PER_TREE), 0);
        let mut i = 0;
        while i < tries && placed < count {
            i += 1;
            let x = x0 + rng.rnd() * (x1 - x0);
            let z = z0 + rng.rnd() * (z1 - z0);
            if !inside_poly(&inner, x, z) || keep.as_ref().is_some_and(|keep| inside_poly(keep, x, z)) {
                continue;
            }
            t.tree(x, y, z, TREE_R_MIN + rng.rnd() * TREE_R_SPAN)?;
            placed += 1;
        }
        Ok(())
    })
}
