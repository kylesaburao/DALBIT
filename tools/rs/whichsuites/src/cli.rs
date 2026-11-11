//! The command line, parsed as CPython 3.9's argparse parses it: an optional positional `base`,
//! `--files PATH [PATH ...]` and `--reach NAME [NAME ...]` (which takes neither of the others), with argparse's
//! abbreviations, `--`, `=` values, help text and error lines. The program name is the basename of `argv[0]`, as
//! argparse takes it, and the help is laid out for its default 78 columns.

use crate::py::errors::str_repr;
use crate::py::path::basename;

/// The help option's names.
const HELP_SHORT: &str = "-h";
/// The help option's long name.
const HELP_LONG: &str = "--help";
/// The files option.
const FILES: &str = "--files";
/// The reach option.
const REACH: &str = "--reach";
/// The positional's name in errors.
const BASE_NAME: &str = "base";
/// The end of options.
const END_OF_OPTIONS: &str = "--";
/// The option prefix.
const PREFIX: char = '-';
/// The separator of an option's explicit value.
const EQUALS: char = '=';
/// The column the help's descriptions start at.
const HELP_COLUMN: usize = 24;
/// argparse's name for the help action in errors.
const HELP_NAME: &str = "-h/--help";

/// What the command line asks.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Action {
    /// Print the help to stdout and exit 0.
    Help,
    /// Run with these arguments.
    Run(Args),
    /// Print the usage and this error to stderr and exit 2.
    Error(String),
}

/// The parsed arguments.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Args {
    /// The base ref.
    pub base: Option<String>,
    /// The paths to take instead of a diff.
    pub files: Option<Vec<String>>,
    /// The suites whose reach to print instead of a run line.
    pub reach: Option<Vec<String>>,
}

/// The program's name as argparse takes it: argv[0]'s basename.
pub fn prog(argv0: &str) -> String {
    basename(argv0).to_owned()
}

/// The usage lines, wrapped before `[base]` as argparse wraps them.
pub fn usage(prog: &str) -> String {
    let indent = " ".repeat(prog.chars().count() + "usage:  ".len());
    format!("usage: {prog} [-h] [--files PATH [PATH ...]] [--reach NAME [NAME ...]]\n{indent}[base]\n")
}

/// The help text.
pub fn help(prog: &str) -> String {
    let column = " ".repeat(HELP_COLUMN);
    format!(
        "{usage}\nList the suites to run for a diff (see tools/rs/README.md).\n\npositional arguments:\n  \
         base{pad}base ref (default: the merge-base with origin/main)\n\noptional arguments:\n  -h, \
         --help{pad_help}show this help message and exit\n  --files PATH [PATH ...]\n{column}take these paths \
         instead of a diff\n  --reach NAME [NAME ...]\n{column}print each named suite and the suites its \
         closure\n{column}reaches, tab-separated, one line each\n",
        usage = usage(prog),
        pad = " ".repeat(HELP_COLUMN - "  base".len()),
        pad_help = " ".repeat(HELP_COLUMN - "  -h, --help".len()),
    )
}

/// The error text argparse prints to stderr.
pub fn error_text(prog: &str, message: &str) -> String {
    format!("{}{prog}: error: {message}\n", usage(prog))
}

/// An option argparse recognised.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Opt {
    Help,
    Files,
    Reach,
    Unknown,
}

/// One argument's class: an option (with how it was written and any `=` value), a positional, or `--`.
#[derive(Debug, Clone, PartialEq, Eq)]
enum Class {
    Option {
        opt: Opt,
        single_dash: bool,
        explicit: Option<String>,
    },
    Positional,
    End,
}

fn exact(arg: &str) -> Option<Opt> {
    match arg {
        HELP_SHORT | HELP_LONG => Some(Opt::Help),
        FILES => Some(Opt::Files),
        REACH => Some(Opt::Reach),
        _ => None,
    }
}

fn is_negative_number(arg: &str) -> bool {
    let rest = &arg[1..];
    let digits = |s: &str| s.chars().all(|c| c.is_ascii_digit());
    (!rest.is_empty() && digits(rest))
        || rest
            .split_once('.')
            .is_some_and(|(a, b)| digits(a) && !b.is_empty() && digits(b))
}

/// `_parse_optional`.
fn classify(arg: &str) -> Class {
    if !arg.starts_with(PREFIX) {
        return Class::Positional;
    }
    let single_dash = !arg.starts_with(END_OF_OPTIONS);
    if let Some(opt) = exact(arg) {
        return Class::Option {
            opt,
            single_dash,
            explicit: None,
        };
    }
    if arg.chars().count() == 1 {
        return Class::Positional;
    }
    if let Some((name, value)) = arg.split_once(EQUALS)
        && let Some(opt) = exact(name)
    {
        return Class::Option {
            opt,
            single_dash: !name.starts_with(END_OF_OPTIONS),
            explicit: Some(value.to_owned()),
        };
    }
    if let Some(found) = prefix_match(arg) {
        return found;
    }
    if is_negative_number(arg) || arg.contains(' ') {
        return Class::Positional;
    }
    Class::Option {
        opt: Opt::Unknown,
        single_dash,
        explicit: None,
    }
}

