//! `plan`: the plan tool (`plans/render_plan.py`, `export_luau.py` and `npc_approaches.py` rewritten).
//!
//! Usage:
//! - `plan export OUT.luau` writes Plan.luau and prints `N constants, M targets -> OUT.luau`.
//! - `plan render OUT.svg` writes the plan sheet, prints its size (`2520x1860`), then the checks' lines
//!   ([`plan::checks::run`]).

use std::io::{self, Write};
use std::process::ExitCode;

use plan::build::{SHEET_H, SHEET_W, floors, page};
use plan::checks;
use plan::export;
use plan::exported::exported;

/// The export subcommand.
const EXPORT: &str = "export";
/// The render subcommand.
const RENDER: &str = "render";
/// The usage line.
const USAGE: &str = "usage: plan export OUT.luau | plan render OUT.svg";

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.as_slice() {
        [cmd, out] if cmd == EXPORT => {
            let values = exported();
            let targets = floors().registry.export_targets();
            if let Err(e) = std::fs::write(out, export::page(&values, &targets)) {
                eprintln!("plan: {out}: {e}");
                return ExitCode::FAILURE;
            }
            println!("{}", export::summary(values.len(), targets.len(), out));
            ExitCode::SUCCESS
        }
        [cmd, out] if cmd == RENDER => {
            let floors = floors();
            if let Err(e) = std::fs::write(out, page(&floors)) {
                eprintln!("plan: {out}: {e}");
                return ExitCode::FAILURE;
            }
            let mut stdout = io::stdout().lock();
            let result =
                writeln!(stdout, "{SHEET_W}x{SHEET_H}").and_then(|()| checks::run(&floors.registry, &mut stdout));
            match result {
                Ok(()) => ExitCode::SUCCESS,
                Err(e) => {
                    eprintln!("plan: stdout: {e}");
                    ExitCode::FAILURE
                }
            }
        }
        _ => {
            eprintln!("{USAGE}");
            ExitCode::FAILURE
        }
    }
}
