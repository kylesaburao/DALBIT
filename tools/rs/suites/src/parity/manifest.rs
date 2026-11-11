//! The closure manifest from the Python's walk: `which_suites.build_suite` and `takes_kit` over `run_suites.discover()`,
//! with `FULL_SUITE_FILES` and `KIT_FILES`, read as JSON and written as a [`Manifest`]. This is the harness's job, not
//! the tool's: the tool reads a manifest through [`crate::closure::ClosureSource`] until a Rust walker is wired in.

use std::collections::BTreeSet;
use std::path::Path;
use std::process::{Command, Stdio};

use serde_json::Value;

use super::PYTHON;
use crate::app::tree_listing;
use crate::closure::{Closure, Manifest};
use crate::discover::Suite;

/// The Python that prints every suite's closure as JSON, run from the repo root.
const WALK: &str = r#"
import json, os, sys
sys.path.insert(0, os.path.join(os.getcwd(), "studio", "gates"))
import which_suites as w
import run_suites as r
tree = w.repo_tree()
reader = w.Reader(tree)
out = {"infra": sorted(w.FULL_SUITE_FILES), "kit": sorted(w.KIT_FILES), "suites": []}
for name, cmd in r.discover():
    s = w.build_suite(tree, reader, name, cmd)
    out["suites"].append({"name": name, "cmd": cmd, "files": sorted(s.files),
                          "folders": sorted([f, bool(d)] for f, d in s.reach_folders),
                          "kit": bool(w.takes_kit(s, reader))})
json.dump(out, sys.stdout)
"#;
/// The Python option that runs code given as text.
const PYTHON_CODE: &str = "-c";

fn strings(value: &Value) -> Vec<String> {
    value
        .as_array()
        .map(|items| items.iter().filter_map(Value::as_str).map(str::to_owned).collect())
        .unwrap_or_default()
}

fn suite_of(entry: &Value) -> Result<(Suite, Closure), String> {
    let text = |key: &str| {
        entry[key]
            .as_str()
            .map(str::to_owned)
            .ok_or_else(|| format!("no {key}"))
    };
    let folders: BTreeSet<(String, bool)> = entry["folders"]
        .as_array()
        .ok_or("no folders")?
        .iter()
        .map(|f| match (f[0].as_str(), f[1].as_bool()) {
            (Some(path), Some(deep)) => Ok((path.to_owned(), deep)),
            _ => Err(format!("bad folder {f}")),
        })
        .collect::<Result<_, String>>()?;
    Ok((
        Suite {
            name: text("name")?,
            cmd: text("cmd")?,
        },
        Closure {
            files: strings(&entry["files"]).into_iter().collect(),
            folders,
            takes_kit: entry["kit"].as_bool().ok_or("no kit")?,
        },
    ))
}

/// Writes the manifest of the repo at `root` to `out`; returns how many suites it holds.
///
/// # Errors
/// When the Python walk fails or its output isn't the expected JSON.
pub fn write_manifest(root: &Path, out: &Path) -> Result<usize, String> {
    let walked = Command::new(PYTHON)
        .args([PYTHON_CODE, WALK])
        .current_dir(root)
        .stdin(Stdio::null())
        .output()
        .map_err(|e| e.to_string())?;
    if !walked.status.success() {
        return Err(format!("the walk failed: {}", String::from_utf8_lossy(&walked.stderr)));
    }
    let value: Value = serde_json::from_slice(&walked.stdout).map_err(|e| e.to_string())?;
    let suites = value["suites"]
        .as_array()
        .ok_or("no suites")?
        .iter()
        .map(suite_of)
        .collect::<Result<Vec<_>, String>>()?;
    let count = suites.len();
    let listing = tree_listing(root).map_err(|e| e.to_string())?;
    let manifest = Manifest::build(root, &listing, strings(&value["infra"]), strings(&value["kit"]), suites)
        .map_err(|e| e.to_string())?;
    std::fs::write(out, manifest.render()).map_err(|e| e.to_string())?;
    Ok(count)
}
