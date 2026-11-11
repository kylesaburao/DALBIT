//! A script's Source size in bytes, as Rojo sets Source. Pure.
//!
//! Measured with Rojo 7.7.1's `rojo build` (to `.rbxmx`, read back as bytes):
//! - a `.lua` or `.luau` file's text with each CRLF pair turned into LF; a byte order mark and a lone CR are kept, and
//!   a file that isn't UTF-8 is an error;
//! - a `.model.json` file's decoded `properties.Source` string (or the legacy `Properties`), empty when it has none.

use serde_json::Value;

use crate::error::Error;

/// The file name endings of a script file Rojo reads as text.
pub const LUA_EXTENSIONS: [&str; 2] = [".lua", ".luau"];
/// The file name ending of a JSON model.
pub const MODEL_EXTENSION: &str = ".model.json";
/// The file name ending of a meta file, which holds properties, never Source.
pub const META_EXTENSION: &str = ".meta.json";
/// A JSON model's properties, as Rojo 7 writes them and in the legacy spelling.
pub const MODEL_PROPERTIES: [&str; 2] = ["properties", "Properties"];
/// The Source property.
pub const SOURCE: &str = "Source";
/// The pair Rojo turns into [`LF`].
const CRLF: &[u8] = b"\r\n";
/// What a [`CRLF`] pair becomes.
const LF: &[u8] = b"\n";

/// How Rojo makes a script's Source from its file.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum SourceKind {
    /// A `.lua` or `.luau` file: its text.
    Lua,
    /// A `.model.json` file: its Source property.
    Model,
}

/// The kind of the file named `name`, or `None` when Rojo makes no Source from it as msizes knows.
pub fn kind(name: &str) -> Option<SourceKind> {
    if LUA_EXTENSIONS.iter().any(|extension| name.ends_with(extension)) {
        Some(SourceKind::Lua)
    } else if name.ends_with(MODEL_EXTENSION) {
        Some(SourceKind::Model)
    } else {
        None
    }
}

/// The file among a node's `filePaths` that holds its Source: the first that isn't a meta file.
pub fn source_file(file_paths: &[String]) -> Option<&String> {
    file_paths.iter().find(|path| !path.ends_with(META_EXTENSION))
}

/// The Source size of a `.lua` or `.luau` file's bytes (the file named `file` in errors).
pub fn lua_size(bytes: &[u8], file: &str) -> Result<u64, Error> {
    std::str::from_utf8(bytes).map_err(|_| Error::NotUtf8(file.to_owned()))?;
    let pairs = bytes.windows(CRLF.len()).filter(|window| *window == CRLF).count();
    let size = bytes.len() - pairs * (CRLF.len() - LF.len());
    Ok(size as u64)
}

/// The Source size of a `.model.json` file's text (the file named `file` in errors).
pub fn model_size(text: &str, file: &str) -> Result<u64, Error> {
    let model: Value = serde_json::from_str(text).map_err(|error| Error::json(file, error.to_string()))?;
    let properties = MODEL_PROPERTIES.iter().find_map(|key| model.get(*key));
    let source = match properties.and_then(|properties| properties.get(SOURCE)) {
        None => return Ok(0),
        Some(Value::String(source)) => source,
        Some(other) => return Err(Error::json(file, format!("{SOURCE} is {other}, not a string"))),
    };
    Ok(source.len() as u64)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sizes_lua_as_rojo_does() {
        assert_eq!(lua_size(b"return 3\n", "f").unwrap(), 9);
        assert_eq!(lua_size(b"return 2\r\nlocal a = \"\xc3\xa9\"\r\n", "f").unwrap(), 24);
        assert_eq!(lua_size(b"\xef\xbb\xbfreturn 1\r\n-- x\r\n", "f").unwrap(), 17);
        assert_eq!(lua_size(b"return 4\r", "f").unwrap(), 9);
        assert_eq!(lua_size(b"return 5\r\r\n\n\r\n", "f").unwrap(), 12);
        assert!(matches!(lua_size(b"a\xff\n", "f"), Err(Error::NotUtf8(_))));
    }

    #[test]
    fn sizes_models() {
        let model = r#"{"className": "LocalScript", "properties": {"Source": "require(x)()\né"}}"#;
        assert_eq!(model_size(model, "m").unwrap(), 15);
        assert_eq!(model_size(r#"{"Properties": {"Source": "ab"}}"#, "m").unwrap(), 2);
        assert_eq!(model_size(r#"{"className": "ModuleScript"}"#, "m").unwrap(), 0);
        assert!(model_size(r#"{"properties": {"Source": 3}}"#, "m").is_err());
    }

    #[test]
    fn picks_the_source_file() {
        let paths = ["a/X.meta.json".to_owned(), "a/X.client.luau".to_owned()];
        assert_eq!(source_file(&paths).unwrap(), "a/X.client.luau");
        assert_eq!(kind("a/X.client.luau"), Some(SourceKind::Lua));
        assert_eq!(kind("README.lua"), Some(SourceKind::Lua));
        assert_eq!(kind("Loading.model.json"), Some(SourceKind::Model));
        assert_eq!(kind("data.json"), None);
        assert_eq!(kind("m.rbxmx"), None);
    }
}
