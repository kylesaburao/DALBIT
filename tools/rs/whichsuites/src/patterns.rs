//! Every regular expression the tool uses, compiled once by [`Patterns::new`] and passed down. Each keeps the name and
//! the text it has in Python's `re` syntax (run_suites.py's discovery patterns are run_suites.py's own). A pattern
//! applied as `re.match` starts with `^`, and one applied as `re.fullmatch` is wrapped in `\A(?:...)\z`. The two
//! lookbehinds are applied by [`crate::py::re::find_all_not_after`]: `SH_PATH` here is its body, and
//! `LUAU_WHOLE_KIT` is split into its two alternatives.

use regex::Regex;

use crate::discover::SUITE_ROOTS;
use crate::py::re::compile;

/// The repo's top folders a path literal starts with (`REPO_TOPS`).
const REPO_TOPS: &str = "(?:studio|docs|plans|tools)";
/// The commands a suite header names (`TOOLS`, studio/gates/run_suites.py:90).
const TOOLS: &str = "(?:luau|sh|python3)";

/// [`SUITE_ROOTS`] as one group: where a suite header's command, and a suite's script, start.
fn suite_roots() -> String {
    let alternatives: Vec<String> = SUITE_ROOTS.iter().map(|r| regex::escape(r)).collect();
    format!("(?:{})", alternatives.join("|"))
}

/// The compiled patterns.
#[derive(Debug)]
pub struct Patterns {
    // the reads and the report
    /// `SH_PATH` without its lookbehind `(?<![\w/.-])`.
    pub sh_path: Regex,
    /// `SH_ASSIGN`.
    pub sh_assign: Regex,
    /// `SH_VAR`.
    pub sh_var: Regex,
    /// `SH_COMMENT`.
    pub sh_comment: Regex,
    /// `SH_COPY_TREE`.
    pub sh_copy_tree: Regex,
    /// `WORD` (both files).
    pub word: Regex,
    /// `WORD.match`.
    pub word_start: Regex,
    /// `PY_LITERAL`.
    pub py_literal: Regex,
    /// `PY_LITERAL.fullmatch`.
    pub py_literal_full: Regex,
    /// `PY_JOIN`.
    pub py_join: Regex,
    /// `PY_IMPORT`.
    pub py_import: Regex,
    /// A call that adds an import search path entry (`syspath`): its arguments are not reads.
    pub py_sys_path: Regex,
    /// `PY_SAME_FOLDER`.
    pub py_same_folder: Regex,
    /// `PY_KIT_TOKEN`.
    pub py_kit_token: Regex,
    /// `PY_WHOLE_TREE`.
    pub py_whole_tree: Regex,
    /// `PLACEHOLDER_CHARS`.
    pub placeholder_chars: Regex,
    /// `AS_NAME`.
    pub as_name: Regex,
    /// `REQUIRE`.
    pub require: Regex,
    /// `REQUIRE_RELATIVE`.
    pub require_relative: Regex,
    /// `LUAU_FIELD`.
    pub luau_field: Regex,
    /// `LUAU_WHOLE_KIT`'s first alternative, without its lookbehind `(?<![\w.])`.
    pub luau_whole_kit_index: Regex,
    /// `LUAU_WHOLE_KIT`'s second alternative.
    pub luau_whole_kit_iterate: Regex,
    /// `LUAU_COMMENT`.
    pub luau_comment: Regex,
    /// `PY_READS_KIT`.
    pub py_reads_kit: Regex,
    /// `LONG_STRING_ONLY`.
    pub long_string_only: Regex,
    /// `NUMERICS_COMMAND`: a generation or check command line of the numerics README (the generator, then
    /// `tools/rs/bin/numerics` `stamp` and `check`).
    pub numerics_command: Regex,
    /// `HUNK`.
    pub hunk: Regex,
    /// `SHOW_SINKS_LINE`.
    pub show_sinks_line: Regex,
    /// `SHOW_SINK_BASE`.
    pub show_sink_base: Regex,
    /// `SHOW_SINK_NAME`.
    pub show_sink_name: Regex,
    // Kit's change map (kitmap)
    /// `KIT_CHAIN`.
    pub kit_chain: Regex,
    /// `KIT_HEAD.match`.
    pub kit_head: Regex,
    /// `LOCAL_FUNCTION.match`.
    pub local_function: Regex,
    /// `LOCAL_NAMES.match`.
    pub local_names: Regex,
    /// `LOCAL_ANNOTATION`.
    pub local_annotation: Regex,
    /// `KIT_WRITE.match`.
    pub kit_write: Regex,
    /// `PLAIN_ASSIGN.match`.
    pub plain_assign: Regex,
    /// `LINE_KEY.match`.
    pub line_key: Regex,
    /// `TABLE_KEY.match`.
    pub table_key: Regex,
    /// `STRING`.
    pub string: Regex,
    /// `INLINE_KEY`.
    pub inline_key: Regex,
    /// `MEMBER_READ`.
    pub member_read: Regex,
    /// `QUOTED_READ`.
    pub quoted_read: Regex,
    /// `WRITE_TARGET`.
    pub write_target: Regex,
    /// `FUNCTION_WORD`.
    pub function_word: Regex,
    /// `FUNCTION_STATEMENT.match`.
    pub function_statement: Regex,
    /// `CLOSER_ONLY.match`.
    pub closer_only: Regex,
    // Kit's sections and what the build reads (kitmap::sections, buildread)
    /// A `local` that aliases Kit or a Kit path: the alias, then the chain after `Kit` (empty: all of Kit).
    pub kit_alias: Regex,
    /// A section a file reads, `Kit.A` or `Kit.A.B`, the dots maybe escaped (a Python regex's `Kit\.A`).
    pub kit_section_read: Regex,
    /// A quoted name, as a Python or sh reader of Kit's text names a block or key.
    pub quoted_name: Regex,
    /// A Python or sh comment, to the line's end.
    pub hash_comment: Regex,
    /// A key (`name =`, group 1, with group 2 the `=` or a comparison's `==`) or a table's brace, in a line's order.
    pub key_or_brace: Regex,
    /// A `local` list: its names (group 1) and its values (group 2).
    pub local_list: Regex,
    /// A whole value that is a dotted chain: its head (group 1) and the rest (group 2).
    pub whole_chain: Regex,
    /// A dotted chain of names, applied with a lookbehind for a word character or a dot.
    pub dotted_chain: Regex,
    /// A call that changes the table its first argument names (group 1, a dotted chain).
    pub mutating_call: Regex,
    /// A function statement's dotted or method name (group 1), local functions aside.
    pub function_head: Regex,
    // run_suites.py
    /// `COMMENT_COMMAND.match` (studio/gates/run_suites.py:91).
    pub comment_command: Regex,
    /// `DOCSTRING_COMMAND.match` (studio/gates/run_suites.py:92).
    pub docstring_command: Regex,
    /// `INLINE_COMMAND` (studio/gates/run_suites.py:93).
    pub inline_command: Regex,
    /// `CONTINUATION_PREFIX` (studio/gates/run_suites.py:94).
    pub continuation_prefix: Regex,
    /// `OPTIONAL_ARGS` (studio/gates/run_suites.py:95).
    pub optional_args: Regex,
    /// `SCRIPT` (studio/gates/run_suites.py:96).
    pub script: Regex,
    /// `PLAIN_LUAU.match` (studio/gates/run_suites.py:97).
    pub plain_luau: Regex,
    /// `PLACEHOLDER` (studio/gates/run_suites.py:73).
    pub placeholder: Regex,
    /// discover()'s inline pattern for the tests a shell script runs.
    pub wrapped_luau: Regex,
}

