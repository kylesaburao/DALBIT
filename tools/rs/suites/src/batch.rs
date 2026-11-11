//! Work items: which suites share one slot take (landing analyst finding 4, the gate's batching idea). A suite whose
//! last measured run took at most [`LIGHT_MAX_SECONDS`] is light; consecutive light suites, in discovery order, share
//! one slot while their measured seconds add up to at most the run's budget ([`budget`]). Every other suite takes a
//! slot of its own, as in the Python. A suite never measured counts as [`UNMEASURED_LUAU_SECONDS`] when its command is
//! a plain `luau <test>` (light), and as heavy otherwise, until a run measures it.
//!
//! The budget follows the pool: with many slots free, batches stay as short as the longest light suite, so the light
//! suites still run side by side (a batch is serial); with few free, the light work is split over the free slots, up to
//! [`BATCH_BUDGET_SECONDS`], so a busy pool is waited on once per batch rather than once per suite. Pure: the weights
//! and the free slots are passed in.

/// The longest last measured run, in seconds, of a light suite.
pub const LIGHT_MAX_SECONDS: f64 = 2.0;
/// The most measured seconds one batch may add up to.
pub const BATCH_BUDGET_SECONDS: f64 = 10.0;
/// The fewest free slots a budget is spread over.
const MIN_FREE_SLOTS: usize = 1;
/// The seconds a never-measured plain `luau <test>` suite counts as (the analyst measured such a run at 0.00 s).
pub const UNMEASURED_LUAU_SECONDS: f64 = 0.5;

/// What a suite weighs.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Weight {
    /// Light, with its seconds.
    Light(f64),
    /// Heavy: a slot of its own.
    Heavy,
}

/// A suite's weight from its last measured seconds (`None` when never measured) and whether its command is a plain
/// `luau <test>`.
pub fn weight(measured: Option<f64>, plain_luau: bool) -> Weight {
    match measured {
        Some(seconds) if seconds <= LIGHT_MAX_SECONDS => Weight::Light(seconds),
        Some(_) => Weight::Heavy,
        None if plain_luau => Weight::Light(UNMEASURED_LUAU_SECONDS),
        None => Weight::Heavy,
    }
}

/// The budget of one batch: the light suites' seconds spread over the free slots, at least the longest light suite
/// and at most [`BATCH_BUDGET_SECONDS`].
pub fn budget(weights: &[Weight], free_slots: usize) -> f64 {
    let light = weights.iter().filter_map(|w| match w {
        Weight::Light(s) => Some(*s),
        Weight::Heavy => None,
    });
    let (total, longest) = light.fold((0.0, 0.0_f64), |(t, l), s| (t + s, l.max(s)));
    let spread = total / free_slots.max(MIN_FREE_SLOTS) as f64;
    spread.max(longest).min(BATCH_BUDGET_SECONDS)
}

/// The work items for suites of these weights, in order: each heavy suite alone, and runs of consecutive light
/// suites cut so each batch's seconds stay within `budget` (a batch always takes at least one suite).
pub fn plan(weights: &[Weight], budget: f64) -> Vec<Vec<usize>> {
    let mut items: Vec<Vec<usize>> = Vec::new();
    let mut batch: Vec<usize> = Vec::new();
    let mut spent = 0.0;
    for (index, w) in weights.iter().enumerate() {
        match *w {
            Weight::Heavy => {
                if !batch.is_empty() {
                    items.push(std::mem::take(&mut batch));
                }
                items.push(vec![index]);
                spent = 0.0;
            }
            Weight::Light(seconds) => {
                if !batch.is_empty() && spent + seconds > budget {
                    items.push(std::mem::take(&mut batch));
                    spent = 0.0;
                }
                batch.push(index);
                spent += seconds;
            }
        }
    }
    if !batch.is_empty() {
        items.push(batch);
    }
    items
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn weights_from_data() {
        assert_eq!(weight(Some(0.1), false), Weight::Light(0.1));
        assert_eq!(weight(Some(LIGHT_MAX_SECONDS + 0.1), true), Weight::Heavy);
        assert_eq!(weight(None, true), Weight::Light(UNMEASURED_LUAU_SECONDS));
        assert_eq!(weight(None, false), Weight::Heavy);
    }

    #[test]
    fn batches_consecutive_light_suites_within_the_budget() {
        let w = [
            Weight::Light(1.0),
            Weight::Light(1.0),
            Weight::Heavy,
            Weight::Light(6.0),
            Weight::Light(5.0),
            Weight::Light(4.0),
        ];
        assert_eq!(plan(&w, 10.0), vec![vec![0, 1], vec![2], vec![3], vec![4, 5]]);
        assert_eq!(plan(&[], 10.0), Vec::<Vec<usize>>::new());
        assert_eq!(plan(&[Weight::Light(20.0)], 10.0), vec![vec![0]]);
    }

    #[test]
    fn the_budget_follows_the_free_slots() {
        let w = [
            Weight::Light(0.1),
            Weight::Light(1.0),
            Weight::Light(0.9),
            Weight::Heavy,
        ];
        assert!((budget(&w, 32) - 1.0).abs() < 1e-9);
        assert!((budget(&w, 0) - 2.0).abs() < 1e-9);
        assert!((budget(&[Weight::Light(2.0); 20], 1) - BATCH_BUDGET_SECONDS).abs() < 1e-9);
        assert_eq!(plan(&w, budget(&w, 32)), vec![vec![0], vec![1], vec![2], vec![3]]);
    }
}
