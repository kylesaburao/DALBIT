//! The `hudicons` binary: writes HudIconShapes.luau, checks it, or prints the segment counts. Its repo is the git top
//! folder of the working directory.
//!   hudicons           writes studio/player/client/HudIconShapes.luau
//!   hudicons --check   fails if the committed file differs from a fresh generation
//!   hudicons --stats   prints each glyph's segment count, the max and the total

use std::fs;
use std::path::PathBuf;
use std::process::{self, Command};

use hudicons::{Error, OUT, SELF, generate_repo, io_error, out_path, stats};

/// The program's name in its usage lines.
const PROGRAM: &str = "hudicons";
/// The options.
const CHECK: &str = "--check";
const STATS: &str = "--stats";
const HELP: [&str; 2] = ["-h", "--help"];
/// The exit codes: done, a failed check or generation, a bad command line.
const OK_EXIT: i32 = 0;
const FAIL_EXIT: i32 = 1;
const USAGE_EXIT: i32 = 2;

fn usage() -> String {
    format!("usage: {PROGRAM} [-h] [{CHECK}] [{STATS}]")
}

fn help() -> String {
    format!(
        "{}\n\nGenerates {OUT}, the HUD icons as GUI shapes, from the spec's ICONS.\n\noptions:\n  -h, --help  show \
         this help message and exit\n  {CHECK}     fail if the committed file differs from a fresh generation\n  \
         {STATS}     print the segment counts",
        usage()
    )
}

fn main() {
    let mut check = false;
    let mut show_stats = false;
    let mut unknown = Vec::new();
    for arg in std::env::args().skip(1) {
        match arg.as_str() {
            CHECK => check = true,
            STATS => show_stats = true,
            a if HELP.contains(&a) => {
                println!("{}", help());
                process::exit(OK_EXIT);
            }
            _ => unknown.push(arg),
        }
    }
    if !unknown.is_empty() {
        eprintln!(
            "{}\n{PROGRAM}: error: unrecognized arguments: {}",
            usage(),
            unknown.join(" ")
        );
        process::exit(USAGE_EXIT);
    }
    match run(check, show_stats) {
        Ok(()) => process::exit(OK_EXIT),
        Err(message) => {
            eprintln!("{message}");
            process::exit(FAIL_EXIT);
        }
    }
}

/// The repo: the git top folder of the working directory.
fn repo() -> Result<PathBuf, String> {
    let out = Command::new("git")
        .args(["rev-parse", "--show-toplevel"])
        .output()
        .map_err(|e| Error(format!("can't run git: {e}")).to_string())?;
    if !out.status.success() {
        return Err(Error("the working directory isn't in a git checkout".to_owned()).to_string());
    }
    Ok(PathBuf::from(
        String::from_utf8_lossy(&out.stdout).trim_end_matches(['\n', '\r']),
    ))
}

fn run(check: bool, show_stats: bool) -> Result<(), String> {
    let repo = repo()?;
    let generated = generate_repo(&repo).map_err(|e| e.to_string())?;
    if show_stats {
        for line in stats(&generated.shapes) {
            println!("{line}");
        }
    }
    let out = out_path(&repo);
    if check {
        let committed = match fs::read_to_string(&out) {
            Ok(text) => text,
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
                return Err(format!("FAIL {SELF} --check: {OUT} is missing"));
            }
            Err(e) => return Err(io_error("read", &out, &e).to_string()),
        };
        if committed != generated.text {
            return Err(format!(
                "FAIL {SELF} --check: {OUT} differs from a fresh generation; run {}",
                hudicons::RUN
            ));
        }
        println!("PASS {SELF} --check: {OUT} matches the spec");
        return Ok(());
    }
    if !show_stats {
        fs::write(&out, &generated.text).map_err(|e| io_error("write", &out, &e).to_string())?;
        println!("wrote {OUT}");
    }
    Ok(())
}
