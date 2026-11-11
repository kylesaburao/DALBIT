//! The parity harness against the Python tool (`run_suites_parity`; never under `check.sh`, as it runs real suites):
//!
//! - `cases <case file>`: runs `python3 studio/gates/run_suites.py <args>` and this tool's binary on the same
//!   arguments, one after the other, in the repo of the current folder, and compares stdout, stderr and the exit code
//!   byte for byte after the masks ([`mask`]). A TERM case starts each, waits until its sleeper suites have each made
//!   a marker file, then sends SIGTERM.
//! - `manifest <out>`: writes the closure manifest ([`crate::closure::Manifest`]) of the repo of the current folder,
//!   from the Python's `which_suites.build_suite`, for `--closures`.
//! - `replay <run_suites binary> <scratch> <args file> <sha>...`: the cache's replay over commits ([`replay`]).
//! - `uncacheable <manifest>`: lists the suites the cache never reuses ([`uncacheable`]).
//!
//! A case file has one case per line, fields joined by ` | `: a label; the environment added (`K=V` words, or `-`);
//! the arguments both get (whitespace-split); optionally arguments only this tool gets (`--closures <path>`); and
//! optionally `term:<n>`, the marker count after which SIGTERM is sent. `#` lines and blank lines are skipped.

mod cases;
mod manifest;
mod mask;
mod replay;
mod uncacheable;

pub use cases::{Case, compare_case, parse_cases, run_cases};
pub use manifest::write_manifest;
pub use mask::mask;
pub use replay::run_replay;
pub use uncacheable::list_uncacheable;

/// The Python tool, from the repo root.
pub const PYTHON: &str = "python3";
/// The Python tool's script, from the repo root.
pub const PYTHON_SCRIPT: &str = "studio/gates/run_suites.py";
/// The environment variable naming the folder a TERM case's sleeper suites make their marker files in.
pub const MARKS_ENV: &str = "SUITES_PARITY_MARKS";
