//! which_suites' answer read as a plan (pure): no suites, the listed ones, or the full suite. The text it reads is
//! which_suites' (`tools/rs/whichsuites`: `report.rs`'s no-suites line, `consts.rs`' `FULL_REASON`, `ONLY` and
//! `RUN_LINE`), kept here as the reader's own copies since that crate keeps the first one private.

/// which_suites' first line when nothing is reached.
pub const NO_SUITES: &str = "no suites to run";
/// Starts the line that says the full suite is required.
pub const FULL_REASON: &str = "run the full suite: ";
/// Names one suite in which_suites' run line.
pub const ONLY: &str = "--only";
/// The run line's start (run_suites' wrapper).
pub const RUN_LINE: &str = "tools/rs/bin/run_suites";

/// What to run.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Plan {
    /// Nothing is reached.
    None,
    /// The listed suites, never empty.
    Only(Vec<String>),
    /// The full suite is required, with which_suites' reason: the watcher doesn't run it.
    Full(String),
    /// An output it can't read: its first line.
    Bad(String),
}

/// The plan in which_suites' `output`.
pub fn read(output: &str) -> Plan {
    let first = output.lines().next().unwrap_or_default();
    if first == NO_SUITES {
        return Plan::None;
    }
    if let Some(reason) = output.lines().find_map(|l| l.strip_prefix(FULL_REASON)) {
        return Plan::Full(reason.to_owned());
    }
    if !first.starts_with(RUN_LINE) {
        return Plan::Bad(first.to_owned());
    }
    let words: Vec<&str> = first.split_whitespace().collect();
    let names: Vec<String> = words
        .windows(2)
        .filter(|pair| pair[0] == ONLY)
        .map(|pair| pair[1].to_owned())
        .collect();
    if names.is_empty() {
        Plan::None
    } else {
        Plan::Only(names)
    }
}

/// run_suites' arguments naming `names`: each as `--only <name>`.
pub fn only_args(names: &[String]) -> Vec<String> {
    names.iter().flat_map(|n| [ONLY.to_owned(), n.clone()]).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_each_kind() {
        assert_eq!(read("no suites to run\n"), Plan::None);
        assert_eq!(
            read("tools/rs/bin/run_suites --only a/x.luau --only b\n2 of 90 suites\n"),
            Plan::Only(vec!["a/x.luau".into(), "b".into()])
        );
        assert_eq!(
            read("tools/rs/bin/run_suites\nrun the full suite: a shared module changed\nrun only the line above\n"),
            Plan::Full("a shared module changed".into())
        );
        assert_eq!(read("something else\n"), Plan::Bad("something else".into()));
        assert_eq!(read(""), Plan::Bad(String::new()));
    }

    #[test]
    fn a_run_line_with_no_suite_names_nothing() {
        assert_eq!(read("tools/rs/bin/run_suites\n"), Plan::None);
    }

    #[test]
    fn only_args_name_each_suite() {
        assert_eq!(only_args(&["a".into(), "b".into()]), ["--only", "a", "--only", "b"]);
    }
}
