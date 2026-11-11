//! [`Fingerprint`], a sha256 value, and [`FingerprintBuilder`], the domain-separated way to make one from fields.

use std::fmt;

use sha2::{Digest, Sha256};

use crate::error::CacheError;

/// Bytes in a fingerprint (sha256).
pub const FINGERPRINT_BYTES: usize = 32;
/// Hex digits in a fingerprint's full form ([`Fingerprint::to_hex`]).
pub const FINGERPRINT_HEX_LEN: usize = FINGERPRINT_BYTES * 2;
/// Hex digits in a fingerprint's short form ([`Fingerprint::short`]), for messages only, never for keys.
pub const SHORT_HEX_LEN: usize = 12;
/// The hex digits, lowercase, by value.
const HEX_DIGITS: &[u8; 16] = b"0123456789abcdef";
/// Bits in one hex digit.
const NIBBLE_BITS: u32 = 4;
/// The low hex digit of a byte.
const NIBBLE_MASK: u8 = 0x0f;

/// Field tags: each field of a [`FingerprintBuilder`] starts with its type's tag, so a string and the same bytes as
/// a nested fingerprint never hash alike.
const TAG_DOMAIN: u8 = 0;
const TAG_STR: u8 = 1;
const TAG_BYTES: u8 = 2;
const TAG_U64: u8 = 3;
const TAG_I64: u8 = 4;
const TAG_F64: u8 = 5;
const TAG_FINGERPRINT: u8 = 6;

/// A sha256 value: the key of a cache entry, a node's fingerprint or an output's hash.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Fingerprint([u8; FINGERPRINT_BYTES]);

impl Fingerprint {
    /// The fingerprint with these bytes.
    pub const fn from_bytes(bytes: [u8; FINGERPRINT_BYTES]) -> Self {
        Self(bytes)
    }

    /// The sha256 of `bytes` (an output's hash, a source's text).
    pub fn of_bytes(bytes: &[u8]) -> Self {
        Self(Sha256::digest(bytes).into())
    }

    /// The raw bytes.
    pub fn as_bytes(&self) -> &[u8; FINGERPRINT_BYTES] {
        &self.0
    }

    /// The full lowercase hex form, [`FINGERPRINT_HEX_LEN`] digits.
    pub fn to_hex(&self) -> String {
        let mut text = String::with_capacity(FINGERPRINT_HEX_LEN);
        for byte in self.0 {
            text.push(char::from(HEX_DIGITS[usize::from(byte >> NIBBLE_BITS)]));
            text.push(char::from(HEX_DIGITS[usize::from(byte & NIBBLE_MASK)]));
        }
        text
    }

    /// The first [`SHORT_HEX_LEN`] hex digits, for messages.
    pub fn short(&self) -> String {
        let mut text = self.to_hex();
        text.truncate(SHORT_HEX_LEN);
        text
    }

    /// Parses the full lowercase hex form ([`Fingerprint::to_hex`]); anything else is [`CacheError::BadHex`].
    pub fn from_hex(text: &str) -> Result<Self, CacheError> {
        let bad = || CacheError::BadHex(text.to_owned());
        if text.len() != FINGERPRINT_HEX_LEN {
            return Err(bad());
        }
        let mut bytes = [0u8; FINGERPRINT_BYTES];
        for (byte, [high, low]) in bytes.iter_mut().zip(text.as_bytes().as_chunks::<2>().0) {
            let high = hex_value(*high).ok_or_else(bad)?;
            let low = hex_value(*low).ok_or_else(bad)?;
            *byte = (high << NIBBLE_BITS) | low;
        }
        Ok(Self(bytes))
    }
}

/// A lowercase hex digit's value.
fn hex_value(digit: u8) -> Option<u8> {
    HEX_DIGITS
        .iter()
        .position(|&d| d == digit)
        .and_then(|v| u8::try_from(v).ok())
}

impl fmt::Display for Fingerprint {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.to_hex())
    }
}

impl fmt::Debug for Fingerprint {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "Fingerprint({})", self.short())
    }
}

/// Builds a [`Fingerprint`] from typed fields. It starts with a domain (what is being fingerprinted), and each field
/// is its type's tag, then its length as a little-endian u64, then its bytes, so no two different field lists hash
/// alike: `("ab", "c")` never equals `("a", "bc")`. Fields hash in the order they are added.
#[derive(Clone)]
pub struct FingerprintBuilder {
    hasher: Sha256,
}

impl FingerprintBuilder {
    /// A builder in the domain `domain` (for example `"graph.node"`), so fingerprints of different things never
    /// collide.
    pub fn new(domain: &str) -> Self {
        let mut builder = Self { hasher: Sha256::new() };
        builder.field(TAG_DOMAIN, domain.as_bytes());
        builder
    }

    fn field(&mut self, tag: u8, value: &[u8]) {
        // usize is at most 64 bits on every target Rust supports, so the length is exact.
        let length = value.len() as u64;
        self.hasher.update([tag]);
        self.hasher.update(length.to_le_bytes());
        self.hasher.update(value);
    }

    /// Adds a string field.
    #[must_use]
    pub fn str(mut self, value: &str) -> Self {
        self.field(TAG_STR, value.as_bytes());
        self
    }

    /// Adds a bytes field.
    #[must_use]
    pub fn bytes(mut self, value: &[u8]) -> Self {
        self.field(TAG_BYTES, value);
        self
    }

    /// Adds an unsigned integer field.
    #[must_use]
    pub fn u64(mut self, value: u64) -> Self {
        self.field(TAG_U64, &value.to_le_bytes());
        self
    }

    /// Adds a signed integer field.
    #[must_use]
    pub fn i64(mut self, value: i64) -> Self {
        self.field(TAG_I64, &value.to_le_bytes());
        self
    }

    /// Adds a float field by its bits, so `0.0` and `-0.0` (and NaNs with different payloads) differ.
    #[must_use]
    pub fn f64(mut self, value: f64) -> Self {
        self.field(TAG_F64, &value.to_bits().to_le_bytes());
        self
    }

    /// Adds a nested fingerprint field.
    #[must_use]
    pub fn fingerprint(mut self, value: &Fingerprint) -> Self {
        self.field(TAG_FINGERPRINT, &value.0);
        self
    }

    /// The fingerprint of the domain and every field added.
    pub fn finish(self) -> Fingerprint {
        Fingerprint(self.hasher.finalize().into())
    }
}
