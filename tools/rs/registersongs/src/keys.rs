//! The keys the logger logs by default: the listed keys TrackData.luau has no analysis for.

use std::collections::HashSet;
use std::path::Path;

use regex::Regex;
use trackanalysis::config::TRACK_DATA;
use trackanalysis::error::{Error, Result};

/// A track's key line in TrackData.luau.
const TRACK_KEY: &str = r#"(?m)^\tkey = "(\w+)",$"#;

/// The keys `text` (TrackData.luau's) has an analysis for.
pub fn keys_in(text: &str) -> Result<HashSet<String>> {
    let re = Regex::new(TRACK_KEY).map_err(|e| Error(format!("key pattern: {e}")))?;
    Ok(re.captures_iter(text).map(|c| c[1].to_owned()).collect())
}

/// The keys the repo's TrackData.luau has an analysis for.
pub fn data_keys(repo: &Path) -> Result<HashSet<String>> {
    let path = repo.join(TRACK_DATA.path);
    let text = std::fs::read_to_string(&path).map_err(|e| Error(format!("cannot read {}: {e}", TRACK_DATA.path)))?;
    keys_in(&text)
}

/// The listed keys without data, in list order: the logger's default KEYS.
pub fn default_keys(listed: &[String], have: &HashSet<String>) -> Vec<String> {
    listed.iter().filter(|k| !have.contains(*k)).cloned().collect()
}

/// The groups of `size` that `count` keys make.
pub fn groups(count: usize, size: usize) -> usize {
    count.div_ceil(size)
}

#[cfg(test)]
#[allow(clippy::unwrap_used)]
mod tests {
    use super::*;

    #[test]
    fn data_keys_are_the_tab_indented_key_lines() {
        let text = "\tkey = \"one\",\n\t\tkey = \"nested\",\n\tkey = \"two\",\nkey = \"bare\",\n\tkey = \"t\", -- x\n";
        let have = keys_in(text).unwrap_or_default();
        let mut got: Vec<_> = have.into_iter().collect();
        got.sort();
        assert_eq!(got, ["one", "two"]);
    }

    #[test]
    fn default_keys_keep_list_order_and_drop_keys_with_data() {
        let listed: Vec<String> = ["c", "a", "b", "d"].map(String::from).to_vec();
        let have: HashSet<String> = ["a", "d"].map(String::from).into_iter().collect();
        assert_eq!(default_keys(&listed, &have), ["c", "b"]);
        assert_eq!(groups(0, 3), 0);
        assert_eq!(groups(3, 3), 1);
        assert_eq!(groups(4, 3), 2);
    }
}
