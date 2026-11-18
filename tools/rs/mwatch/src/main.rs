//! The `mwatch` binary: `mwatch [--once]` from inside any checkout of the repository; the crate docs are its contract.

use std::path::{Path, PathBuf};
use std::process::{self, Command};
use std::thread;
use std::time::Duration;

use mwatch::pass::{self, Config};
use mwatch::{INTERVAL_S, WATCH_DIR};

/// One pass, then exit.
const ONCE: &str = "--once";
const USAGE: &str = "usage: mwatch [--once]";
/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;
/// The watcher's worktree, state file and logs in [`WATCH_DIR`].
const TREE: &str = "tree";
const STATE: &str = "last";
const LOGS: &str = "logs";
/// The tools, in the watcher's worktree.
const WHICH: &str = "tools/rs/bin/which_suites";
const RUN: &str = "tools/rs/bin/run_suites";
const HOLD: [&str; 5] = ["tools/rs/bin/mhold", "slots", "build", "--quiet", "--"];
/// The check-in tool, on PATH.
const MCHECK: &str = "mcheck";

/// The main checkout: the parent of the repository's common git folder.
fn main_checkout() -> Result<PathBuf, String> {
    let out = Command::new("git")
        .args(["rev-parse", "--path-format=absolute", "--git-common-dir"])
        .output()
        .map_err(|e| format!("git didn't start: {e}"))?;
    if !out.status.success() {
        return Err("not inside a git checkout".to_owned());
    }
    let common = PathBuf::from(String::from_utf8_lossy(&out.stdout).trim());
    common
        .parent()
        .map(Path::to_owned)
        .ok_or_else(|| "the git folder has no parent".to_owned())
}

fn config() -> Result<Config, String> {
    let dir = Path::new(WATCH_DIR);
    std::fs::create_dir_all(dir).map_err(|e| format!("{WATCH_DIR}: {e}"))?;
    let tree = dir.join(TREE);
    Ok(Config {
        repo: main_checkout()?,
        which: vec![tree.join(WHICH).display().to_string()],
        run: vec![tree.join(RUN).display().to_string()],
        hold: std::iter::once(tree.join(HOLD[0]).display().to_string())
            .chain(HOLD[1..].iter().map(|s| (*s).to_owned()))
            .collect(),
        mcheck: vec![MCHECK.to_owned()],
        state: dir.join(STATE),
        logs: dir.join(LOGS),
        tree,
    })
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
            process::exit(1);
        }
    };
    loop {
        match pass::pass(&cfg) {
            Ok(outcome) => println!("{}", outcome.line()),
            Err(why) => {
                println!("ERROR {why}");
                if once {
                    process::exit(1);
                }
            }
        }
        if once {
            return;
        }
        thread::sleep(Duration::from_secs(INTERVAL_S));
    }
}
