//! The pool block: the free slots of the machine pool and the full-suite lock's holder, probed without taking either.

use std::path::Path;

use common::machine_lock::{Pool, probe_full_suite};

use crate::model::PoolState;

/// The pool at `pool_path` (of `size` slots, or the machine's size) and the full-suite lock at `full_suite_path`.
pub fn gather(pool_path: &Path, size: Option<usize>, full_suite_path: &Path) -> Result<PoolState, String> {
    let pool = Pool::new(pool_path, size, 0).map_err(|error| error.to_string())?;
    let held = pool.probe_held().map_err(|error| error.to_string())?;
    let full_suite = probe_full_suite(full_suite_path).map_err(|error| error.to_string());
    Ok(PoolState {
        free: pool.size().saturating_sub(held.len()),
        size: pool.size(),
        full_suite,
    })
}
