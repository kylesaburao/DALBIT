//! The show inputs' digests (docs/DECISIONS.md "Regenerate only on show changes"): the show data files
//! [`show_inputs`] lists, each against its digest in the manifest's `dependencies`, which the generator writes for every
//! file it reads. Only these files are compared; the other dependencies are kept in the manifest and not compared.
//!
//! A saved digest is current when it is [`raw_digest`] (sha256 of the bytes, what the Python generator writes) or
//! [`blind_digest`] (a Luau module's code tokens, blind to comments and whitespace) of the file now ([`is_current`]).

use std::path::Path;

use sha2::{Digest, Sha256};

use crate::error::Result;
use crate::names::SHOW_INPUTS;
use crate::py;
use crate::tokens::{Kind, pieces};

/// The extensions of a Luau module.
const LUAU_EXT: &str = ".luau";
const LUA_EXT: &str = ".lua";
/// A comment line of the show inputs list.
const LIST_COMMENT: &str = "#";

/// sha256 of the bytes as lowercase hex (generate.py `digest`).
#[must_use]
pub fn sha256_hex(bytes: &[u8]) -> String {
    Sha256::digest(bytes).iter().map(|b| format!("{b:02x}")).collect()
}

/// [`sha256_hex`] of the bytes, whatever the file: what generate_numerics.py records.
#[must_use]
pub fn raw_digest(_path: &str, bytes: &[u8]) -> String {
    sha256_hex(bytes)
}

/// The first line of every token digest: names its form, so a change to the form changes every digest.
const TOKEN_DOMAIN: &str = "moonlight-numerics-luau-tokens-v1\n";
/// A directive comment, which is code to Luau (`--!strict`), kept verbatim when it opens a line.
const DIRECTIVE: &str = "--!";

/// The digest of a `.luau` or `.lua` file with valid UTF-8 bytes: sha256 over [`TOKEN_DOMAIN`], then each kept piece of
/// the file in order (every token of kit_reads.py's pattern, and a directive comment that starts a line) as its byte
/// length in eight little-endian bytes followed by its source bytes. Comments and whitespace are not in it, and the
/// lengths keep `a--[[x]]b`, `ab` and `a b` apart. Any other file is [`raw_digest`].
#[must_use]
pub fn blind_digest(path: &str, bytes: &[u8]) -> String {
    let is_luau = path.ends_with(LUAU_EXT) || path.ends_with(LUA_EXT);
    let Some(text) = is_luau.then(|| std::str::from_utf8(bytes).ok()).flatten() else {
        return raw_digest(path, bytes);
    };
    let mut hasher = Sha256::new();
    hasher.update(TOKEN_DOMAIN.as_bytes());
    for piece in pieces(text) {
        let source = &text[piece.start..piece.end];
        let kept = piece.kind == Kind::Kept
            || (piece.kind == Kind::Comment && piece.line_start && source.starts_with(DIRECTIVE));
        if kept {
            hasher.update((source.len() as u64).to_le_bytes());
            hasher.update(source.as_bytes());
        }
    }
    hasher.finalize().iter().map(|b| format!("{b:02x}")).collect()
}

/// Kit's files as kit_source.py reads them (bytes decoded as UTF-8, Python's error words).
pub fn kit_files(repo: &Path) -> Result<Vec<(&'static str, String)>> {
    luaubundle::kit_files_with(repo, |path| py::decode(py::read_bytes(path)?))
}

/// The show data files, repo-relative, in the order [`SHOW_INPUTS`] lists them.
pub fn show_inputs(repo: &Path) -> Result<Vec<String>> {
    let text = py::read_text(&repo.join(SHOW_INPUTS))?;
    Ok(parse_show_inputs(&text))
}

/// The paths of a show inputs list: each line trimmed, blank and comment lines left out.
#[must_use]
pub fn parse_show_inputs(text: &str) -> Vec<String> {
    text.lines()
        .map(str::trim)
        .filter(|line| !line.is_empty() && !line.starts_with(LIST_COMMENT))
        .map(str::to_owned)
        .collect()
}

