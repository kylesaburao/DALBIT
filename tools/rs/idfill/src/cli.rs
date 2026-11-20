//! `idfill`'s command line, parsed without running anything.

use std::path::PathBuf;

/// The help text.
pub const USAGE: &str = "\
idfill: fills an upload list's id column from a Creator export CSV (tools/rs/README.md \"idfill\").

usage:
  idfill <export.csv> <upload_list.tsv|.md> [--studio <file>] [--out <file>] [--force] [--snippet <file>]
      Fills the blank ids: exact names first (same name and type), then names the filter replaced with #, matched by
      type and length, where only a match no other upload can claim is taken (and none when the export holds more
      filtered rows of a type than the list has open uploads of it: some are another list's). It prints one line per upload it can't
      fill (UNMATCHED or AMBIGUOUS) and never guesses. A Mesh upload whose Mesh row is missing but whose Model row is
      there is filled from Studio: the snippet that reads the Models' MeshIds is written to --snippet (default
      upload_ids_studio.luau beside the list); run it with execute_luau, save the printed lines to a file and run again
      with --studio <file>. The list, with ids filled, is written to --out (default upload_ids.<tsv|md> beside the
      list; an output file that exists is never overwritten (FAIL, exit 1, the file untouched) unless --force is given).
      The last line is `PASS <n> filled` (exit 0) or `FAIL <n> unmatched` (exit 1).
  idfill --help
      This text.
Exit 2 is a bad command line, 3 a file that couldn't be read or written or isn't the table it should be.
";

/// Names the Studio read-back file.
pub const STUDIO: &str = "--studio";
/// Names the filled list to write.
pub const OUT: &str = "--out";
/// Allows `--out` to overwrite an existing file.
pub const FORCE: &str = "--force";
/// Names the snippet file to write.
pub const SNIPPET: &str = "--snippet";
/// Asks for the help text.
pub const HELP: [&str; 3] = ["--help", "-h", "help"];

/// What the command line asks for.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Action {
    /// Print the help text.
    Help,
    /// Fill a list.
    Fill(Options),
}

/// The fill's files.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Options {
    /// The Creator export.
    pub csv: PathBuf,
    /// The upload list.
    pub list: PathBuf,
    /// The Studio read-back.
    pub studio: Option<PathBuf>,
    /// The filled list to write; `None` is `upload_ids.<extension>` beside the list.
    pub out: Option<PathBuf>,
    /// Whether an existing `out` file may be overwritten.
    pub force: bool,
    /// The snippet to write; `None` is `upload_ids_studio.luau` beside the list.
    pub snippet: Option<PathBuf>,
}

/// Parses `args` (the arguments after the program's name).
pub fn parse(args: &[String]) -> Result<Action, String> {
    if args.iter().any(|arg| HELP.contains(&arg.as_str())) {
        return Ok(Action::Help);
    }
    let mut files: Vec<PathBuf> = Vec::new();
    let mut force = false;
    let (mut studio, mut out, mut snippet) = (None, None, None);
    let mut rest = args.iter();
    while let Some(arg) = rest.next() {
        let slot = match arg.as_str() {
            STUDIO => &mut studio,
            OUT => &mut out,
            SNIPPET => &mut snippet,
            FORCE => {
                force = true;
                continue;
            }
            flag if flag.starts_with('-') => return Err(format!("unknown option {flag}")),
            file => {
                files.push(PathBuf::from(file));
                continue;
            }
        };
        let value = rest.next().ok_or_else(|| format!("{arg} needs a file"))?;
        if slot.replace(PathBuf::from(value)).is_some() {
            return Err(format!("{arg} given twice"));
        }
    }
    let [csv, list] =
        <[PathBuf; 2]>::try_from(files).map_err(|_| "needs the export CSV and the upload list".to_owned())?;
    Ok(Action::Fill(Options {
        csv,
        list,
        studio,
        out,
        force,
        snippet,
    }))
}
