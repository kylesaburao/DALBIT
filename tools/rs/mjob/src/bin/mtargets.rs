//! The `mtargets` binary, `mtargets [--quiet] [--shared <folder>]`: the cap on the machine's cargo targets
//! (`mjob::targets`), with [`TARGETS_CAP_BYTES`], [`IDLE_SECS`] and [`RECHECK_SECS`], the working folder's checkout as
//! the caller's and `CARGO_TARGET_DIR` as its own target. It exits 0 whatever it freed or failed to (an error is one
//! `mtargets: <error>` line), so it never stops a build; a bad command line exits [`USAGE_CODE`].

use std::env;
use std::io;
use std::path::PathBuf;
use std::process;
use std::time::{Duration, SystemTime};

use mjob::targets::format::PREFIX;
use mjob::targets::{self, Config, IDLE_SECS, RECHECK_SECS, TARGETS_CAP_BYTES, USAGE, busy};

/// The exit code of a bad command line.
const USAGE_CODE: i32 = 2;
/// cargo's target folder override.
const TARGET_DIR_VAR: &str = "CARGO_TARGET_DIR";

fn main() {
    let argv: Vec<String> = env::args().skip(1).collect();
    let (quiet, shared) = match targets::parse_args(&argv) {
        Ok(parsed) => parsed,
        Err(error) => {
            eprintln!("{PREFIX}{error}\n{USAGE}");
            process::exit(USAGE_CODE);
        }
    };
    let cwd = match env::current_dir() {
        Ok(cwd) => cwd,
        Err(error) => {
            println!("{PREFIX}no working folder: {error}");
            return;
        }
    };
    let config = Config {
        cwd,
        shared,
        own_target: env::var_os(TARGET_DIR_VAR).filter(|v| !v.is_empty()).map(PathBuf::from),
        cap: TARGETS_CAP_BYTES,
        idle: Duration::from_secs(IDLE_SECS),
        recheck: Duration::from_secs(RECHECK_SECS),
        now: SystemTime::now(),
        quiet,
    };
    if let Err(error) = targets::run(&config, &busy::probe, &mut io::stdout().lock()) {
        println!("{PREFIX}{error}");
    }
}
