//! The run's files: the section's modules in the pages folder, every earlier page of the section this run doesn't
//! write as an empty table (`seoul_plan_luau.unused_texts`: a file under a Rojo-watched path is never deleted), and the
//! facts. [`check`] compares them with what is on disk; [`write`] writes the ones that differ.

use std::fs;
use std::path::{Path, PathBuf};

use luaupage::{Header, ModuleText};
use seoul_core::assemble::headers::{GENERATED_BY, HAND_EDIT, MIRROR, MODULE_EXT, section_module};

use crate::run::error::{Result, RunError};

/// The pages folder in the repo (`studio/context`, Rojo's `ServerStorage.DalbitContext`).
pub const PAGES_DIR: &str = "studio/context";
/// An unused module's summary, with `{key}` for the section (`seoul_plan_luau.UNUSED_SUMMARY`,
/// `studio/context/seoul_plan_luau.py:245`).
pub const UNUSED_SUMMARY: &str = "nothing requires this module now: SeoulPlan.{key} needs no module of this name, so \
it returns an empty table. It stays because deleting a file under a Rojo-watched path crashes the serve. ";
/// An unused module's body: an empty table.
pub const UNUSED_BODY: &str = "return {}\n";

/// One file the run writes: its path and its text.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct FileText {
    /// The path.
    pub path: PathBuf,
    /// The text.
    pub text: String,
}

/// How a file on disk compares with the run's.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Compare {
    /// The same bytes.
    Same,
    /// Different bytes.
    Differs,
    /// No file there.
    Missing,
}

/// The text of section `key`'s unused module `name` (module doc).
pub fn unused_text(key: &str, name: &str) -> Result<String> {
    let first = format!("{GENERATED_BY}{}{HAND_EDIT}", UNUSED_SUMMARY.replace("{key}", key));
    let mirror = MIRROR.replace("{name}", name);
    let mut text = String::new();
    Header::wrapped(true, &[&first, &mirror])?.write(&mut text);
    text.push_str(UNUSED_BODY);
    Ok(text)
}

/// Whether `file` (a file name) is section `key`'s module or one of its numbered pages.
pub fn is_section_file(key: &str, file: &str) -> bool {
    let stem = section_module(key);
    file.strip_suffix(MODULE_EXT)
        .and_then(|f| f.strip_prefix(&stem))
        .is_some_and(|n| n.chars().all(|c| c.is_ascii_digit()))
}

/// The section `key`'s files in `folder`: its `modules`, then every earlier module of the section there that they
/// don't name, as an unused module, in name order.
pub fn section_files(folder: &Path, key: &str, modules: &[ModuleText]) -> Result<Vec<FileText>> {
    let mut out: Vec<FileText> = modules
        .iter()
        .map(|m| FileText {
            path: folder.join(format!("{}{MODULE_EXT}", m.name)),
            text: m.text.clone(),
        })
        .collect();
    let entries = match fs::read_dir(folder) {
        Ok(entries) => entries,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(out),
        Err(e) => return Err(RunError::io(folder, e)),
    };
    let mut unused = Vec::new();
    for entry in entries {
        let entry = entry.map_err(|e| RunError::io(folder, e))?;
        let name = entry.file_name().to_string_lossy().into_owned();
        let path = folder.join(&name);
        if is_section_file(key, &name) && !out.iter().any(|f| f.path == path) {
            unused.push(name);
        }
    }
    unused.sort();
    for name in unused {
        let stem = name.strip_suffix(MODULE_EXT).unwrap_or(&name).to_owned();
        out.push(FileText {
            path: folder.join(&name),
            text: unused_text(key, &stem)?,
        });
    }
    Ok(out)
}

/// How each file compares with what is on disk.
pub fn check(files: &[FileText]) -> Result<Vec<Compare>> {
    files
        .iter()
        .map(|f| match fs::read(&f.path) {
            Ok(bytes) if bytes == f.text.as_bytes() => Ok(Compare::Same),
            Ok(_) => Ok(Compare::Differs),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(Compare::Missing),
            Err(e) => Err(RunError::io(&f.path, e)),
        })
        .collect()
}

/// Writes every file that differs from what is on disk (making its folder when missing); returns the paths written.
pub fn write(files: &[FileText]) -> Result<Vec<PathBuf>> {
    let mut written = Vec::new();
    for (f, state) in files.iter().zip(check(files)?) {
        if state == Compare::Same {
            continue;
        }
        if let Some(parent) = f.path.parent() {
            fs::create_dir_all(parent).map_err(|e| RunError::io(parent, e))?;
        }
        written.push((f.path.as_path(), f.text.as_str()));
    }
    seoul_core::publish::publish(written.iter().copied())?;
    Ok(written.into_iter().map(|(path, _)| path.to_owned()).collect())
}
