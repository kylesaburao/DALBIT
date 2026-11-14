//! luau's flags and runs (luau_bundle.py `luau_flags`, `luau_mode`; generate.py `run_compiler`'s streamed child).

use std::fs::File;
use std::io::{BufRead, BufReader};
use std::path::Path;
use std::process::{Command, ExitStatus, Stdio};

use crate::{Error, Result};

/// The luau binary (luau_bundle.py `LUAU`).
pub const LUAU: &str = "luau";
/// luau's flags by default (luau_bundle.py `LUAU_FLAGS`) and on the plain interpreter (`PLAIN_FLAGS`, none).
const LUAU_FLAGS: [&str; 2] = ["-O2", "--codegen"];
const PLAIN_FLAGS: [&str; 0] = [];
/// The environment variable that asks for the plain interpreter when set to anything but empty (luau_bundle.py
/// `PLAIN_ENV`), and the value a plain run sets it to for its children (`PLAIN_ON`).
pub const PLAIN_ENV: &str = "MOONLIGHT_LUAU_PLAIN";
const PLAIN_ON: &str = "1";
/// The mode names a run records (luau_bundle.py `MODE_NATIVE`, `MODE_PLAIN`).
pub const MODE_NATIVE: &str = "native";
pub const MODE_PLAIN: &str = "plain";
/// The line end, and the carriage return Python's text mode also reads as one.
const LF: u8 = b'\n';
const CR: char = '\r';

/// Whether this run is plain: the caller asks for it (`--plain`, luau_bundle.py `use_plain`) or `PLAIN_ENV` is set to
/// anything but empty (luau_bundle.py `is_plain`).
#[must_use]
pub fn is_plain(asked: bool) -> bool {
    asked || std::env::var_os(PLAIN_ENV).is_some_and(|v| !v.is_empty())
}

/// luau's flags for a run (luau_bundle.py `luau_flags`).
#[must_use]
pub fn luau_flags(asked_plain: bool) -> &'static [&'static str] {
    if is_plain(asked_plain) {
        &PLAIN_FLAGS
    } else {
        &LUAU_FLAGS
    }
}

/// The mode a run computes on (luau_bundle.py `luau_mode`).
#[must_use]
pub fn luau_mode(asked_plain: bool) -> &'static str {
    if is_plain(asked_plain) { MODE_PLAIN } else { MODE_NATIVE }
}

/// `luau <flags> <script>` run from `repo`; a plain run also sets `PLAIN_ENV` for the child, as `use_plain` does.
#[must_use]
pub fn luau_command(repo: &Path, script: &Path, asked_plain: bool) -> Command {
    let mut command = Command::new(LUAU);
    command.args(luau_flags(asked_plain)).arg(script).current_dir(repo);
    if asked_plain {
        command.env(PLAIN_ENV, PLAIN_ON);
    }
    command
}

/// A streamed run's end: its exit status and its stderr file's bytes.
#[derive(Debug)]
pub struct Streamed {
    /// The child's exit status.
    pub status: ExitStatus,
    /// What it wrote to stderr.
    pub stderr: Vec<u8>,
}

/// Runs `command` with its stderr in the file `stderr_path` (so its block-buffered stdout isn't split around its
/// unbuffered error text) and hands each stdout line to `on_line` as it comes, without its line end, split as Python's
/// text mode reads it (`\n`, `\r\n` and a lone `\r` each end a line; invalid UTF-8 is replaced).
pub fn stream(mut command: Command, stderr_path: &Path, mut on_line: impl FnMut(&str)) -> Result<Streamed> {
    let stderr_file =
        File::create(stderr_path).map_err(|e| Error(format!("cannot make {}: {e}", stderr_path.display())))?;
    let mut child = command
        .stdout(Stdio::piped())
        .stderr(stderr_file)
        .spawn()
        .map_err(|e| Error(format!("{LUAU}: {e}")))?;
    let Some(stdout) = child.stdout.take() else {
        return Err(Error(format!("{LUAU}: no stdout")));
    };
    let mut reader = BufReader::new(stdout);
    let mut chunk = Vec::new();
    loop {
        chunk.clear();
        let read = reader
            .read_until(LF, &mut chunk)
            .map_err(|e| Error(format!("{LUAU}: {e}")))?;
        if read == 0 {
            break;
        }
        universal_lines(&String::from_utf8_lossy(&chunk), &mut on_line);
    }
    let status = child.wait().map_err(|e| Error(format!("{LUAU}: {e}")))?;
    let stderr =
        std::fs::read(stderr_path).map_err(|e| Error(format!("cannot read {}: {e}", stderr_path.display())))?;
    Ok(Streamed { status, stderr })
}

/// The lines in one chunk read up to and including a `\n` (or the stream's end): `\r\n` is one line end and a lone
/// `\r` another, as Python's universal newlines read them.
fn universal_lines(chunk: &str, on_line: &mut impl FnMut(&str)) {
    let (body, ended) = match chunk.strip_suffix(char::from(LF)) {
        Some(body) => (body.strip_suffix(CR).unwrap_or(body), true),
        None => (chunk, false),
    };
    let mut pieces: Vec<&str> = body.split(CR).collect();
    if !ended && pieces.len() > 1 && pieces.last().is_some_and(|p| p.is_empty()) {
        pieces.pop();
    }
    for piece in pieces {
        on_line(piece);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn lines(chunk: &str) -> Vec<String> {
        let mut out = Vec::new();
        universal_lines(chunk, &mut |line: &str| out.push(line.to_owned()));
        out
    }

    #[test]
    fn line_ends_follow_universal_newlines() {
        assert_eq!(lines("a\n"), ["a"]);
        assert_eq!(lines("a\r\n"), ["a"]);
        assert_eq!(lines("a\rb\n"), ["a", "b"]);
        assert_eq!(lines("a\r\r\n"), ["a", ""]);
        assert_eq!(lines("a"), ["a"]);
        assert_eq!(lines("a\r"), ["a"]);
        assert_eq!(lines("\n"), [""]);
    }

    /// The flags and names against luau_bundle.py's text (a drift test).
    #[test]
    fn the_constants_match_the_python() {
        let bundle = pysource::PySource::load(&crate::tree::tests::repo(), "studio/gates/luau_bundle.py")
            .unwrap_or_else(|e| panic!("{e}"));
        let string = |name: &str| bundle.string(name).unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(string("LUAU"), LUAU);
        assert_eq!(string("PLAIN_ENV"), PLAIN_ENV);
        assert_eq!(string("PLAIN_ON"), PLAIN_ON);
        assert_eq!(string("MODE_NATIVE"), MODE_NATIVE);
        assert_eq!(string("MODE_PLAIN"), MODE_PLAIN);
        let flags = format!("({})", LUAU_FLAGS.map(|f| format!("\"{f}\"")).join(", "));
        bundle.expect("LUAU_FLAGS", &flags).unwrap_or_else(|e| panic!("{e}"));
        bundle.expect("PLAIN_FLAGS", "()").unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(string("TEMP_PREFIX"), crate::tree::TEMP_PREFIX);
    }
}
