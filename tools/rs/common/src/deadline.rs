//! A wait's deadline (docs/BUILDER.md "Every wait ends by itself"): a whole, non-zero number of seconds, written with
//! a named unit, `90s`, `20m` or `2h`, or as a bare number of seconds. [`Deadline`]'s text form is what
//! [`crate::runlog::wait_command`] prints and what `mwait` parses, so the two always agree.

use std::fmt;
use std::num::NonZeroU64;
use std::str::FromStr;
use std::time::Duration;

/// The unit of seconds.
pub const SECONDS_UNIT: char = 's';
/// The unit of minutes.
pub const MINUTES_UNIT: char = 'm';
/// The unit of hours.
pub const HOURS_UNIT: char = 'h';
/// Seconds in a second: a bare number's unit.
pub const SECONDS_PER_SECOND: u64 = 1;
/// Seconds in a minute.
pub const SECONDS_PER_MINUTE: u64 = 60;
/// Seconds in an hour.
pub const SECONDS_PER_HOUR: u64 = 60 * SECONDS_PER_MINUTE;
/// Each unit with its seconds, largest first (the order [`Deadline`]'s text form tries them in).
const UNITS: [(char, u64); 3] = [
    (HOURS_UNIT, SECONDS_PER_HOUR),
    (MINUTES_UNIT, SECONDS_PER_MINUTE),
    (SECONDS_UNIT, SECONDS_PER_SECOND),
];

/// A wait's deadline: how long after the wait starts it gives up. Never zero.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub struct Deadline(NonZeroU64);

impl Deadline {
    /// The deadline of `seconds`.
    pub const fn new(seconds: NonZeroU64) -> Self {
        Self(seconds)
    }

    /// Its whole seconds.
    pub fn seconds(self) -> u64 {
        self.0.get()
    }

    /// Its length.
    pub fn duration(self) -> Duration {
        Duration::from_secs(self.0.get())
    }
}

impl fmt::Display for Deadline {
    /// The text form, in the largest unit that holds it exactly: `2h`, `20m`, `90s`.
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let seconds = self.0.get();
        let (unit, size) = UNITS
            .into_iter()
            .find(|(_, size)| seconds.is_multiple_of(*size))
            .unwrap_or((SECONDS_UNIT, SECONDS_PER_SECOND));
        write!(f, "{}{unit}", seconds / size)
    }
}

/// Why a deadline's text didn't parse.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum DeadlineError {
    /// The text is not a whole number with an optional named unit.
    Unparsable(String),
    /// The deadline is zero.
    Zero(String),
    /// The deadline is too long to hold in seconds.
    TooLong(String),
}

impl fmt::Display for DeadlineError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Unparsable(text) => write!(
                f,
                "deadline {text:?}: not a whole number of seconds, or one with a unit \
                 ({SECONDS_UNIT}, {MINUTES_UNIT} or {HOURS_UNIT})"
            ),
            Self::Zero(text) => write!(f, "deadline {text:?}: zero, so the wait would end at once"),
            Self::TooLong(text) => write!(f, "deadline {text:?}: too long"),
        }
    }
}

impl std::error::Error for DeadlineError {}

impl FromStr for Deadline {
    type Err = DeadlineError;

    /// Parses `90s`, `20m`, `2h` or a bare number of seconds.
    fn from_str(text: &str) -> Result<Self, Self::Err> {
        let unparsable = || DeadlineError::Unparsable(text.to_owned());
        let (number, size) = match UNITS.into_iter().find(|(unit, _)| text.ends_with(*unit)) {
            Some((unit, size)) => (&text[..text.len() - unit.len_utf8()], size),
            None => (text, SECONDS_PER_SECOND),
        };
        if number.is_empty() || !number.bytes().all(|byte| byte.is_ascii_digit()) {
            return Err(unparsable());
        }
        let count: u64 = number.parse().map_err(|_| DeadlineError::TooLong(text.to_owned()))?;
        let seconds = count
            .checked_mul(size)
            .ok_or_else(|| DeadlineError::TooLong(text.to_owned()))?;
        NonZeroU64::new(seconds)
            .map(Self)
            .ok_or_else(|| DeadlineError::Zero(text.to_owned()))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn seconds(text: &str) -> u64 {
        text.parse::<Deadline>().unwrap().seconds()
    }

    #[test]
    fn parses_units_and_bare_seconds() {
        assert_eq!(seconds("90s"), 90);
        assert_eq!(seconds("20m"), 1200);
        assert_eq!(seconds("2h"), 7200);
        assert_eq!(seconds("45"), 45);
    }

    #[test]
    fn rejects_bad_text() {
        for text in ["", "s", "1.5m", "-3s", "10d", "m5", " 5s", "5 s", "1h30m"] {
            assert_eq!(
                text.parse::<Deadline>(),
                Err(DeadlineError::Unparsable(text.to_owned())),
                "{text}"
            );
        }
        for text in ["0", "0s", "0m", "00h"] {
            assert_eq!(text.parse::<Deadline>(), Err(DeadlineError::Zero(text.to_owned())));
        }
        let huge = format!("{}h", u64::MAX);
        assert_eq!(huge.parse::<Deadline>(), Err(DeadlineError::TooLong(huge.clone())));
        let past = "99999999999999999999999";
        assert_eq!(past.parse::<Deadline>(), Err(DeadlineError::TooLong(past.to_owned())));
    }

    #[test]
    fn text_round_trips_in_the_largest_exact_unit() {
        for (text, shown) in [
            ("90s", "90s"),
            ("120", "2m"),
            ("20m", "20m"),
            ("7200s", "2h"),
            ("61m", "61m"),
        ] {
            let deadline: Deadline = text.parse().unwrap();
            assert_eq!(deadline.to_string(), shown);
            assert_eq!(shown.parse::<Deadline>(), Ok(deadline));
        }
    }
}
