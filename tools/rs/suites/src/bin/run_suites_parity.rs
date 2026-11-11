//! The parity harness's binary (`suites::parity`), run from inside the repo it compares in:
//!
//! ```text
//! run_suites_parity cases <case file> <run_suites binary> <scratch folder>
//! run_suites_parity manifest <out>
//! run_suites_parity replay <run_suites binary> <scratch folder> <args file> <sha>...
//! run_suites_parity uncacheable <manifest>
//! ```

use std::path::Path;

use suites::parity::{list_uncacheable, parse_cases, run_cases, run_replay, write_manifest};
use suites::repo::root_of;

/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;
/// The usage text.
const USAGE: &str = "usage: run_suites_parity cases <case file> <run_suites binary> <scratch folder>\n       \
                     run_suites_parity manifest <out>\n       \
                     run_suites_parity replay <run_suites binary> <scratch folder> <args file> <sha>...\n       \
                     run_suites_parity uncacheable <manifest>";

fn main() {
    let argv: Vec<String> = std::env::args().skip(1).collect();
    std::process::exit(run(&argv));
}

fn fail(why: &str, code: i32) -> i32 {
    eprintln!("run_suites_parity: {why}");
    code
}

fn run(argv: &[String]) -> i32 {
    let root = match std::env::current_dir()
        .map_err(|e| e.to_string())
        .and_then(|d| root_of(&d).map_err(|e| e.to_string()))
    {
        Ok(root) => root,
        Err(why) => return fail(&why, 1),
    };
    match argv {
        [cmd, file, rust, scratch] if cmd == "cases" => {
            let cases = match std::fs::read_to_string(file)
                .map_err(|e| e.to_string())
                .and_then(|t| parse_cases(&t))
            {
                Ok(cases) => cases,
                Err(why) => return fail(&why, USAGE_EXIT),
            };
            let rust = std::path::absolute(rust).unwrap_or_else(|_| Path::new(rust).to_path_buf());
            run_cases(&cases, &root, &rust, Path::new(scratch))
        }
        [cmd, out] if cmd == "manifest" => match write_manifest(&root, Path::new(out)) {
            Ok(count) => {
                println!("manifest: {count} suites written to {out}");
                0
            }
            Err(why) => fail(&why, 1),
        },
        [cmd, rust, scratch, args, shas @ ..] if cmd == "replay" && !shas.is_empty() => {
            let args: Vec<String> = match std::fs::read_to_string(args) {
                Ok(text) => text.split_whitespace().map(str::to_owned).collect(),
                Err(why) => return fail(&why.to_string(), USAGE_EXIT),
            };
            let rust = std::path::absolute(rust).unwrap_or_else(|_| Path::new(rust).to_path_buf());
            run_replay(&root, &rust, Path::new(scratch), &args, shas)
        }
        [cmd, manifest] if cmd == "uncacheable" => {
            list_uncacheable(&root, Path::new(manifest)).unwrap_or_else(|why| fail(&why, 1))
        }
        _ => fail(USAGE, USAGE_EXIT),
    }
}
