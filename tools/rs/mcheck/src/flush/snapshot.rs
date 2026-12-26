//! Exact regular-file snapshots of a Git tree, its index or the progress checkout.
use std::collections::BTreeMap;
use std::fs;
use std::os::unix::fs::MetadataExt;
use std::path::Path;

use super::{FlushError, git};

pub(super) type Files = BTreeMap<String, Vec<u8>>;

fn invalid() -> FlushError {
    FlushError::Setup("unexpected file, mode or Git record in progress checkout".into())
}

/// Read the listed objects in one batch, checking every header and byte count.
fn blobs(tree: &Path, entries: Vec<(String, String)>) -> Result<Files, FlushError> {
    let mut files = Files::new();
    if entries.is_empty() {
        return Ok(files);
    }
    let mut request = Vec::new();
    for (_, oid) in &entries {
        request.extend_from_slice(oid.as_bytes());
        request.push(b'\n');
    }
    let bytes = git::bytes(tree, &["cat-file", "--batch"], Some(request))?;
    let mut rest = bytes.as_slice();
    for (path, oid) in entries {
        let end = rest.iter().position(|b| *b == b'\n').ok_or_else(invalid)?;
        let size = std::str::from_utf8(&rest[..end])
            .ok()
            .and_then(|header| header.strip_prefix(&format!("{oid} blob ")))
            .and_then(|length| length.parse::<usize>().ok())
            .ok_or_else(invalid)?;
        let (data, remaining) = rest[end + 1..].split_at_checked(size).ok_or_else(invalid)?;
        rest = remaining.strip_prefix(b"\n").ok_or_else(invalid)?;
        if files.insert(path, data.to_vec()).is_some() {
            return Err(invalid());
        }
    }
    if !rest.is_empty() {
        return Err(invalid());
    }
    Ok(files)
}

/// None selects the index. A commit always selects its tree, including ignored paths.
pub(super) fn tracked(tree: &Path, commit: Option<&str>) -> Result<Files, FlushError> {
    let listing = match commit {
        Some(sha) => git::bytes(tree, &["ls-tree", "-rz", sha], None)?,
        None => git::bytes(tree, &["ls-files", "--stage", "-z"], None)?,
    };
    let mut entries = Vec::new();
    for record in std::str::from_utf8(&listing)
        .map_err(|_| invalid())?
        .split_terminator('\0')
    {
        let (meta, path) = record.split_once('\t').ok_or_else(invalid)?;
        let fields: Vec<_> = meta.split(' ').collect();
        let oid = match (commit, fields.as_slice()) {
            (Some(_), ["100644", "blob", oid]) | (None, ["100644", oid, "0"]) => *oid,
            _ => return Err(invalid()),
        };
        entries.push((path.to_owned(), oid.to_owned()));
    }
    blobs(tree, entries)
}

fn scan(dir: &Path, prefix: &str, files: &mut Files) -> Result<(), FlushError> {
    let io = |e| FlushError::io(format!("read {}", dir.display()), e);
    for entry in fs::read_dir(dir).map_err(io)? {
        let entry = entry.map_err(io)?;
        let name = entry.file_name().into_string().map_err(|_| invalid())?;
        if prefix.is_empty() && name == ".git" {
            continue;
        }
        let path = format!("{prefix}{name}");
        let meta = fs::symlink_metadata(entry.path()).map_err(io)?;
        if meta.is_dir() {
            scan(&entry.path(), &format!("{path}/"), files)?;
        } else if meta.is_file() && meta.nlink() == 1 && meta.mode() & 0o111 == 0 {
            files.insert(path, fs::read(entry.path()).map_err(io)?);
        } else {
            return Err(invalid());
        }
    }
    Ok(())
}

pub(super) fn working(tree: &Path) -> Result<Files, FlushError> {
    let mut files = Files::new();
    scan(tree, "", &mut files)?;
    Ok(files)
}
