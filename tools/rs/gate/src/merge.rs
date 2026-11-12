//! `code_quality merge-baseline-lower <ours> <theirs> <out>`: resolves a merge conflict in the code-quality baseline by
//! taking the lower count per entry (docs/ops/rules.md "No working around the gate": "A baseline merge conflict takes
//! the lower count per entry, then the code is fixed"). `tools/gate/merge_baseline_lower.py` ported whole: the same
//! rules, messages and exit codes, and the output written by the gate's own baseline writer ([`baseline::render_to`]).
//!
//! Per file entry:
//! - each count takes the lower of the two sides;
//! - analyze takes a number over [`TOO_COMPLEX`] (the gate fails a numeric count that becomes too complex and accepts
//!   anything once an entry is too complex, so the number is the stricter);
//! - strict is true when either side is true (strict only goes from false to true);
//! - an entry on one side only is kept as it is (a file one side added; a deleted file's entry leaves at the next
//!   downward `--rebaseline`, which removes deleted files).
//!
//! An entry that lacks a key on both sides fails the merge (the gate's `--rebaseline` fills a missing key), and nothing
//! is written. Nothing but the three named files is read or written.

use std::fs;
use std::io;
use std::path::Path;

use crate::baseline;
use crate::error::GateError;
use crate::out::Out;
use crate::py::json::{Value, loads};
use crate::py::ops::{eq, lt, truthy};
use crate::record::{KEYS, STRICT, TOO_COMPLEX};

/// The subcommand's name, the first argument of `code_quality`.
pub const SUBCOMMAND: &str = "merge-baseline-lower";
/// The arguments it takes.
const ARG_COUNT: usize = 3;
/// The usage line.
const USAGE: &str = "usage: code_quality merge-baseline-lower <ours> <theirs> <out>";
/// The help after the usage line: how to get the two sides in a conflicted merge or rebase.
const HELP: &str = "\
Takes the lower count per baseline entry of two sides of a conflicted code-quality baseline (docs/ops/rules.md
\"No working around the gate\") and writes the merge to <out> in the gate's own format. In a conflicted merge or
rebase, the two sides are git's stages 2 and 3:
    git show :2:studio/gates/code_quality_baseline.json > <scratch>/ours.json
    git show :3:studio/gates/code_quality_baseline.json > <scratch>/theirs.json
    tools/rs/bin/code_quality merge-baseline-lower <scratch>/ours.json <scratch>/theirs.json studio/gates/code_quality_baseline.json
then `git add` the baseline. The gate's next run fails any file whose code is above the merged count: fix the code.";
/// The help flags.
const HELP_FLAGS: [&str; 2] = ["-h", "--help"];
/// The exit code of a usage error (Python's `return 2`).
const USAGE_EXIT: i32 = 2;
/// The exit code of a merge that lacks keys.
const FAIL_EXIT: i32 = 1;

/// One side's entries in file order.
type Entries = Vec<(String, Value)>;

/// The subcommand's whole run, `args` being the words after [`SUBCOMMAND`]: the exit code.
pub fn main(args: &[String], out: &Out) -> Result<i32, GateError> {
    if args.len() == 1 && HELP_FLAGS.contains(&args[0].as_str()) {
        out.line(&format!("{USAGE}\n\n{HELP}"));
        return Ok(0);
    }
    if args.len() != ARG_COUNT {
        out.line(USAGE);
        return Ok(USAGE_EXIT);
    }
    let ours = read_side(Path::new(&args[0]))?;
    let theirs = read_side(Path::new(&args[1]))?;
    let merged = merge(&ours, &theirs)?;
    let missing: Vec<&String> = merged
        .iter()
        .filter(|(_, entry)| KEYS.iter().any(|key| entry.get(key).is_none()))
        .map(|(path, _)| path)
        .collect();
    if let Some(first) = missing.first() {
        out.line(&format!(
            "FAIL {} entries lack a key on both sides (first: {first}); the gate's --rebaseline fills a missing key",
            missing.len()
        ));
        return Ok(FAIL_EXIT);
    }
    let target = Path::new(&args[2]);
    let mut file = fs::File::create(target).map_err(|e| GateError::io("write", target, e))?;
    baseline::render_to(&merged, &mut file)?;
    let changed = merged
        .iter()
        .filter(|(path, entry)| side_entry(&ours, path).is_some_and(|before| !eq(entry, before)))
        .count();
    out.line(&format!(
        "wrote {}: {} entries, {changed} taken lower than ours",
        args[2],
        merged.len()
    ));
    Ok(0)
}

/// One side's baseline file, an object of entries.
fn read_side(path: &Path) -> Result<Entries, GateError> {
    let bytes = fs::read(path).map_err(|e| GateError::io("read", path, e))?;
    let text = String::from_utf8(bytes)
        .map_err(|_| GateError::io("read", path, io::Error::from(io::ErrorKind::InvalidData)))?;
    match loads(&text) {
        Some(Value::Object(pairs)) => Ok(pairs),
        Some(_) => Err(GateError::crash(format!("{} holds no JSON object", path.display()))),
        None => Err(GateError::crash(format!("{} is not valid JSON", path.display()))),
    }
}

fn side_entry<'a>(side: &'a Entries, path: &str) -> Option<&'a Value> {
    side.iter().find(|(p, _)| p == path).map(|(_, entry)| entry)
}

/// The two sides merged, entries sorted by path (Python's `merge`).
pub fn merge(ours: &Entries, theirs: &Entries) -> Result<Entries, GateError> {
    let mut paths: Vec<&String> = ours.iter().chain(theirs).map(|(path, _)| path).collect();
    paths.sort();
    paths.dedup();
    let mut out = Vec::with_capacity(paths.len());
    for path in paths {
        let entry = match (side_entry(ours, path), side_entry(theirs, path)) {
            (Some(a), Some(b)) => merge_entry(a, b)?,
            (Some(only), None) | (None, Some(only)) => only.clone(),
            (None, None) => continue,
        };
        out.push((path.clone(), entry));
    }
    Ok(out)
}

/// One entry present on both sides: each key the lower of the two, or the one side's value.
fn merge_entry(a: &Value, b: &Value) -> Result<Value, GateError> {
    let mut entry = Vec::with_capacity(KEYS.len());
    for key in KEYS {
        let value = match (a.get(key), b.get(key)) {
            (Some(x), Some(y)) => lower(key, x, y)?,
            (Some(only), None) | (None, Some(only)) => only.clone(),
            (None, None) => continue,
        };
        entry.push((key.to_owned(), value));
    }
    Ok(Value::Object(entry))
}

/// The stricter of two recorded values for one key (Python's `lower`).
fn lower(key: &str, a: &Value, b: &Value) -> Result<Value, GateError> {
    if key == STRICT {
        return Ok(Value::Bool(truthy(a) || truthy(b)));
    }
    let too_complex = |v: &Value| v.as_str() == Some(TOO_COMPLEX);
    if too_complex(a) {
        return Ok(b.clone());
    }
    if too_complex(b) {
        return Ok(a.clone());
    }
    // Python's min(a, b): b only when it is strictly lower.
    let b_lower = lt(b, a).map_err(|e| GateError::crash(format!("TypeError: {} (key {key})", e.0)))?;
    Ok(if b_lower { b.clone() } else { a.clone() })
}
