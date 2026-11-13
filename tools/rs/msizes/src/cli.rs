//! `msizes`'s command line, parsed without running anything.

use std::path::PathBuf;

/// The help text; [`PROJECT_FIELD`] stands for [`DEFAULT_PROJECT`] ([`usage`]).
const USAGE: &str = "\
msizes: the Source-size and duplicate check (tools/rs/README.md \"msizes\"; docs/ops/rojo.md \"Rojo quirks\").

usage:
  msizes disk [--project <file>] --out <disk.tsv> [<checkout>]
      Run a one-shot `rojo sourcemap <file>` in <checkout> (default: the current folder; <file> default {project},
      testplace.project.json for a test place) and write one row per script Rojo maps: full name, class, Source size
      in bytes, served file. Prints the TSV's path, the roots for the place snippet, the place TSV's path and the
      compare command.
  msizes compare <disk.tsv> <place.tsv>
      Compare with the place's rows (a Sonnet general-purpose helper's snippet): size or class differences, scripts missing in the
      place, full names more often in the place than on disk, unmapped copies, the folders to probe, then one verdict
      line. Exits 0 when all match, 1 when any differ.
  msizes --help
      This text.
Exit 2 is a bad command line, 3 a file or rojo that couldn't be read or run.
";
/// Where [`USAGE`] names the default project file.
const PROJECT_FIELD: &str = "{project}";

/// The help text.
pub fn usage() -> String {
    USAGE.replace(PROJECT_FIELD, DEFAULT_PROJECT)
}

/// The project file when `--project` is not given: the main checkout's.
pub const DEFAULT_PROJECT: &str = "default.project.json";
/// The disk command.
pub const DISK: &str = "disk";
/// The compare command.
pub const COMPARE: &str = "compare";
/// Names the project file.
pub const PROJECT: &str = "--project";
/// Names the disk TSV to write.
pub const OUT: &str = "--out";
/// Asks for the help text.
pub const HELP: [&str; 3] = ["--help", "-h", "help"];
/// Starts a flag.
const FLAG_PREFIX: char = '-';

/// What the command line asks for.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Action {
    /// Print the help text.
    Help,
    /// The disk side.
    Disk {
        /// The project file, relative to the checkout.
        project: String,
        /// The disk TSV to write.
        out: PathBuf,
        /// The checkout; `None` is the current folder.
        checkout: Option<PathBuf>,
    },
    /// The comparison.
    Compare {
        /// The disk TSV.
        disk: PathBuf,
        /// The place TSV.
        place: PathBuf,
    },
}

fn parse_disk(args: &[String]) -> Result<Action, String> {
    let mut project = DEFAULT_PROJECT.to_owned();
    let mut out = None;
    let mut checkout = None;
    let mut rest = args.iter();
    while let Some(arg) = rest.next() {
        let value = |flag: &str, next: Option<&String>| next.cloned().ok_or_else(|| format!("{flag} needs a value"));
        match arg.as_str() {
            PROJECT => project = value(PROJECT, rest.next())?,
            OUT => out = Some(PathBuf::from(value(OUT, rest.next())?)),
            flag if flag.starts_with(FLAG_PREFIX) => return Err(format!("unknown flag {flag:?}")),
            path if checkout.is_none() => checkout = Some(PathBuf::from(path)),
            extra => return Err(format!("unexpected argument {extra:?}")),
        }
    }
    let out = out.ok_or_else(|| format!("{DISK} needs {OUT} <disk.tsv>"))?;
    Ok(Action::Disk { project, out, checkout })
}

/// Parses the arguments after the program name; the error is a one-line reason.
pub fn parse(args: &[String]) -> Result<Action, String> {
    let Some((command, rest)) = args.split_first() else {
        return Ok(Action::Help);
    };
    match (command.as_str(), rest) {
        (name, []) if HELP.contains(&name) => Ok(Action::Help),
        (DISK, rest) => parse_disk(rest),
        (COMPARE, [disk, place]) => Ok(Action::Compare {
            disk: PathBuf::from(disk),
            place: PathBuf::from(place),
        }),
        (COMPARE, _) => Err(format!("{COMPARE} needs <disk.tsv> <place.tsv>")),
        _ => Err(format!("unexpected arguments {args:?}")),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(parts: &[&str]) -> Vec<String> {
        parts.iter().map(|part| (*part).to_owned()).collect()
    }

    #[test]
    fn parses() {
        assert_eq!(parse(&[]), Ok(Action::Help));
        assert_eq!(
            parse(&args(&["disk", "--out", "/t/d.tsv", "/co"])),
            Ok(Action::Disk {
                project: DEFAULT_PROJECT.to_owned(),
                out: PathBuf::from("/t/d.tsv"),
                checkout: Some(PathBuf::from("/co")),
            })
        );
        assert_eq!(
            parse(&args(&[
                "disk",
                "--project",
                "testplace.project.json",
                "--out",
                "d.tsv"
            ])),
            Ok(Action::Disk {
                project: "testplace.project.json".to_owned(),
                out: PathBuf::from("d.tsv"),
                checkout: None,
            })
        );
        assert!(parse(&args(&["disk"])).is_err());
        assert!(parse(&args(&["disk", "--out"])).is_err());
        assert!(parse(&args(&["disk", "--out", "d.tsv", "a", "b"])).is_err());
        assert!(parse(&args(&["compare", "a"])).is_err());
        assert!(usage().contains(DEFAULT_PROJECT));
    }
}
