//! The `mwatch` binary: `mwatch [--once]` from inside any checkout of the repository; the crate docs are its contract.

use std::path::{Path, PathBuf};
use std::process;
use std::thread;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use mwatch::error::WatchError;
use mwatch::exec::Cmd;
use mwatch::git::Git;
use mwatch::pass::{self, Config};
use mwatch::{
    CHECK_PROFILE, HOLD_TOOL, INTERVAL_S, LOGS, MCHECK_TOOL, RUN_TOOL, STATE_FILE, TREE, WATCH_DIR, WHICH_TOOL,
};

/// One pass, then exit.
const ONCE: &str = "--once";
const USAGE: &str = "usage: mwatch [--once]";
/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;
/// The exit code of a `--once` pass that couldn't run, and of a start that couldn't.
const FAILED_EXIT: i32 = 1;
/// mhold's words after the tool, before the command it holds the slots for.
const HOLD_ARGS: [&str; 4] = ["slots", CHECK_PROFILE, "--quiet", "--"];

/// The repository's common git folder, from the folder the binary runs in.
fn common_dir() -> Result<PathBuf, WatchError> {
    let cwd = std::env::current_dir().map_err(|e| WatchError::io("the working folder", e))?;
    Git::new(&cwd)
        .run(&["rev-parse", "--path-format=absolute", "--git-common-dir"])
        .map(PathBuf::from)
}

fn config() -> Result<Config, WatchError> {
    let common = common_dir()?;
    let repo = common
        .parent()
        .map(Path::to_owned)
        .ok_or_else(|| WatchError::io(common.display().to_string(), std::io::ErrorKind::NotFound.into()))?;
    let dir = Path::new(WATCH_DIR);
    std::fs::create_dir_all(dir).map_err(|e| WatchError::io(format!("creating {WATCH_DIR}"), e))?;
    let tree = dir.join(TREE);
    let tool = |relative: &str| tree.join(relative).display().to_string();
    let hold: Cmd = std::iter::once(tool(HOLD_TOOL))
        .chain(HOLD_ARGS.iter().map(|s| (*s).to_owned()))
        .collect();
    Ok(Config {
        repo,
        which: vec![tool(WHICH_TOOL)],
        run: vec![tool(RUN_TOOL)],
        hold,
        mcheck: vec![MCHECK_TOOL.to_owned()],
        state: common.join(STATE_FILE),
        logs: dir.join(LOGS),
        tree,
    })
}

/// The seconds since the epoch, which start each line the watcher prints.
fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_secs())
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let once = match args.as_slice() {
        [] => false,
        [flag] if flag == ONCE => true,
        _ => {
            eprintln!("{USAGE}");
            process::exit(USAGE_EXIT);
        }
    };
    let cfg = match config() {
        Ok(cfg) => cfg,
        Err(why) => {
            eprintln!("mwatch: {why}");
            process::exit(FAILED_EXIT);
        }
    };
    loop {
        match pass::pass(&cfg) {
            Ok(outcome) => {
                if let Some(line) = outcome.line() {
                    println!("{} {line}", now());
                }
            }
            Err(why) => {
                println!("{} ERROR {why}", now());
                if once {
                    process::exit(FAILED_EXIT);
                }
            }
        }
        if once {
            return;
        }
        thread::sleep(Duration::from_secs(INTERVAL_S));
    }
}
