//! Which received logs are kept: a key with no lost batch whose file arrived is copied into the logs folder.

use std::fs;
use std::path::{Path, PathBuf};

use trackanalysis::error::{Error, Result};

use crate::LOG_SUFFIX;

/// What happens to one key's log.
#[derive(Debug, PartialEq, Eq)]
pub enum Decision {
    /// Copied from the scratch file.
    Keep(PathBuf),
    /// Left out, with this WARN line.
    Warn(String),
}

/// The decision for `key` with `lost` batches, its log looked for in `scratch`.
pub fn decide(scratch: &Path, key: &str, lost: i64) -> Decision {
    let src = scratch.join(format!("{key}{LOG_SUFFIX}"));
    if lost != 0 {
        let reason = if lost < 0 {
            "never loaded".to_owned()
        } else {
            format!("{lost} lost batches after its re-logs")
        };
        return Decision::Warn(format!("WARN {key}: {reason}, so its log is not kept; log it again"));
    }
    if !src.exists() {
        return Decision::Warn(format!(
            "WARN {key}: no {} arrived, so it has no new log; log it again",
            src.display()
        ));
    }
    Decision::Keep(src)
}

/// Copies each complete log into `logs`, printing each WARN; returns the keys copied.
pub fn keep_logs(scratch: &Path, lost: &[(String, i64)], logs: &Path) -> Result<Vec<String>> {
    let mut kept = Vec::new();
    for (key, n) in lost {
        match decide(scratch, key, *n) {
            Decision::Warn(line) => println!("{line}"),
            Decision::Keep(src) => {
                let dst = logs.join(format!("{key}{LOG_SUFFIX}"));
                fs::copy(&src, &dst)
                    .map_err(|e| Error(format!("cannot copy {} to {}: {e}", src.display(), dst.display())))?;
                kept.push(key.clone());
            }
        }
    }
    Ok(kept)
}

#[cfg(test)]
#[allow(clippy::unwrap_used)]
mod tests {
    use super::*;
    use crate::scratch::make_scratch;

    #[test]
    fn complete_logs_are_kept_and_the_rest_warned() {
        let tmp = std::env::temp_dir();
        let scratch = make_scratch(&tmp, "registersongs-test-in-").unwrap();
        let logs = make_scratch(&tmp, "registersongs-test-out-").unwrap();
        fs::write(scratch.join(format!("ok{LOG_SUFFIX}")), "rows").unwrap();
        fs::write(scratch.join(format!("lossy{LOG_SUFFIX}")), "rows").unwrap();
        assert_eq!(
            decide(&scratch, "ok", 0),
            Decision::Keep(scratch.join(format!("ok{LOG_SUFFIX}")))
        );
        assert_eq!(
            decide(&scratch, "lossy", 2),
            Decision::Warn("WARN lossy: 2 lost batches after its re-logs, so its log is not kept; log it again".into())
        );
        assert_eq!(
            decide(&scratch, "dead", -1),
            Decision::Warn("WARN dead: never loaded, so its log is not kept; log it again".into())
        );
        let missing = scratch.join(format!("gone{LOG_SUFFIX}"));
        assert_eq!(
            decide(&scratch, "gone", 0),
            Decision::Warn(format!(
                "WARN gone: no {} arrived, so it has no new log; log it again",
                missing.display()
            ))
        );
        let lost = [("ok".to_owned(), 0), ("lossy".to_owned(), 2), ("gone".to_owned(), 0)];
        assert_eq!(keep_logs(&scratch, &lost, &logs).unwrap(), ["ok"]);
        assert_eq!(
            fs::read_to_string(logs.join(format!("ok{LOG_SUFFIX}"))).unwrap(),
            "rows"
        );
        assert!(!logs.join(format!("lossy{LOG_SUFFIX}")).exists());
        fs::remove_dir_all(&scratch).unwrap();
        fs::remove_dir_all(&logs).unwrap();
    }
}
