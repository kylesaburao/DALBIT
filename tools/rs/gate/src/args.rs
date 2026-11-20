//! The command line, parsed as Python's argparse parser parses it: the options below, unique prefixes accepted
//! (`--self` is `--self-test`) except for [`CHECK_NEW`], which matches
//! only in full (so `--check` stays an unrecognized argument), `--opt=value` and `--opt value`, unknown arguments
//! collected and reported together, and argparse's usage, help and `prog: error: message` text (exit 2), wrapped at
//! its default 80 columns.

/// The options, in argparse's order: `(long name, metavar when it takes a value, help)`.
const OPTIONS: [(&str, Option<&str>, &str); 7] = [
    ("--help", None, "show this help message and exit"),
    (
        "--self-test",
        None,
        "test the counters, the ratchet and the strict check on fixtures",
    ),
    (
        "--per-file",
        None,
        "analyze each file in its own luau-lsp process instead of in batches (same counts, slower)",
    ),
    (
        "--dump-analyze",
        Some("OUT_JSON"),
        "write each file's analyze record and too-complex flag to OUT_JSON and exit; writes nothing else (no \
         ratchet)",
    ),
    ("--full", None, "measure every file, reading and writing no cache"),
    (CHECK_NEW, None, "the plain run, by its older name"),
    (
        BASE,
        Some("REV"),
        "compare with REV's counts instead of the merge-base of HEAD and origin/main",
    ),
];
/// The base commit's option.
pub const BASE: &str = "--base";
/// The analyze dump's option.
const DUMP_ANALYZE: &str = "--dump-analyze";
/// The check-only option for new files, matched only when written in full.
pub const CHECK_NEW: &str = "--check-new";
/// The options no prefix of their name selects.
const EXACT_ONLY: [&str; 1] = [CHECK_NEW];
/// The short form of `--help`.
const SHORT_HELP: &str = "-h";
/// The parser's description.
const DESCRIPTION: &str = "The code-quality ratchet (see the crate docs, tools/rs/gate/src/lib.rs).";
/// argparse's width: `COLUMNS` (80 when unset and not a terminal) minus 2.
const WIDTH: usize = 78;
/// argparse's `max_help_position`.
const HELP_POSITION: usize = 24;
/// argparse's indent for an option line.
const INDENT: usize = 2;
/// The usage line's prefix.
const USAGE: &str = "usage: ";
/// The exit code of a usage error.
pub const USAGE_EXIT: i32 = 2;

/// The parsed options.
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct Args {
    /// `--self-test`.
    pub self_test: bool,
    /// `--per-file`.
    pub per_file: bool,
    /// `--dump-analyze OUT_JSON`.
    pub dump_analyze: Option<String>,
    /// `--full`.
    pub full: bool,
    /// `--check-new`.
    pub check_new: bool,
    /// `--base REV`.
    pub base: Option<String>,
}

/// What the command line asks.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Parsed {
    /// Run with these options.
    Run(Args),
    /// Print this help on stdout and exit 0.
    Help(String),
    /// Print this on stderr and exit [`USAGE_EXIT`].
    Error(String),
}

/// argparse's usage text (with its `usage: ` prefix and a newline).
pub fn usage(prog: &str) -> String {
    let parts: Vec<String> = std::iter::once(format!("[{SHORT_HELP}]"))
        .chain(OPTIONS[1..].iter().map(|(name, metavar, _)| match metavar {
            Some(m) => format!("[{name} {m}]"),
            None => format!("[{name}]"),
        }))
        .collect();
    let flat = format!("{prog} {}", parts.join(" "));
    if USAGE.len() + flat.len() <= WIDTH {
        return format!("{USAGE}{flat}\n");
    }
    let indent = " ".repeat(USAGE.len() + prog.len() + 1);
    let mut lines: Vec<String> = Vec::new();
    let mut line: Vec<&str> = Vec::new();
    let mut line_len = USAGE.len() - 1;
    for part in std::iter::once(prog).chain(parts.iter().map(String::as_str)) {
        if line_len + 1 + part.len() > WIDTH && !line.is_empty() {
            lines.push(format!("{indent}{}", line.join(" ")));
            line.clear();
            line_len = indent.len() - 1;
        }
        line.push(part);
        line_len += part.len() + 1;
    }
    if !line.is_empty() {
        lines.push(format!("{indent}{}", line.join(" ")));
    }
    if let Some(first) = lines.first_mut() {
        *first = first[indent.len()..].to_owned();
    }
    format!("{USAGE}{}\n", lines.join("\n"))
}

