//! The test sources a tests-only change scans ([`crate::select::Selection::Tests`]), read from disk.

use std::fs;
use std::path::Path;

use crate::data::CODE_EXT;

/// The texts of the Rust files under `dir`, at any depth; a file or folder that can't be read is left out.
pub fn test_sources(dir: &Path) -> Vec<String> {
    let mut texts = Vec::new();
    let Ok(list) = fs::read_dir(dir) else {
        return texts;
    };
    for entry in list.filter_map(Result::ok) {
        let path = entry.path();
        if path.is_dir() {
            texts.extend(test_sources(&path));
        } else if path.to_string_lossy().ends_with(CODE_EXT)
            && let Ok(text) = fs::read_to_string(&path)
        {
            texts.push(text);
        }
    }
    texts
}
