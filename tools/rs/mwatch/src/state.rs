//! The last sha checked, in one file in the git common dir (shared by every worktree), replaced atomically.

use std::fs;
use std::io;
use std::path::{Path, PathBuf};

use crate::error::WatchError;

/// The suffix of the file a write goes through before it replaces the state.
const TEMP_SUFFIX: &str = ".tmp";

/// The last sha checked in the file at `path`: None when there is no file or it holds nothing.
pub fn read(path: &Path) -> Result<Option<String>, WatchError> {
    match fs::read_to_string(path) {
        Ok(text) => Ok(Some(text.trim().to_owned()).filter(|sha| !sha.is_empty())),
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(None),
        Err(e) => Err(WatchError::io(format!("reading {}", path.display()), e)),
    }
}

/// Records `sha` in the file at `path`: written beside it, then renamed over it, so a reader sees the old sha or the
/// new one whole.
pub fn write(path: &Path, sha: &str) -> Result<(), WatchError> {
    let mut temp = path.as_os_str().to_owned();
    temp.push(TEMP_SUFFIX);
    let temp = PathBuf::from(temp);
    fs::write(&temp, format!("{sha}\n")).map_err(|e| WatchError::io(format!("writing {}", temp.display()), e))?;
    fs::rename(&temp, path).map_err(|e| WatchError::io(format!("replacing {}", path.display()), e))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn folder(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("mwatch-state-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn a_missing_or_empty_file_holds_no_sha() {
        let dir = folder("missing");
        let path = dir.join("last");
        assert_eq!(read(&path).unwrap(), None);
        fs::write(&path, "\n").unwrap();
        assert_eq!(read(&path).unwrap(), None);
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn a_sha_round_trips_and_leaves_no_temp_file() {
        let dir = folder("round");
        let path = dir.join("last");
        write(&path, "abc123").unwrap();
        assert_eq!(read(&path).unwrap().as_deref(), Some("abc123"));
        write(&path, "def456").unwrap();
        assert_eq!(read(&path).unwrap().as_deref(), Some("def456"));
        let names: Vec<_> = fs::read_dir(&dir).unwrap().map(|e| e.unwrap().file_name()).collect();
        assert_eq!(names, ["last"]);
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn a_write_into_a_missing_folder_is_a_typed_error() {
        let dir = folder("nowhere");
        assert!(matches!(
            write(&dir.join("gone/last"), "abc"),
            Err(WatchError::Io { .. })
        ));
        fs::remove_dir_all(dir).unwrap();
    }
}
