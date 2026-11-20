//! `mturn`, the MOONLIGHT turn helper (tools/rs/README.md "mturn"; brief 83 "tools over agents"): what a MOONLIGHT
//! write turn needs from git, as one tool instead of an agent's reading.
//!
//! - [`roots`]: the roots a turn rebuilds and the sums file of each;
//! - [`git`]: the one place git runs;
//! - [`expected`]: the expected diff of a root's rebuild;
//! - [`cli`]: the command line.

pub mod cli;
pub mod expected;
pub mod git;
pub mod roots;
