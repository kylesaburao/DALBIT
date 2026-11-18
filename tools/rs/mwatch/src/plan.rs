//! which_suites' output read as a plan (pure; tools/land.sh's `suite_plan` reads it the same way): no suites, the
//! listed ones, or the full suite.

/// which_suites' first line when nothing is reached.
pub const NO_SUITES: &str = "no suites to run";
/// Starts the line that says the full suite is required.
pub const FULL_REASON: &str = "run the full suite: ";
/// Names one suite in which_suites' run line.
pub const ONLY: &str = "--only";

/// What to run.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Plan {
    /// Nothing is reached.
    None,
    /// The listed suites, each run with `--only <name>`.
    Only(Vec<String>),
    /// The full suite, with which_suites' reason.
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
    let words: Vec<&str> = first.split_whitespace().collect();
    let names: Vec<String> = words
        .windows(2)
        .filter(|pair| pair[0] == ONLY)
        .map(|pair| pair[1].to_owned())
        .collect();
    if names.is_empty() {
        Plan::Bad(first.to_owned())
    } else {
        Plan::Only(names)
    }
}

impl Plan {
    /// run_suites' arguments for the plan (none for the full suite).
    pub fn args(&self) -> Vec<String> {
        match self {
            Plan::Only(names) => names.iter().flat_map(|n| [ONLY.to_owned(), n.clone()]).collect(),
            _ => Vec::new(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_each_kind() {
        assert_eq!(read("no suites to run\n"), Plan::None);
        assert_eq!(
            read("tools/rs/bin/run_suites --only a/x.luau --only b\n"),
            Plan::Only(vec!["a/x.luau".into(), "b".into()])
        );
        assert_eq!(
            read("tools/rs/bin/run_suites\nrun the full suite: a shared module changed\n"),
            Plan::Full("a shared module changed".into())
        );
        assert_eq!(read("something else\n"), Plan::Bad("something else".into()));
        assert_eq!(
            Plan::Only(vec!["a".into()]).args(),
            vec!["--only".to_owned(), "a".to_owned()]
        );
        assert!(Plan::Full(String::new()).args().is_empty());
    }
}
