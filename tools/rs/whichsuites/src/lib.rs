//! `which_suites`: lists the offline suites to run for a diff. A whole rewrite of studio/gates/which_suites.py (with
//! which_suites_kit.py and the parts of run_suites.py and kit_source.py it uses) at byte parity: the same arguments
//! give the same stdout, stderr and exit code. The Python module docstrings are the spec.
//!
//! - [`run`]: a whole run, from the command line to the printed lines;
//! - [`cli`]: argparse's parse of the command line;
//! - [`analyze`]: the pure core, on a [`tree::Tree`] and the changed paths;
//! - [`reads`] and [`suites`]: the transitive read walk and each suite's closure;
//! - [`kitmap`] and [`kitreaders`]: Kit's changed blocks and fields, and the suites that read them;
//! - [`report`] and [`numerics`]: the printed lines and the reminders;
//! - [`hold`] and [`holdreport`]: the hold (hold.py) and which_suites under it;
//! - [`discover`]: run_suites.py's suite discovery;
//! - [`diffs`], [`git`] and [`disk`]: git and file access, kept out of the pure core;
//! - [`py`]: the CPython runtime behaviour the output depends on;
//! - [`parity`]: the parity harness against the Python tool;
//! - [`consts`] and [`patterns`]: the Python's named constants and patterns.

pub mod analyze;
pub mod cli;
pub mod consts;
pub mod diffs;
pub mod discover;
pub mod disk;
pub mod error;
pub mod git;
pub mod hold;
pub mod holdreport;
pub mod kitmap;
pub mod kitreaders;
pub mod numerics;
pub mod parity;
pub mod patterns;
pub mod py;
pub mod reads;
pub mod report;
pub mod run;
pub mod suites;
pub mod tree;