/// Greedy word wrap (Python's `textwrap.wrap`).
fn wrap(text: &str, width: usize) -> Vec<String> {
    let mut lines = Vec::new();
    let mut line = String::new();
    for word in text.split_whitespace() {
        if !line.is_empty() && line.len() + 1 + word.len() > width {
            lines.push(std::mem::take(&mut line));
        }
        if !line.is_empty() {
            line.push(' ');
        }
        line.push_str(word);
    }
    if !line.is_empty() {
        lines.push(line);
    }
    lines
}

/// argparse's help text.
pub fn help(prog: &str) -> String {
    let mut out = format!("{}\n{DESCRIPTION}\n\noptional arguments:\n", usage(prog));
    let help_width = WIDTH - HELP_POSITION;
    for (i, (name, metavar, text)) in OPTIONS.iter().enumerate() {
        let invocation = match (i, metavar) {
            (0, _) => format!("{SHORT_HELP}, {name}"),
            (_, Some(m)) => format!("{name} {m}"),
            _ => (*name).to_owned(),
        };
        let lines = wrap(text, help_width);
        let pad = " ".repeat(HELP_POSITION);
        if invocation.len() <= HELP_POSITION - INDENT * 2 {
            out.push_str(&format!(
                "{}{invocation:<width$}",
                " ".repeat(INDENT),
                width = HELP_POSITION - INDENT
            ));
        } else {
            out.push_str(&format!("{}{invocation}\n{pad}", " ".repeat(INDENT)));
        }
        out.push_str(&lines.join(&format!("\n{pad}")));
        out.push('\n');
    }
    out
}

/// A usage error's full stderr text.
pub fn error(prog: &str, message: &str) -> String {
    format!("{}{prog}: error: {message}\n", usage(prog))
}

/// The long option `word` names: exact, or the one option outside [`EXACT_ONLY`] it is a prefix of.
fn option(word: &str) -> Result<Option<usize>, String> {
    if let Some(i) = OPTIONS.iter().position(|(name, _, _)| *name == word) {
        return Ok(Some(i));
    }
    let matches: Vec<usize> = (0..OPTIONS.len())
        .filter(|&i| !EXACT_ONLY.contains(&OPTIONS[i].0) && OPTIONS[i].0.starts_with(word))
        .collect();
    match matches.as_slice() {
        [] => Ok(None),
        [one] => Ok(Some(*one)),
        many => {
            let names: Vec<&str> = many.iter().map(|&i| OPTIONS[i].0).collect();
            Err(format!("ambiguous option: {word} could match {}", names.join(", ")))
        }
    }
}

