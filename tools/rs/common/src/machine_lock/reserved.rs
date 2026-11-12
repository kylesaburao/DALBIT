//! The gate's reserved slots: a small pool of its own beside the machine pool's files, outside the machine pool's
//! count, so a landing's code-quality gate has one slot that never queues behind suites holding every machine slot
//! (its sourcemap and one analyze worker run on it; further workers take machine slots). It is a plain
//! [`Pool`] at [`reserved_path`] with [`GATE_RESERVED_SLOTS`] slots: its queue file makes gates wait in turn among
//! themselves, its holder details and waiting line are the machine pool's, and the OS frees a killed holder's slot.
//!
//! A holder (`mgate`, `tools/rs/README.md` "mgate") takes one reserved slot and runs the gate with
//! [`super::LOCK_HELD_ENV`] set ([`super::held_env`]), so the gate's first slot is the reserved one.

use std::ffi::OsString;
use std::io;
use std::path::{Path, PathBuf};

use super::Pool;

/// The reserved pool's queue file's suffix after the machine pool's path; its gate and slot files follow from it as
/// the machine pool's do (`<pool>.reserved.gate`, `<pool>.reserved.slot<index>`).
pub const RESERVED_SUFFIX: &str = ".reserved";
/// Gates that run at once on reserved slots, each holding one. More than one, so a gate whose cache misses send its
/// other workers into the machine queue doesn't hold back every other landing's gate; small, since each runs beyond
/// the machine pool's count.
pub const GATE_RESERVED_SLOTS: usize = 2;
/// The number of reserved slots a parent (`mgate`) holds for this process, set beside [`super::LOCK_HELD_ENV`] and read
/// by [`reserved_held`].
pub const GATE_RESERVED_ENV: &str = "MOONLIGHT_GATE_RESERVED";

/// The reserved pool's queue file beside the machine pool at `path`: `path` + [`RESERVED_SUFFIX`].
pub fn reserved_path(path: &Path) -> PathBuf {
    let mut name = path.as_os_str().to_owned();
    name.push(RESERVED_SUFFIX);
    PathBuf::from(name)
}

/// The gate's reserved pool beside the machine pool at `path`: [`GATE_RESERVED_SLOTS`] slots, none inherited.
pub fn reserved_pool(path: &Path) -> io::Result<Pool> {
    Pool::new(reserved_path(path), Some(GATE_RESERVED_SLOTS), 0)
}

/// The reserved slots the environment (`lookup`, e.g. `|name| std::env::var_os(name)`) says a parent holds for this
/// process: [`GATE_RESERVED_ENV`] as a count from 1 to [`GATE_RESERVED_SLOTS`], else 0.
pub fn reserved_held(lookup: impl Fn(&str) -> Option<OsString>) -> usize {
    lookup(GATE_RESERVED_ENV)
        .and_then(|value| value.into_string().ok())
        .and_then(|value| value.parse::<usize>().ok())
        .filter(|count| (1..=GATE_RESERVED_SLOTS).contains(count))
        .unwrap_or(0)
}
