//! Ports the study's random numbers: `rnd` (html line 77), a 32-bit linear congruential generator over one global seed
//! (set at line 76), which the lit-room textures draw from first, then the towers in the build order. The port is
//! exact: the seed is a `u32` advanced with wrapping arithmetic, which is what the study's `>>> 0` computes, and the
//! draw is the seed over 2^32, exact in an f64.

/// The study's starting seed (html line 76, `var seed = 20261111`).
pub const SEED_START: u32 = 20_261_111;
/// The generator's multiplier (html line 77).
const MULTIPLIER: u32 = 1_664_525;
/// The generator's increment (html line 77).
const INCREMENT: u32 = 1_013_904_223;
/// The divisor that maps a seed into [0, 1): 2^32 (html line 77, `seed / 4294967296`).
const SPAN: f64 = 4_294_967_296.0;

/// The study's generator: its state is the global `seed`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Lcg(pub u32);

impl Default for Lcg {
    /// The generator at the study's start ([`SEED_START`]).
    fn default() -> Self {
        Self(SEED_START)
    }
}

impl Lcg {
    /// The generator at the study's start ([`SEED_START`]).
    pub fn new() -> Self {
        Self::default()
    }

    /// The next number in [0, 1), advancing the seed (`rnd`: `seed = (seed * 1664525 + 1013904223) >>> 0;
    /// return seed / 4294967296`).
    pub fn rnd(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(MULTIPLIER).wrapping_add(INCREMENT);
        f64::from(self.0) / SPAN
    }

    /// The current seed (the study's global `seed`).
    pub fn seed(&self) -> u32 {
        self.0
    }
}
