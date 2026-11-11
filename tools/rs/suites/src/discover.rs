//! The suites, as run_suites.py's `discover()` finds them: each tracked test file under a `tests` folder in studio/
//! whose header names its command. File reads are passed in ([`SuiteFiles`]), so the logic is pure.
//!
//! Lifted from the whichsuites crate's `discover` (branch b4-62-which), which ports the same Python; once both crates
//! are on main, one of them owns discovery and the other uses it.

use crate::consts::{
    AND_THEN, BUNDLE_RUNNER, HEADER_LINES, LATE_COMMAND, PY_EXT, SH_EXT, STUDIO, SUITE_EXTS, TESTS_SEGMENT,
};
use crate::error::Error;
use crate::patterns::Patterns;
use crate::py::re::{findall0, findall1, group, sub, sub_first};
use crate::py::text::{rstrip, split_whitespace, splitlines, strip};
use crate::template::fill;

/// A header line's continuation mark.
const CONTINUATION: char = '\\';
/// The folder separator in a git path.
const PATH_SEPARATOR: char = '/';

/// One suite: its name and its command.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Suite {
    /// The path under studio/ of the script its command runs last (`suite_name`).
    pub name: String,
    /// Its command, run from the repo root under `sh -c`.
    pub cmd: String,
}

/// What discovery reads.
pub trait SuiteFiles {
    /// A file's text as `open(path, errors="replace").read()` gives it (repo-relative path).
    ///
    /// # Errors
    /// When the file can't be read.
    fn read(&self, path: &str) -> Result<String, Error>;
    /// Whether `path` exists (`os.path.exists`).
    fn exists(&self, path: &str) -> bool;
}

/// The test files among `git ls-files -- studio`'s lines (`test_files`).
pub fn test_files(listed: &[String]) -> Vec<String> {
    listed
        .iter()
        .filter(|p| SUITE_EXTS.iter().any(|e| p.ends_with(e)))
        .filter(|p| {
            let segments: Vec<&str> = p.split(PATH_SEPARATOR).collect();
            segments[..segments.len().saturating_sub(1)].contains(&TESTS_SEGMENT)
        })
        .cloned()
        .collect()
}

/// The header command a line names, if any (`command_match`'s group 1).
fn command_match<'t>(p: &Patterns, path: &str, line: &'t str) -> Option<&'t str> {
    let caps = p
        .comment_command
        .captures(line)
        .or_else(|| {
            if path.ends_with(PY_EXT) {
                p.docstring_command.captures(line)
            } else {
                None
            }
        })
        .or_else(|| p.inline_command.captures(line))?;
    caps.get(1).map(|m| m.as_str())
}

/// The command a header names, with its continuations joined (`header_command`).
pub fn header_command(p: &Patterns, path: &str, text: &str) -> Option<String> {
    let lines: Vec<&str> = splitlines(text).into_iter().take(HEADER_LINES).collect();
    for (i, line) in lines.iter().enumerate() {
        let Some(found) = command_match(p, path, line) else {
            continue;
        };
        let mut parts = vec![rstrip(found).to_owned()];
        let mut j = i;
        while parts.last().is_some_and(|last| last.ends_with(CONTINUATION)) && j + 1 < lines.len() {
            j += 1;
            if let Some(last) = parts.last_mut() {
                last.pop();
            }
            parts.push(rstrip(&sub_first(&p.continuation_prefix, lines[j], "")).to_owned());
        }
        return Some(split_whitespace(&parts.join(" ")).join(" "));
    }
    None
}

/// `(line number, text)` of the lines past [`HEADER_LINES`] that match the header command pattern, a placeholder
/// usage line aside (`late_commands`): run_suites would not see such a command, so the file would silently not run.
pub fn late_commands(p: &Patterns, path: &str, text: &str) -> Vec<(usize, String)> {
    splitlines(text)
        .into_iter()
        .enumerate()
        .skip(HEADER_LINES)
        .filter(|(_, line)| command_match(p, path, line).is_some_and(|cmd| !p.placeholder.is_match(cmd)))
        .map(|(i, line)| (i + 1, strip(line).to_owned()))
        .collect()
}

/// One FAIL line per test file whose run command sits past [`HEADER_LINES`] (`late_command_problems`).
///
/// # Errors
/// When a test file can't be read.
pub fn late_command_problems(p: &Patterns, tests: &[String], files: &dyn SuiteFiles) -> Result<Vec<String>, Error> {
    let mut sorted: Vec<&String> = tests.iter().collect();
    sorted.sort();
    let mut out = Vec::new();
    let header = HEADER_LINES.to_string();
    for path in sorted {
        for (n, text) in late_commands(p, path, &files.read(path)?) {
            let n = n.to_string();
            out.push(fill(
                LATE_COMMAND,
                &[("path", path), ("line", &n), ("header", &header), ("text", &text)],
            ));
        }
    }
    Ok(out)
}

/// A suite's name: the path under studio/ of the script its command runs last (`suite_name`).
pub fn suite_name(p: &Patterns, cmd: &str) -> String {
    let last = cmd.rsplit(AND_THEN).next().unwrap_or_default();
    let mut scripts = findall0(&p.script, last);
    if scripts.is_empty() {
        scripts = findall0(&p.script, cmd);
    }
    match scripts.into_iter().find(|s| *s != BUNDLE_RUNNER) {
        Some(script) => script.get(STUDIO.len() + 1..).unwrap_or_default().to_owned(),
        None => cmd.to_owned(),
    }
}