/// Parses the arguments after the program name.
pub fn parse(prog: &str, argv: &[String]) -> Parsed {
    let mut args = Args::default();
    let mut extras: Vec<String> = Vec::new();
    let mut i = 0;
    while i < argv.len() {
        let arg = &argv[i];
        i += 1;
        if arg == "--" {
            extras.extend(argv[i..].iter().cloned());
            break;
        }
        if arg == SHORT_HELP {
            return Parsed::Help(help(prog));
        }
        if !arg.starts_with("--") {
            extras.push(arg.clone());
            continue;
        }
        let (word, value) = match arg.split_once('=') {
            Some((w, v)) => (w, Some(v.to_owned())),
            None => (arg.as_str(), None),
        };
        let index = match option(word) {
            Ok(Some(index)) => index,
            Ok(None) => {
                extras.push(arg.clone());
                continue;
            }
            Err(message) => return Parsed::Error(error(prog, &message)),
        };
        let (name, metavar, _) = OPTIONS[index];
        if metavar.is_some() {
            let value = match value {
                Some(v) => v,
                None => match argv.get(i).filter(|v| !v.starts_with('-') || v.as_str() == "-") {
                    Some(v) => {
                        i += 1;
                        v.clone()
                    }
                    None => return Parsed::Error(error(prog, &format!("argument {name}: expected one argument"))),
                },
            };
            if name == DUMP_ANALYZE {
                args.dump_analyze = Some(value);
            } else {
                args.base = Some(value);
            }
            continue;
        }
        if let Some(v) = value {
            return Parsed::Error(error(
                prog,
                &format!("argument {name}: ignored explicit argument '{v}'"),
            ));
        }
        match name {
            "--help" => return Parsed::Help(help(prog)),
            "--self-test" => args.self_test = true,
            "--per-file" => args.per_file = true,
            "--full" => args.full = true,
            _ => args.check_new = true,
        }
    }
    if !extras.is_empty() {
        return Parsed::Error(error(prog, &format!("unrecognized arguments: {}", extras.join(" "))));
    }
    Parsed::Run(args)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn run(argv: &[&str]) -> Parsed {
        parse(
            "code_quality",
            &argv.iter().map(|s| (*s).to_owned()).collect::<Vec<_>>(),
        )
    }

    #[test]
    fn usage_wraps_like_argparse() {
        assert_eq!(
            usage("code_quality_test.py"),
            "usage: code_quality_test.py [-h] [--self-test] [--per-file]\n                            \
             [--dump-analyze OUT_JSON] [--full] [--check-new]\n                            [--base REV]\n"
        );
    }

    #[test]
    fn help_matches_argparse_layout() {
        let text = help("code_quality_test.py");
        assert!(text.contains(
            "  --base REV            compare with REV's counts instead of the merge-base of\n                        HEAD and origin/main\n"
        ));
        assert!(text.contains("  --dump-analyze OUT_JSON\n                        write each file's analyze record"));
    }

    #[test]
    fn prefixes_and_values() {
        let want = Args {
            self_test: true,
            dump_analyze: Some("x.json".into()),
            base: Some("abc123".into()),
            ..Args::default()
        };
        assert_eq!(run(&["--self", "--dump=x.json", "--base", "abc123"]), Parsed::Run(want));
        assert!(
            matches!(run(&["--rebaseline"]), Parsed::Error(e) if e.ends_with("error: unrecognized arguments: --rebaseline\n"))
        );
        assert!(
            matches!(run(&["--allow-raise"]), Parsed::Error(e) if e.ends_with("error: unrecognized arguments: --allow-raise\n"))
        );
        assert!(
            matches!(run(&["--dump-analyze"]), Parsed::Error(e) if e.ends_with("argument --dump-analyze: expected one argument\n"))
        );
        assert!(
            matches!(run(&["--bogus", "x"]), Parsed::Error(e) if e.ends_with("error: unrecognized arguments: --bogus x\n"))
        );
        assert!(matches!(run(&["--full=1"]), Parsed::Error(e) if e.ends_with("ignored explicit argument '1'\n")));
    }

    #[test]
    fn check_new_matches_only_in_full() {
        let want = Args {
            check_new: true,
            ..Args::default()
        };
        assert_eq!(run(&[CHECK_NEW]), Parsed::Run(want));
        for prefix in ["--check", "--check-n", "--c"] {
            assert!(
                matches!(run(&[prefix]), Parsed::Error(e) if e.ends_with(&format!("error: unrecognized arguments: {prefix}\n"))),
                "{prefix}"
            );
        }
        assert_eq!(
            run(&["--full"]),
            Parsed::Run(Args {
                full: true,
                ..Args::default()
            })
        );
    }
}
