//! Which suites are never cached (the director's condition (c), 2026-11-11): a suite whose closure reads the time,
//! unseeded randomness, entropy or the network, or runs git or a tool that reads the repo's or the machine's state, or
//! reads a folder's whole subtree, always runs. A suite that runs a pure formatter or linter is cached, keyed by the
//! tool ([`formatters`]).
//!
//! The scan is static and exact per language. Each code file is lexed in its own language ([`luau`], [`python`],
//! [`shell`]), comments dropped and string literals kept apart from the code, and each rule matches only its own
//! language's API names in that language's code: a Luau API name inside a Python string (a generator writing Luau
//! text) or a comment reads nothing. A shell script also carries the code of the languages it feeds (a here-document
//! or `-c` string given to `python3`, `luau` or a shell), scanned as that language. One rule reads text rather than
//! code: Python runs git and the other tools by naming them in a string (`["git", "show"]`), so the tool rule
//! matches Python's string literals that start with a tool's name; Luau has no way to run a program, so no rule there
//! looks for one. A seed clears its own language's randomness rule only. Every code file of a suite's closure is
//! scanned, the shared test infrastructure included ([`crate::key::KeyContext::uncacheable`]); [`FORCE_UNCACHEABLE`]
//! adds the gate's two suites, whose external tools no file of theirs names.
//!
//! Pure: the texts are passed in. Each file is read once per run into its [`Marks`] (which rules it flags and which
//! it clears), and a suite's verdict combines its files' marks.

pub mod formatters;
pub mod luau;
pub mod python;
pub mod shell;

use regex::Regex;

use formatters::Finder;

/// The extensions that say a code file's language.
const LUAU_EXT: &str = ".luau";
const PY_EXT: &str = ".py";
const SH_EXT: &str = ".sh";
/// The code files the scan reads, by extension.
pub const SCANNED_EXTS: [&str; 3] = [LUAU_EXT, PY_EXT, SH_EXT];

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
/// Why a suite that reads a folder's whole subtree is never cached.
const DEEP_REASON: &str = "reads a folder's whole subtree";

/// A code file's language.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Lang {
    /// Luau.
    Luau,
    /// Python.
    Python,
    /// A POSIX shell.
    Shell,
}

/// A file's code apart from its comments and string literals.
#[derive(Debug, Default, PartialEq, Eq)]
pub struct Lexed {
    /// The code, each string literal written `""` and each comment dropped.
    pub code: String,
    /// Each string literal's text, in order.
    pub strings: Vec<String>,
}

/// What a rule's pattern is matched against.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Text {
    /// The language's code.
    Code,
    /// Each of its string literals, alone.
    Strings,
}

