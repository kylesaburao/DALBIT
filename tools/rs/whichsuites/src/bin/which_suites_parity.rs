//! The `which_suites_parity` binary: replays the parity cases on a reference build of `which_suites` and on the one
//! beside this binary, at the current sha (`whichsuites::parity`), to prove a change to what the tool selects. A long
//! run: start it in the background with a log. From the repo root:
//!     tools/rs/target/release/which_suites_parity --reference <which_suites build> [--commits N] [--scratch DIR]
//! It prints one line per case (`SAME`, or `DIFF` with the stdout lines only one build printed), then the counts, the
//! first difference and the times, and exits 0 when every case is byte-identical, 1 when one differs, 2 on a bad
//! command line and 3 when the harness fails.

use std::io;
use std::path::PathBuf;
use std::process;

use whichsuites::parity::{COMMIT_CASES, Config, TOOL_NAME, run};

/// The exit code when a case differs.
const EXIT_DIFFERENT: i32 = 1;
/// The exit code of a bad command line.
const EXIT_USAGE: i32 = 2;
/// The exit code when the harness itself fails.
const EXIT_FAILED: i32 = 3;
/// The scratch folder's name under the temp dir, before the pid.
const SCRATCH_PREFIX: &str = "which_suites_parity_";
/// The usage line.
const USAGE: &str = "usage: which_suites_parity --reference <which_suites build> [--commits N] [--scratch DIR]";

/// The parsed command line.
struct Parsed {
    reference: PathBuf,
    commits: usize,
    scratch: Option<PathBuf>,
}

fn parse(args: &[String]) -> Result<Parsed, String> {
    let mut commits = COMMIT_CASES;
    let mut scratch = None;
    let mut reference = None;
    let mut it = args.iter();
    while let Some(arg) = it.next() {
        match arg.as_str() {
            "--commits" => {
                let value = it.next().ok_or("--commits needs a number")?;
                commits = value.parse().map_err(|_| format!("--commits {value}: not a number"))?;
            }
            "--scratch" => scratch = Some(PathBuf::from(it.next().ok_or("--scratch needs a folder")?)),
            "--reference" => reference = Some(PathBuf::from(it.next().ok_or("--reference needs a build")?)),
            other => return Err(format!("unknown argument {other}")),
        }
    }
    let reference = reference.ok_or("--reference is required")?;
    Ok(Parsed {
        reference,
        commits,
        scratch,
    })
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let parsed = match parse(&args) {
        Ok(parsed) => parsed,
        Err(reason) => {
            eprintln!("{USAGE}\nwhich_suites_parity: {reason}");
            process::exit(EXIT_USAGE);
        }
    };
    let setup = std::env::current_exe()
        .and_then(|exe| Ok((exe, std::env::current_dir()?, std::path::absolute(&parsed.reference)?)));
    let (exe, cwd, reference) = match setup {
        Ok(found) => found,
        Err(error) => {
            eprintln!("which_suites_parity: {error}");
            process::exit(EXIT_FAILED);
        }
    };
    let repo = match whichsuites::git::toplevel(&cwd) {
        Ok(repo) => repo,
        Err(error) => {
            eprintln!("which_suites_parity: {error}");
            process::exit(EXIT_FAILED);
        }
    };
    let config = Config {
        repo,
        reference,
        current: exe.with_file_name(TOOL_NAME),
        scratch: parsed
            .scratch
            .unwrap_or_else(|| std::env::temp_dir().join(format!("{SCRATCH_PREFIX}{}", process::id()))),
        commits: parsed.commits,
    };
    let code = match run(&config, &mut io::stdout()) {
        Ok(results) if results.iter().all(|r| r.difference.is_none()) => 0,
        Ok(_) => EXIT_DIFFERENT,
        Err(error) => {
            eprintln!("which_suites_parity: {error}");
            EXIT_FAILED
        }
    };
    process::exit(code);
}