impl Patterns {
    /// Compiles every pattern.
    pub fn new() -> Result<Self, regex::Error> {
        let roots = suite_roots();
        Ok(Self {
            sh_path: compile(&format!(r"{REPO_TOPS}/[\w./$*{{}}+-]*"))?,
            sh_assign: compile(r#"(?m)^\s*([A-Za-z_]\w*)=["']?([^"'\n]*)["']?\s*$"#)?,
            sh_var: compile(r"\$\{?([A-Za-z_]\w*)\}?")?,
            sh_comment: compile(r"(?m)^\s*#.*$")?,
            sh_copy_tree: compile(r#"\bcp\s+-R\s+"?([^\s"]+)"#)?,
            word: compile(r"[A-Za-z_]\w*")?,
            word_start: compile(r"^[A-Za-z_]\w*")?,
            py_literal: compile(r#"["']([\w./*%{}$+-]{1,200})["']"#)?,
            py_literal_full: compile(r#"\A(?:["']([\w./*%{}$+-]{1,200})["'])\z"#)?,
            py_join: compile(r"\bjoin\(([^()]*)\)")?,
            py_import: compile(r"(?m)^\s*(?:from\s+([\w.]+)\s+import\s+([\w, ]+)|import\s+([\w., ]+))")?,
            py_sys_path: compile(r"\bsys\.path\.(?:insert|append)\(")?,
            py_same_folder: compile(r#"\bjoin\(\s*(?:HERE|here|os\.path\.dirname\(__file__\))\s*,\s*[^"'\s]"#)?,
            py_kit_token: compile(r#"["']kit["']"#)?,
            py_whole_tree: compile(r"\brecursive=True|\bos\.walk\(|\brglob\(|ls-files")?,
            placeholder_chars: compile(r"[%{}$*]")?,
            as_name: compile(r"\s+as\s+\w+")?,
            require: compile(r"\brequire\(((?:[^()]|\([^()]*\))*)\)")?,
            require_relative: compile(r#"["'](\.\.?/[^"']+)["']"#)?,
            luau_field: compile(r#"[.](\w+)|["'](\w+)["']"#)?,
            luau_whole_kit_index: compile(r#"[Kk]it\s*\[[^"'\]]"#)?,
            luau_whole_kit_iterate: compile(r"\b(?:in|pairs\(|ipairs\()\s*[Kk]it\s*(?:\)|do\b)")?,
            luau_comment: compile(r"--.*")?,
            py_reads_kit: compile(r"\bkit_(?:text|files|chunk)\b|\bKit\.luau\b|KIT_MODULES")?,
            long_string_only: compile(r"(?m)^\s*from\s+build_mock_test\s+import\s+long_string\s*(?:#.*)?$")?,
            numerics_command: compile(
                r"(?m)^(?:PYTHONDONTWRITEBYTECODE=1 python3 \S*generate_numerics\.py|tools/rs/bin/numerics (?:stamp|check))(?: --\S+)*$",
            )?,
            hunk: compile(r"(?m)^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@")?,
            show_sinks_line: compile(r"(?m)^GENERATED_SINKS\b.*$")?,
            show_sink_base: compile(r#""(studio/[^"]+)""#)?,
            show_sink_name: compile(r#""([A-Za-z]+)""#)?,
            kit_chain: compile(r"\bKit((?:\.[A-Za-z_]\w*)+)")?,
            kit_head: compile(r"^(?:function\s+)?Kit\.([A-Za-z_]\w*)((?:\.[A-Za-z_]\w*)*)")?,
            local_function: compile(r"^local\s+function\s+([A-Za-z_]\w*)")?,
            local_names: compile(r"^local\s+([^=]+?)(?:=|$)")?,
            local_annotation: compile(r":[^,]*")?,
            kit_write: compile(
                r"^\s*(?:function\s+)?Kit\.([A-Za-z_]\w*)((?:\.[A-Za-z_]\w*)*)[^=\n]*?(?:[-+*/]?=[^=]|\()",
            )?,
            plain_assign: compile(r"^\s*([A-Za-z_]\w*)\s*[-+*/]?=[^=]")?,
            line_key: compile(r#"^\s*(?:\[\s*["'])?([A-Za-z_]\w*)(?:["']\s*\])?\s*=[^=]"#)?,
            table_key: compile(r#"^\s*(?:\[\s*["'])?([A-Za-z_]\w*)(?:["']\s*\])?\s*=.*\{\s*(?:--.*)?$"#)?,
            string: compile(r#""[^"\n]*"|'[^'\n]*'"#)?,
            inline_key: compile(r"[{,]\s*([A-Za-z_]\w*)\s*=[^=]")?,
            member_read: compile(r"\.([A-Za-z_]\w*)")?,
            quoted_read: compile(r#"\[\s*["']([A-Za-z_]\w*)["']\s*\]"#)?,
            write_target: compile(r"^\s*(?:function\s+)?Kit(?:\.[A-Za-z_]\w*)+")?,
            function_word: compile(r"\bfunction\b")?,
            function_statement: compile(r"^\s*(?:local\s+)?function\b")?,
            closer_only: compile(r"^\s*(?:[})\]]|end\b)[\s})\],;]*$")?,
            kit_alias: compile(
                r"^\s*local\s+([A-Za-z_]\w*)\s*(?::[^=]*)?=\s*(?:[A-Za-z_][\w.]*\.)?Kit((?:\.[A-Za-z_]\w*)*)\s*$",
            )?,
            kit_section_read: compile(r"\bKit\\?\.([A-Za-z_]\w*)(?:\\?\.([A-Za-z_]\w*))?")?,
            quoted_name: compile(r#"["']([A-Za-z_]\w*)["']"#)?,
            hash_comment: compile(r"#[^\n]*")?,
            key_or_brace: compile(r"([A-Za-z_]\w*)\s*(==?)|[{}]")?,
            local_list: compile(r"^\s*local\s+([A-Za-z_]\w*(?:\s*,\s*[A-Za-z_]\w*)*)\s*(?::[^=]*)?=\s*(.+?)\s*$")?,
            whole_chain: compile(r"^([A-Za-z_]\w*)((?:\.[A-Za-z_]\w*)*)$")?,
            dotted_chain: compile(r"[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*")?,
            function_head: compile(r"^\s*function\s+([A-Za-z_]\w*(?:[.:][A-Za-z_]\w*)+)\s*\(")?,
            mutating_call: compile(
                r"\b(?:table\.(?:insert|remove|sort|clear|move)|rawset)\s*\(\s*([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*)",
            )?,
            comment_command: compile(&format!(r"^(?:--|#)\s+({TOOLS} {roots}/.*)$"))?,
            docstring_command: compile(&format!(r"^\s+({TOOLS} {roots}/.*)$"))?,
            inline_command: compile(&format!(r"Run from the repo root:\s+({TOOLS} {roots}/\S+)\s*$"))?,
            continuation_prefix: compile(r"^(?:--|#)?\s*")?,
            optional_args: compile(r"\s*\[[^\]]*\]\s*$")?,
            script: compile(&format!(r"\b{roots}/\S+\.(?:luau|sh|py)\b"))?,
            plain_luau: compile(r"^luau (studio/\S+\.luau)$")?,
            placeholder: compile(r"<[a-z_]+>")?,
            wrapped_luau: compile(r"\bluau (studio/\S+\.luau)")?,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_pattern_compiles() {
        assert!(Patterns::new().is_ok());
    }
}