/// One rule: its reason, its language, what it reads, the flagging pattern and the seed (in the same language's
/// code, in any file of the closure) that clears it.
type Rule = (&'static str, Lang, Text, &'static str, Option<&'static str>);

/// A shell call of a Rust tool's wrapper in `tools/rs/bin` (`tools/rs/bin/numerics check`): the tool reads repo files at
/// run time that no closure walk sees (numerics its manifest and the saved scene data), so a cached result could be
/// replayed after they change.
pub const RUST_TOOL_CALL: &str = r"(?:^|[\s;&|(`])(?:[^\s;&|(`]*/)?tools/rs/bin/[A-Za-z_]+(?:\s|$)";

/// The rules. A reason may have a rule per language; each rule is its own bit, so a seed clears only its own.
const RULES: [Rule; 15] = [
    (
        "reads the time",
        Lang::Luau,
        Text::Code,
        r"\bos\.time\(\s*\)|\bos\.clock\(|\btick\(\s*\)|\bos\.date\([^,)]*\)|\bDateTime\.now\(|\bGetServerTimeNow\(",
        None,
    ),
    (
        "reads the time",
        Lang::Python,
        Text::Code,
        r"\btime\.(?:time|time_ns|monotonic|monotonic_ns|perf_counter|perf_counter_ns)\(|\bdatetime\.(?:datetime\.)?(?:now|today|utcnow)\(|\bdate\.today\(",
        None,
    ),
    (
        "reads the time",
        Lang::Shell,
        Text::Code,
        r"(?:^|[\s;&|(`])date(?:\s|$|[;&|)`])",
        None,
    ),
    (
        "uses Luau randomness without a seed",
        Lang::Luau,
        Text::Code,
        r"\bmath\.random\(",
        Some(r"\bmath\.randomseed\("),
    ),
    (
        "makes an unseeded Random",
        Lang::Luau,
        Text::Code,
        r"\bRandom\.new\(\s*\)",
        None,
    ),
    (
        "uses Python randomness without a seed",
        Lang::Python,
        Text::Code,
        r"(?m)^\s*(?:import\s+random\b|from\s+random\s+import\b)",
        Some(r"\brandom\.seed\(|\bRandom\(\s*[^)\s]"),
    ),
    ("reads entropy", Lang::Luau, Text::Code, r"\bGenerateGUID\(", None),
    (
        "reads entropy",
        Lang::Python,
        Text::Code,
        r"(?m)^\s*(?:import\s+(?:uuid|secrets)\b|from\s+(?:uuid|secrets)\s+import\b)|\bos\.urandom\(",
        None,
    ),
    (
        "reads entropy",
        Lang::Shell,
        Text::Code,
        r"\$\{?RANDOM\b|/dev/u?random\b|(?:^|[\s;&|(`])uuidgen\b",
        None,
    ),
    (
        "uses the network",
        Lang::Luau,
        Text::Code,
        r"\bHttpService\s*:\s*(?:GetAsync|PostAsync|RequestAsync)\(",
        None,
    ),
    (
        "uses the network",
        Lang::Python,
        Text::Code,
        r"(?m)^\s*(?:import\s+(?:urllib|http\.client|requests|socket)\b|from\s+(?:urllib|http\.client|requests|socket)\b|from\s+http\s+import\s+client\b)",
        None,
    ),
    (
        "uses the network",
        Lang::Shell,
        Text::Code,
        r"(?:^|[\s;&|(`])(?:curl|wget)(?:\s|$)",
        None,
    ),
    (
        "runs git or a tool that reads the repo's or the machine's state",
        Lang::Python,
        Text::Strings,
        r"\A\s*(?:git|rojo|cargo)(?:\s|\z)",
        None,
    ),
    (
        "runs git or a tool that reads the repo's or the machine's state",
        Lang::Shell,
        Text::Code,
        r"(?:^|[\s;&|(`])(?:git|rojo|cargo)(?:\s|$)",
        None,
    ),
    (
        "runs a Rust tool that reads repo files no closure walk sees",
        Lang::Shell,
        Text::Code,
        RUST_TOOL_CALL,
        None,
    ),
];

/// One compiled rule.
struct Compiled {
    reason: &'static str,
    lang: Lang,
    text: Text,
    flags: Regex,
    clears: Option<Regex>,
}

/// The compiled rules.
pub struct Scanner {
    rules: Vec<Compiled>,
    finder: Finder,
}

/// The language of a file at `path`, by its extension.
pub fn lang_of(path: &str) -> Option<Lang> {
    if path.ends_with(LUAU_EXT) {
        Some(Lang::Luau)
    } else if path.ends_with(PY_EXT) {
        Some(Lang::Python)
    } else if path.ends_with(SH_EXT) {
        Some(Lang::Shell)
    } else {
        None
    }
}

/// `text` lexed in `lang` (a shell script's own code only).
fn lexed(lang: Lang, text: &str) -> Lexed {
    match lang {
        Lang::Luau => luau::lex(text),
        Lang::Python => python::lex(text),
        Lang::Shell => shell::lex(text).lexed,
    }
}

impl Scanner {
    /// Compiles the rules.
    ///
    /// # Errors
    /// Never for these texts; a regex error would be a bug in a constant.
    pub fn new() -> Result<Self, regex::Error> {
        let rules = RULES
            .iter()
            .map(|(reason, lang, text, flags, clears)| {
                Ok(Compiled {
                    reason,
                    lang: *lang,
                    text: *text,
                    flags: Regex::new(flags)?,
                    clears: clears.map(Regex::new).transpose()?,
                })
            })
            .collect::<Result<_, regex::Error>>()?;
        Ok(Self {
            rules,
            finder: Finder::new()?,
        })
    }

    /// The marks of one piece of code in `lang`.
    fn marks_of(&self, lang: Lang, lexed: &Lexed) -> Marks {
        let mut marks = Marks::default();
        for (i, rule) in self.rules.iter().enumerate().filter(|(_, r)| r.lang == lang) {
            let bit = 1 << i;
            let hit = match rule.text {
                Text::Code => rule.flags.is_match(&lexed.code),
                Text::Strings => lexed.strings.iter().any(|s| rule.flags.is_match(s)),
            };
            if hit {
                marks.flags |= bit;
            }
            if rule.clears.as_ref().is_some_and(|c| c.is_match(&lexed.code)) {
                marks.clears |= bit;
            }
        }
        marks.formatters = self.finder.runs(lang, lexed);
        marks
    }

    /// The rules the file at `path` flags and clears: its own language's, and for a shell script those of the code it
    /// feeds to another language too (none for a file in no scanned language).
    pub fn marks(&self, path: &str, text: &str) -> Marks {
        let Some(lang) = lang_of(path) else {
            return Marks::default();
        };
        if lang != Lang::Shell {
            return self.marks_of(lang, &lexed(lang, text));
        }
        let script = shell::lex(text);
        let mut marks = self.marks_of(Lang::Shell, &script.lexed);
        for (inner, code) in &script.embedded {
            let more = self.marks_of(*inner, &lexed(*inner, code));
            marks.flags |= more.flags;
            marks.clears |= more.clears;
            marks.formatters |= more.formatters;
        }
        marks
    }

    /// Why the suite called `name`, whose closure's code files have these marks (path and marks, in path order) and
    /// which reads a whole subtree when `deep`, is never cached; `None` when it may be.
    pub fn uncacheable(&self, name: &str, files: &[(&str, Marks)], deep: bool) -> Option<String> {
        if let Some((_, reason)) = FORCE_UNCACHEABLE.iter().find(|(n, _)| *n == name) {
            return Some((*reason).to_owned());
        }
        if deep {
            return Some(DEEP_REASON.to_owned());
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
    /// The formatters it runs, one bit each in [`formatters::FORMATTERS`]' order.
    pub formatters: u8,
}

/// Whether the scan reads a file, by its extension.
pub fn scanned(path: &str) -> bool {
    lang_of(path).is_some()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn check(s: &Scanner, name: &str, texts: &[(&str, &str)], deep: bool) -> Option<String> {
        let marks: Vec<(&str, Marks)> = texts.iter().map(|(p, t)| (*p, s.marks(p, t))).collect();
        s.uncacheable(name, &marks, deep)
    }

    #[test]
    fn flags_each_languages_apis_in_its_code() {
        let s = Scanner::new().unwrap();
        assert!(RULES.len() <= u16::BITS as usize);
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
        assert!(check(&s, "a", &[("x.py", "GIT = \"git\"\nrun([GIT, x])")], false).is_some());
        assert!(check(&s, "a", &[("x.luau", "print(1)")], true).is_some());
        assert!(check(&s, "a", &[("x.luau", "local r = Random.new(42)")], false).is_none());
        assert!(check(&s, "gates/tests/code_quality_test.py", &[], false).is_some());
        assert!(scanned("a/b.sh") && !scanned("a/b.json"));
        assert!(check(&s, "a", &[("x.luau", "os.date(fmt, at)")], false).is_none());
        assert!(check(&s, "a", &[("x.luau", "os.date(fmt)")], false).is_some());
        assert!(check(&s, "a", &[("x.sh", "now=$(date +%s)\n")], false).is_some());
        assert!(check(&s, "a", &[("x.sh", "echo \"$RANDOM\"\n")], false).is_some());
        assert!(check(&s, "a", &[("x.sh", "git show HEAD:x > y\n")], false).is_some());
        assert!(check(&s, "a", &[("x.sh", "tools/rs/bin/prebuilt item build -- x\n")], false).is_some());
        assert!(check(&s, "a", &[("x.sh", "X=1 tools/rs/bin/numerics check\n")], false).is_some());
        assert!(check(&s, "a", &[("x.sh", "#!/usr/bin/env sh\n/usr/bin/env true\n")], false).is_none());
        let formats = "STYLUA = \"stylua\"\nsubprocess.run([STYLUA, \"-\"])\n";
        assert!(check(&s, "a", &[("x.py", formats)], false).is_none());
        assert_eq!(s.marks("x.py", formats).formatters, 0b001);
    }

    /// The suites that run a Rust tool's wrapper, by their own scripts: never cached.
    const RUST_TOOL_SUITES: [&str; 4] = [
        "studio/club/tests/prepared_freshness.sh",
        "studio/context/tests/boutique.sh",
        "studio/player/tests/hud_icons.sh",
        "studio/context/tests/production_kit_inputs.sh",
    ];

    #[test]
    fn a_suite_that_runs_a_rust_tool_is_never_cached() {
        let s = Scanner::new().unwrap();
        let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
        for path in RUST_TOOL_SUITES {
            let text = std::fs::read_to_string(repo.join(path)).unwrap();
            assert!(
                check(&s, path, &[(path, &text)], false).is_some(),
                "{path} runs a tools/rs/bin tool but would be cached"
            );
        }
    }

    #[test]
    fn comments_strings_and_other_languages_read_nothing() {
        let s = Scanner::new().unwrap();
        assert!(check(&s, "a", &[("x.luau", "-- os.clock() in a comment\nlocal x = 1")], false).is_none());
        assert!(check(&s, "a", &[("x.luau", "--[[ tick() ]] local x = \"os.time()\"")], false).is_none());
        assert!(
            check(
                &s,
                "a",
                &[("x.py", "\"\"\"time.time() in a docstring\"\"\"\nx = 1 # time.time()")],
                false
            )
            .is_none()
        );
        let writes_luau = "out.append(\"-- workspace:GetServerTimeNow() drives the clock\")\n";
        assert!(check(&s, "a", &[("district_plan.py", writes_luau)], false).is_none());
        assert!(check(&s, "a", &[("x.py", "t = tick()  # a Luau name in Python code")], false).is_none());
        assert!(
            check(
                &s,
                "a",
                &[("x.luau", "local s = \"git show HEAD\"\nlocal r = time.time()")],
                false
            )
            .is_none()
        );
        assert!(check(&s, "a", &[("x.sh", "echo 'curl it' \"then git show\"\n")], false).is_none());
        assert!(
            check(
                &s,
                "a",
                &[("x.luau", "math.random(3)"), ("y.py", "random.seed(4)")],
                false
            )
            .is_some()
        );
    }

    #[test]
    fn code_a_shell_script_feeds_is_scanned_in_its_language() {
        let s = Scanner::new().unwrap();
        let heredoc = "python3 - \"$TMP\" <<'EOF'\nimport time\nprint(time.time())\nEOF\n";
        assert_eq!(
            check(&s, "a", &[("x.sh", heredoc)], false).unwrap(),
            "reads the time (x.sh)"
        );
        let data = "cat > f.py <<'EOF'\nimport time\nprint(time.time())\nEOF\n";
        assert!(check(&s, "a", &[("x.sh", data)], false).is_none());
        assert!(
            check(
                &s,
                "a",
                &[("x.sh", "python3 -c \"import uuid; print(uuid.uuid4())\"\n")],
                false
            )
            .is_some()
        );
        assert!(check(&s, "a", &[("x.luau", "print(`at {os.clock()}`)")], false).is_some());
        assert!(check(&s, "a", &[("x.py", "s = f\"{time.time()}\"")], false).is_some());
    }
}
