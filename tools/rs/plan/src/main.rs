//! `plan`: the plan tool (`plans/render_plan.py`, `export_luau.py` and `npc_approaches.py` rewritten).
//!
//! Usage: `plan export OUT.luau` writes Plan.luau and prints `N constants, M targets -> OUT.luau`.

use std::process::ExitCode;

use plan::build::floors;
use plan::export;
use plan::exported::exported;

/// The export subcommand.
const EXPORT: &str = "export";
/// The usage line.
const USAGE: &str = "usage: plan export OUT.luau";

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
        _ => {
            eprintln!("{USAGE}");
            ExitCode::FAILURE
        }
    }
}
