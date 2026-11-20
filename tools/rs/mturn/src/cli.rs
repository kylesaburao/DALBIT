//! The command line: `mturn expected <root> [--base <sha>] [--candidates] [--head <ref>] [--served <sha>] [--repo <path>]`.

use std::path::PathBuf;

/// The ref an expected diff runs to unless `--head` says otherwise.
pub const DEFAULT_HEAD: &str = "origin/main";

/// The subcommand that lists a rebuild's expected diff.
pub const EXPECTED: &str = "expected";
const BASE: &str = "--base";
const CANDIDATES: &str = "--candidates";
const HEAD: &str = "--head";
const SERVED: &str = "--served";
const REPO: &str = "--repo";

/// What was asked.
#[derive(Debug, PartialEq, Eq)]
pub enum Action {
    /// `expected`: the commits since a root's last live build.
    Expected {
        /// The root's name, not yet checked against the known roots.
        root: String,
        /// The root's last sums commit, when given.
        base: Option<String>,
        /// Print the root's last sums commits as hints.
        candidates: bool,
        /// The ref the list runs to.
        head: String,
        /// The commit MOONLIGHT's serve has now, when given (else the main checkout's HEAD).
        served: Option<String>,
        /// The repository folder, when given (else the working directory's repository).
        repo: Option<PathBuf>,
    },
}

/// The usage text.
pub fn usage() -> String {
    format!(
        "usage: mturn {EXPECTED} <root> [{BASE} <sha>] [{CANDIDATES}] [{HEAD} <ref>] [{SERVED} <sha>] [{REPO} <path>]"
    )
}

/// Reads the arguments after the program name.
pub fn parse(args: &[String]) -> Result<Action, String> {
    let (command, rest) = args.split_first().ok_or_else(usage)?;
    if command != EXPECTED {
        return Err(usage());
    }
    let mut root = None;
    let mut base = None;
    let mut candidates = false;
    let mut head = DEFAULT_HEAD.to_owned();
    let mut served = None;
    let mut repo = None;
    let mut iter = rest.iter();
    while let Some(arg) = iter.next() {
        match arg.as_str() {
            CANDIDATES => candidates = true,
            BASE => base = Some(value(&mut iter, BASE)?),
            HEAD => head = ref_value(&mut iter, HEAD)?,
            SERVED => served = Some(ref_value(&mut iter, SERVED)?),
            REPO => repo = Some(PathBuf::from(value(&mut iter, REPO)?)),
            flag if flag.starts_with("--") => return Err(format!("unknown option {flag}\n{}", usage())),
            name if root.is_none() => root = Some(name.to_owned()),
            _ => return Err(usage()),
        }
    }
    let root = root.ok_or_else(usage)?;
    Ok(Action::Expected {
        root,
        base,
        candidates,
        head,
        served,
        repo,
    })
}

fn value<'a>(iter: &mut impl Iterator<Item = &'a String>, flag: &str) -> Result<String, String> {
    iter.next()
        .cloned()
        .ok_or_else(|| format!("{flag} needs a value\n{}", usage()))
}

/// A ref, which git would read as an option if it began with a dash.
fn ref_value<'a>(iter: &mut impl Iterator<Item = &'a String>, flag: &str) -> Result<String, String> {
    let head = value(iter, flag)?;
    if head.starts_with('-') {
        return Err(format!("{flag} {head} is not a ref\n{}", usage()));
    }
    Ok(head)
}
