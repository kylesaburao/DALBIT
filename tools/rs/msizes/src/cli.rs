//! `msizes`'s command line, parsed without running anything.

use std::path::PathBuf;

use crate::snippet::{DEFAULT_PAGE_SIZE, FIRST_PAGE};

/// The help text; [`PROJECT_FIELD`] stands for [`DEFAULT_PROJECT`] ([`usage`]).
const USAGE: &str = "\
msizes: the Source-size and duplicate check (tools/rs/README.md \"msizes\"; docs/ops/rojo.md \"Rojo quirks\").

usage:
  msizes disk [--project <file>] --out <disk.tsv> [<checkout>]
      Run a one-shot `rojo sourcemap <file>` in <checkout> (default: the current folder; <file> default {project},
      testplace.project.json for a test place) and write one row per script Rojo maps: full name, class, Source size
      in bytes, served file. Prints the TSV's path, the snippet command, the place TSV's path and the compare command.
  msizes snippet <disk.tsv> --digest
      Print the digest snippet: one line per folder (folder, script count, hash of its rows), short enough to paste by
      hand. Save its output to a file and run `compare --digest`.
  msizes snippet <disk.tsv> --kit-opts
      Print the opts table of the PlayKit's size module (PlayKitSizes.digest and .folder, the same output as the two
      snippets above and below, run from the kit): `{ roots = { ... } }` from the disk TSV's #root lines, one line.
  msizes snippet <disk.tsv> --folder <name>...
      Print the row snippet for the named folders only (full names, as the compare lists them).
  msizes snippet <disk.tsv> [--page N] [--page-size S]
      Print the place snippet for execute_luau: ROOTS from the disk TSV's #root lines, page N (default 1) of the
      sorted rows, S rows a page (default {size}). Its first line is a comment with the page count.
  msizes compare <disk.tsv> --digest <digest.txt>
      Compare the folder digests: print the folders whose count or hash differ, or that one side lacks, and the
      `snippet --folder` command for the mapped ones. Exits 0 when all match, 1 when any differ.
  msizes compare <disk.tsv> [--folders] <place.tsv>...
      Compare with the place's rows (the snippet's pages, saved one after another in one or more files, joined as one
      set): size or class differences, scripts missing in the place, full names more often in the place than on disk,
      unmapped copies, the folders to probe, then one verdict line. Exits 0 when all match, 1 when any differ.
      --folders: the place rows are `snippet --folder` runs, including the #folders line naming the requested scope.
  msizes --help
      This text.
Exit 2 is a bad command line, 3 a file or rojo that couldn't be read or run.
";
/// Where [`USAGE`] names the default project file.
const PROJECT_FIELD: &str = "{project}";
/// Where [`USAGE`] names the default page size.
const SIZE_FIELD: &str = "{size}";

/// The help text.
pub fn usage() -> String {
    USAGE
        .replace(PROJECT_FIELD, DEFAULT_PROJECT)
        .replace(SIZE_FIELD, &DEFAULT_PAGE_SIZE.to_string())
}

/// The project file when `--project` is not given: the main checkout's.
pub const DEFAULT_PROJECT: &str = "default.project.json";
/// The disk command.
pub const DISK: &str = "disk";
/// The snippet command.
pub const SNIPPET: &str = "snippet";
/// Names the snippet page.
pub const PAGE: &str = "--page";
/// Names the snippet's rows per page.
pub const PAGE_SIZE: &str = "--page-size";
/// Asks for the digest snippet, or names the place digest file of compare.
pub const DIGEST: &str = "--digest";
/// Asks for the opts table of the PlayKit's size module.
pub const KIT_OPTS: &str = "--kit-opts";
/// Names a folder of the folder snippet.
pub const FOLDER: &str = "--folder";
/// Limits compare to the requested folders.
pub const FOLDERS: &str = "--folders";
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
    /// The place snippet.
    Snippet {
        /// The disk TSV.
        disk: PathBuf,
        /// The page, from 1.
        page: usize,
        /// Rows per page.
        page_size: usize,
    },
    /// The digest snippet.
    SnippetDigest {
        /// The disk TSV.
        disk: PathBuf,
    },
    /// The PlayKit size module's opts table.
    SnippetKitOpts {
        /// The disk TSV.
        disk: PathBuf,
    },
    /// The row snippet for some folders.
    SnippetFolders {
        /// The disk TSV.
        disk: PathBuf,
        /// The folders' full names.
        folders: Vec<String>,
    },
    /// The digest comparison.
    CompareDigest {
        /// The disk TSV.
        disk: PathBuf,
        /// The place's digest file.
        digest: PathBuf,
    },
    /// The comparison.
    Compare {
        /// The disk TSV.
        disk: PathBuf,
        /// The place TSV files, the snippet's pages.
        places: Vec<PathBuf>,
        /// Whether to compare only the requested folders.
        folders_only: bool,
    },
}

