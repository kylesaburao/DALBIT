//! The parity test's committed snapshot: one line per value, `<path><TAB><kind><TAB><value>`, sorted by path. Kinds
//! are bool (True or False), int (decimal), float (the IEEE bits as an unsigned decimal), str (the text), none (an empty
//! value), list (its length; items follow at `<path>.<index>`) and map (its keys sorted and joined by ","; entries
//! follow at `<path>.<key>`).

use std::collections::BTreeMap;
use std::path::PathBuf;

/// A value's kind and its text, by path.
pub type Lines = BTreeMap<String, (String, String)>;

/// The snapshot, relative to the crate.
pub const SNAPSHOT: &str = "tests/fixtures/context_plan_values.tsv";

/// The snapshot's path.
pub fn path() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join(SNAPSHOT)
}

/// `lines` as the snapshot's text.
pub fn render(lines: &Lines) -> String {
    lines
        .iter()
        .map(|(path, (kind, value))| format!("{path}\t{kind}\t{value}\n"))
        .collect()
}

/// The committed snapshot's text.
pub fn read() -> String {
    std::fs::read_to_string(path()).unwrap_or_else(|e| panic!("{SNAPSHOT} can't be read ({e}); bless it"))
}

/// The snapshot's lines.
pub fn parse(text: &str) -> Lines {
    text.lines()
        .map(|l| {
            let f: Vec<&str> = l.splitn(3, '\t').collect();
            assert_eq!(f.len(), 3, "{SNAPSHOT} line {l:?}");
            (f[0].to_owned(), (f[1].to_owned(), f[2].to_owned()))
        })
        .collect()
}

/// Every path whose line differs between `ours` and the snapshot's `theirs`.
pub fn differences(ours: &Lines, theirs: &Lines) -> Vec<String> {
    let mut out = Vec::new();
    for (path, mine) in ours {
        match theirs.get(path) {
            None => out.push(format!("{path}: datum {mine:?}, not in the snapshot")),
            Some(other) if other != mine => out.push(format!("{path}: datum {mine:?}, snapshot {other:?}")),
            Some(_) => {}
        }
    }
    for (path, other) in theirs {
        if !ours.contains_key(path) {
            out.push(format!("{path}: snapshot {other:?}, datum has nothing"));
        }
    }
    out
}
