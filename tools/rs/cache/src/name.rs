//! Entry file names: `<item>.<fingerprint hex>.bin`, with the item sanitised so two different items never share a
//! name, on a case-insensitive file system included.

use crate::error::CacheError;
use crate::fingerprint::{FINGERPRINT_HEX_LEN, Fingerprint};

/// The characters an item keeps in its file name; every other byte (uppercase letters included, since macOS file
/// names ignore case) is percent-encoded as `%` and two lowercase hex digits.
pub const ITEM_CHARS: &str = "abcdefghijklmnopqrstuvwxyz0123456789._-";
/// The characters a tool name may hold (it names the folder `cache/<tool>/`, so it is never encoded).
pub const TOOL_CHARS: &str = "abcdefghijklmnopqrstuvwxyz0123456789_-";
/// Starts a percent-encoded byte.
const ESCAPE: char = '%';
/// Encoded in front of a name, so no entry is a hidden file.
const DOT: u8 = b'.';
/// The hex digits of an escaped byte.
const ESCAPE_HEX: &[u8; 16] = b"0123456789abcdef";
/// Bits in one hex digit.
const NIBBLE_BITS: u32 = 4;
/// The low hex digit of a byte.
const NIBBLE_MASK: u8 = 0x0f;
/// Joins an entry name's parts.
const SEPARATOR: char = '.';
/// An entry file's extension.
pub const ENTRY_SUFFIX: &str = ".bin";
/// A temp file's extension: never [`ENTRY_SUFFIX`], so a half-written file is never read as an entry.
pub const TEMP_SUFFIX: &str = ".tmp";
/// The longest file name the file systems in use take, in bytes (APFS and ext4).
const NAME_MAX: usize = 255;
/// Decimal digits of the largest pid (a u32) and of the largest temp counter (a u64), in a temp name's tag.
const PID_DIGITS: usize = 10;
const COUNTER_DIGITS: usize = 20;
/// The longest temp tag, `.<pid>-<counter>.tmp`.
const TEMP_TAG_MAX: usize = 1 + PID_DIGITS + 1 + COUNTER_DIGITS + TEMP_SUFFIX.len();
/// The longest encoded item, in bytes, so an entry's temp name (`<item>.<fingerprint>.bin<tag>`) stays inside
/// [`NAME_MAX`].
pub const MAX_ITEM_BYTES: usize =
    NAME_MAX - SEPARATOR.len_utf8() - FINGERPRINT_HEX_LEN - ENTRY_SUFFIX.len() - TEMP_TAG_MAX;

/// Checks a tool name: non-empty, every character from [`TOOL_CHARS`].
pub fn check_tool(tool: &str) -> Result<(), CacheError> {
    if tool.is_empty() || !tool.chars().all(|c| TOOL_CHARS.contains(c)) {
        return Err(CacheError::BadTool(tool.to_owned()));
    }
    Ok(())
}

/// The item's file-name form: characters from [`ITEM_CHARS`] kept, every other byte (and a leading `.`) written as
/// `%xx`. The encoding is one-to-one, so two different items never share a file name.
pub fn encode_item(item: &str) -> Result<String, CacheError> {
    if item.is_empty() {
        return Err(CacheError::EmptyItem);
    }
    let mut name = String::with_capacity(item.len());
    for (index, byte) in item.bytes().enumerate() {
        let keep = ITEM_CHARS.as_bytes().contains(&byte) && !(index == 0 && byte == DOT);
        if keep {
            name.push(char::from(byte));
        } else {
            name.push(ESCAPE);
            name.push(char::from(ESCAPE_HEX[usize::from(byte >> NIBBLE_BITS)]));
            name.push(char::from(ESCAPE_HEX[usize::from(byte & NIBBLE_MASK)]));
        }
    }
    if name.len() > MAX_ITEM_BYTES {
        return Err(CacheError::ItemTooLong(item.to_owned()));
    }
    Ok(name)
}

/// The entry file name of an encoded item at `fingerprint`.
pub fn entry_name(encoded: &str, fingerprint: &Fingerprint) -> String {
    format!("{encoded}{SEPARATOR}{}{ENTRY_SUFFIX}", fingerprint.to_hex())
}

/// The fingerprint of an entry file name when it belongs to the encoded item exactly, read from the right (the item
/// may hold dots): `None` for another item's entry, a temp file or any other name.
pub fn entry_fingerprint(file_name: &str, encoded: &str) -> Option<Fingerprint> {
    let stem = file_name.strip_suffix(ENTRY_SUFFIX)?;
    let split = stem.len().checked_sub(FINGERPRINT_HEX_LEN)?;
    let (head, hex) = (stem.get(..split)?, stem.get(split..)?);
    let item = head.strip_suffix(SEPARATOR)?;
    if item != encoded {
        return None;
    }
    Fingerprint::from_hex(hex).ok()
}
