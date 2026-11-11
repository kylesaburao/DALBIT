//! A job's grouped report (docs/BUILDER.md "Seoul plan runs": one line per distinct failing check), the pure part:
//! the log's FAIL lines with every number replaced, counted, as
//! `grep FAIL <log> | sed -E 's/[0-9.-]+/#/g' | sort | uniq -c | sort -rn` reads them.
//!
//! The report's text:
//!
//! ```text
//! job <id>
//! check <check> <args>
//! sha <sha>
//! exit <code>
//! elapsed <n>s
//! total FAIL lines <n>, distinct <m>
//! <count> <normalized line>
//! ```

use std::fmt::Write as _;

/// The word that marks a failing line (matched anywhere in the line, as `grep FAIL` does).
pub const FAIL_WORD: &str = "FAIL";
/// The characters a number run is made of (`[0-9.-]` in the sed expression).
pub const NUMBER_CHARS: &str = "0123456789.-";
/// What each run of [`NUMBER_CHARS`] becomes.
pub const NUMBER_MARK: char = '#';

/// The report's header keys.
pub const JOB_HEADING: &str = "job";
/// The check and its arguments.
pub const CHECK_HEADING: &str = "check";
/// The job's sha.
pub const SHA_HEADING: &str = "sha";
/// The check's exit code (or mjob's, when a step failed).
pub const EXIT_HEADING: &str = "exit";
/// Seconds from the job's start to the report.
pub const ELAPSED_HEADING: &str = "elapsed";
/// After the elapsed seconds.
pub const ELAPSED_UNIT: &str = "s";
/// The totals line, `total FAIL lines <n>, distinct <m>`.
pub const TOTAL_HEADING: &str = "total FAIL lines";
/// Between the totals.
pub const DISTINCT_HEADING: &str = ", distinct";

/// The header facts of a report.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Header<'a> {
    /// The job id.
    pub id: &'a str,
    /// The check's name.
    pub check: &'a str,
    /// The check's extra arguments.
    pub args: &'a [String],
    /// The job's sha.
    pub sha: &'a str,
    /// The exit code.
    pub exit: i32,
    /// Seconds from the start.
    pub elapsed: u64,
}

/// One distinct FAIL line and how often it came.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Group {
    /// The lines that normalized to [`Group::line`].
    pub count: usize,
    /// The normalized line.
    pub line: String,
}

/// `line` with every run of [`NUMBER_CHARS`] replaced by one [`NUMBER_MARK`].
pub fn normalize(line: &str) -> String {
    let mut out = String::with_capacity(line.len());
    let mut in_number = false;
    for c in line.chars() {
        if NUMBER_CHARS.contains(c) {
            if !in_number {
                out.push(NUMBER_MARK);
            }
            in_number = true;
        } else {
            out.push(c);
            in_number = false;
        }
    }
    out
}

/// The FAIL lines of `lines`, normalized and counted: by count, highest first, then by text. Lines for which `skip`
/// holds (mjob's own lines) are not counted.
pub fn group<'a>(lines: impl IntoIterator<Item = &'a str>, skip: impl Fn(&str) -> bool) -> Vec<Group> {
    let mut normalized: Vec<String> = lines
        .into_iter()
        .filter(|line| line.contains(FAIL_WORD) && !skip(line))
        .map(normalize)
        .collect();
    normalized.sort();
    let mut groups: Vec<Group> = Vec::new();
    for line in normalized {
        match groups.last_mut() {
            Some(last) if last.line == line => last.count += 1,
            _ => groups.push(Group { count: 1, line }),
        }
    }
    groups.sort_by(|a, b| b.count.cmp(&a.count).then_with(|| a.line.cmp(&b.line)));
    groups
}

/// The report's text: the header, the totals line, then one `<count> <line>` line per group.
pub fn render(header: &Header<'_>, groups: &[Group]) -> String {
    let mut check = header.check.to_owned();
    for arg in header.args {
        check.push(' ');
        check.push_str(arg);
    }
    let mut out = String::new();
    let _ = writeln!(out, "{JOB_HEADING} {}", header.id);
    let _ = writeln!(out, "{CHECK_HEADING} {check}");
    let _ = writeln!(out, "{SHA_HEADING} {}", header.sha);
    let _ = writeln!(out, "{EXIT_HEADING} {}", header.exit);
    let _ = writeln!(out, "{ELAPSED_HEADING} {}{ELAPSED_UNIT}", header.elapsed);
    let _ = writeln!(out, "{}", totals_line(groups));
    for group in groups {
        let _ = writeln!(out, "{}", group_line(group));
    }
    out
}

/// The totals line of `groups`, `total FAIL lines <n>, distinct <m>`, without its newline.
pub fn totals_line(groups: &[Group]) -> String {
    let total: usize = groups.iter().map(|group| group.count).sum();
    format!("{TOTAL_HEADING} {total}{DISTINCT_HEADING} {}", groups.len())
}

/// One group's line, `<count> <normalized line>`, without its newline.
pub fn group_line(group: &Group) -> String {
    format!("{} {}", group.count, group.line)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalizes_like_sed() {
        assert_eq!(normalize("FAIL x 1.5 y"), "FAIL x # y");
        assert_eq!(normalize("FAIL a-b 2 -3.25e4 .."), "FAIL a#b # #e# #");
        assert_eq!(normalize("no numbers"), "no numbers");
    }

    #[test]
    fn groups_by_count_then_text() {
        let log = [
            "PASS a",
            "FAIL x 1.5 y",
            "FAIL b 7",
            "FAIL x 2 y",
            "FAILED c",
            "FAIL b 8",
            "FAIL x 3 y",
            "mjob: FAIL not counted",
        ];
        let groups = group(log, |line| line.starts_with("mjob: "));
        let shown: Vec<(usize, &str)> = groups.iter().map(|g| (g.count, g.line.as_str())).collect();
        assert_eq!(shown, vec![(3, "FAIL x # y"), (2, "FAIL b #"), (1, "FAILED c")]);
    }

    #[test]
    fn renders_header_totals_and_groups() {
        let args = vec!["npc".to_owned()];
        let header = Header {
            id: "j",
            check: "suites",
            args: &args,
            sha: "abc",
            exit: 1,
            elapsed: 12,
        };
        let groups = vec![Group {
            count: 2,
            line: "FAIL x #".to_owned(),
        }];
        assert_eq!(
            render(&header, &groups),
            "job j\ncheck suites npc\nsha abc\nexit 1\nelapsed 12s\ntotal FAIL lines 2, distinct 1\n2 FAIL x #\n"
        );
    }
}
