//! `plan`: the plan tool (`plans/render_plan.py`, `export_luau.py` and `npc_approaches.py` rewritten).
//!
//! Usage:
//! - `plan export OUT.luau` writes Plan.luau and prints `N constants, M targets -> OUT.luau`.
//! - `plan render OUT.svg` writes the plan sheet, prints its size (`2520x1860`), then the checks' lines
//!   ([`plan::checks::run`]).
//! - `plan approaches [--label LABEL]` prints the NPC approach survey (`npc_approaches.py`'s output).

use std::io::{self, Write};
use std::process::ExitCode;

use plan::approaches::{self, DEFAULT_LABEL};
use plan::build::{SHEET_H, SHEET_W, floors, page};
use plan::checks;
use plan::checks::kit::Kit;
use plan::export;
use plan::exported::exported;

/// The export subcommand.
const EXPORT: &str = "export";
/// The render subcommand.
const RENDER: &str = "render";
/// The survey subcommand.
const APPROACHES: &str = "approaches";
/// The survey's label option (`--label LABEL` or `--label=LABEL`).
const LABEL: &str = "--label";
/// The usage lines.
const USAGE: &str = "usage: plan export OUT.luau\n       plan render OUT.svg\n       plan approaches [--label LABEL]";

/// The label the survey's arguments give: the default with no arguments, else `--label LABEL` or `--label=LABEL`.
fn label_from(args: &[String]) -> Option<String> {
    match args {
        [] => Some(DEFAULT_LABEL.to_owned()),
        [flag, label] if flag == LABEL => Some(label.clone()),
        [joined] => joined.strip_prefix(LABEL)?.strip_prefix('=').map(str::to_owned),
        _ => None,
    }
}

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
            let kit = Kit::of_this_checkout();
            let result = writeln!(stdout, "{SHEET_W}x{SHEET_H}")
                .and_then(|()| checks::run(&floors.registry, &kit, &mut stdout));
            match result {
                Ok(()) => ExitCode::SUCCESS,
                Err(e) => {
                    eprintln!("plan: stdout: {e}");
                    ExitCode::FAILURE
                }
            }
        }
        [cmd, rest @ ..] if cmd == APPROACHES => {
            let Some(label) = label_from(rest) else {
                eprintln!("{USAGE}");
                return ExitCode::FAILURE;
            };
            print!(
                "{}",
                approaches::survey(&floors().registry, &label, &approaches::plan_path())
            );
            ExitCode::SUCCESS
        }
        _ => {
            eprintln!("{USAGE}");
            ExitCode::FAILURE
        }
    }
}
