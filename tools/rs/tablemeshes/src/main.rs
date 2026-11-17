//! The `tablemeshes` binary: parses the command line and runs the dump or Blender.

use std::ffi::OsString;
use std::io::{self, Write};
use std::process;

use tablemeshes::cli::{self, Action};
use tablemeshes::{blender, dump, generate};

/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;
/// The exit code when tablemeshes itself failed (no slots, a dump that failed, Blender that didn't start).
const FAILED_EXIT: i32 = 125;
/// Starts tablemeshes's own messages on stderr.
const ERROR_PREFIX: &str = "tablemeshes: error: ";

fn main() {
    let args: Vec<OsString> = std::env::args_os().skip(1).collect();
    let env = |name: &str| std::env::var_os(name);
    let code = match cli::parse(&args) {
        Ok(Action::Help) => print(&cli::usage()),
        Ok(Action::Dump { out, repo }) => {
            dump::run(&out, repo.as_deref()).map_or_else(|e| fail(&e.to_string()), |()| 0)
        }
        Ok(Action::Generate(request)) => generate::run(&request).map_or_else(|e| fail(&e), |()| 0),
        Ok(Action::Blender(request)) => blender::run(&request, env).unwrap_or_else(|e| fail(&e.to_string())),
        Err(reason) => {
            eprintln!("{ERROR_PREFIX}{reason}\n{}", cli::usage());
            USAGE_EXIT
        }
    };
    process::exit(code);
}

fn print(text: &str) -> i32 {
    let mut out = io::stdout().lock();
    match out.write_all(text.as_bytes()).and_then(|()| out.flush()) {
        Ok(()) => 0,
        Err(error) => fail(&error.to_string()),
    }
}

fn fail(reason: &str) -> i32 {
    eprintln!("{ERROR_PREFIX}{reason}");
    FAILED_EXIT
}
