//! The deletion order and the prune loop, pure: the idle unprotected targets that no live process uses, oldest last
//! activity first (ties by path), deleted one at a time until the total is not over the cap.

use std::io;
use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime};

/// A measured target.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Target {
    /// Its folder.
    pub path: PathBuf,
    /// Its bytes on disk.
    pub bytes: u64,
    /// The newest change in it or in its worktree's tracked files; `None` when unknown, which is never idle.
    pub last_active: Option<SystemTime>,
    /// The caller's, a main checkout's or `CARGO_TARGET_DIR`: never deleted.
    pub protected: bool,
    /// A live process uses it: never deleted.
    pub busy: bool,
}

/// What a prune did: each attempted deletion in order with its result, and the total after them.
#[derive(Debug)]
pub struct Pruned {
    /// The index of each target it tried to delete, and how that went.
    pub steps: Vec<(usize, io::Result<()>)>,
    /// The total bytes left.
    pub total: u64,
}

/// Whether a target last active at `last_active` is idle at `now`: unchanged for at least `idle`.
pub fn is_idle(last_active: Option<SystemTime>, now: SystemTime, idle: Duration) -> bool {
    last_active.is_some_and(|t| now.duration_since(t).is_ok_and(|age| age >= idle))
}

/// The indexes of the targets that may go, oldest last activity first, ties by path.
pub fn idle_order(targets: &[Target], now: SystemTime, idle: Duration) -> Vec<usize> {
    let mut order: Vec<usize> = (0..targets.len())
        .filter(|&i| {
            let t = &targets[i];
            !t.protected && !t.busy && is_idle(t.last_active, now, idle)
        })
        .collect();
    order.sort_by(|&a, &b| (targets[a].last_active, &targets[a].path).cmp(&(targets[b].last_active, &targets[b].path)));
    order
}

/// Deletes `order`'s targets through `delete`, in order, while `total` is over `cap`; a failed deletion frees nothing
/// and the next one is tried.
pub fn prune(
    targets: &[Target],
    order: &[usize],
    total: u64,
    cap: u64,
    mut delete: impl FnMut(&Path) -> io::Result<()>,
) -> Pruned {
    let mut pruned = Pruned {
        steps: Vec::new(),
        total,
    };
    for &i in order {
        if pruned.total <= cap {
            break;
        }
        let result = delete(&targets[i].path);
        if result.is_ok() {
            pruned.total = pruned.total.saturating_sub(targets[i].bytes);
        }
        pruned.steps.push((i, result));
    }
    pruned
}
