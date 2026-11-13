//! The folder digest (tools/rs/README.md "msizes"): one line per folder, so the place side is short enough to paste by
//! hand, and the compare that names the folders to look at row by row. The hash and the line format are defined in
//! [`crate::snippet::fnv1a`]. Pure.

use std::collections::BTreeMap;

use crate::error::Error;
use crate::project::NAME_SEPARATOR;
use crate::snippet::fnv1a;
use crate::tsv::{COMMENT, DiskRow, DiskTable, PlaceRow, SEPARATOR};

/// Ends a line.
const NEWLINE: char = '\n';
/// Dropped from a line's end.
const CR: char = '\r';
/// A digest line's field count.
const FIELDS: usize = 3;

/// A folder's digest: its script count and the hash of its rows.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Entry {
    /// The scripts in the folder.
    pub count: usize,
    /// [`fnv1a`] of its rows.
    pub hash: u32,
}

/// The digest of every folder, by the folder's full name.
pub type Digest = BTreeMap<String, Entry>;

/// The folder of a script's full name: the name without its last segment.
pub fn folder_of(path: &str) -> &str {
    path.rsplit_once(NAME_SEPARATOR).map_or("", |(folder, _)| folder)
}

fn name_of(path: &str) -> &str {
    path.rsplit_once(NAME_SEPARATOR).map_or(path, |(_, name)| name)
}

/// The digest of scripts given as (full name, class, size).
fn digest<'a>(scripts: impl Iterator<Item = (&'a str, &'a str, u64)>) -> Digest {
    let mut folders: BTreeMap<String, Vec<String>> = BTreeMap::new();
    for (path, class, size) in scripts {
        folders
            .entry(folder_of(path).to_owned())
            .or_default()
            .push(format!("{}{SEPARATOR}{class}{SEPARATOR}{size}", name_of(path)));
    }
    folders
        .into_iter()
        .map(|(folder, mut rows)| {
            rows.sort();
            let entry = Entry {
                count: rows.len(),
                hash: fnv1a(&rows.join("\n")),
            };
            (folder, entry)
        })
        .collect()
}

/// The disk side's digest.
pub fn from_disk(rows: &[DiskRow]) -> Digest {
    digest(rows.iter().map(|row| (row.path.as_str(), row.class.as_str(), row.size)))
}

/// A digest line's text.
pub fn line(folder: &str, entry: Entry) -> String {
    format!("{folder}{SEPARATOR}{}{SEPARATOR}{:08x}", entry.count, entry.hash)
}

/// Reads the place's digest text (the digest snippet's output, saved; the file named `file` in errors). A blank line
/// and a line starting with `#` are skipped.
pub fn parse(text: &str, file: &str) -> Result<Digest, Error> {
    let mut found = Digest::new();
    for (index, raw) in text.split(NEWLINE).enumerate() {
        let raw = raw.strip_suffix(CR).unwrap_or(raw);
        if raw.is_empty() || raw.starts_with(COMMENT) {
            continue;
        }
        let bad = |reason: String| Error::Tsv {
            file: file.to_owned(),
            line: index + 1,
            reason,
        };
        let parts: Vec<&str> = raw.split(SEPARATOR).collect();
        if parts.len() != FIELDS {
            return Err(bad(format!("{} fields, not {FIELDS}", parts.len())));
        }
        let count = parts[1]
            .parse()
            .map_err(|_| bad(format!("count {:?} is not a whole number", parts[1])))?;
        let hash =
            u32::from_str_radix(parts[2], 16).map_err(|_| bad(format!("hash {:?} is not hexadecimal", parts[2])))?;
        found.insert(parts[0].to_owned(), Entry { count, hash });
    }
    Ok(found)
}

/// The folders where the two digests disagree.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Report {
    /// The disk side's folder count.
    pub disk_folders: usize,
    /// Folders in both with another count or hash: the folder, disk, place.
    pub differ: Vec<(String, Entry, Entry)>,
    /// Folders on disk only.
    pub missing: Vec<String>,
    /// Folders in the place only.
    pub unmapped: Vec<String>,
}

impl Report {
    /// Whether every folder matches.
    pub fn passed(&self) -> bool {
        self.differ.is_empty() && self.missing.is_empty() && self.unmapped.is_empty()
    }

