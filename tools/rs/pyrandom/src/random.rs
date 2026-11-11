//! [`Random`]: CPython 3.9's `random.Random` with an int seed, method by method (`Lib/random.py` and
//! `Modules/_randommodule.c` of 3.9). Each method draws the same words from the generator in the same order as its
//! Python namesake, so a seeded sequence of calls gives the same values, bit for bit.

use crate::error::Error;
use crate::mt::Mt19937;

/// The widest `getrandbits` this crate returns, the bits of a `u128`.
pub const GETRANDBITS_MAX: u32 = u128::BITS;
/// The bits in one generator word.
const WORD_BITS: u32 = u32::BITS;
/// `random()`'s word shifts: the first word keeps 27 bits, the second 26 (`random_random` in `_randommodule.c`).
const RANDOM_A_SHIFT: u32 = 5;
const RANDOM_B_SHIFT: u32 = 6;
/// 2^26, which places the first word's 27 bits above the second word's 26 (`random_random`'s `67108864.0`).
const RANDOM_A_SCALE: f64 = 67_108_864.0;
/// 2^53, the denominator of the 53-bit float (`random_random`'s `9007199254740992.0`).
const RANDOM_DENOMINATOR: f64 = 9_007_199_254_740_992.0;

/// A generator seeded and drawn exactly as CPython 3.9's `random.Random`.
#[derive(Clone, Debug)]
pub struct Random {
    mt: Mt19937,
}

impl Random {
    /// `random.Random(seed)` for an int seed: all of its bits are used, and its sign is dropped (`abs(seed)`).
    pub fn new(seed: i128) -> Self {
        Self {
            mt: Mt19937::from_key(&key_from_int(seed)),
        }
    }

    /// `seed(seed)` for an int seed: restarts the generator as [`Random::new`] does.
    pub fn seed(&mut self, seed: i128) {
        *self = Self::new(seed);
    }

    /// `random()`: a float in [0, 1) from two words, 27 and 26 of their bits, as 53-bit `(a * 2^26 + b) / 2^53`.
    pub fn random(&mut self) -> f64 {
        let a = self.mt.next_u32() >> RANDOM_A_SHIFT;
        let b = self.mt.next_u32() >> RANDOM_B_SHIFT;
        (f64::from(a) * RANDOM_A_SCALE + f64::from(b)) * (1.0 / RANDOM_DENOMINATOR)
    }

    /// `getrandbits(k)`: an integer of `k` random bits. Up to 32 bits come from one word's top bits; more fill 32-bit
    /// words from the least significant, the last word keeping its top bits. `k = 0` gives 0 and draws nothing.
    pub fn getrandbits(&mut self, k: u32) -> Result<u128, Error> {
        if k > GETRANDBITS_MAX {
            return Err(Error::TooManyBits { bits: k });
        }
        Ok(self.bits(k))
    }

    /// `getrandbits` for `k` at most [`GETRANDBITS_MAX`].
    fn bits(&mut self, k: u32) -> u128 {
        if k == 0 {
            return 0;
        }
        if k <= WORD_BITS {
            return u128::from(self.mt.next_u32() >> (WORD_BITS - k));
        }
        let mut out = 0u128;
        let mut left = k;
        let mut shift = 0;
        while left > 0 {
            let mut word = self.mt.next_u32();
            if left < WORD_BITS {
                word >>= WORD_BITS - left;
            }
            out |= u128::from(word) << shift;
            shift += WORD_BITS;
            left = left.saturating_sub(WORD_BITS);
        }
        out
    }

    /// `_randbelow(n)` (`_randbelow_with_getrandbits`, the one 3.9's `Random` uses): an integer in [0, n), drawing
    /// `n.bit_length()` bits until the value falls below `n`. `n = 0` gives 0 and draws nothing.
    pub fn randbelow(&mut self, n: u128) -> u128 {
        if n == 0 {
            return 0;
        }
        let k = GETRANDBITS_MAX - n.leading_zeros();
        let mut r = self.bits(k);
        while r >= n {
            r = self.bits(k);
        }
        r
    }

    /// `randrange(stop)`: an integer in [0, stop). Fails as CPython does when `stop <= 0`.
    pub fn randrange_below(&mut self, stop: i64) -> Result<i64, Error> {
        if stop <= 0 {
            return Err(Error::EmptyRangeBelow);
        }
        let r = self.randbelow(stop.unsigned_abs().into());
        // r < stop, an i64.
        Ok(r as i64)
    }

