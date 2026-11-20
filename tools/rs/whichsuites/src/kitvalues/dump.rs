//! Kit's evaluated values from a luau run: the dump script (`dump.luau`, its header gives the line format) with one
//! side's sources in front of it as long strings, run by `luau`, its stdout read into a path-to-value map.

use std::collections::BTreeMap;
use std::path::Path;
use std::process::{Command, Stdio};

use super::sources::module_name;

use super::sources::KitSources;

/// The dump script.
const DUMP_SCRIPT: &str = include_str!("dump.luau");
/// The interpreter.
pub const LUAU: &str = "luau";
/// Separates a dump line's path from its value.
const VALUE_TAB: char = '\t';
/// Separates a path's segments.
pub const SEGMENT_SEPARATOR: char = '\u{1f}';
/// A named key's segment prefix.
pub const NAME_SEGMENT: &str = "s:";
/// A function's value opens with this, then `<module>:<line>`, where its definition starts.
pub const FUNCTION_OPEN: &str = "<function ";
/// A table met before opens its value with this, then the path it was first met at, then VALUE_CLOSE.
pub const REF_OPEN: &str = "<ref ";
/// A function's or a met table's value closes with this.
pub const VALUE_CLOSE: &str = ">";
/// Separates a function's module from its line.
pub const LOCATION_COLON: char = ':';

/// Kit's values: each path (segments joined by SEGMENT_SEPARATOR, Kit's root first) to its value.
pub type Dump = BTreeMap<String, String>;

/// `text` as a Luau long string whose closing bracket it doesn't hold; the newline after the opening bracket is
/// dropped by Luau, so the string is the text exactly.
fn long_string(text: &str) -> String {
    let mut level = String::new();
    while text.contains(&format!("]{level}]")) {
        level.push('=');
    }
    format!("[{level}[\n{text}]{level}]")
}

/// The script for `sources`: their texts bound to the names the dump script reads, then the dump script.
pub fn script(sources: &KitSources) -> String {
    let siblings: Vec<String> = sources
        .siblings
        .iter()
        .map(|(path, text)| format!("[\"{}\"] = {}", module_name(path), long_string(text)))
        .collect();
    format!(
        "local KIT = {}\nlocal PLAN = {}\nlocal STUBS_HOST = {}\nlocal SIBLINGS = {{ {} }}\n{DUMP_SCRIPT}",
        long_string(&sources.entry),
        long_string(&sources.plan),
        long_string(&sources.stubs_host),
        siblings.join(", "),
    )
}

/// Runs the script at `path` and reads its lines; Err says why it gave none.
pub fn run(path: &Path) -> Result<Dump, String> {
    let output = Command::new(LUAU)
        .arg(path)
        .stdin(Stdio::null())
        .output()
        .map_err(|error| format!("{LUAU} can't start ({error})"))?;
    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr);
        let first = stderr.lines().next().unwrap_or_default();
        return Err(format!("Kit doesn't evaluate under {LUAU}: {first}"));
    }
    let stdout = String::from_utf8(output.stdout).map_err(|_| format!("{LUAU}'s dump isn't UTF-8"))?;
    Ok(parse(&stdout))
}

/// The dump's lines as a map.
pub fn parse(stdout: &str) -> Dump {
    stdout
        .lines()
        .filter_map(|line| line.split_once(VALUE_TAB))
        .map(|(path, value)| (path.to_owned(), value.to_owned()))
        .collect()
}
