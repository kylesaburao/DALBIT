//! The `mgate` binary, `mgate <command> [args...]`: runs the command on one of the gate's reserved slots beside the
//! machine pool (`mjob::gate_slot`) and exits with its code; a usage error exits `USAGE_EXIT`, a failure to take the
//! slot or start the command `STEP_FAILED_EXIT`, each with one line on stderr.

use std::path::Path;
use std::process;

use common::machine_lock::FULL_RUN_LOCK;
use mjob::gate_slot::{PROGRAM, USAGE, USAGE_EXIT, run_on_reserved};
use mjob::runner::STEP_FAILED_EXIT;

fn main() {
    let argv: Vec<String> = std::env::args().skip(1).collect();
    if argv.is_empty() {
        eprintln!("{USAGE}");
        process::exit(USAGE_EXIT);
    }
    match run_on_reserved(Path::new(FULL_RUN_LOCK), &argv) {
        Ok(code) => process::exit(code),
        Err(error) => {
            eprintln!("{PROGRAM}: error: {error}");
            process::exit(STEP_FAILED_EXIT);
        }
    }
}
