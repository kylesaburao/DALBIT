//! Which suites are never cached (the director's condition (c), 2026-11-11): a suite whose closure reads the time,
//! unseeded randomness, the network, git's state or an external tool, or reads a folder's whole subtree, always runs.
//! The scan reads the code of the closure's code files, comments and docstrings left out ([`code_only`]; a comment
//! that names `os.clock()` reads no clock), the shared test infrastructure aside (the runner's own lock and temp-folder
//! code doesn't reach a suite's verdict), and the named lists override it where it misses or is wrong.
//! Pure: the texts are passed in. Each file is read once per run into its [`Marks`] (which rules it flags and which
//! it clears), and a suite's verdict combines its files' marks.

use regex::Regex;

/// The code files the scan reads, by extension.
pub const SCANNED_EXTS: [&str; 3] = [".luau", ".py", ".sh"];

/// Suites never cached whatever the scan finds, with the reason.
pub const FORCE_UNCACHEABLE: &[(&str, &str)] = &[
    (
        "gates/tests/code_quality_test.py",
        "the gate runs luau-lsp, selene and stylua against its baseline",
    ),
    (
        "gates/tests/code_quality_crash_test.py",
        "it runs the gate's external tools",
    ),
];
/// Suites cached although the scan flags them, with the reason the flag is wrong.
pub const FORCE_CACHEABLE: &[(&str, &str)] = &[];

/// One rule: its reason, the pattern that flags a text, and the pattern that clears the flag when any closure file
/// matches it (a seed), if any.
struct Rule {
    reason: &'static str,
    flags: Regex,
    clears: Option<Regex>,
}

/// The rules' texts: reason, flagging pattern, clearing pattern.
const RULES: [(&str, &str, Option<&str>); 7] = [
    (
        "reads the time",
        r"\bos\.time\(\s*\)|\bos\.clock\(|\btick\(\)|\bos\.date\([^,)]*\)|\btime\.time\(|\btime\.monotonic|\btime\.perf_counter|\bdatetime\.(?:datetime\.)?(?:now|today|utcnow)\(|\bdate\.today\(|\bDateTime\.now\(|GetServerTimeNow\(|\$\(date\b",
        None,
    ),
    (
        "uses Luau randomness without a seed",
        r"\bmath\.random\(",
        Some(r"\bmath\.randomseed\("),
    ),
    ("makes an unseeded Random", r"\bRandom\.new\(\s*\)", None),
    (
        "uses Python randomness without a seed",
        r"(?m)^\s*(?:import\s+random\b|from\s+random\s+import\b)",
        Some(r"\brandom\.seed\(|\bRandom\(\s*[^)\s]"),
    ),
    (
        "reads entropy",
        r"\buuid\b|\bsecrets\b|\bos\.urandom\(|\$RANDOM\b|GenerateGUID",
        None,
    ),
    (
        "uses the network",
        r"\burllib\b|\bhttp\.client\b|\bimport\s+requests\b|\bsocket\b|HttpService:(?:GetAsync|PostAsync|RequestAsync)|\bcurl\s|\bwget\s",
        None,
    ),
    (
        "runs git or an external tool",
        r#"\bgit\s+(?:show|diff|log|ls-files|rev-parse|status|cat-file|grep)\b|\[\s*["']git["']|\bluau-lsp\b|\brojo\s+(?:sourcemap|build|serve)\b|\bselene\b|\bstylua\b|\bcargo\s"#,
        None,
    ),
];

/// The comments a file's language has, removed before the rules are applied: Luau block and line comments, Python
/// docstrings and line comments, shell line comments.
const LUAU_COMMENTS: &str = r"--\[\[[\s\S]*?\]\]|--\[=\[[\s\S]*?\]=\]|--\[==\[[\s\S]*?\]==\]|--[^\n]*";
const PY_COMMENTS: &str = r#""{3}[\s\S]*?"{3}|'{3}[\s\S]*?'{3}|#[^\n]*"#;
const SH_COMMENTS: &str = r"(?m)(?:^|[ \t])#[^\n]*";
/// The Luau extension.
const LUAU_EXT: &str = ".luau";
/// The Python extension.
const PY_EXT: &str = ".py";

/// The compiled rules.
pub struct Scanner {
    rules: Vec<Rule>,
    luau_comments: Regex,
    py_comments: Regex,
    sh_comments: Regex,
}

impl Scanner {
    /// Compiles the rules.
    ///
    /// # Errors
    /// Never for these texts; a regex error would be a bug in a constant.
    pub fn new() -> Result<Self, regex::Error> {
        let rules = RULES
            .iter()
            .map(|(reason, flags, clears)| {
                Ok(Rule {
                    reason,
                    flags: Regex::new(flags)?,
                    clears: clears.map(Regex::new).transpose()?,
                })
            })
            .collect::<Result<_, regex::Error>>()?;
        Ok(Self {
            rules,
            luau_comments: Regex::new(LUAU_COMMENTS)?,
            py_comments: Regex::new(PY_COMMENTS)?,
            sh_comments: Regex::new(SH_COMMENTS)?,
        })
    }