/// The suites in path order (`discover`).
///
/// # Errors
/// When a test file or a shell script a command runs can't be read.
pub fn discover(p: &Patterns, tests: &[String], files: &dyn SuiteFiles) -> Result<Vec<Suite>, Error> {
    let mut sorted: Vec<&String> = tests.iter().collect();
    sorted.sort();
    let mut commands: Vec<String> = Vec::new();
    for path in sorted {
        let text = files.read(path)?;
        if let Some(cmd) = header_command(p, path, &text)
            && !p.placeholder.is_match(&cmd)
        {
            let cmd = sub(&p.optional_args, &cmd, "");
            if !commands.contains(&cmd) {
                commands.push(cmd);
            }
        }
    }
    let mut scripts_run: Vec<&str> = commands
        .iter()
        .flat_map(|c| findall0(&p.script, c))
        .filter(|s| s.ends_with(SH_EXT))
        .collect();
    scripts_run.sort_unstable();
    scripts_run.dedup();
    let mut wrapped: Vec<String> = Vec::new();
    for sh in scripts_run {
        if files.exists(sh) {
            let text = files.read(sh)?;
            wrapped.extend(findall1(&p.wrapped_luau, &text).into_iter().map(str::to_owned));
        }
    }
    let mut suites = Vec::new();
    for cmd in &commands {
        if let Some(plain) = p.plain_luau.captures(cmd)
            && wrapped.iter().any(|w| w == group(&plain, 1))
        {
            continue;
        }
        suites.push(Suite {
            name: suite_name(p, cmd),
            cmd: cmd.clone(),
        });
    }
    Ok(suites)
}

/// The suites a run selects (`main`'s filter): every suite whose name holds an `--only` pick (all when there is none)
/// and no `--skip` pick.
pub fn select<'s>(suites: &'s [Suite], only: &[String], skip: &[String]) -> Vec<&'s Suite> {
    suites
        .iter()
        .filter(|s| only.is_empty() || only.iter().any(|o| s.name.contains(o.as_str())))
        .filter(|s| !skip.iter().any(|k| s.name.contains(k.as_str())))
        .collect()
}

#[cfg(test)]
mod tests {
    use std::collections::BTreeMap;

    use super::*;

    struct Files(BTreeMap<&'static str, &'static str>);

    impl SuiteFiles for Files {
        fn read(&self, path: &str) -> Result<String, Error> {
            self.0
                .get(path)
                .map(|t| (*t).to_owned())
                .ok_or_else(|| Error::Read(path.to_owned(), "missing".to_owned()))
        }
        fn exists(&self, path: &str) -> bool {
            self.0.contains_key(path)
        }
    }

    #[test]
    fn discovers_names_commands_and_wrapped_tests() {
        let p = Patterns::new().unwrap();
        let files = Files(BTreeMap::from([
            ("studio/a/tests/one.luau", "-- luau studio/a/tests/one.luau\n"),
            ("studio/a/tests/two.luau", "-- luau studio/a/tests/two.luau\n"),
            (
                "studio/a/tests/run.sh",
                "# sh studio/a/tests/run.sh [args]\nluau studio/a/tests/two.luau\n",
            ),
            (
                "studio/a/tests/b.py",
                "\"\"\"x\n    python3 studio/gates/luau_bundle.py studio/a/tests/one.luau \\\n      kit\n\"\"\"\n",
            ),
            ("studio/a/tests/usage.py", "# python3 studio/a/tests/usage.py <test>\n"),
        ]));
        let tests: Vec<String> = files.0.keys().map(|k| (*k).to_owned()).collect();
        let found = discover(&p, &test_files(&tests), &files).unwrap();
        let pairs: Vec<(&str, &str)> = found.iter().map(|s| (s.name.as_str(), s.cmd.as_str())).collect();
        assert_eq!(
            pairs,
            [
                (
                    "a/tests/one.luau",
                    "python3 studio/gates/luau_bundle.py studio/a/tests/one.luau kit"
                ),
                ("a/tests/one.luau", "luau studio/a/tests/one.luau"),
                ("a/tests/run.sh", "sh studio/a/tests/run.sh"),
            ]
        );
        let only = vec!["one".to_owned()];
        let skip = vec!["bundle".to_owned()];
        assert_eq!(select(&found, &only, &[]).len(), 2);
        assert_eq!(select(&found, &[], &skip).len(), 3);
    }

    #[test]
    fn test_files_need_a_tests_folder() {
        let listed = vec![
            "studio/a/tests/x.luau".to_owned(),
            "studio/a/x.luau".to_owned(),
            "studio/tests.luau".to_owned(),
            "studio/a/tests/x.json".to_owned(),
        ];
        assert_eq!(test_files(&listed), ["studio/a/tests/x.luau"]);
    }

    #[test]
    fn late_commands_are_found_past_the_header() {
        let p = Patterns::new().unwrap();
        let mut text = "\n".repeat(HEADER_LINES);
        text.push_str("-- luau studio/x/tests/late.luau  \n-- luau studio/x/tests/<test>\n");
        assert_eq!(
            late_commands(&p, "studio/x/tests/late.luau", &text),
            [(HEADER_LINES + 1, "-- luau studio/x/tests/late.luau".to_owned())]
        );
        let held = format!(
            "-- luau studio/x/tests/held.luau\n{}",
            "-- filler\n".repeat(HEADER_LINES)
        );
        assert!(late_commands(&p, "studio/x/tests/held.luau", &held).is_empty());
        let usage = format!(
            "{}    python3 studio/gates/x.py <test>\n",
            "-- filler\n".repeat(HEADER_LINES)
        );
        assert!(late_commands(&p, "studio/x/tests/usage.py", &usage).is_empty());
    }
}
