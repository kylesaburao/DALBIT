//! Batches, ported from code_quality_test.py: the sentinel files that end each file's block of output
//! (`write_sentinels`, `batch_command`, `split_blocks`, `batch_records`) and the batch plan (`plan_batches`).

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::LazyLock;

use regex::Regex;

use super::attrib::{ANALYZE_TOO_COMPLEX, Target, analyze_count, is_diagnostic};
use crate::error::GateError;
use crate::py::text::{splitlines, strip};
use crate::record::Analyzed;
use crate::scope::SCOPE_EXT;

/// Python's `BATCH_SENTINEL_STEM`.
pub const BATCH_SENTINEL_STEM: &str = "MoonlightAnalyzeEnd";
/// Python's `BATCH_SENTINEL_SOURCE`: the unused local luau-lsp always reports.
pub const BATCH_SENTINEL_SOURCE: &str = "local moonlightAnalyzeEnd{index} = 1\n";
/// Python's `BATCH_STDERR_DIAGNOSTIC`.
pub const BATCH_STDERR_DIAGNOSTIC: &str =
    "luau-lsp wrote a diagnostic to stderr, which has no sentinels to place it by file";
/// Python's `BATCH_SENTINELS_MISSING`.
pub const BATCH_SENTINELS_MISSING: &str = "its output's sentinels are missing or out of order";

/// Python's `BATCH_SENTINEL_LINE`, searched in each stdout line.
static SENTINEL_LINE: LazyLock<Option<Regex>> = LazyLock::new(|| {
    Regex::new(&format!(
        r"(?:^|/){BATCH_SENTINEL_STEM}(\d+){}:\d+:\d+",
        regex::escape(SCOPE_EXT)
    ))
    .ok()
});

/// `count` end-of-block sentinels in `directory` (Python's `write_sentinels`).
pub fn write_sentinels(directory: &Path, count: usize) -> Result<Vec<PathBuf>, GateError> {
    (0..count)
        .map(|i| {
            let path = directory.join(format!("{BATCH_SENTINEL_STEM}{i}{SCOPE_EXT}"));
            let source = BATCH_SENTINEL_SOURCE.replace("{index}", &i.to_string());
            fs::write(&path, source).map_err(|e| GateError::io("write", &path, e))?;
            Ok(path)
        })
        .collect()
}

/// The files of a batch command, each followed by its own sentinel (`zip` stops at the shorter list, as Python's).
pub fn interleave(files: &[String], sentinels: &[String]) -> Vec<String> {
    files
        .iter()
        .zip(sentinels)
        .flat_map(|(f, s)| [f.clone(), s.clone()])
        .collect()
}

/// The index of the sentinel a line names, when it is a sentinel line; `Some(None)` for a sentinel whose index isn't
/// an ASCII number.
fn sentinel_index(line: &str) -> Option<Option<usize>> {
    let re = SENTINEL_LINE.as_ref()?;
    let caps = re.captures(line)?;
    Some(caps.get(1).and_then(|m| m.as_str().parse().ok()))
}

/// luau-lsp's stdout lines for a batch of `count` files cut into one block per file (Python's `split_blocks`).
pub fn split_blocks<'a>(lines: &[&'a str], count: usize) -> Option<Vec<Vec<&'a str>>> {
    let mut blocks: Vec<Vec<&'a str>> = Vec::new();
    let mut block = Vec::new();
    for &line in lines {
        match sentinel_index(line) {
            None => block.push(line),
            Some(index) => {
                if index != Some(blocks.len()) {
                    return None;
                }
                blocks.push(std::mem::take(&mut block));
            }
        }
    }
    if blocks.len() != count || block.iter().any(|line| !strip(line).is_empty()) {
        return None;
    }
    Some(blocks)
}

/// Each target's record from its own block, keyed by absolute path, or why the output can't be charged file by file
/// (Python's `batch_records`).
pub fn batch_records(
    stdout: &str,
    stderr: &str,
    targets: &[Target],
) -> Result<BTreeMap<String, Analyzed>, &'static str> {
    if splitlines(stderr)
        .iter()
        .any(|line| is_diagnostic(line) || line.contains(ANALYZE_TOO_COMPLEX))
    {
        return Err(BATCH_STDERR_DIAGNOSTIC);
    }
    let lines = splitlines(stdout);
    let blocks = split_blocks(&lines, targets.len()).ok_or(BATCH_SENTINELS_MISSING)?;
    Ok(targets
        .iter()
        .zip(blocks)
        .map(|(t, block)| (t.absolute.clone(), analyze_count(&block, t)))
        .collect())
}

/// `targets` split into at most `count` batches, largest first, dealt in turn (Python's `plan_batches`).
pub fn plan_batches(targets: &[Target], count: usize, size_of: impl Fn(&Target) -> u64) -> Vec<Vec<Target>> {
    let slots = count.min(targets.len()).max(1);
    let mut batches: Vec<Vec<Target>> = vec![Vec::new(); slots];
    let mut sorted: Vec<(u64, &Target)> = targets.iter().map(|t| (size_of(t), t)).collect();
    sorted.sort_by(|a, b| b.0.cmp(&a.0).then_with(|| a.1.absolute.cmp(&b.1.absolute)));
    for (i, (_, target)) in sorted.into_iter().enumerate() {
        batches[i % slots].push(target.clone());
    }
    batches.retain(|b| !b.is_empty());
    batches
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sentinel_pattern_compiles() {
        assert_eq!(
            sentinel_index("../x/MoonlightAnalyzeEnd3.luau:1:7-24: (W0) LocalUnused: v"),
            Some(Some(3))
        );
        assert_eq!(sentinel_index("xMoonlightAnalyzeEnd3.luau:1:7"), None);
    }
}