    /// The code of a file at `path`, its comments (and Python's docstrings) removed.
    pub fn code_only(&self, path: &str, text: &str) -> String {
        let comments = if path.ends_with(LUAU_EXT) {
            &self.luau_comments
        } else if path.ends_with(PY_EXT) {
            &self.py_comments
        } else {
            &self.sh_comments
        };
        comments.replace_all(text, "").into_owned()
    }

    /// The rules the code of the file at `path` flags and clears.
    pub fn marks(&self, path: &str, text: &str) -> Marks {
        let text = self.code_only(path, text);
        let text = text.as_str();
        let mut marks = Marks::default();
        for (i, rule) in self.rules.iter().enumerate() {
            if rule.flags.is_match(text) {
                marks.flags |= 1 << i;
            }
            if rule.clears.as_ref().is_some_and(|c| c.is_match(text)) {
                marks.clears |= 1 << i;
            }
        }
        marks
    }

    /// Why the suite called `name`, whose closure's code files have these marks (path and marks, in path order) and
    /// which reads a whole subtree when `deep`, is never cached; `None` when it may be.
    pub fn uncacheable(&self, name: &str, files: &[(&str, Marks)], deep: bool) -> Option<String> {
        if let Some((_, reason)) = FORCE_UNCACHEABLE.iter().find(|(n, _)| *n == name) {
            return Some((*reason).to_owned());
        }
        if FORCE_CACHEABLE.iter().any(|(n, _)| *n == name) {
            return None;
        }
        if deep {
            return Some("reads a folder's whole subtree".to_owned());
        }
        let cleared = files.iter().fold(0, |acc, (_, m)| acc | m.clears);
        for (i, rule) in self.rules.iter().enumerate() {
            let bit = 1 << i;
            if cleared & bit != 0 {
                continue;
            }
            if let Some((path, _)) = files.iter().find(|(_, m)| m.flags & bit != 0) {
                return Some(format!("{} ({path})", rule.reason));
            }
        }
        None
    }
}

/// The rules a file flags and clears, one bit per rule.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct Marks {
    /// The rules whose pattern it matches.
    pub flags: u16,
    /// The rules whose seed it holds.
    pub clears: u16,
}

/// Whether the scan reads a file, by its extension.
pub fn scanned(path: &str) -> bool {
    SCANNED_EXTS.iter().any(|e| path.ends_with(e))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn check(s: &Scanner, name: &str, texts: &[(&str, &str)], deep: bool) -> Option<String> {
        let marks: Vec<(&str, Marks)> = texts.iter().map(|(p, t)| (*p, s.marks(p, t))).collect();
        s.uncacheable(name, &marks, deep)
    }

    #[test]
    fn flags_time_randomness_and_tools() {
        let s = Scanner::new().unwrap();
        assert_eq!(
            check(&s, "a", &[("x.luau", "local t = os.clock()")], false).unwrap(),
            "reads the time (x.luau)"
        );
        assert!(check(&s, "a", &[("x.luau", "math.random(3)")], false).is_some());
        assert!(
            check(
                &s,
                "a",
                &[("x.luau", "math.random(3)"), ("y.luau", "math.randomseed(4)")],
                false
            )
            .is_none()
        );
        assert!(check(&s, "a", &[("x.py", "import random\nrandom.seed(1)")], false).is_none());
        assert!(check(&s, "a", &[("x.py", "import random\nrandom.choice(x)")], false).is_some());
        assert!(check(&s, "a", &[("x.py", "subprocess.run(['git', 'show'])")], false).is_some());
        assert!(check(&s, "a", &[("x.luau", "print(1)")], true).is_some());
        assert!(check(&s, "a", &[("x.luau", "local r = Random.new(42)")], false).is_none());
        assert!(check(&s, "gates/tests/code_quality_test.py", &[], false).is_some());
        assert!(scanned("a/b.sh") && !scanned("a/b.json"));
        assert!(check(&s, "a", &[("x.luau", "-- os.clock() in a comment\nlocal x = 1")], false).is_none());
        assert!(check(&s, "a", &[("x.luau", "--[[ tick() ]] local x = 1")], false).is_none());
        assert!(
            check(
                &s,
                "a",
                &[("x.py", "\"\"\"time.time() in a docstring\"\"\"\nx = 1 # time.time()")],
                false
            )
            .is_none()
        );
        assert!(check(&s, "a", &[("x.luau", "os.date(fmt, at)")], false).is_none());
        assert!(check(&s, "a", &[("x.luau", "os.date(fmt)")], false).is_some());
    }
}
