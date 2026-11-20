//! The owner a failure is posted for (pure): the author of the newest pushed commit, as an mcheck owner name.

/// The most characters of an mcheck writer or owner name (mcheck's `names::WRITER_MAX`).
pub const NAME_MAX: usize = 64;
/// The name for an author with no usable characters.
pub const UNKNOWN: &str = "unknown";
/// What stands for each run of characters mcheck's names refuse.
const JOIN: char = '-';
/// The punctuation a name keeps.
const KEPT_PUNCTUATION: [char; 3] = ['.', '_', '-'];
/// Names mcheck refuses outright.
const RESERVED: [&str; 2] = [".", ".."];

/// `author` as an mcheck name: `[A-Za-z0-9._-]` only (each run of other characters becomes one `-`), at most
/// [`NAME_MAX`], and [`UNKNOWN`] when nothing is left.
pub fn name(author: &str) -> String {
    let mut out = String::new();
    for c in author.chars() {
        if c.is_ascii_alphanumeric() || KEPT_PUNCTUATION.contains(&c) {
            out.push(c);
        } else if !out.ends_with(JOIN) {
            out.push(JOIN);
        }
    }
    let name: String = out.trim_matches(JOIN).chars().take(NAME_MAX).collect();
    if name.is_empty() || RESERVED.contains(&name.as_str()) {
        UNKNOWN.to_owned()
    } else {
        name
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_name_keeps_mchecks_characters() {
        assert_eq!(name("Kyle Saburao"), "Kyle-Saburao");
        assert_eq!(name("  a.b_c-d  "), "a.b_c-d");
        assert_eq!(name("é  x"), "x");
    }

    #[test]
    fn a_name_with_nothing_usable_is_unknown() {
        assert_eq!(name(""), UNKNOWN);
        assert_eq!(name("   "), UNKNOWN);
        assert_eq!(name(".."), UNKNOWN);
    }

    #[test]
    fn a_long_name_is_cut() {
        assert_eq!(name(&"a".repeat(NAME_MAX + 9)).len(), NAME_MAX);
    }
}
