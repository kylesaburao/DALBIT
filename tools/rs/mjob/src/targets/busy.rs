//! Whether a live process uses a target: any process whose command line names the target, or a build process (its
//! program's name starting with one of [`BUILD_TOOLS`]) whose command line or working folder is in the target's
//! worktree. The processes come from `ps` (command lines) and `lsof -d cwd` (working folders); when either can't be
//! read, [`probe`] gives `None` and the caller keeps every target.

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::process::Command;

/// The program names a build runs under, matched at the start of the name (`cargo-clippy` is a `cargo`).
pub const BUILD_TOOLS: &[&str] = &["cargo", "rustc", "rustdoc", "clippy-driver"];
/// macOS's link to the real temp folder, and that folder: a process may name a path under either.
const TMP_LINK: &str = "/tmp/";
const TMP_REAL: &str = "/private/tmp/";
/// `lsof -F`'s field letters: a process id and a file's name.
const LSOF_PID: char = 'p';
const LSOF_NAME: char = 'n';

/// One live process: its command line and its working folder when known.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Proc {
    /// The command line, its arguments joined by spaces.
    pub args: String,
    /// Its working folder.
    pub cwd: Option<PathBuf>,
}

/// Every live process, from `ps -ax -o pid=,args=` and `lsof -w -a -d cwd -Fpn`; `None` when either can't run or
/// prints nothing.
pub fn probe() -> Option<Vec<Proc>> {
    let ps = Command::new("ps").args(["-ax", "-o", "pid=,args="]).output().ok()?;
    let lsof = Command::new("lsof")
        .args(["-w", "-a", "-d", "cwd", "-Fpn"])
        .output()
        .ok()?;
    if !ps.status.success() || ps.stdout.is_empty() || lsof.stdout.is_empty() {
        return None;
    }
    let cwds = parse_lsof(&String::from_utf8_lossy(&lsof.stdout));
    Some(
        parse_ps(&String::from_utf8_lossy(&ps.stdout))
            .into_iter()
            .map(|(pid, args)| Proc {
                args,
                cwd: cwds.get(&pid).cloned(),
            })
            .collect(),
    )
}

/// `ps -o pid=,args=`'s lines as (pid, command line).
pub fn parse_ps(text: &str) -> Vec<(u32, String)> {
    text.lines()
        .filter_map(|line| {
            let (pid, args) = line.trim_start().split_once(' ')?;
            Some((pid.parse().ok()?, args.trim_start().to_owned()))
        })
        .collect()
}

/// `lsof -Fpn`'s lines as each process's working folder.
pub fn parse_lsof(text: &str) -> HashMap<u32, PathBuf> {
    let mut cwds = HashMap::new();
    let mut pid = None;
    for line in text.lines() {
        if let Some(id) = line.strip_prefix(LSOF_PID) {
            pid = id.parse().ok();
        } else if let (Some(name), Some(id)) = (line.strip_prefix(LSOF_NAME), pid) {
            cwds.insert(id, PathBuf::from(name));
        }
    }
    cwds
}

/// Whether one of `procs` uses `target` (any process naming it) or builds in `worktree` (a build process naming it
/// or working in it).
pub fn uses(procs: &[Proc], target: &Path, worktree: &Path) -> bool {
    procs.iter().any(|p| {
        let cwd = p
            .cwd
            .as_ref()
            .map(|c| c.to_string_lossy().into_owned())
            .unwrap_or_default();
        let names = |path: &Path| mentions(&p.args, path) || mentions(&cwd, path);
        names(target) || (is_build_tool(&p.args) && names(worktree))
    })
}

/// Whether the program a command line runs is a build tool.
fn is_build_tool(args: &str) -> bool {
    let program = args.split_whitespace().next().unwrap_or_default();
    let name = program.rsplit('/').next().unwrap_or_default();
    BUILD_TOOLS.iter().any(|tool| name.starts_with(tool))
}

/// Whether `text` names `path` or a path inside it, in either of its temp folder forms: an occurrence followed by the
/// end, a `/` or a character no path name in it holds (so `/a/tree` doesn't match `/a/tree-2`).
pub fn mentions(text: &str, path: &Path) -> bool {
    let path = path.to_string_lossy();
    let mut forms = vec![path.to_string()];
    if let Some(rest) = path.strip_prefix(TMP_REAL) {
        forms.push(format!("{TMP_LINK}{rest}"));
    }
    forms.iter().any(|form| {
        text.match_indices(form.as_str()).any(|(at, _)| {
            text[at + form.len()..]
                .chars()
                .next()
                .is_none_or(|c| c == '/' || !is_name_char(c))
        })
    })
}

/// A character a file name in a checkout's path may hold.
fn is_name_char(c: char) -> bool {
    c.is_alphanumeric() || matches!(c, '-' | '_' | '.' | '+')
}
