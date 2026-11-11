//! `Random.sample` of CPython 3.9 (`Lib/random.py`), without its `counts` argument: k distinct positions of a
//! population, in selection order, by the same one of its two strategies and the same draws.

use std::collections::BTreeSet;

use crate::error::Error;
use crate::random::Random;

/// `sample`'s `setsize` before the set's table: "size of a small set minus size of an empty list" (`random.py`).
const SMALL_SET_SIZE: usize = 21;
/// Above this many selections, `sample` adds the set's table size to `setsize` (`random.py`'s `if k > 5`).
const SMALL_SET_MAX_K: usize = 5;
/// `random.py`'s table size: `4 ** ceil(log(k * 3, 4))`.
const TABLE_BASE: usize = 4;
const TABLE_K_FACTOR: usize = 3;

impl Random {
    /// `sample(range(n), k)`: k distinct indices in [0, n), in selection order. Fails as CPython does when `k > n`,
    /// before drawing anything.
    ///
    /// When `n <= setsize` it draws from a pool list (`_randbelow(n - i)`, the chosen slot refilled from the pool's
    /// end), else it draws `_randbelow(n)` until it gets an index not yet selected.
    pub fn sample_indices(&mut self, n: usize, k: usize) -> Result<Vec<usize>, Error> {
        if k > n {
            return Err(Error::SampleTooLarge);
        }
        let mut result = Vec::with_capacity(k);
        if n <= set_size(k) {
            let mut pool: Vec<usize> = (0..n).collect();
            for i in 0..k {
                let j = self.randbelow_index(n - i);
                result.push(pool[j]);
                pool[j] = pool[n - i - 1];
            }
        } else {
            let mut selected = BTreeSet::new();
            for _ in 0..k {
                let mut j = self.randbelow_index(n);
                while selected.contains(&j) {
                    j = self.randbelow_index(n);
                }
                selected.insert(j);
                result.push(j);
            }
        }
        Ok(result)
    }

    /// `sample(population, k)`: k elements at distinct positions of `population`, in selection order (repeated values
    /// are distinct elements, as in Python).
    pub fn sample<T: Clone>(&mut self, population: &[T], k: usize) -> Result<Vec<T>, Error> {
        let picks = self.sample_indices(population.len(), k)?;
        // Every pick is below the population's length.
        Ok(picks.into_iter().map(|i| population[i].clone()).collect())
    }
}

/// `random.py`'s `setsize` for k selections: 21, plus `4 ** ceil(log(3k, 4))` when k > 5.
///
/// The exponent is computed in integers, as the smallest m with `4^m >= 3k`. It equals Python's float
/// `ceil(log(3k, 4))` for every k a population in memory allows: `3k` is never a power of 4, so the float never sits
/// on an integer it could round across, and its error is far below the gap to the next integer until 3k nears 2^48.
fn set_size(k: usize) -> usize {
    if k <= SMALL_SET_MAX_K {
        return SMALL_SET_SIZE;
    }
    let target = k.saturating_mul(TABLE_K_FACTOR);
    let mut table = 1usize;
    while table < target {
        table = table.saturating_mul(TABLE_BASE);
    }
    SMALL_SET_SIZE.saturating_add(table)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn set_sizes() {
        assert_eq!(set_size(0), 21);
        assert_eq!(set_size(5), 21);
        // 3 * 6 = 18 needs 4^3 = 64.
        assert_eq!(set_size(6), 21 + 64);
        // 3 * 21 = 63 needs 64; 3 * 22 = 66 needs 256.
        assert_eq!(set_size(21), 21 + 64);
        assert_eq!(set_size(22), 21 + 256);
    }
}
