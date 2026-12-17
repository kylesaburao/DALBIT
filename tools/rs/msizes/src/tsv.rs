//! The two TSV files (tools/rs/README.md "msizes"). Pure.
//!
//! The disk TSV, written by `msizes disk`, sorted:
//! - `#root<TAB><full name>`, one line per topmost mapped root (the snippet's roots);
//! - `<full name><TAB><class><TAB><size><TAB><file>`, one line per script Rojo maps.
//!
//! The place TSV, from a Sonnet general-purpose helper's snippet: `<full name><TAB><class><TAB><size>` per script, in any order,
//! pages concatenated. In both, an empty line and any other line starting with `#` is skipped, and a CR before a line's
//! LF is dropped. A place page's `# <total> rows` line is checked against the row count ([`parse_place`]).

use crate::error::Error;

/// A TSV file's name ending.
pub const EXTENSION: &str = ".tsv";
/// The place TSV's name ending, which replaces the disk TSV's [`EXTENSION`].
pub const PLACE_EXTENSION: &str = ".place.tsv";
/// Starts a root line of the disk TSV.
pub const ROOT_MARK: &str = "#root";
/// Starts a line that isn't a row.
pub const COMMENT: char = '#';
/// Separates fields.
pub const SEPARATOR: char = '\t';
/// Starts a page's total line in the place TSV (`# <total> rows`, the snippet's first line).
pub const TOTAL_PREFIX: &str = "# ";
/// Ends it.
pub const TOTAL_SUFFIX: &str = " rows";
/// Ends a line.
const NEWLINE: char = '\n';
/// Dropped from a line's end (a reader that saved CRLF lines).
const CR: char = '\r';
/// A disk row's field count.
const DISK_FIELDS: usize = 4;
/// A place row's field count.
const PLACE_FIELDS: usize = 3;

/// One script on disk.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub struct DiskRow {
    /// Its full name.
    pub path: String,
    /// Its class.
    pub class: String,
    /// Its Source size in bytes.
    pub size: u64,
    /// The file Rojo reads it from, as the project serves it, relative to the checkout.
    pub file: String,
}

/// One script in the place.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub struct PlaceRow {
    /// Its full name (`GetFullName`).
    pub path: String,
    /// Its `ClassName`.
    pub class: String,
    /// `#Source`.
    pub size: u64,
}

/// The disk TSV's content.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct DiskTable {
    /// The topmost mapped roots' full names.
    pub roots: Vec<String>,
    /// The scripts.
    pub rows: Vec<DiskRow>,
}

/// The disk TSV's text, roots and rows each sorted.
pub fn write_disk(table: &DiskTable) -> String {
    let mut roots = table.roots.clone();
    roots.sort();
    let mut rows = table.rows.clone();
    rows.sort();
    let mut text = String::new();
    for root in roots {
        text.push_str(&format!("{ROOT_MARK}{SEPARATOR}{root}{NEWLINE}"));
    }
    for row in rows {
        let DiskRow {
            path,
            class,
            size,
            file,
        } = row;
        text.push_str(&format!(
            "{path}{SEPARATOR}{class}{SEPARATOR}{size}{SEPARATOR}{file}{NEWLINE}"
        ));
    }
    text
}

/// The place TSV's text for `rows`, in order.
pub fn write_place(rows: &[PlaceRow]) -> String {
    rows.iter()
        .map(|row| format!("{}{SEPARATOR}{}{SEPARATOR}{}{NEWLINE}", row.path, row.class, row.size))
        .collect()
}

/// The lines of `text` that hold data, each with its number from 1, split into fields.
fn data_lines(text: &str) -> impl Iterator<Item = (usize, &str)> {
    text.split(NEWLINE)
        .enumerate()
        .map(|(index, line)| (index + 1, line.strip_suffix(CR).unwrap_or(line)))
        .filter(|(_, line)| !line.is_empty())
}

fn fields<'a>(line: &'a str, count: usize, file: &str, number: usize) -> Result<Vec<&'a str>, Error> {
    let parts: Vec<&str> = line.split(SEPARATOR).collect();
    if parts.len() != count {
        return Err(Error::Tsv {
            file: file.to_owned(),
            line: number,
            reason: format!("{} fields, not {count}", parts.len()),
        });
    }
    Ok(parts)
}

fn size(text: &str, file: &str, number: usize) -> Result<u64, Error> {
    text.parse().map_err(|_| Error::Tsv {
        file: file.to_owned(),
        line: number,
        reason: format!("size {text:?} is not a whole number"),
    })
}

/// Reads a disk TSV's `text` (the file named `file` in errors).
pub fn parse_disk(text: &str, file: &str) -> Result<DiskTable, Error> {
    let mut table = DiskTable::default();
    for (number, line) in data_lines(text) {
        if let Some(root) = line
            .strip_prefix(ROOT_MARK)
            .and_then(|rest| rest.strip_prefix(SEPARATOR))
        {
            table.roots.push(root.to_owned());
        } else if !line.starts_with(COMMENT) {
            let parts = fields(line, DISK_FIELDS, file, number)?;
            table.rows.push(DiskRow {
                path: parts[0].to_owned(),
                class: parts[1].to_owned(),
                size: size(parts[2], file, number)?,
                file: parts[3].to_owned(),
            });
        }
    }
    Ok(table)
}

