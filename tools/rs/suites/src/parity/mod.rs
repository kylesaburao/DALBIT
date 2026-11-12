//! The cache's harness (`run_suites_parity`; never under `check.sh`, as it runs real suites). Its byte-parity cases
//! against the Python tool went with the Python at the switch; what stays proves the cache:
//!
//! - `replay <run_suites binary> <scratch> <args file> <sha>...`: the cache's replay over commits ([`replay`]).
//! - `uncacheable`: lists the suites the cache never reuses ([`uncacheable`]).
//!
//! [`mask`] drops the lines that legitimately differ between two runs (the replay's and the tests' comparisons).

mod mask;
mod replay;
mod uncacheable;

pub use mask::mask;
pub use replay::run_replay;
pub use uncacheable::list_uncacheable;