    /// Every folder that disagrees, sorted: the ones to pass to `snippet --folder`.
    pub fn folders(&self) -> Vec<&str> {
        let mut names: Vec<&str> = self
            .differ
            .iter()
            .map(|(folder, _, _)| folder.as_str())
            .chain(self.missing.iter().map(String::as_str))
            .chain(self.unmapped.iter().map(String::as_str))
            .collect();
        names.sort_unstable();
        names
    }
}

/// Compares the disk digest with the place's.
pub fn compare(disk: &Digest, place: &Digest) -> Report {
    let mut report = Report {
        disk_folders: disk.len(),
        ..Report::default()
    };
    for (folder, entry) in disk {
        match place.get(folder) {
            Some(other) if other == entry => {}
            Some(other) => report.differ.push((folder.clone(), *entry, *other)),
            None => report.missing.push(folder.clone()),
        }
    }
    report.unmapped = place
        .keys()
        .filter(|folder| !disk.contains_key(*folder))
        .cloned()
        .collect();
    report
}

/// The text `msizes compare --digest` prints: a line per folder, then the verdict.
pub fn render(report: &Report) -> String {
    let mut lines: Vec<String> = Vec::new();
    for (folder, disk, place) in &report.differ {
        lines.push(format!(
            "differ {folder}: disk {} scripts {:08x}; place {} scripts {:08x}",
            disk.count, disk.hash, place.count, place.hash
        ));
    }
    lines.extend(
        report
            .missing
            .iter()
            .map(|folder| format!("missing {folder}: disk only")),
    );
    lines.extend(
        report
            .unmapped
            .iter()
            .map(|folder| format!("unmapped {folder}: place only")),
    );
    lines.push(if report.passed() {
        format!("digest: all {} folders match", report.disk_folders)
    } else {
        format!(
            "digest: {} differ of {} folders ({} differ, {} missing, {} unmapped)",
            report.folders().len(),
            report.disk_folders,
            report.differ.len(),
            report.missing.len(),
            report.unmapped.len()
        )
    });
    let mut text = lines.join("\n");
    text.push('\n');
    text
}

/// `disk` limited to the folders that `place` holds rows of: the row compare for a `snippet --folder` run.
pub fn restrict(disk: &DiskTable, place: &[PlaceRow]) -> DiskTable {
    let folders: std::collections::BTreeSet<&str> = place.iter().map(|row| folder_of(&row.path)).collect();
    DiskTable {
        roots: disk.roots.clone(),
        rows: disk
            .rows
            .iter()
            .filter(|row| folders.contains(folder_of(&row.path)))
            .cloned()
            .collect(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn row(path: &str, size: u64) -> DiskRow {
        DiskRow {
            path: path.to_owned(),
            class: "ModuleScript".to_owned(),
            size,
            file: "f.luau".to_owned(),
        }
    }

    #[test]
    fn lines_group_by_folder() {
        let digest = from_disk(&[row("A.B.Y", 2), row("A.B.X", 1), row("A.C", 3)]);
        assert_eq!(digest["A.B"].count, 2);
        assert_eq!(digest["A"].count, 1);
        assert_eq!(digest["A.B"].hash, fnv1a("X\tModuleScript\t1\nY\tModuleScript\t2"));
        let text = line("A.B", digest["A.B"]);
        assert_eq!(
            parse(&format!("# c\n{text}\r\n\n"), "d.txt").unwrap()["A.B"],
            digest["A.B"]
        );
        assert!(parse("A\t1\n", "d.txt").is_err());
        assert!(parse("A\tx\t00000000\n", "d.txt").is_err());
    }

    #[test]
    fn compare_finds_each_kind() {
        let disk = from_disk(&[row("A.X", 1), row("B.X", 1), row("C.X", 1), row("D.X", 1)]);
        let place = from_disk(&[
            row("A.X", 1),
            row("B.X", 2),
            row("C.X", 1),
            row("C.Y", 1),
            row("E.X", 1),
        ]);
        let report = compare(&disk, &place);
        assert_eq!(report.folders(), ["B", "C", "D", "E"]);
        assert_eq!(report.missing, ["D"]);
        assert_eq!(report.unmapped, ["E"]);
        assert!(render(&report).ends_with("digest: 4 differ of 4 folders (2 differ, 1 missing, 1 unmapped)\n"));
        assert!(compare(&disk, &disk).passed());
    }
}
