//! The masks: only values that legitimately differ from run to run.
//!
//! - The machine pool's lines (`waiting for lock ...`, `lock taken`) and the full-suite lock's: whether and when a run
//!   waits depends on what else holds slots at that moment, so these lines are dropped from both outputs.
//! - In `--self-test-lock`'s shown lines: pids, start times and the temporary folder (Python's `tempfile` name, this
//!   tool's own).
//! - `luau_bundle.py`'s temporary folder (`luau_bundle-<random>`), which a FAIL's tail can name.
//! - The first line's measured seconds and never-measured count ([`crate::summary::mask_plan_lines`]).
//! - The DONE line's cache counts (`hooks::DONE_CACHE`, with the cache on, so unless `--no-cache`): a cached run and a
//!   fresh one print the same verdicts with other counts, or none.

use regex::Regex;

use crate::summary::mask_plan_lines;

/// A dropped line's prefix or whole text.
const DROPPED_PREFIXES: [&str; 2] = ["waiting for lock ", "waiting for the full-suite lock "];
const DROPPED_LINES: [&str; 2] = ["lock taken", "full-suite lock taken"];
/// The masks applied to the remaining text: pattern and replacement.
const MASKS: [(&str, &str); 5] = [
    (r"pid \d+", "pid #"),
    (r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d[+-]\d\d:\d\d", "#time"),
    (r"\S*/(full-suite\.lock(?:\.fullsuite)?)", "<tmp>/$1"),
    (r"luau_bundle-[A-Za-z0-9_]+", "luau_bundle-#"),
    (r"(?m)^(DONE .*), \d+ cached, \d+ run$", "$1"),
];

/// `text` with the pool's lines dropped and the run-to-run values masked.
pub fn mask(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    for line in text.split_inclusive('\n') {
        let bare = line.trim_end_matches('\n');
        if DROPPED_LINES.contains(&bare) || DROPPED_PREFIXES.iter().any(|p| bare.starts_with(p)) {
            continue;
        }
        out.push_str(line);
    }
    for (pattern, replacement) in MASKS {
        if let Ok(re) = Regex::new(pattern) {
            out = re.replace_all(&out, replacement).into_owned();
        }
    }
    mask_plan_lines(&out)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn drops_pool_lines_and_masks_values() {
        let text = "waiting for lock /x (0 of 2 slots free; held by pid 1)\nlock taken\nPASS a\n     waiting for lock \
                    /var/t/tmpab/full-suite.lock (held by pid 42 in /w since 2026-11-11T10:00:00-08:00)\n";
        assert_eq!(
            mask(text),
            "PASS a\n     waiting for lock <tmp>/full-suite.lock (held by pid # in /w since #time)\n"
        );
    }

    #[test]
    fn drops_the_cache_counts_of_the_done_line_only() {
        let text = "PASS a (1 cached, 2 run)\nDONE 2 passed, 0 failed, 1 known red on main, 1 cached, 2 run\n";
        assert_eq!(
            mask(text),
            "PASS a (1 cached, 2 run)\nDONE 2 passed, 0 failed, 1 known red on main\n"
        );
    }
}
