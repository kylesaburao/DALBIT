//! A node's [`Output`]: bytes made by postcard, a compact serde format whose bytes are a pure function of the value
//! (fixed field order, varint integers, floats by their bits, no padding).

use std::fmt;

use serde::Serialize;
use serde::de::DeserializeOwned;

/// A node's output, or a source item's value: the encoded bytes.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Output(Vec<u8>);

impl Output {
    /// Wraps bytes already encoded (for example a cache hit).
    pub fn from_bytes(bytes: Vec<u8>) -> Self {
        Self(bytes)
    }

    /// The bytes.
    pub fn as_bytes(&self) -> &[u8] {
        &self.0
    }

    /// The bytes, owned.
    pub fn into_bytes(self) -> Vec<u8> {
        self.0
    }
}

/// A value that couldn't be encoded or decoded.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CodecError {
    /// postcard couldn't encode the value.
    Encode(String),
    /// postcard couldn't decode the bytes as the type asked for.
    Decode(String),
    /// The bytes decoded with this many left over: they hold another type.
    TrailingBytes(usize),
}

impl fmt::Display for CodecError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Encode(reason) => write!(f, "encode: {reason}"),
            Self::Decode(reason) => write!(f, "decode: {reason}"),
            Self::TrailingBytes(count) => write!(f, "decode: {count} bytes left over"),
        }
    }
}

impl std::error::Error for CodecError {}

/// Encodes `value` as an [`Output`] with postcard. The bytes are what is cached and hashed, so `T` must hold no
/// `HashMap` or `HashSet` (their order varies run to run): use `BTreeMap`, `BTreeSet` or sorted `Vec`s.
pub fn encode<T: Serialize + ?Sized>(value: &T) -> Result<Output, CodecError> {
    postcard::to_allocvec(value)
        .map(Output)
        .map_err(|e| CodecError::Encode(e.to_string()))
}

/// Decodes `bytes` as a `T`, using every byte.
pub fn decode<T: DeserializeOwned>(bytes: &[u8]) -> Result<T, CodecError> {
    let (value, rest) = postcard::take_from_bytes(bytes).map_err(|e| CodecError::Decode(e.to_string()))?;
    if !rest.is_empty() {
        return Err(CodecError::TrailingBytes(rest.len()));
    }
    Ok(value)
}