/// `_get_option_tuples`: the one option `arg` abbreviates (no two of ours share a first letter, so never several).
fn prefix_match(arg: &str) -> Option<Class> {
    let names = [
        (HELP_SHORT, Opt::Help),
        (HELP_LONG, Opt::Help),
        (FILES, Opt::Files),
        (REACH, Opt::Reach),
    ];
    if arg.starts_with(END_OF_OPTIONS) {
        let (prefix, explicit) = match arg.split_once(EQUALS) {
            Some((prefix, value)) => (prefix, Some(value.to_owned())),
            None => (arg, None),
        };
        let (_, opt) = names.iter().find(|(name, _)| name.starts_with(prefix))?;
        return Some(Class::Option {
            opt: *opt,
            single_dash: false,
            explicit,
        });
    }
    let short_end = arg.char_indices().nth(2).map_or(arg.len(), |(i, _)| i);
    let (short, short_explicit) = arg.split_at(short_end);
    for (name, opt) in names {
        if name == short {
            return Some(Class::Option {
                opt,
                single_dash: true,
                explicit: Some(short_explicit.to_owned()),
            });
        }
        if name.starts_with(arg) {
            return Some(Class::Option {
                opt,
                single_dash: true,
                explicit: None,
            });
        }
    }
    None
}

/// The arguments' classes and argparse's pattern of them (`O`, `A`, `-`).
fn classes(args: &[String]) -> Vec<Class> {
    let mut out = Vec::with_capacity(args.len());
    let mut ended = false;
    for arg in args {
        if ended {
            out.push(Class::Positional);
        } else if arg == END_OF_OPTIONS {
            ended = true;
            out.push(Class::End);
        } else {
            out.push(classify(arg));
        }
    }
    out
}

/// The parser's state while consuming (`parse_known_args`).
struct Parse<'a> {
    args: &'a [String],
    classes: Vec<Class>,
    parsed: Args,
    base_taken: bool,
    extras: Vec<String>,
}

impl Parse<'_> {
    fn is_option(&self, i: usize) -> bool {
        matches!(self.classes[i], Class::Option { .. })
    }

    /// `consume_positionals`: `base` (`-*A?-*`) takes what it can, once.
    fn positionals(&mut self, start: usize) -> usize {
        if self.base_taken {
            return start;
        }
        self.base_taken = true;
        let mut i = start;
        let mut value = None;
        while i < self.args.len() && self.classes[i] == Class::End {
            i += 1;
        }
        if i < self.args.len() && self.classes[i] == Class::Positional {
            value = Some(self.args[i].clone());
            i += 1;
        }
        while i < self.args.len() && self.classes[i] == Class::End {
            i += 1;
        }
        self.parsed.base = value;
        i
    }

    /// `consume_optional`: Ok(next index), or the action's outcome when it ends the parse.
    fn optional(&mut self, start: usize) -> Result<usize, Action> {
        let Class::Option {
            opt,
            single_dash,
            explicit,
        } = self.classes[start].clone()
        else {
            return Ok(start + 1);
        };
        match (opt, explicit) {
            (Opt::Unknown, _) => {
                self.extras.push(self.args[start].clone());
                Ok(start + 1)
            }
            (Opt::Help, None) => Err(Action::Help),
            (Opt::Help, Some(value)) => {
                let rest = if single_dash {
                    value.trim_start_matches('h')
                } else {
                    value.as_str()
                };
                if single_dash && rest.is_empty() {
                    return Err(Action::Help);
                }
                Err(Action::Error(format!(
                    "argument {HELP_NAME}: ignored explicit argument {}",
                    str_repr(rest)
                )))
            }
            (Opt::Files | Opt::Reach, Some(value)) => {
                *self.list(opt) = Some(vec![value]);
                Ok(start + 1)
            }
            (Opt::Files | Opt::Reach, None) => {
                let count = self.classes[start + 1..]
                    .iter()
                    .take_while(|c| **c == Class::Positional)
                    .count();
                if count == 0 {
                    let name = if opt == Opt::Reach { REACH } else { FILES };
                    return Err(Action::Error(format!(
                        "argument {name}: expected at least one argument"
                    )));
                }
                *self.list(opt) = Some(self.args[start + 1..start + 1 + count].to_vec());
                Ok(start + 1 + count)
            }
        }
    }

    /// The list a `nargs="+"` option fills.
    fn list(&mut self, opt: Opt) -> &mut Option<Vec<String>> {
        if opt == Opt::Reach {
            &mut self.parsed.reach
        } else {
            &mut self.parsed.files
        }
    }
}

