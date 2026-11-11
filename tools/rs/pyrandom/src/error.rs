//! The crate's error: each argument check CPython 3.9 makes, with its message, plus the limits of the Rust types.

use std::fmt;

/// An argument a method refuses. The randrange and sample messages are CPython 3.9's own text; the empty `choice` and
/// [`Error::TooManyBits`] messages are this crate's (CPython raises an indexing error for the first and has no limit
/// for the second).
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Error {
    /// `randrange(stop)` with `stop <= 0`: CPython's "empty range for randrange()".
    EmptyRangeBelow,
    /// `randrange(start, stop)` with `stop <= start`: CPython's "empty range for randrange() (start, stop, width)".
    EmptyRange {
        /// The range's start.
        start: i128,
        /// The range's stop.
        stop: i128,
        /// `stop - start`.
        width: i128,
    },
    /// A non-unit step whose range holds no value: CPython's "empty range for randrange()".
    EmptySteppedRange,
    /// `randrange(start, stop, 0)`: CPython's "zero step for randrange()".
    ZeroStep,
    /// `sample(population, k)` with `k` above the population's size: CPython's "Sample larger than population or is
    /// negative".
    SampleTooLarge,
    /// `choice` of an empty sequence (CPython raises `IndexError` from the empty sequence's indexing).
    EmptySequence,
    /// `getrandbits(k)` with `k` above [`crate::GETRANDBITS_MAX`], the widest integer this crate returns.
    TooManyBits {
        /// The bits asked for.
        bits: u32,
    },
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::EmptyRangeBelow | Self::EmptySteppedRange => write!(f, "empty range for randrange()"),
            Self::EmptyRange { start, stop, width } => {
                write!(f, "empty range for randrange() ({start}, {stop}, {width})")
            }
            Self::ZeroStep => write!(f, "zero step for randrange()"),
            Self::SampleTooLarge => write!(f, "Sample larger than population or is negative"),
            Self::EmptySequence => write!(f, "Cannot choose from an empty sequence"),
            Self::TooManyBits { bits } => write!(
                f,
                "getrandbits({bits}): more than {} bits do not fit the returned integer",
                crate::GETRANDBITS_MAX
            ),
        }
    }
}

impl std::error::Error for Error {}