/// Focused scans carry their own total and requested scope, even if no scripts were returned.
pub fn parse_scans<'a>(
    files: &[(&'a str, &str)],
) -> Result<(std::collections::BTreeSet<&'a str>, Vec<PlaceRow>), Error> {
    let mut folders = std::collections::BTreeSet::new();
    let mut rows = Vec::new();
    for &(text, file) in files {
        let mut lines = data_lines(text);
        let invalid = || Error::Tsv {
            file: file.to_owned(),
            line: 1,
            reason: "expected a row count and #folders scope; save one complete folder scan per file".to_owned(),
        };
        lines
            .next()
            .and_then(|(_, line)| page_total(line))
            .ok_or_else(invalid)?;
        let scope = lines
            .next()
            .and_then(|(_, line)| line.strip_prefix("#folders\t"))
            .ok_or_else(invalid)?;
        if scope.split(SEPARATOR).any(str::is_empty) || lines.any(|(_, line)| line.starts_with(COMMENT)) {
            return Err(invalid());
        }
        folders.extend(scope.split(SEPARATOR));
        rows.extend(parse_place(text, file)?);
    }
    Ok((folders, rows))
}

/// Reads a place TSV's `text` (the file named `file` in errors); see [`parse_place_files`].
pub fn parse_place(text: &str, file: &str) -> Result<Vec<PlaceRow>, Error> {
    parse_place_files(&[(text, file)])
}

/// Reads the place TSV files `files` (each its text and the name shown in errors) as one place set, their rows joined.
/// A page's `# <total> rows` line gives the place's row count; when any page has one, every such line must agree and
/// the joined rows must add up to it, so a page left out is an error rather than a list of missing scripts.
pub fn parse_place_files(files: &[(&str, &str)]) -> Result<Vec<PlaceRow>, Error> {
    let mut rows = Vec::new();
    let mut totals: Vec<(&str, usize, usize)> = Vec::new();
    for &(text, file) in files {
        for (number, line) in data_lines(text) {
            if line.starts_with(COMMENT) {
                if let Some(total) = page_total(line) {
                    totals.push((file, number, total));
                }
                continue;
            }
            let parts = fields(line, PLACE_FIELDS, file, number)?;
            rows.push(PlaceRow {
                path: parts[0].to_owned(),
                class: parts[1].to_owned(),
                size: size(parts[2], file, number)?,
            });
        }
    }
    if let Some(&(file, number, total)) = totals.iter().find(|(_, _, total)| *total != rows.len()) {
        return Err(Error::Tsv {
            file: file.to_owned(),
            line: number,
            reason: format!(
                "the page says {total} rows, the files hold {}: a page is missing or the place changed between pages",
                rows.len()
            ),
        });
    }
    Ok(rows)
}

/// The total of a page's `# <total> rows` line, if `line` is one.
fn page_total(line: &str) -> Option<usize> {
    line.strip_prefix(TOTAL_PREFIX)?
        .strip_suffix(TOTAL_SUFFIX)?
        .parse()
        .ok()
}

/// The place TSV's path beside the disk TSV `out`: its [`EXTENSION`] replaced by [`PLACE_EXTENSION`].
pub fn place_path(out: &str) -> Result<String, Error> {
    out.strip_suffix(EXTENSION)
        .map(|stem| format!("{stem}{PLACE_EXTENSION}"))
        .ok_or_else(|| Error::OutPath(out.to_owned()))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn row(path: &str, size: u64, file: &str) -> DiskRow {
        DiskRow {
            path: path.to_owned(),
            class: "ModuleScript".to_owned(),
            size,
            file: file.to_owned(),
        }
    }

    #[test]
    fn disk_round_trips_sorted() {
        let table = DiskTable {
            roots: vec!["Workspace.README".to_owned(), "ServerStorage".to_owned()],
            rows: vec![row("ServerStorage.B", 2, "b.luau"), row("ServerStorage.A", 1, "a.luau")],
        };
        let text = write_disk(&table);
        assert_eq!(
            text,
            "#root\tServerStorage\n#root\tWorkspace.README\n\
             ServerStorage.A\tModuleScript\t1\ta.luau\nServerStorage.B\tModuleScript\t2\tb.luau\n"
        );
        let back = parse_disk(&text, "d.tsv").unwrap();
        assert_eq!(back.roots, ["ServerStorage", "Workspace.README"]);
        assert_eq!(back.rows[0], row("ServerStorage.A", 1, "a.luau"));
    }

    #[test]
    fn place_pages_concatenate() {
        let text = "# 2 rows\r\nA.X\tScript\t5\r\n\n# 2 rows\nA.Y\tModuleScript\t0\n";
        let rows = parse_place(text, "p.tsv").unwrap();
        assert_eq!(rows.len(), 2);
        assert_eq!(rows[1].size, 0);
        assert_eq!(write_place(&rows), "A.X\tScript\t5\nA.Y\tModuleScript\t0\n");
        let error = parse_place("# 3 rows\nA.X\tScript\t5\n", "p.tsv")
            .unwrap_err()
            .to_string();
        assert!(
            error.starts_with("p.tsv:1: the page says 3 rows, the files hold 1"),
            "{error}"
        );
        assert!(parse_place("# 1 rows\nA.X\tScript\t5\n# 2 rows\n", "p.tsv").is_err());
    }

    #[test]
    fn rejects_bad_rows() {
        let error = parse_place("A\tScript\n", "p.tsv").unwrap_err().to_string();
        assert_eq!(error, "p.tsv:1: 2 fields, not 3");
        assert!(parse_place("A\tScript\tx\n", "p.tsv").is_err());
        assert!(parse_disk("A\tScript\t1\n", "d.tsv").is_err());
        assert_eq!(place_path("/t/sizes.tsv").unwrap(), "/t/sizes.place.tsv");
        assert!(place_path("/t/sizes.txt").is_err());
    }
}
