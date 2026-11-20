//! The command line: `mturn expected <root> [--base <sha>] [--candidates] [--ref <ref>] [--repo <path>]`.

use std::path::PathBuf;

/// The ref an expected diff runs to unless `--ref` says otherwise.
pub const DEFAULT_REF: &str = "origin/main";

/// The subcommand that lists a rebuild's expected diff.
pub const EXPECTED: &str = "expected";
const BASE: &str = "--base";
const CANDIDATES: &str = "--candidates";
const REF: &str = "--ref";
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
        reference: String,
        /// The repository folder, when given (else the working directory's repository).
        repo: Option<PathBuf>,
    },
}

/// The usage text.
pub fn usage() -> String {
    format!("usage: mturn {EXPECTED} <root> [{BASE} <sha>] [{CANDIDATES}] [{REF} <ref>] [{REPO} <path>]")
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
    let mut reference = DEFAULT_REF.to_owned();
    let mut repo = None;
    let mut iter = rest.iter();
    while let Some(arg) = iter.next() {
        match arg.as_str() {
            CANDIDATES => candidates = true,
            BASE => base = Some(value(&mut iter, BASE)?),
            REF => reference = ref_value(&mut iter)?,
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
        reference,
        repo,
    })
}

fn value<'a>(iter: &mut impl Iterator<Item = &'a String>, flag: &str) -> Result<String, String> {
    iter.next()
        .cloned()
        .ok_or_else(|| format!("{flag} needs a value\n{}", usage()))
}

/// A ref, which git would read as an option if it began with a dash.
fn ref_value<'a>(iter: &mut impl Iterator<Item = &'a String>) -> Result<String, String> {
    let reference = value(iter, REF)?;
    if reference.starts_with('-') {
        return Err(format!("{REF} {reference} is not a ref\n{}", usage()));
    }
    Ok(reference)
}
