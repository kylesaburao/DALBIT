//! Reads a check's slot count from a constant in a source file ([`crate::checks::Slots::FromFile`]), e.g.
//! `WORKERS_MAX = 8         # children at once, at most` in studio/context/seoul_fork.py.

use std::path::Path;

/// Between the constant's name and its value.
const ASSIGN: char = '=';
/// Starts a trailing comment.
const COMMENT: char = '#';

/// The integer of the first top-level line `<name> = <n>` (spaces optional, a trailing comment allowed) in `text`.
pub fn parse_constant(text: &str, name: &str) -> Result<usize, String> {
    let value = text.lines().find_map(|line| {
        let rest = line.strip_prefix(name)?.trim_start().strip_prefix(ASSIGN)?;
        let rest = rest.split(COMMENT).next().unwrap_or(rest).trim();
        Some(rest.to_owned())
    });
    match value {
        None => Err(format!("no line `{name} {ASSIGN} <n>` found")),
        Some(value) => value
            .parse()
            .map_err(|_| format!("`{name} {ASSIGN} {value}` is not a whole number")),
    }
}

/// The constant `name` of the file at `path` ([`parse_constant`]); the error names the file.
pub fn read_constant(path: &Path, name: &str) -> Result<usize, String> {
    let text = std::fs::read_to_string(path).map_err(|error| format!("reading {}: {error}", path.display()))?;
    parse_constant(&text, name).map_err(|reason| format!("{}: {reason}", path.display()))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_line_with_its_comment() {
        let text = "\"\"\"WORKERS_MAX children at once\"\"\"\nimport os\nWORKERS_MAX = 8         # at most\n";
        assert_eq!(parse_constant(text, "WORKERS_MAX"), Ok(8));
        assert_eq!(parse_constant("WORKERS_MAX=3\n", "WORKERS_MAX"), Ok(3));
    }

    #[test]
    fn missing_or_bad_is_an_error() {
        assert!(parse_constant("    WORKERS_MAX = 8\n", "WORKERS_MAX").is_err());
        assert!(parse_constant("WORKERS_MAXIMUM = 8\n", "WORKERS_MAX").is_err());
        assert!(parse_constant("WORKERS_MAX = os.cpu_count()\n", "WORKERS_MAX").is_err());
        assert!(parse_constant("", "WORKERS_MAX").is_err());
    }
}
