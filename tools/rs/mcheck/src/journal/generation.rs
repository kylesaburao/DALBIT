//! A stable lock per logical writer protects both generation selection and the physical journal append.
//! Persist the expected end before appending. A crash can strand a generation but never reuse a returned ID.
use super::{JOURNAL_DIR, append_with, dir, final_seq, lock, path};
use crate::names;
use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Write};
use std::os::unix::fs::MetadataExt;
use std::path::{Path, PathBuf};

const WRITERS: &str = "writers";
// 128 random bits leave room for a readable prefix even at the writer length limit.
const TOKEN_BYTES: usize = 16;
const PREFIX_LEN: usize = names::WRITER_MAX - 1 - 2 * TOKEN_BYTES;

#[derive(serde::Serialize, serde::Deserialize)]
struct Generation {
    physical: String,
    inode: u64,
    length: u64,
    seq: u64,
}

fn token() -> io::Result<String> {
    let mut bytes = [0; TOKEN_BYTES];
    File::open("/dev/urandom")?.read_exact(&mut bytes)?;
    Ok(hex(&bytes))
}

fn hex(bytes: &[u8]) -> String {
    use std::fmt::Write;
    let mut out = String::new();
    for b in bytes {
        let _ = write!(out, "{b:02x}");
    }
    out
}

fn state(root: &Path, logical: &str) -> io::Result<PathBuf> {
    if !names::is_writer(logical) {
        return Err(io::Error::other("invalid logical writer"));
    }
    // A hex key distinguishes case on case-insensitive filesystems.
    Ok(root.join(JOURNAL_DIR[0]).join(WRITERS).join(hex(logical.as_bytes())))
}

fn load(state: &Path) -> io::Result<Option<Generation>> {
    match fs::read(state) {
        Ok(bytes) => {
            let value: Generation = serde_json::from_slice(&bytes)?;
            if !names::is_writer(&value.physical) {
                return Err(io::Error::other("invalid journal generation"));
            }
            Ok(Some(value))
        }
        Err(err) if err.kind() == io::ErrorKind::NotFound => Ok(None),
        Err(err) => Err(err),
    }
}

/// The current generation recorded for a logical writer, without creating a journal.
pub fn current_path(root: &Path, logical: &str) -> io::Result<Option<PathBuf>> {
    Ok(load(&state(root, logical)?)?.map(|gen_state| path(root, &gen_state.physical)))
}

impl Generation {
    fn reusable(&self, root: &Path) -> io::Result<bool> {
        let journal = path(root, &self.physical);
        let meta = match fs::symlink_metadata(&journal) {
            Ok(meta) => meta,
            Err(err) if err.kind() == io::ErrorKind::NotFound => return Ok(false),
            Err(err) => return Err(err),
        };
        if !meta.is_file() || meta.ino() != self.inode {
            return Ok(false);
        }
        let len = meta.len();
        // A torn LF still holds the complete reserved event. append_with finishes it.
        let Some(end) = self.length.checked_sub(1) else {
            return Ok(false);
        };
        Ok(len >= end && final_seq(&File::open(journal)?, end)? == Some(self.seq))
    }

    fn save(&self, state: &Path) -> io::Result<()> {
        let temp = state.with_extension(token()?);
        let mut file = File::create_new(&temp)?;
        let mut save = || {
            file.write_all(&serde_json::to_vec(self)?)?;
            file.sync_all()?;
            fs::rename(&temp, state)?;
            File::open(
                state
                    .parent()
                    .ok_or_else(|| io::Error::other("missing writer directory"))?,
            )?
            .sync_all()
        };
        let result = save();
        if result.is_err() {
            let _ = fs::remove_file(temp);
        }
        result
    }
}

pub(crate) fn write(
    root: &Path,
    logical: &str,
    render: impl FnOnce(&str, u64) -> String,
) -> io::Result<(PathBuf, String)> {
    let state = state(root, logical)?;
    let folder = state
        .parent()
        .ok_or_else(|| io::Error::other("missing writer directory"))?;
    for directory in [root.join(JOURNAL_DIR[0]), dir(root), folder.to_owned()] {
        if directory.is_symlink() {
            return Err(io::Error::other("unexpected symlink in journal path"));
        }
        fs::create_dir_all(directory)?;
    }
    let guard = OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .open(state.with_extension("lock"))?;
    lock(&guard)?;
    let physical = match load(&state)? {
        Some(previous) if previous.reusable(root)? => previous.physical,
        _ => {
            let prefix = &logical[..logical.len().min(PREFIX_LEN)];
            let name = format!("{prefix}-{}", token()?);
            File::create_new(path(root, &name))?;
            name
        }
    };
    let journal = path(root, &physical);
    let line = append_with(
        &journal,
        |seq| render(&physical, seq),
        |file, length, seq| {
            Generation {
                physical: physical.clone(),
                inode: file.metadata()?.ino(),
                length,
                seq,
            }
            .save(&state)
        },
    )?;
    Ok((journal, line))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{cli::Kind, event};
    #[test]
    fn same_instant_and_interrupted_reservation_do_not_reuse_ids() -> io::Result<()> {
        let root = std::env::temp_dir().join(format!("mcheck-generation-{}", token()?));
        fs::create_dir(&root)?;
        let now = event::now();
        let render =
            |writer: &str, seq| event::render(writer, seq, &now, Some("t"), &Kind::Note { text: "test".into() });
        let (file, first) = write(&root, "a", render)?;
        let (same, second) = write(&root, "a", render)?;
        assert_eq!(file, same);
        assert_ne!(first, second);
        let key = state(&root, "a")?;
        let mut reserved = load(&key)?.ok_or_else(|| io::Error::other("missing generation"))?;
        reserved.seq += 1;
        reserved.length += first.len() as u64;
        reserved.save(&key)?;
        let (new, third) = write(&root, "a", render)?;
        assert_ne!(file, new);
        assert_ne!(first, third);
        assert_eq!(fs::read_to_string(file)?, first + &second);
        fs::remove_dir_all(root)
    }
}
