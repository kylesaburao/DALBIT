//! The `register_songs` binary (the crate docs are its contract).

use std::path::Path;
use std::process::{self, Command};

use registersongs::keep::keep_logs;
use registersongs::keys::{data_keys, default_keys, groups};
use registersongs::scratch::make_scratch;
use registersongs::summary::{parse, repr};
use registersongs::{
    CHECKS, DONE, DONE_FILE, GROUP_SIZE, HALL_LOGS, LOGS, PYTHON, PYTHON_ISOLATED, RECV, RECV_UNTIL, SCRATCH_PREFIX,
    TOOL,
};
use trackanalysis::error::{Error, Result};
use trackanalysis::inputs::venue_keys;
use trackanalysis::run::{Options, Outcome, repo_root, run};

/// The options.
const PORT: &str = "--port";
const DRY_RUN: &str = "--dry-run";
const HELP: [&str; 2] = ["-h", "--help"];
/// What the help says the tool does.
const DESCRIPTION: &str = "register show venues' songs: logs in, TrackData out";
/// The exit codes: done, a failed run, a bad argument (argparse's).
const OK_EXIT: i32 = 0;
const FAIL_EXIT: i32 = 1;
const USAGE_EXIT: i32 = 2;

/// The parsed arguments.
struct Args {
    port: Option<i64>,
    dry_run: bool,
}

fn usage() -> String {
    format!("usage: {TOOL} [{}] [{PORT} PORT] [{DRY_RUN}]", HELP[0])
}

fn bad_args(why: &str) -> ! {
    eprintln!("{}\n{TOOL}: error: {why}", usage());
    process::exit(USAGE_EXIT);
}

fn port_value(text: &str) -> i64 {
    text.trim()
        .parse()
        .unwrap_or_else(|_| bad_args(&format!("argument {PORT}: invalid int value: {}", repr(text))))
}

fn help() -> String {
    format!(
        "{}\n\n{DESCRIPTION}\n\noptions:\n  {}, {}  show this help message and exit\n  {PORT} PORT  recv.py's port (the \
         relay's PORT)\n  {DRY_RUN}    print the default keys and stop",
        usage(),
        HELP[0],
        HELP[1]
    )
}

fn parse_args() -> Args {
    let mut args = Args {
        port: None,
        dry_run: false,
    };
    let mut it = std::env::args().skip(1);
    while let Some(arg) = it.next() {
        if HELP.contains(&arg.as_str()) {
            println!("{}", help());
            process::exit(OK_EXIT);
        } else if arg == DRY_RUN {
            args.dry_run = true;
        } else if arg == PORT {
            let Some(value) = it.next() else {
                bad_args(&format!("argument {PORT}: expected one argument"))
            };
            args.port = Some(port_value(&value));
        } else if let Some(value) = arg.strip_prefix(PORT).and_then(|r| r.strip_prefix('=')) {
            args.port = Some(port_value(value));
        } else {
            bad_args(&format!("unrecognized arguments: {arg}"));
        }
    }
    args
}

/// recv.py into `scratch` until the summary lands; a non-zero exit is a failure.
fn receive(repo: &Path, scratch: &Path, port: Option<i64>) -> Result<()> {
    let mut cmd = Command::new(PYTHON);
    cmd.arg(PYTHON_ISOLATED).arg(repo.join(RECV)).arg(scratch);
    if let Some(port) = port {
        cmd.arg(port.to_string());
    }
    let status = cmd
        .args([RECV_UNTIL, DONE_FILE])
        .status()
        .map_err(|e| Error(format!("cannot run {RECV}: {e}")))?;
    if !status.success() {
        return Err(Error(format!("{RECV} failed ({status})")));
    }
    Ok(())
}

fn register(args: &Args) -> Result<()> {
    let repo = repo_root()?;
    let listed = venue_keys(&repo)?;
    let keys = default_keys(&listed, &data_keys(&repo)?);
    let named = if keys.is_empty() {
        "nothing to log".to_owned()
    } else {
        keys.join(" ")
    };
    println!(
        "listed {}, without data {} ({} groups of up to {GROUP_SIZE}): {named}",
        listed.len(),
        keys.len(),
        groups(keys.len(), GROUP_SIZE)
    );
    if args.dry_run {
        println!("{DONE}");
        return Ok(());
    }
    let scratch = make_scratch(&std::env::temp_dir(), SCRATCH_PREFIX)?;
    println!(
        "receiving into {} until the logger's summary {DONE_FILE}; run the relay, then the logger",
        scratch.display()
    );
    receive(&repo, &scratch, args.port)?;
    let done = scratch.join(DONE_FILE);
    let text = std::fs::read_to_string(&done).map_err(|e| Error(format!("cannot read {}: {e}", done.display())))?;
    let summary = parse(&text)?;
    for line in &summary.unread {
        println!("WARN {TOOL}: summary line {} doesn't read", repr(line));
    }
    let kept = keep_logs(&scratch, &summary.lost, &repo.join(LOGS))?;
    let named = if kept.is_empty() {
        "none".to_owned()
    } else {
        kept.join(" ")
    };
    println!("kept {} logs in {LOGS}: {named}", kept.len());
    let options = Options {
        folder: repo.join(LOGS),
        hall_folder: Some(repo.join(HALL_LOGS)),
        check: false,
        gaps: false,
    };
    if run(&repo, &options)? == Outcome::CheckFailed {
        return Err(Error("trackanalysis's run failed".to_owned()));
    }
    println!("then check, from the repo root:\n    {}", CHECKS.join("\n    "));
    println!("{DONE}");
    Ok(())
}

fn main() {
    let args = parse_args();
    if let Err(e) = register(&args) {
        eprintln!("{TOOL}: {e}");
        process::exit(FAIL_EXIT);
    }
    process::exit(OK_EXIT);
}
