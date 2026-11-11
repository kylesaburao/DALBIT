//! `seoul`: the Seoul plan generator (brief 62 order item 3). The layered run, the pages and the command line
//! (`--check`, write, `--only`, `--element`, `--check-id`, `--diff <ref>`) are package P19's; until then the binary
//! says so and exits [`NOT_BUILT`].

use std::process::ExitCode;

/// The exit code while the run isn't built.
const NOT_BUILT: u8 = 2;
/// The code hash of the plan's crates and the workspace's `Cargo.lock` (made by `build.rs`), the run's nodes' code
/// fingerprint.
const CODE_HASH: &str = env!("CODE_HASH");

fn main() -> ExitCode {
    eprintln!(
        "seoul: the layered run isn't built yet (package P19); the Roof's node kinds: {}; code {CODE_HASH}",
        seoul_roof::names::KINDS.len()
    );
    ExitCode::from(NOT_BUILT)
}
