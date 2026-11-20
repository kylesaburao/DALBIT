//! `mhold`'s command line, parsed without running anything.

use std::ffi::OsString;

use common::machine_lock::{LOCK_HELD_ENV, LOCK_SLOTS_ENV};

use crate::caps::{BUILD_SLOTS, CAPPED_ENVS, CHECK_SLOTS, PROFILE_BUILD, PROFILE_CHECK, Profile};
use crate::hold::Request;

/// The help text; its fields are filled by [`usage`].
const USAGE: &str = "\
mhold: holds machine-pool slots around a command (tools/rs/README.md \"mhold\").

usage:
  mhold slots <profile> [--quiet] -- <command> [args...]
      Take the profile's slots from the machine pool in one take (check: {check}, build: {build}; at most the pool's
      size; none when {held} says an ancestor holds slots), run the command with {capped} capped at that count (or at
      the ancestor's), {held} and {slots} set when it took slots, and exit with its code. --quiet drops the pool's
      waiting and taken lines.
  mhold --help
      This text.
";

/// The slots command.
pub const SLOTS: &str = "slots";
/// Drops the pool's lines.
pub const QUIET: &str = "--quiet";
/// Ends the options before the command.
pub const COMMAND_START: &str = "--";
/// Ask for the help text.
pub const HELP: [&str; 3] = ["--help", "-h", "help"];

/// The help text.
pub fn usage() -> String {
    USAGE
        .replace("{check}", &CHECK_SLOTS.to_string())
        .replace("{build}", &BUILD_SLOTS.to_string())
        .replace("{held}", LOCK_HELD_ENV)
        .replace("{slots}", LOCK_SLOTS_ENV)
        .replace("{capped}", &CAPPED_ENVS.join(" and "))
}

/// What the command line asks for.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Action {
    /// Print the help text.
    Help,
    /// Hold slots around a command.
    Slots(Request),
}

/// Parses the arguments after the program name; the error is a one-line reason.
pub fn parse(args: &[OsString]) -> Result<Action, String> {
    let Some((command, rest)) = args.split_first() else {
        return Ok(Action::Help);
    };
    let command = command.to_string_lossy();
    match command.as_ref() {
        name if HELP.contains(&name) => Ok(Action::Help),
        SLOTS => parse_slots(rest),
        other => Err(format!("unknown command {other}")),
    }
}

fn parse_slots(args: &[OsString]) -> Result<Action, String> {
    let Some((name, rest)) = args.split_first() else {
        return Err(format!("{SLOTS} needs a profile ({PROFILE_CHECK} or {PROFILE_BUILD})"));
    };
    let name = name.to_string_lossy();
    let profile =
        Profile::named(&name).ok_or_else(|| format!("unknown profile {name} ({PROFILE_CHECK} or {PROFILE_BUILD})"))?;
    let mut quiet = false;
    let mut rest = rest.iter();
    for arg in rest.by_ref() {
        match arg.to_string_lossy().as_ref() {
            QUIET => quiet = true,
            COMMAND_START => break,
            other => {
                return Err(format!(
                    "unknown option {other} (the command goes after {COMMAND_START})"
                ));
            }
        }
    }
    let command: Vec<OsString> = rest.cloned().collect();
    if command.is_empty() {
        return Err(format!("{SLOTS} needs a command after {COMMAND_START}"));
    }
    Ok(Action::Slots(Request {
        profile,
        quiet,
        command,
    }))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(words: &[&str]) -> Vec<OsString> {
        words.iter().map(OsString::from).collect()
    }

    #[test]
    fn parses_slots() {
        assert_eq!(
            parse(&args(&["slots", "build", "--quiet", "--", "cargo", "build", "--"])),
            Ok(Action::Slots(Request {
                profile: Profile::Build,
                quiet: true,
                command: args(&["cargo", "build", "--"]),
            }))
        );
        assert_eq!(parse(&[]), Ok(Action::Help));
        assert!(parse(&args(&["slots", "check", "--"])).is_err());
        assert!(parse(&args(&["slots", "check", "cargo"])).is_err());
        assert!(parse(&args(&["slots", "big", "--", "x"])).is_err());
        assert!(parse(&args(&["land", "/w", "b"])).is_err());
        assert!(usage().contains(&format!("check: {CHECK_SLOTS}, build: {BUILD_SLOTS}")));
        assert!(!usage().contains('{'));
    }
}
