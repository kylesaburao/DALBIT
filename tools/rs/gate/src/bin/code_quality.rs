//! The `code_quality` binary: the code-quality gate (its arguments are in the crate docs) over the repo of the working
//! directory, on the machine pool. Run it from inside the repo, through `tools/rs/bin/code_quality`, which builds it.

use std::path::Path;
use std::process;

use common::machine_lock::{FULL_RUN_LOCK, inherited_slots};
use gate::out::Out;
use gate::proc::System;
use gate::run::Settings;

/// The program name argparse shows when argv has none.
const DEFAULT_PROG: &str = "code_quality";
/// The exit code of a run that couldn't find its repo (the Python's uncaught exception).
const CRASH_EXIT: i32 = 1;

fn main() {
    let mut argv = std::env::args();
    let prog = argv
        .next()
        .and_then(|p| Path::new(&p).file_name().map(|n| n.to_string_lossy().into_owned()))
        .unwrap_or_else(|| DEFAULT_PROG.to_owned());
    let argv: Vec<String> = argv.collect();
    let out = Out::system();
    let runner = System;
    let repo = match std::env::current_dir()
        .map_err(|e| gate::error::GateError::io("read", Path::new("."), e))
        .and_then(|cwd| gate::find_repo(&runner, &cwd))
    {
        Ok(repo) => repo,
        Err(error) => {
            out.err_line(&format!("{DEFAULT_PROG}: error: {error}"));
            process::exit(CRASH_EXIT);
        }
    };
    let settings = Settings {
        repo,
        pool_path: FULL_RUN_LOCK.into(),
        pool_size: None,
        inherited: inherited_slots(|name| std::env::var_os(name)),
        full: false,
        scope: None,
    };
    process::exit(gate::main_with(&prog, &argv, settings, &runner, &out));
}
