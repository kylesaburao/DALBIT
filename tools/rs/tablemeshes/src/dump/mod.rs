//! `tablemeshes dump`: builds every table model through the real constructors on the offline mock, in `luau`, and
//! writes their parts and consumption stages as one canonical JSON ([`canon`]), checked by [`validate`].
//!
//! The script is `tools/meshes/dump_table_specs.luau` ([`bundle::SCRIPT_PATH`]), bundled with the mock and the sources
//! it loads ([`bundle`]); it prints one `TABLEMESHES_JSON <json>` line, and any other stdout line is its progress.

pub mod bundle;
pub mod canon;
pub mod validate;

use std::fs;
use std::path::Path;

use luaubundle::{TempDir, luau_command, stream};
use serde_json::Value;

/// Starts the one stdout line that holds the JSON.
pub const MARKER: &str = "TABLEMESHES_JSON ";
/// The bundle's file name and the stderr file's, in the private folder.
const BUNDLE_FILE: &str = "dump_table_specs_bundle.luau";
const STDERR_FILE: &str = "luau.stderr";
/// The private folder's name prefix.
const TEMP_PREFIX: &str = "tablemeshes-dump-";

/// Runs the dump and writes the JSON to `out`. `repo` is the checkout to read (the one holding the working folder when
/// `None`).
pub fn run(out: &Path, repo: Option<&Path>) -> Result<(), String> {
    let repo = match repo {
        Some(repo) => repo.to_path_buf(),
        None => {
            let here = std::env::current_dir().map_err(|e| e.to_string())?;
            bundle::find_repo(&here)?
        }
    };
    let read = |rel: &str| fs::read_to_string(repo.join(rel)).map_err(|e| format!("cannot read {rel}: {e}"));
    let mock = read(bundle::MOCK_PATH)?;
    let script = read(bundle::SCRIPT_PATH)?;
    let entries = bundle::source_entries(&repo)?;
    let text = bundle::chunk(bundle::mock_prefix(&mock)?, &script, &entries);

    let temp = TempDir::new(TEMP_PREFIX).map_err(|e| e.to_string())?;
    let bundle_path = temp.path().join(BUNDLE_FILE);
    fs::write(&bundle_path, text).map_err(|e| format!("cannot write {}: {e}", bundle_path.display()))?;
    let mut payload: Option<String> = None;
    let streamed = stream(
        luau_command(&repo, &bundle_path, false),
        &temp.path().join(STDERR_FILE),
        |line| match line.strip_prefix(MARKER) {
            Some(json) => payload = Some(json.to_owned()),
            None => println!("{line}"),
        },
    )
    .map_err(|e| e.to_string())?;
    if !streamed.status.success() {
        return Err(format!(
            "luau failed ({}):\n{}",
            streamed.status,
            String::from_utf8_lossy(&streamed.stderr)
        ));
    }
    let payload = payload.ok_or("the dump script printed no JSON line")?;
    let dump: Value = serde_json::from_str(&payload).map_err(|e| format!("the dump's JSON does not parse: {e}"))?;
    let problems = validate::check(&dump);
    if !problems.is_empty() {
        return Err(format!("the dump is unsound:\n{}", problems.join("\n")));
    }
    let canonical = canon::write(&dump)?;
    if let Some(folder) = out.parent().filter(|p| !p.as_os_str().is_empty()) {
        fs::create_dir_all(folder).map_err(|e| format!("cannot make {}: {e}", folder.display()))?;
    }
    fs::write(out, canonical.as_bytes()).map_err(|e| format!("cannot write {}: {e}", out.display()))?;
    let (items, stages, pieces) = validate::counts(&dump);
    println!(
        "tablemeshes: wrote {} ({items} items, {stages} stages, {pieces} pieces, {} bytes)",
        out.display(),
        canonical.len()
    );
    Ok(())
}
