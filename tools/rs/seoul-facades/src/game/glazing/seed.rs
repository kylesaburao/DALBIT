//! The package's own random draws. The study's one sequence ([`crate::study::rng`]) ends with its last tower, and
//! nothing here reads or advances it: each piece that varies draws from a generator of its own, the study's kind
//! ([`Lcg`]) started from the study's start seed mixed with the piece's identity (its source's tag and its place on
//! it), so a piece's draws depend on nothing built before it and no study draw can shift.

use crate::study::PieceTag;
use crate::study::rng::{Lcg, SEED_START};

/// FNV-1a's 32-bit prime, the mix's multiplier.
const FNV_PRIME: u32 = 16_777_619;
/// Draws let go before the first one used, so seeds that differ in few bits give unrelated draws.
const WARM_UP: usize = 2;

/// What a generator is for: each use of one source has its own sequence.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Use {
    /// A room's silhouette.
    Silhouette,
    /// A balcony's door.
    Door,
}

/// The generator of `what` on the piece tagged `tag`, at `place` on it (a glass side and a room's index there, or
/// zeros).
pub fn generator(what: Use, tag: &PieceTag, place: [u32; 2]) -> Lcg {
    let words = [what as u32, tag.site, tag.call, place[0], place[1]];
    let seed = words
        .iter()
        .flat_map(|w| w.to_le_bytes())
        .fold(SEED_START, |h, byte| (h ^ u32::from(byte)).wrapping_mul(FNV_PRIME));
    let mut rng = Lcg(seed);
    for _ in 0..WARM_UP {
        rng.rnd();
    }
    rng
}

/// A draw from `rng` spread over `lo` to `hi`.
pub fn between(rng: &mut Lcg, lo: f64, hi: f64) -> f64 {
    lo + (hi - lo) * rng.rnd()
}
