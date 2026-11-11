//! `mstatus`'s command line.

/// The window when `--hours` is not given.
pub const DEFAULT_HOURS: u64 = 24;
/// Sets the window.
pub const HOURS: &str = "--hours";
/// Asks for the help text.
pub const HELP: [&str; 2] = ["--help", "-h"];
/// The help text; [`DEFAULT_FIELD`] stands for [`DEFAULT_HOURS`] ([`usage`]).
const USAGE: &str = "\
mstatus: one screen of where everything is (tools/rs/README.md \"mstatus\"). Reads only.

usage: mstatus [--hours H]
  Branches: local branches not on origin/main whose last commit is within H hours (default {default}).
  Jobs: mjob's jobs, running first, then those finished within H hours.
  Pool: the machine pool's free slots and the full-suite lock.
  Places: tools/director/places.sh status, from the main checkout.
";
/// Where [`USAGE`] names the default window.
const DEFAULT_FIELD: &str = "{default}";

/// The help text.
pub fn usage() -> String {
    USAGE.replace(DEFAULT_FIELD, &DEFAULT_HOURS.to_string())
}

/// What the command line asks for.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Action {
    /// Print the help text.
    Help,
    /// Print the screen with this window, in hours.
    Show(u64),
}

/// Parses the arguments after the program name; the error is a one-line reason.
pub fn parse(args: &[String]) -> Result<Action, String> {
    match args {
        [] => Ok(Action::Show(DEFAULT_HOURS)),
        [flag] if HELP.contains(&flag.as_str()) => Ok(Action::Help),
        [flag, hours] if flag == HOURS => hours
            .parse()
            .map(Action::Show)
            .map_err(|_| format!("{HOURS} needs a whole number of hours, not {hours:?}")),
        _ => Err(format!("unexpected arguments {args:?}")),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(parts: &[&str]) -> Vec<String> {
        parts.iter().map(|part| (*part).to_owned()).collect()
    }

    #[test]
    fn parses() {
        assert_eq!(parse(&[]), Ok(Action::Show(DEFAULT_HOURS)));
        assert_eq!(parse(&args(&["--hours", "6"])), Ok(Action::Show(6)));
        assert_eq!(parse(&args(&["-h"])), Ok(Action::Help));
        assert!(parse(&args(&["--hours", "x"])).is_err());
        assert!(parse(&args(&["--hours"])).is_err());
        assert!(usage().contains(&format!("(default {DEFAULT_HOURS})")));
    }
}