/// Whether `saved` is the raw or the comment-blind digest of the file `path` with `bytes`.
#[must_use]
pub fn is_current(saved: &str, path: &str, bytes: &[u8]) -> bool {
    saved == raw_digest(path, bytes) || saved == blind_digest(path, bytes)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_list_leaves_out_comments_and_blank_lines() {
        assert_eq!(
            parse_show_inputs("# a note\n\n a/B.luau \n#c/D.luau\nc/E.luau\n"),
            ["a/B.luau", "c/E.luau"]
        );
    }

    #[test]
    fn a_raw_or_blind_digest_is_current() {
        let bytes = b"-- note\nlocal x = 1\n";
        assert!(is_current(&raw_digest(MODULE, bytes), MODULE, bytes));
        assert!(is_current(
            &blind_digest(MODULE, bytes),
            MODULE,
            b"local x = 1 -- other note\n"
        ));
        assert!(!is_current(
            &raw_digest(MODULE, bytes),
            MODULE,
            b"-- note\nlocal x = 2\n"
        ));
        assert!(!is_current(&blind_digest(MODULE, bytes), MODULE, b"local x = 2\n"));
    }

    const MODULE: &str = "m.luau";

    fn blind(text: &str) -> String {
        blind_digest(MODULE, text.as_bytes())
    }

    #[test]
    fn comments_and_whitespace_do_not_change_the_digest() {
        let base = blind("local x = 1\nreturn x + 2\n");
        for same in [
            "-- a note\nlocal x = 1\nreturn x + 2\n",
            "local x = 1\nreturn x + 2 -- trailing\n",
            "local x = 1 --[[ block ]] \nreturn x + 2\n",
            "local x = 1\n--[==[ level two ]] still ]==]\nreturn x + 2\n",
            "local x = 1\n--[==[ a different note ]==]\nreturn x + 2\n",
            "\n\nlocal x  =  1\n\n\t  return x+2",
        ] {
            assert_eq!(blind(same), base, "{same:?}");
        }
    }

    #[test]
    fn code_changes_change_the_digest() {
        let base = blind("local x = 1\nreturn x + 2\n");
        for different in [
            "local x = 1\nreturn x + 3\n",
            "local y = 1\nreturn y + 2\n",
            "local x = 1\nreturn x - 2\n",
            "local x = 1\nreturn x + 2 + 0\n",
        ] {
            assert_ne!(blind(different), base, "{different:?}");
        }
    }

    #[test]
    fn comment_openers_inside_strings_are_code() {
        for (a, b) in [
            ("s = \"a -- b\"", "s = \"a -- c\""),
            ("s = 'a -- b'", "s = 'a -- c'"),
            ("s = [[a -- b]]", "s = [[a -- c]]"),
            ("s = [==[a -- b]==]", "s = [==[a -- c]==]"),
            ("s = `a -- {x} b`", "s = `a -- {x} c`"),
        ] {
            assert_ne!(blind(a), blind(b), "{a:?}");
        }
    }

    #[test]
    fn a_directive_at_a_line_start_is_code() {
        let plain = blind("local x = 1\n");
        let strict = blind("--!strict\nlocal x = 1\n");
        assert_ne!(strict, plain);
        assert_ne!(blind("--!nonstrict\nlocal x = 1\n"), strict);
        assert_eq!(blind("-- !strict\nlocal x = 1\n"), plain);
        assert_eq!(blind("local x = 1 --!strict\n"), plain);
        assert_eq!(blind("--!strict\n\n\nlocal x = 1\n"), strict);
    }

    #[test]
    fn token_lengths_keep_neighbours_apart() {
        assert_ne!(blind("a--[[x]]b"), blind("ab"));
        assert_ne!(blind("a b"), blind("ab"));
        assert_eq!(blind("a--[[x]]b"), blind("a b"));
    }

    #[test]
    fn other_files_are_raw() {
        let bytes = b"# a\nx = 1\n";
        assert_eq!(blind_digest("tool.py", bytes), sha256_hex(bytes));
        let invalid = [0x66, 0xff, 0x6f];
        assert_eq!(blind_digest("m.luau", &invalid), sha256_hex(&invalid));
        assert_eq!(blind_digest("tool.py", bytes), raw_digest("tool.py", bytes));
    }
}
