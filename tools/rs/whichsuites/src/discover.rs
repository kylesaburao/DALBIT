//! The suites, as run_suites.py `discover()` finds them: each tracked test file under a `tests` folder in studio/
//! whose header names its command. The file reads are passed in, so the logic is pure.

use crate::consts::{BUNDLE_RUNNER, PY_EXT, SH_EXT};
use crate::error::Error;
use crate::patterns::Patterns;
use crate::py::re::{findall0, findall1, group, sub_first};
use crate::py::text::{rstrip, split_whitespace, splitlines, strip};

/// The folder suites live under (`STUDIO`, studio/gates/run_suites.py:69).
pub const STUDIO: &str = "studio";
/// The folder segment that marks a test (`TESTS_SEGMENT`, studio/gates/run_suites.py:70).
const TESTS_SEGMENT: &str = "tests";
/// A suite's file extensions (`SUITE_EXTS`, studio/gates/run_suites.py:71).
const SUITE_EXTS: [&str; 3] = [".luau", ".sh", ".py"];
/// The header's length in lines (`HEADER_LINES`, studio/gates/run_suites.py:72).
pub const HEADER_LINES: usize = 60;
/// What joins commands in a suite's command line.
const AND_THEN: &str = "&&";
/// A header line's continuation mark.
const CONTINUATION: char = '\\';

/// What discovery reads.
pub trait SuiteFiles {
    /// A test file's text as `open(path, errors="replace").read()` gives it; an error stops the run.
    fn read(&self, path: &str) -> Result<String, Error>;
    /// Whether `path` exists (`os.path.exists`).
    fn exists(&self, path: &str) -> bool;
}

/// The test files of `git ls-files -- studio`'s lines (`test_files`).
pub fn test_files(listed: &[&str]) -> Vec<String> {
    listed
        .iter()
        .filter(|p| SUITE_EXTS.iter().any(|e| p.ends_with(e)))
        .filter(|p| {
            let segments: Vec<&str> = p.split('/').collect();
            segments[..segments.len().saturating_sub(1)].contains(&TESTS_SEGMENT)
        })
        .map(|p| (*p).to_owned())
        .collect()
}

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
/// usage line aside (run_suites.py `late_commands`): run_suites would not see such a command, so the file would
/// silently not run.
pub fn late_commands(p: &Patterns, path: &str, text: &str) -> Vec<(usize, String)> {
    splitlines(text)
        .into_iter()
        .enumerate()
        .skip(HEADER_LINES)
        .filter(|(_, line)| command_match(p, path, line).is_some_and(|cmd| !p.placeholder.is_match(cmd)))
        .map(|(i, line)| (i + 1, strip(line).to_owned()))
        .collect()
}

/// A suite's name: the path under studio/ of the script its command runs last (`suite_name`).
pub fn suite_name(p: &Patterns, cmd: &str) -> String {
    let last = cmd.rsplit(AND_THEN).next().unwrap_or_default();
    let mut scripts = findall0(&p.script, last);
    if scripts.is_empty() {
        scripts = findall0(&p.script, cmd);
    }
    match scripts.into_iter().find(|s| *s != BUNDLE_RUNNER) {
        Some(script) => script[STUDIO.len() + 1..].to_owned(),
        None => cmd.to_owned(),
    }
}

/// [(name, command)] in path order (`discover`).
pub fn discover(p: &Patterns, files: &[String], reader: &dyn SuiteFiles) -> Result<Vec<(String, String)>, Error> {
    let mut sorted: Vec<&String> = files.iter().collect();
    sorted.sort();
    let mut commands: Vec<String> = Vec::new();
    for path in sorted {
        let text = reader.read(path)?;
        if let Some(cmd) = header_command(p, path, &text)
            && !p.placeholder.is_match(&cmd)
        {
            let cmd = crate::py::re::sub(&p.optional_args, &cmd, "");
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
        if reader.exists(sh) {
            let text = reader.read(sh)?;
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
        suites.push((suite_name(p, cmd), cmd.clone()));
    }
    Ok(suites)
}

#[cfg(test)]
mod tests {
    use std::collections::BTreeMap;

    use super::*;

    struct Files(BTreeMap<&'static str, &'static str>);

    impl SuiteFiles for Files {
        fn read(&self, path: &str) -> Result<String, Error> {
            self.0.get(path).map(|t| (*t).to_owned()).ok_or_else(|| Error::Io {
                what: path.to_owned(),
                source: std::io::ErrorKind::NotFound.into(),
            })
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
        let listed: Vec<&str> = files.0.keys().copied().collect();
        let found = discover(&p, &test_files(&listed), &files).unwrap();
        let pairs: Vec<(&str, &str)> = found.iter().map(|(n, c)| (n.as_str(), c.as_str())).collect();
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
            "{}    python3 studio/x/tests/usage.py <test>\n",
            "-- filler\n".repeat(HEADER_LINES)
        );
        assert!(late_commands(&p, "studio/x/tests/usage.py", &usage).is_empty());
    }

    #[test]
    fn test_files_need_a_tests_folder() {
        let listed = [
            "studio/a/tests/x.luau",
            "studio/a/x.luau",
            "studio/tests.luau",
            "studio/a/tests/x.json",
        ];
        assert_eq!(test_files(&listed), ["studio/a/tests/x.luau"]);
    }
}
