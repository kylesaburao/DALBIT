//! The disk side: a one-shot `rojo sourcemap` of a checkout, then one row per script Rojo maps, with its Source size
//! ([`crate::source`]) and its served file ([`crate::served`]).

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::error::Error;
use crate::project::{self, NAME_SEPARATOR};
use crate::served::served_file;
use crate::source::{self, SourceKind};
use crate::sourcemap;
use crate::tsv::{DiskRow, DiskTable};

/// The Rojo command.
pub const ROJO: &str = "rojo";
/// Its sourcemap command.
pub const SOURCEMAP: &str = "sourcemap";
/// Its output flag.
pub const OUTPUT_FLAG: &str = "-o";
/// The temp sourcemap's name prefix, before the process id.
const TEMP_PREFIX: &str = "msizes-sourcemap-";
/// The temp sourcemap's name ending.
const TEMP_EXTENSION: &str = ".json";

/// The disk side's result.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Disk {
    /// The TSV's content.
    pub table: DiskTable,
    /// One line per script whose served file wasn't found in its mapped folder (its file column is then the
    /// sourcemap's canonical path), and per temp file left behind.
    pub warnings: Vec<String>,
}

fn read(path: &Path) -> Result<Vec<u8>, Error> {
    fs::read(path).map_err(|error| Error::io("read", path, error))
}

fn text(path: &Path) -> Result<String, Error> {
    let bytes = read(path)?;
    String::from_utf8(bytes).map_err(|_| Error::NotUtf8(path.display().to_string()))
}

/// The rows of every script in the sourcemap `map` (its text, named `map_name`) of `checkout`, whose project file
/// holds the text `project` (named `project_name`).
pub fn rows(checkout: &Path, project: &str, project_name: &str, map: &str, map_name: &str) -> Result<Disk, Error> {
    let roots = project::roots(project, project_name)?;
    let mut disk = Disk {
        table: DiskTable {
            roots: project::topmost(&roots).iter().map(|root| root.full_name()).collect(),
            rows: Vec::new(),
        },
        warnings: Vec::new(),
    };
    for node in sourcemap::scripts(map, map_name)? {
        let path = node.names.join(NAME_SEPARATOR);
        let file = source::source_file(&node.file_paths).ok_or_else(|| Error::NoSourceFile(path.clone()))?;
        let absolute = checkout.join(file);
        let canonical = fs::canonicalize(&absolute).map_err(|error| Error::io("resolve", &absolute, error))?;
        let served = served_file(checkout, &roots, &node.names, &canonical).unwrap_or_else(|| {
            disk.warnings.push(format!(
                "{path}: no entry of its mapped folder is {file}; its file column is the sourcemap's path"
            ));
            file.clone()
        });
        let shown = canonical.display().to_string();
        let size = match source::kind(&served) {
            Some(SourceKind::Lua) => source::lua_size(&read(&canonical)?, &shown)?,
            Some(SourceKind::Model) => source::model_size(&text(&canonical)?, &shown)?,
            None => return Err(Error::UnsupportedSource { path, file: served }),
        };
        disk.table.rows.push(DiskRow {
            path,
            class: node.class,
            size,
            file: served,
        });
    }
    disk.table.rows.sort();
    Ok(disk)
}

/// Runs `rojo sourcemap <project> -o <temp>` in `checkout` and returns the sourcemap's text and any warning. The temp
/// file goes in `temp_dir` (the system's temp folder from the binary), never the checkout, where a new file would
/// sync, and is removed after.
pub fn run_sourcemap(checkout: &Path, project: &str, temp_dir: &Path) -> Result<(String, Vec<String>), Error> {
    let temp: PathBuf = temp_dir.join(format!("{TEMP_PREFIX}{}{TEMP_EXTENSION}", std::process::id()));
    let output = Command::new(ROJO)
        .args([SOURCEMAP, project, OUTPUT_FLAG])
        .arg(&temp)
        .current_dir(checkout)
        .stdin(Stdio::null())
        .output()
        .map_err(|error| Error::Rojo(format!("{ROJO} did not start: {error}")))?;
    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr).trim().to_owned();
        return Err(Error::Rojo(format!(
            "{} in {}: {stderr}",
            output.status,
            checkout.display()
        )));
    }
    let map = text(&temp);
    let mut warnings = Vec::new();
    if let Err(error) = fs::remove_file(&temp) {
        warnings.push(format!(
            "the temp sourcemap {} was not removed: {error}",
            temp.display()
        ));
    }
    Ok((map?, warnings))
}

/// The whole disk side for the project file `project` in `checkout`, with the temp sourcemap in `temp_dir`.
pub fn disk(checkout: &Path, project: &str, temp_dir: &Path) -> Result<Disk, Error> {
    let project_path = checkout.join(project);
    let project_text = text(&project_path)?;
    let (map, temp_warnings) = run_sourcemap(checkout, project, temp_dir)?;
    let mut found = rows(checkout, &project_text, project, &map, SOURCEMAP)?;
    found.warnings.extend(temp_warnings);
    Ok(found)
}
