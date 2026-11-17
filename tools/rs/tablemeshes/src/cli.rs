//! The command line: `tablemeshes dump ...`, `tablemeshes blender ...`, `tablemeshes --help`.

use std::ffi::OsString;
use std::path::PathBuf;

use crate::blender::{self, Request};
use crate::generate;

/// The dump subcommand.
pub const DUMP: &str = "dump";
/// The runtime-table generator subcommand.
pub const GEN: &str = "gen";
/// The Blender subcommand.
pub const BLENDER: &str = "blender";
/// Ends the options of `blender` and starts Blender's own arguments.
pub const SEPARATOR: &str = "--";

/// What the command line asks for.
#[derive(Debug, PartialEq, Eq)]
pub enum Action {
    /// Print the usage.
    Help,
    /// `dump`: write the specs JSON to `out`, reading the repo at `repo` (the checkout holding the working folder when
    /// `None`).
    Dump { out: PathBuf, repo: Option<PathBuf> },
    /// `gen`: write the runtime mesh table.
    Generate(generate::Request),
    /// `blender`: run Blender under slots.
    Blender(Request),
}

/// The usage text.
#[must_use]
pub fn usage() -> String {
    format!(
        "usage:\n  tablemeshes {DUMP} --out <specs.json> [--repo <root>]\n  tablemeshes {GEN} --out <export dir>... [--ids <file>] [--module <file>] [--repo <root>]\n  tablemeshes {BLENDER} [--slots N] {SEPARATOR} <blender args...>\n\
         {BLENDER} takes N machine-pool slots (default {}) in one call and gives Blender --threads N.\n",
        blender::default_slots()
    )
}

fn value(args: &[OsString], at: usize, flag: &str) -> Result<OsString, String> {
    args.get(at).cloned().ok_or_else(|| format!("{flag} needs a value"))
}

/// Parses the arguments after the program name.
pub fn parse(args: &[OsString]) -> Result<Action, String> {
    let Some(first) = args.first() else {
        return Err("no command".to_owned());
    };
    match first.to_str() {
        Some("--help" | "-h") => Ok(Action::Help),
        Some(DUMP) => parse_dump(&args[1..]),
        Some(GEN) => parse_gen(&args[1..]),
        Some(BLENDER) => parse_blender(&args[1..]),
        _ => Err(format!("unknown command {}", first.to_string_lossy())),
    }
}

fn parse_dump(args: &[OsString]) -> Result<Action, String> {
    let (mut out, mut repo) = (None, None);
    let mut at = 0;
    while at < args.len() {
        match args[at].to_str() {
            Some("--out") => out = Some(PathBuf::from(value(args, at + 1, "--out")?)),
            Some("--repo") => repo = Some(PathBuf::from(value(args, at + 1, "--repo")?)),
            _ => return Err(format!("{DUMP}: unknown argument {}", args[at].to_string_lossy())),
        }
        at += 2;
    }
    let out = out.ok_or_else(|| format!("{DUMP}: --out is required"))?;
    Ok(Action::Dump { out, repo })
}

fn parse_gen(args: &[OsString]) -> Result<Action, String> {
    let mut request = generate::Request {
        outs: Vec::new(),
        ids: None,
        module: None,
        repo: None,
    };
    let mut at = 0;
    while at < args.len() {
        let path = PathBuf::from(value(args, at + 1, &args[at].to_string_lossy())?);
        match args[at].to_str() {
            Some("--out") => request.outs.push(path),
            Some("--ids") => request.ids = Some(path),
            Some("--module") => request.module = Some(path),
            Some("--repo") => request.repo = Some(path),
            _ => return Err(format!("{GEN}: unknown argument {}", args[at].to_string_lossy())),
        }
        at += 2;
    }
    if request.outs.is_empty() {
        return Err(format!("{GEN}: at least one --out is required"));
    }
    Ok(Action::Generate(request))
}

fn parse_blender(args: &[OsString]) -> Result<Action, String> {
    let mut slots = None;
    let mut at = 0;
    while at < args.len() {
        match args[at].to_str() {
            Some(SEPARATOR) => {
                let slots = slots.unwrap_or_else(blender::default_slots);
                return Ok(Action::Blender(Request {
                    slots,
                    args: args[at + 1..].to_vec(),
                }));
            }
            Some("--slots") => {
                let text = value(args, at + 1, "--slots")?;
                let count = text
                    .to_str()
                    .and_then(|t| t.parse::<usize>().ok())
                    .filter(|n| *n > 0)
                    .ok_or_else(|| format!("--slots wants a positive number, got {}", text.to_string_lossy()))?;
                slots = Some(count);
                at += 2;
            }
            _ => {
                return Err(format!(
                    "{BLENDER}: expected --slots or {SEPARATOR}, got {}",
                    args[at].to_string_lossy()
                ));
            }
        }
    }
    Err(format!("{BLENDER}: Blender's arguments follow {SEPARATOR}"))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn os(args: &[&str]) -> Vec<OsString> {
        args.iter().map(OsString::from).collect()
    }

    #[test]
    fn dump_takes_out_and_an_optional_repo() {
        assert_eq!(
            parse(&os(&["dump", "--out", "a.json"])),
            Ok(Action::Dump {
                out: "a.json".into(),
                repo: None
            })
        );
        assert_eq!(
            parse(&os(&["dump", "--repo", "/r", "--out", "a.json"])),
            Ok(Action::Dump {
                out: "a.json".into(),
                repo: Some("/r".into())
            })
        );
        assert!(parse(&os(&["dump"])).is_err());
        assert!(parse(&os(&["dump", "--out"])).is_err());
    }

    #[test]
    fn gen_takes_each_out_and_the_optional_paths() {
        assert_eq!(
            parse(&os(&[
                "gen", "--out", "a", "--out", "b", "--ids", "i.json", "--module", "m.luau"
            ])),
            Ok(Action::Generate(generate::Request {
                outs: vec!["a".into(), "b".into()],
                ids: Some("i.json".into()),
                module: Some("m.luau".into()),
                repo: None
            }))
        );
        assert!(parse(&os(&["gen"])).is_err());
        assert!(parse(&os(&["gen", "--out"])).is_err());
        assert!(parse(&os(&["gen", "--out", "a", "--bad", "x"])).is_err());
    }

    #[test]
    fn blender_passes_everything_after_the_separator() {
        assert_eq!(
            parse(&os(&[
                "blender",
                "--slots",
                "6",
                "--",
                "--background",
                "--",
                "--items",
                "a"
            ])),
            Ok(Action::Blender(Request {
                slots: 6,
                args: os(&["--background", "--", "--items", "a"])
            }))
        );
        assert_eq!(
            parse(&os(&["blender", "--", "-b"])),
            Ok(Action::Blender(Request {
                slots: blender::default_slots(),
                args: os(&["-b"])
            }))
        );
    }

    #[test]
    fn blender_refuses_a_bad_slot_count_and_a_missing_separator() {
        assert!(parse(&os(&["blender", "--slots", "0", "--", "-b"])).is_err());
        assert!(parse(&os(&["blender", "--slots", "x", "--", "-b"])).is_err());
        assert!(parse(&os(&["blender", "-b"])).is_err());
        assert!(parse(&os(&["blender", "--slots", "2"])).is_err());
    }

    #[test]
    fn a_bad_command_is_an_error() {
        assert!(parse(&[]).is_err());
        assert!(parse(&os(&["bake"])).is_err());
        assert_eq!(parse(&os(&["--help"])), Ok(Action::Help));
    }
}
