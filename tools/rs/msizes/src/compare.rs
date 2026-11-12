//! The disk TSV against the place TSV: what differs, and the text `msizes compare` prints. Pure.
//!
//! Rows are matched by full name as multisets, since one folder may legally map two scripts of one name (`Foo.luau`
//! beside `Foo.server.luau`). Per full name, with d disk rows and p place rows:
//! - p = 0 < d: missing; 0 < p < d: missing (some copies);
//! - d = 0 < p: unmapped (a copy Rojo doesn't map, kept because Rojo keeps unknown instances);
//! - p > d > 0: duplicate (the stale duplicate case, docs/ops/rojo.md "Rojo quirks");
//! - p = d: a match when the (class, size) pairs agree as multisets, else differ.

use std::collections::BTreeMap;

use crate::error::Error;
use crate::project::NAME_SEPARATOR;
use crate::tsv::{DiskRow, DiskTable, PlaceRow};

/// The folder of a file with no `/` in its path.
const HERE: &str = ".";
/// Separates a file path's folders.
const PATH_SEPARATOR: char = '/';
/// A side with no rows.
const NONE: &str = "none";

/// How a full name's rows disagree.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Kind {
    /// As many rows on each side, but a class or size differs.
    Differ,
    /// Fewer rows in the place than on disk.
    Missing,
    /// More rows in the place than on disk, which maps it.
    Duplicate,
    /// Rows in the place under a mapped root, none on disk.
    Unmapped,
}

impl Kind {
    /// The word that starts its lines.
    pub fn word(self) -> &'static str {
        match self {
            Self::Differ => "differ",
            Self::Missing => "missing",
            Self::Duplicate => "duplicate",
            Self::Unmapped => "unmapped",
        }
    }
}

/// One full name whose rows disagree.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Problem {
    /// How.
    pub kind: Kind,
    /// The full name.
    pub path: String,
    /// Its disk rows, sorted.
    pub disk: Vec<DiskRow>,
    /// Its place rows, sorted.
    pub place: Vec<PlaceRow>,
}

/// The comparison.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Report {
    /// The disk TSV's script count.
    pub disk_count: usize,
    /// Every full name whose rows disagree, by kind, then full name.
    pub problems: Vec<Problem>,
    /// The folders to probe (docs/ops/rojo.md "Rojo quirks"): the folders of the files of every differing and missing
    /// script, sorted.
    pub probe_folders: Vec<String>,
}

impl Report {
    /// Whether every script matches.
    pub fn passed(&self) -> bool {
        self.problems.is_empty()
    }

    fn count(&self, kind: Kind) -> usize {
        self.problems.iter().filter(|problem| problem.kind == kind).count()
    }
}

fn under(path: &str, root: &str) -> bool {
    path == root
        || path
            .strip_prefix(root)
            .is_some_and(|rest| rest.starts_with(NAME_SEPARATOR))
}

fn classify(disk: &[DiskRow], place: &[PlaceRow]) -> Option<Kind> {
    if disk.is_empty() {
        return Some(Kind::Unmapped);
    }
    if place.len() < disk.len() {
        return Some(Kind::Missing);
    }
    if place.len() > disk.len() {
        return Some(Kind::Duplicate);
    }
    let mut disk_pairs: Vec<(&str, u64)> = disk.iter().map(|row| (row.class.as_str(), row.size)).collect();
    let mut place_pairs: Vec<(&str, u64)> = place.iter().map(|row| (row.class.as_str(), row.size)).collect();
    disk_pairs.sort();
    place_pairs.sort();
    (disk_pairs != place_pairs).then_some(Kind::Differ)
}

fn folder(file: &str) -> String {
    file.rsplit_once(PATH_SEPARATOR)
        .map_or_else(|| HERE.to_owned(), |(dir, _)| dir.to_owned())
}

/// Compares `disk` with `place`. A place row under none of the disk TSV's roots is an error (the snippet ran with
/// other roots); a disk TSV without roots checks none.
pub fn compare(disk: &DiskTable, place: &[PlaceRow]) -> Result<Report, Error> {
    if !disk.roots.is_empty()
        && let Some(outside) = place
            .iter()
            .find(|row| !disk.roots.iter().any(|root| under(&row.path, root)))
    {
        return Err(Error::OutsideRoots(outside.path.clone()));
    }
    let mut names: BTreeMap<&str, (Vec<DiskRow>, Vec<PlaceRow>)> = BTreeMap::new();
    for row in &disk.rows {
        names.entry(&row.path).or_default().0.push(row.clone());
    }
    for row in place {
        names.entry(&row.path).or_default().1.push(row.clone());
    }
    let mut problems = Vec::new();
    for (path, (mut disk_rows, mut place_rows)) in names {
        if let Some(kind) = classify(&disk_rows, &place_rows) {
            disk_rows.sort();
            place_rows.sort();
            problems.push(Problem {
                kind,
                path: path.to_owned(),
                disk: disk_rows,
                place: place_rows,
            });
        }
    }
    problems.sort_by(|a, b| (a.kind, &a.path).cmp(&(b.kind, &b.path)));
    let mut probe_folders: Vec<String> = problems
        .iter()
        .filter(|problem| matches!(problem.kind, Kind::Differ | Kind::Missing))
        .flat_map(|problem| problem.disk.iter().map(|row| folder(&row.file)))
        .collect();
    probe_folders.sort();
    probe_folders.dedup();
    Ok(Report {
        disk_count: disk.rows.len(),
        problems,
        probe_folders,
    })
}

fn side<T>(rows: &[T], cell: impl Fn(&T) -> String) -> String {
    if rows.is_empty() {
        return NONE.to_owned();
    }
    rows.iter().map(cell).collect::<Vec<String>>().join(", ")
}

/// The verdict line: `sizes: all N match`, or `sizes: K differ of N (...)` with each kind's count.
pub fn verdict(report: &Report) -> String {
    let total = report.disk_count;
    if report.passed() {
        return format!("sizes: all {total} match");
    }
    let counts: Vec<String> = [Kind::Differ, Kind::Missing, Kind::Duplicate, Kind::Unmapped]
        .iter()
        .map(|kind| format!("{} {}", report.count(*kind), kind.word()))
        .collect();
    format!(
        "sizes: {} differ of {total} ({})",
        report.problems.len(),
        counts.join(", ")
    )
}

/// The text `msizes compare` prints: one line per problem, one per probe folder, then [`verdict`].
pub fn render(report: &Report) -> String {
    let mut lines: Vec<String> = report
        .problems
        .iter()
        .map(|problem| {
            let disk = side(&problem.disk, |row| {
                format!("{} {} ({})", row.class, row.size, row.file)
            });
            let place = side(&problem.place, |row| format!("{} {}", row.class, row.size));
            format!("{} {}: disk {disk}; place {place}", problem.kind.word(), problem.path)
        })
        .collect();
    lines.extend(report.probe_folders.iter().map(|dir| format!("probe folder {dir}")));
    lines.push(verdict(report));
    let mut text = lines.join("\n");
    text.push('\n');
    text
}