/// argparse's error for `--reach` beside another argument (a mutually exclusive group's message), or None.
fn exclusive(parsed: &Args) -> Option<Action> {
    parsed.reach.as_ref()?;
    let other = if parsed.files.is_some() {
        FILES
    } else if parsed.base.is_some() {
        BASE_NAME
    } else {
        return None;
    };
    Some(Action::Error(format!(
        "argument {REACH}: not allowed with argument {other}"
    )))
}

/// Parses the arguments after argv[0].
pub fn parse(args: &[String]) -> Action {
    let mut state = Parse {
        args,
        classes: classes(args),
        parsed: Args::default(),
        base_taken: false,
        extras: Vec::new(),
    };
    let options: Vec<usize> = (0..args.len()).filter(|&i| state.is_option(i)).collect();
    let mut start = 0;
    while let Some(&next) = options.iter().find(|&&i| i >= start) {
        if start != next {
            let end = state.positionals(start);
            if end > start {
                start = end;
                continue;
            }
        }
        if !state.is_option(start) {
            state.extras.extend(args[start..next].iter().cloned());
            start = next;
        }
        match state.optional(start) {
            Ok(after) => start = after,
            Err(action) => return action,
        }
    }
    let stop = state.positionals(start);
    state.extras.extend(args[stop..].iter().cloned());
    if !state.extras.is_empty() {
        return Action::Error(format!("unrecognized arguments: {}", state.extras.join(" ")));
    }
    exclusive(&state.parsed).unwrap_or(Action::Run(state.parsed))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn run(args: &[&str]) -> Action {
        parse(&args.iter().map(|s| (*s).to_owned()).collect::<Vec<_>>())
    }

    fn owned(list: Option<&[&str]>) -> Option<Vec<String>> {
        list.map(|f| f.iter().map(|s| (*s).to_owned()).collect())
    }

    fn ok(base: Option<&str>, files: Option<&[&str]>) -> Action {
        Action::Run(Args {
            base: base.map(str::to_owned),
            files: owned(files),
            reach: None,
        })
    }

    #[test]
    fn reach_takes_names_and_nothing_else() {
        let reach = |names: &[&str]| {
            Action::Run(Args {
                reach: owned(Some(names)),
                ..Args::default()
            })
        };
        assert_eq!(run(&["--reach", "a", "b"]), reach(&["a", "b"]));
        assert_eq!(run(&["--r", "a"]), reach(&["a"]));
        assert_eq!(run(&["--reach=a"]), reach(&["a"]));
        assert_eq!(
            run(&["--reach"]),
            Action::Error("argument --reach: expected at least one argument".to_owned())
        );
        assert_eq!(
            run(&["--reach", "a", "--files", "b"]),
            Action::Error("argument --reach: not allowed with argument --files".to_owned())
        );
        assert_eq!(
            run(&["HEAD", "--reach", "a"]),
            Action::Error("argument --reach: not allowed with argument base".to_owned())
        );
    }

    /// Outcomes from CPython 3.9's argparse on the same parser.
    #[test]
    fn matches_argparse() {
        assert_eq!(run(&["--files", "a", "--", "b"]), ok(Some("b"), Some(&["a"])));
        assert_eq!(run(&["--fi", "a"]), ok(None, Some(&["a"])));
        assert_eq!(run(&["--files=a", "b"]), ok(Some("b"), Some(&["a"])));
        assert_eq!(run(&["-x"]), Action::Error("unrecognized arguments: -x".to_owned()));
        assert_eq!(run(&["--files", "a", "-1"]), ok(None, Some(&["a", "-1"])));
        assert_eq!(run(&["-1"]), ok(Some("-1"), None));
        assert_eq!(run(&["--", "--files"]), ok(Some("--files"), None));
        assert_eq!(run(&["a", "--files", "b", "c"]), ok(Some("a"), Some(&["b", "c"])));
        assert_eq!(run(&["--files", "a", "--files", "b"]), ok(None, Some(&["b"])));
        assert_eq!(
            run(&["--", "a", "b"]),
            Action::Error("unrecognized arguments: b".to_owned())
        );
        assert_eq!(run(&["--files", "-"]), ok(None, Some(&["-"])));
        assert_eq!(run(&["--f=x"]), ok(None, Some(&["x"])));
        assert_eq!(
            run(&["--files"]),
            Action::Error("argument --files: expected at least one argument".to_owned())
        );
        assert_eq!(run(&["a", "b"]), Action::Error("unrecognized arguments: b".to_owned()));
        assert_eq!(
            run(&["--bogus"]),
            Action::Error("unrecognized arguments: --bogus".to_owned())
        );
        assert_eq!(run(&["a", "b", "-h"]), Action::Help);
        assert_eq!(run(&["--he"]), Action::Help);
        assert_eq!(run(&["-hh"]), Action::Help);
        assert_eq!(
            run(&["-hx"]),
            Action::Error("argument -h/--help: ignored explicit argument 'x'".to_owned())
        );
        assert_eq!(run(&[]), ok(None, None));
    }
}