    /// `randrange(start, stop, step)`: a value of `range(start, stop, step)`. Fails as CPython does on an empty
    /// range or a zero step, before drawing anything.
    pub fn randrange(&mut self, start: i64, stop: i64, step: i64) -> Result<i64, Error> {
        let r = self.randrange_wide(start.into(), stop.into(), step.into())?;
        // The value lies in range(start, stop, step), so between two i64 values, and the cast is exact.
        Ok(r as i64)
    }

    /// `randint(a, b)`: an integer in [a, b], as `randrange(a, b + 1)`.
    pub fn randint(&mut self, a: i64, b: i64) -> Result<i64, Error> {
        let r = self.randrange_wide(a.into(), i128::from(b) + 1, 1)?;
        // The value lies in [a, b], so the cast is exact.
        Ok(r as i64)
    }

    /// `randrange`'s body over i128, wide enough for any i64 arguments and `b + 1` of `randint`.
    fn randrange_wide(&mut self, start: i128, stop: i128, step: i128) -> Result<i128, Error> {
        let width = stop - start;
        if step == 1 {
            if width > 0 {
                return Ok(start + self.randbelow_wide(width));
            }
            return Err(Error::EmptyRange { start, stop, width });
        }
        let n = match step {
            0 => return Err(Error::ZeroStep),
            s if s > 0 => floor_div(width + s - 1, s),
            s => floor_div(width + s + 1, s),
        };
        if n <= 0 {
            return Err(Error::EmptySteppedRange);
        }
        Ok(start + step * self.randbelow_wide(n))
    }

    /// `_randbelow` of a positive i128 (a range's width or count from i64 arguments, below 2^65).
    fn randbelow_wide(&mut self, n: i128) -> i128 {
        // n > 0 and below 2^65, and the result is below n, so both casts are exact.
        self.randbelow(n as u128) as i128
    }

    /// `uniform(a, b)`: `a + (b - a) * random()`, in that order of operations.
    pub fn uniform(&mut self, a: f64, b: f64) -> f64 {
        a + (b - a) * self.random()
    }

    /// `choice(seq)`: `seq[_randbelow(len(seq))]`. An empty sequence fails, drawing nothing, as CPython's does.
    pub fn choice<'a, T>(&mut self, seq: &'a [T]) -> Result<&'a T, Error> {
        let i = self.randbelow_index(seq.len());
        seq.get(i).ok_or(Error::EmptySequence)
    }

    /// `_randbelow` of a length: an index in [0, len), or 0 for an empty length.
    pub(crate) fn randbelow_index(&mut self, len: usize) -> usize {
        // A usize fits a u128, and the result is below len, so the cast back is exact.
        self.randbelow(len as u128) as usize
    }
}

/// `random_seed`'s key for an int: the 32-bit words of `abs(seed)`, least significant first, as many as its bit
/// length needs, and at least one (seed 0 gives `[0]`).
fn key_from_int(seed: i128) -> Vec<u32> {
    let mut n = seed.unsigned_abs();
    let mut key = Vec::new();
    loop {
        // The mask keeps the low word, so the cast is exact.
        key.push((n & u128::from(u32::MAX)) as u32);
        n >>= WORD_BITS;
        if n == 0 {
            return key;
        }
    }
}

/// Python's `//` on integers: the quotient rounded toward negative infinity. `d` is non-zero.
fn floor_div(n: i128, d: i128) -> i128 {
    let q = n / d;
    if (n % d != 0) && ((n < 0) != (d < 0)) { q - 1 } else { q }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn key_words() {
        assert_eq!(key_from_int(0), vec![0]);
        assert_eq!(key_from_int(-5), vec![5]);
        assert_eq!(key_from_int(1 << 32), vec![0, 1]);
        assert_eq!(key_from_int(i128::MIN), vec![0, 0, 0, 1 << 31]);
    }

    #[test]
    fn floor_division() {
        assert_eq!(floor_div(7, 2), 3);
        assert_eq!(floor_div(-7, 2), -4);
        assert_eq!(floor_div(7, -2), -4);
        assert_eq!(floor_div(-7, -2), 3);
        assert_eq!(floor_div(-6, 2), -3);
    }
}
