//! `mhold` (tools/rs/README.md "mhold"): the machine's caps on work that isn't a suite, from the cost audit of
//! 2026-11-11.
//!
//! - [`hold`] (`mhold slots <profile> -- <command>`): holds machine-pool slots around a command that takes none of its
//!   own, cargo's builds and tests (`tools/rs/check.sh`, the `tools/rs/bin` wrappers' builds), in one
//!   `Pool::take_many` call (the multi-slot rule), with the command's threads capped to them ([`caps`]). Under an
//!   ancestor's slots (`MOONLIGHT_LOCK_HELD`) it takes none and runs at most the ancestor's count of threads, so a
//!   nested hold never waits while its ancestors hold slots.
//! - [`cli`]: the command line.

pub mod caps;
pub mod cli;
pub mod hold;
