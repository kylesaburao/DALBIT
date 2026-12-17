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
use plan::build::{Floors, SHEET_H, SHEET_W, floors, page};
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
        [cmd, out] if cmd == EXPORT || cmd == RENDER => match output(cmd, out, &floors(), &mut io::stdout().lock()) {
            Ok(status) => status,
            Err(e) => {
                eprintln!("plan: {out}: {e}");
                ExitCode::FAILURE
            }
        },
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

fn output(cmd: &str, out: &str, floors: &Floors, stdout: &mut impl Write) -> io::Result<ExitCode> {
    let mut diagnostics = Vec::new();
    let bad = checks::run(&floors.registry, &Kit::of_this_checkout(), &mut diagnostics)?;
    if cmd == RENDER {
        writeln!(stdout, "{SHEET_W}x{SHEET_H}")?;
    }
    if cmd == RENDER || bad > 0 {
        stdout.write_all(&diagnostics)?;
    }
    if bad > 0 {
        return Ok(ExitCode::FAILURE);
    }
    if cmd == EXPORT {
        let values = exported();
        let targets = floors.registry.export_targets();
        std::fs::write(out, export::page(&values, &targets))?;
        writeln!(stdout, "{}", export::summary(values.len(), targets.len(), out))?;
    } else {
        std::fs::write(out, page(floors))?;
    }
    Ok(ExitCode::SUCCESS)
}

#[cfg(test)]
mod tests {
    use super::*;
    use plan::registry::{Kind, Level};

    #[test]
    fn blocked_arrival_fails_without_replacing_output() -> io::Result<()> {
        let mut plan = floors();
        let [x, y] = checks::walk::arrival(Level::Main);
        plan.registry.reg_kind(
            Level::Main,
            "arrival blocker",
            [x - 1, y - 1, x + 1, y + 1],
            Kind::Solid,
        );
        let path = std::env::temp_dir().join(format!("plan-blocked-{}", std::process::id()));
        std::fs::write(&path, "unchanged")?;
        for cmd in [RENDER, EXPORT] {
            let mut diagnostics = Vec::new();
            assert_eq!(
                output(cmd, &path.to_string_lossy(), &plan, &mut diagnostics)?,
                ExitCode::FAILURE
            );
            assert!(String::from_utf8_lossy(&diagnostics).contains("walkability main:"));
            assert_eq!(std::fs::read_to_string(&path)?, "unchanged");
        }
        std::fs::remove_file(path)
    }
}
