//! An entry file's contents: a header ([`ENTRY_MAGIC`], the payload's length and its sha256), then the payload. The
//! header is how a corrupt entry is told from a good one, and its sha256 is the payload's hash a reader needs anyway
//! (a graph node's output hash).

use crate::error::CorruptReason;
use crate::fingerprint::{FINGERPRINT_BYTES, Fingerprint};

/// The first bytes of every entry file (the format's name and version).
pub const ENTRY_MAGIC: &[u8; 8] = b"MLCACHE1";
/// Bytes of the payload length field (a little-endian u64).
const LENGTH_BYTES: usize = 8;
/// Bytes before the payload.
pub const HEADER_BYTES: usize = ENTRY_MAGIC.len() + LENGTH_BYTES + FINGERPRINT_BYTES;

/// An entry file's bytes for `payload`.
pub fn encode(payload: &[u8]) -> Vec<u8> {
    let mut bytes = Vec::with_capacity(HEADER_BYTES + payload.len());
    bytes.extend_from_slice(ENTRY_MAGIC);
    // usize is at most 64 bits on every target Rust supports, so the length is exact.
    bytes.extend_from_slice(&(payload.len() as u64).to_le_bytes());
    bytes.extend_from_slice(Fingerprint::of_bytes(payload).as_bytes());
    bytes.extend_from_slice(payload);
    bytes
}

/// The payload length and sha256 a header names, given the entry file's total length.
pub fn parse_header(header: &[u8], file_len: u64) -> Result<Fingerprint, CorruptReason> {
    let header = header.get(..HEADER_BYTES).ok_or(CorruptReason::Truncated)?;
    let (magic, rest) = header.split_at(ENTRY_MAGIC.len());
    if magic != ENTRY_MAGIC {
        return Err(CorruptReason::BadMagic);
    }
    let (length, digest) = rest.split_at(LENGTH_BYTES);
    let length = u64::from_le_bytes(length.try_into().map_err(|_| CorruptReason::Truncated)?);
    if Some(length) != file_len.checked_sub(HEADER_BYTES as u64) {
        return Err(CorruptReason::BadLength);
    }
    let digest: [u8; FINGERPRINT_BYTES] = digest.try_into().map_err(|_| CorruptReason::Truncated)?;
    Ok(Fingerprint::from_bytes(digest))
}

/// A whole entry file's payload and its sha256, checked against the header.
pub fn decode(mut bytes: Vec<u8>) -> Result<(Vec<u8>, Fingerprint), CorruptReason> {
    let file_len = bytes.len() as u64;
    let digest = parse_header(&bytes, file_len)?;
    let payload = bytes.split_off(HEADER_BYTES);
    if Fingerprint::of_bytes(&payload) != digest {
        return Err(CorruptReason::BadDigest);
    }
    Ok((payload, digest))
}
