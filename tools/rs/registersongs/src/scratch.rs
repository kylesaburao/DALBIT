//! The scratch folder recv.py writes into: a new folder `<prefix><8 characters>` in the given folder, mode 0700,
//! created atomically (an existing name is never reused), as Python's `tempfile.mkdtemp` makes one.

use std::collections::hash_map::RandomState;
use std::hash::{BuildHasher, Hasher};
use std::io::ErrorKind;
use std::os::unix::fs::DirBuilderExt;
use std::path::{Path, PathBuf};

use trackanalysis::error::{Error, Result};

/// The name's random characters: tempfile's alphabet and count.
const ALPHABET: &[u8] = b"abcdefghijklmnopqrstuvwxyz0123456789_";
const NAME_CHARS: usize = 8;
/// The folder's mode: its owner only.
const MODE: u32 = 0o700;
/// Names tried before giving up: tempfile's TMP_MAX.
const ATTEMPTS: u32 = 10000;

/// A random name tail.
fn tail() -> String {
    let mut h = RandomState::new().build_hasher();
    h.write_u128(
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map_or(0, |d| d.as_nanos()),
    );
    let mut bits = h.finish();
    let n = ALPHABET.len() as u64;
    (0..NAME_CHARS)
        .map(|_| {
            let c = ALPHABET[(bits % n) as usize] as char;
            bits /= n;
            c
        })
        .collect()
}

/// Makes a new folder `<prefix><tail>` in `parent` and returns its path.
pub fn make_scratch(parent: &Path, prefix: &str) -> Result<PathBuf> {
    let mut builder = std::fs::DirBuilder::new();
    builder.mode(MODE);
    for _ in 0..ATTEMPTS {
        let path = parent.join(format!("{prefix}{}", tail()));
        match builder.create(&path) {
            Ok(()) => return Ok(path),
            Err(e) if e.kind() == ErrorKind::AlreadyExists => continue,
            Err(e) => return Err(Error(format!("cannot make {}: {e}", path.display()))),
        }
    }
    Err(Error(format!("no free scratch name in {}", parent.display())))
}

#[cfg(test)]
#[allow(clippy::unwrap_used)]
mod tests {
    use super::*;
    use std::os::unix::fs::PermissionsExt;

    #[test]
    fn each_scratch_is_new_private_and_prefixed() {
        let tmp = std::env::temp_dir();
        let a = make_scratch(&tmp, "registersongs-test-").unwrap();
        let b = make_scratch(&tmp, "registersongs-test-").unwrap();
        assert_ne!(a, b);
        let name = a.file_name().unwrap().to_string_lossy().into_owned();
        assert_eq!(name.len(), "registersongs-test-".len() + NAME_CHARS);
        assert_eq!(std::fs::metadata(&a).unwrap().permissions().mode() & 0o777, MODE);
        std::fs::remove_dir(&a).unwrap();
        std::fs::remove_dir(&b).unwrap();
    }
}