fn parse_snippet(args: &[String]) -> Result<Action, String> {
    let mut page = FIRST_PAGE;
    let mut page_size = DEFAULT_PAGE_SIZE;
    let mut disk = None;
    let mut digest = false;
    let mut kit_opts = false;
    let mut paged = false;
    let mut folders: Vec<String> = Vec::new();
    let mut rest = args.iter();
    while let Some(arg) = rest.next() {
        let mut number = |flag: &str| {
            rest.next()
                .and_then(|text| text.parse::<usize>().ok())
                .filter(|number| *number >= 1)
                .ok_or_else(|| format!("{flag} needs a whole number from 1"))
        };
        match arg.as_str() {
            PAGE => {
                page = number(PAGE)?;
                paged = true;
            }
            PAGE_SIZE => {
                page_size = number(PAGE_SIZE)?;
                paged = true;
            }
            DIGEST => digest = true,
            KIT_OPTS => kit_opts = true,
            FOLDER => folders.push(
                rest.next()
                    .cloned()
                    .ok_or_else(|| format!("{FOLDER} needs a folder name"))?,
            ),
            flag if flag.starts_with(FLAG_PREFIX) => return Err(format!("unknown flag {flag:?}")),
            path if disk.is_none() => disk = Some(PathBuf::from(path)),
            extra => return Err(format!("unexpected argument {extra:?}")),
        }
    }
    let disk = disk.ok_or_else(|| format!("{SNIPPET} needs <disk.tsv>"))?;
    if kit_opts {
        return if digest || paged || !folders.is_empty() {
            Err(format!(
                "{KIT_OPTS} stands alone: no {DIGEST}, {FOLDER}, {PAGE} or {PAGE_SIZE}"
            ))
        } else {
            Ok(Action::SnippetKitOpts { disk })
        };
    }
    match (digest, folders.is_empty()) {
        (true, true) => Ok(Action::SnippetDigest { disk }),
        (false, false) => Ok(Action::SnippetFolders { disk, folders }),
        (false, true) => Ok(Action::Snippet { disk, page, page_size }),
        (true, false) => Err(format!("{DIGEST} and {FOLDER} are separate snippets")),
    }
}

fn parse_compare(args: &[String]) -> Result<Action, String> {
    let mut disk = None;
    let mut digest = None;
    let mut places = Vec::new();
    let mut folders_only = false;
    let mut rest = args.iter();
    while let Some(arg) = rest.next() {
        match arg.as_str() {
            DIGEST => {
                digest = Some(PathBuf::from(
                    rest.next().ok_or_else(|| format!("{DIGEST} needs a file"))?,
                ));
            }
            FOLDERS => folders_only = true,
            flag if flag.starts_with(FLAG_PREFIX) => return Err(format!("unknown flag {flag:?}")),
            path if disk.is_none() => disk = Some(PathBuf::from(path)),
            path => places.push(PathBuf::from(path)),
        }
    }
    let disk = disk.ok_or_else(|| format!("{COMPARE} needs <disk.tsv> <place.tsv>..."))?;
    match (digest, places.is_empty(), folders_only) {
        (Some(digest), true, false) => Ok(Action::CompareDigest { disk, digest }),
        (Some(_), _, _) => Err(format!("{COMPARE} {DIGEST} takes no place.tsv or {FOLDERS}")),
        (None, true, _) => Err(format!("{COMPARE} needs <disk.tsv> <place.tsv>...")),
        (None, false, folders_only) => Ok(Action::Compare {
            disk,
            places,
            folders_only,
        }),
    }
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
        (SNIPPET, rest) => parse_snippet(rest),
        (COMPARE, rest) => parse_compare(rest),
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
        assert_eq!(
            parse(&args(&["compare", "d", "p1", "p2"])),
            Ok(Action::Compare {
                disk: PathBuf::from("d"),
                places: vec![PathBuf::from("p1"), PathBuf::from("p2")],
                folders_only: false,
            })
        );
        assert_eq!(
            parse(&args(&["compare", "d", "--folders", "p1"])),
            Ok(Action::Compare {
                disk: PathBuf::from("d"),
                places: vec![PathBuf::from("p1")],
                folders_only: true,
            })
        );
        assert_eq!(
            parse(&args(&["compare", "d", "--digest", "g.txt"])),
            Ok(Action::CompareDigest {
                disk: PathBuf::from("d"),
                digest: PathBuf::from("g.txt"),
            })
        );
        assert!(parse(&args(&["compare", "d", "--digest", "g.txt", "p1"])).is_err());
        assert!(parse(&args(&["compare", "d", "--digest"])).is_err());
        assert_eq!(
            parse(&args(&["snippet", "d", "--digest"])),
            Ok(Action::SnippetDigest {
                disk: PathBuf::from("d")
            })
        );
        assert_eq!(
            parse(&args(&["snippet", "d", "--folder", "A.B", "--folder", "C"])),
            Ok(Action::SnippetFolders {
                disk: PathBuf::from("d"),
                folders: vec!["A.B".to_owned(), "C".to_owned()],
            })
        );
        assert_eq!(
            parse(&args(&["snippet", "d", "--kit-opts"])),
            Ok(Action::SnippetKitOpts {
                disk: PathBuf::from("d")
            })
        );
        for other in [
            &["--digest"][..],
            &["--folder", "A"],
            &["--page", "2"],
            &["--page-size", "5"],
        ] {
            let mut line = vec!["snippet", "d", "--kit-opts"];
            line.extend_from_slice(other);
            assert!(parse(&args(&line)).is_err(), "{other:?}");
        }
        assert!(parse(&args(&["snippet", "d", "--folder"])).is_err());
        assert!(parse(&args(&["snippet", "d", "--folder", "A", "--digest"])).is_err());
        assert_eq!(
            parse(&args(&["snippet", "d.tsv"])),
            Ok(Action::Snippet {
                disk: PathBuf::from("d.tsv"),
                page: 1,
                page_size: DEFAULT_PAGE_SIZE,
            })
        );
        assert_eq!(
            parse(&args(&["snippet", "--page", "3", "d.tsv", "--page-size", "50"])),
            Ok(Action::Snippet {
                disk: PathBuf::from("d.tsv"),
                page: 3,
                page_size: 50,
            })
        );
        assert!(parse(&args(&["snippet"])).is_err());
        assert!(parse(&args(&["snippet", "d.tsv", "--page", "0"])).is_err());
        assert!(parse(&args(&["snippet", "d.tsv", "--page-size"])).is_err());
        assert!(usage().contains(DEFAULT_PROJECT));
    }
}
