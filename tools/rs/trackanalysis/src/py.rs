//! Python's numeric and text semantics where the port's outputs depend on them bit for bit: CPython 3.12+'s `sum` of
//! floats (Neumaier's compensated sum), `x ** 2` (the C library's `pow`), two-argument `max` and `min` (the first wins
//! a tie), `int(x)` and `round(x)` on a float, `repr` of a float, `%`-formatting of a float, `float(text)`,
//! `str.strip`'s whitespace, a text file's universal newlines, `str.splitlines` and `zlib.crc32`.

use std::hint::black_box;

/// The exponent of `x ** 2`.
const SQUARE: f64 = 2.0;
/// Python's `repr` of a float switches to exponent form below this decimal exponent.
const REPR_EXP_LOW: i32 = -4;
/// Python's `repr` of a float switches to exponent form at or above this decimal exponent.
const REPR_EXP_HIGH: i32 = 16;
/// The fewest digits Python writes a `repr` exponent with.
const REPR_EXP_DIGITS: usize = 2;
/// `float(text)`'s names of the infinities and NaN, matched without case.
const INF_NAMES: [&str; 2] = ["inf", "infinity"];
const NAN_NAME: &str = "nan";
/// Python's text for the infinities and NaN in `repr` and `%`-formatting.
const INF_TEXT: &str = "inf";
const NAN_TEXT: &str = "nan";
/// The control characters Python's `str.isspace` counts besides Unicode's White_Space (the information separators).
const SEPARATORS: std::ops::RangeInclusive<char> = '\u{1c}'..='\u{1f}';
/// `str.splitlines`' line boundaries besides `\n` and `\r` (vertical tab, form feed, the separators, NEL, LS, PS).
const LINE_BREAKS: [char; 9] = [
    '\u{b}', '\u{c}', '\u{1c}', '\u{1d}', '\u{1e}', '\u{85}', '\u{2028}', '\u{2029}', '\n',
];
/// zlib's CRC-32 polynomial (reflected).
const CRC32_POLY: u32 = 0xEDB8_8320;
/// The CRC-32's initial value and final mask.
const CRC32_MASK: u32 = 0xFFFF_FFFF;

/// `sum(values)` for floats on CPython 3.12 and later: Neumaier's compensated sum, the compensation added at the end
/// only when it is non-zero and finite. An empty sum is 0.
pub fn fsum<I: IntoIterator<Item = f64>>(values: I) -> f64 {
    let (mut hi, mut lo) = (0.0_f64, 0.0_f64);
    for x in values {
        let t = hi + x;
        if hi.abs() >= x.abs() {
            lo += (hi - t) + x;
        } else {
            lo += (x - t) + hi;
        }
        hi = t;
    }
    if lo != 0.0 && lo.is_finite() { hi + lo } else { hi }
}

/// `x ** 2` on a float: CPython calls the C library's `pow`, so this does too (the exponent is hidden from the
/// optimiser, which would otherwise rewrite it as `x * x`).
#[must_use]
pub fn pow2(x: f64) -> f64 {
    x.powf(black_box(SQUARE))
}

/// `max(a, b)`: `a` unless `b` is greater.
#[must_use]
pub fn max2(a: f64, b: f64) -> f64 {
    if b > a { b } else { a }
}

/// `min(a, b)`: `a` unless `b` is less.
#[must_use]
pub fn min2(a: f64, b: f64) -> f64 {
    if b < a { b } else { a }
}

/// `int(x)` on a float: toward zero (saturating where Python's int would be larger than an i64).
#[must_use]
#[allow(clippy::cast_possible_truncation)]
pub fn int(x: f64) -> i64 {
    x.trunc() as i64
}

/// `round(x)` on a float: to the nearest integer, a tie to the even one.
#[must_use]
#[allow(clippy::cast_possible_truncation)]
pub fn round(x: f64) -> i64 {
    x.round_ties_even() as i64
}

/// `round(x, digits)` on a float.
#[must_use]
pub fn round_to(x: f64, digits: i32) -> f64 {
    geom::pymath::round::pyround(x, digits)
}

/// `repr(x)` of a float: the shortest digits that read back as `x`, in fixed form for decimal exponents from
/// `REPR_EXP_LOW` up to `REPR_EXP_HIGH` (with `.0` when whole), else `d.ddde+XX`.
#[must_use]
pub fn repr(x: f64) -> String {
    if !x.is_finite() {
        return special(x, false);
    }
    let sci = format!("{:e}", x.abs());
    let (mantissa, exp) = sci.split_once('e').unwrap_or((sci.as_str(), "0"));
    let exp: i32 = exp.parse().unwrap_or(0);
    let digits: String = mantissa.chars().filter(char::is_ascii_digit).collect();
    let sign = if x.is_sign_negative() { "-" } else { "" };
    if (REPR_EXP_LOW..REPR_EXP_HIGH).contains(&exp) {
        let point = exp + 1;
        let body = if point <= 0 {
            format!("0.{}{digits}", "0".repeat(point.unsigned_abs() as usize))
        } else {
            let point = point.unsigned_abs() as usize;
            if digits.len() <= point {
                format!("{digits}{}.0", "0".repeat(point - digits.len()))
            } else {
                format!("{}.{}", &digits[..point], &digits[point..])
            }
        };
        return format!("{sign}{body}");
    }
    let (first, rest) = digits.split_at(1);
    let mantissa = if rest.is_empty() {
        first.to_owned()
    } else {
        format!("{first}.{rest}")
    };
    let exp_sign = if exp < 0 { '-' } else { '+' };
    format!(
        "{sign}{mantissa}e{exp_sign}{:0width$}",
        exp.unsigned_abs(),
        width = REPR_EXP_DIGITS
    )
}

/// `"%.<precision>f" % x`, with `plus` the `%+` flag.
#[must_use]
pub fn fixed(x: f64, precision: usize, plus: bool) -> String {
    if !x.is_finite() {
        return special(x, plus);
    }
    if plus {
        format!("{x:+.precision$}")
    } else {
        format!("{x:.precision$}")
    }
}

/// Python's text of an infinity or NaN, signed as `%+` or a negative value asks.
fn special(x: f64, plus: bool) -> String {
    let body = if x.is_nan() { NAN_TEXT } else { INF_TEXT };
    if x.is_sign_negative() && !x.is_nan() {
        format!("-{body}")
    } else if plus {
        format!("+{body}")
    } else {
        body.to_owned()
    }
}

/// Whether Python's `str.isspace` holds for `c`.
#[must_use]
pub fn is_space(c: char) -> bool {
    c.is_whitespace() || SEPARATORS.contains(&c)
}

/// `text.strip()`.
#[must_use]
pub fn strip(text: &str) -> &str {
    text.trim_matches(is_space)
}

/// `text.split()`: the runs of non-whitespace.
pub fn split_words(text: &str) -> impl Iterator<Item = &str> {
    text.split(is_space).filter(|w| !w.is_empty())
}

/// `float(text)`: surrounding whitespace dropped, single underscores between digits allowed, `inf`, `infinity` and
/// `nan` in any case with an optional sign, else Rust's reading of the same decimal grammar; `None` where Python
/// raises `ValueError`.
#[must_use]
pub fn float(text: &str) -> Option<f64> {
    let text = strip(text);
    let (negative, unsigned) = match text.as_bytes().first() {
        Some(b'-') => (true, &text[1..]),
        Some(b'+') => (false, &text[1..]),
        _ => (false, text),
    };
    if unsigned.starts_with(['+', '-']) {
        return None;
    }
    let lower = unsigned.to_ascii_lowercase();
    if INF_NAMES.contains(&lower.as_str()) {
        return Some(if negative { f64::NEG_INFINITY } else { f64::INFINITY });
    }
    if lower == NAN_NAME {
        return Some(if negative { -f64::NAN } else { f64::NAN });
    }
    let bytes = unsigned.as_bytes();
    let mut plain = String::with_capacity(unsigned.len());
    for (i, &b) in bytes.iter().enumerate() {
        if b == b'_' {
            let digit_before = i > 0 && bytes[i - 1].is_ascii_digit();
            let digit_after = bytes.get(i + 1).is_some_and(u8::is_ascii_digit);
            if !(digit_before && digit_after) {
                return None;
            }
            continue;
        }
        if !(b.is_ascii_digit() || matches!(b, b'.' | b'e' | b'E' | b'+' | b'-')) {
            return None;
        }
        plain.push(char::from(b));
    }
    let value: f64 = plain.parse().ok()?;
    Some(if negative { -value } else { value })
}

/// A text file's lines as Python's text mode reads them (universal newlines: `\n`, `\r\n` and `\r` each end a line),
/// each without its ending.
pub fn file_lines(text: &str) -> Vec<&str> {
    let mut out = Vec::new();
    let bytes = text.as_bytes();
    let (mut start, mut i) = (0, 0);
    while i < bytes.len() {
        match bytes[i] {
            b'\n' => {
                out.push(&text[start..i]);
                start = i + 1;
            }
            b'\r' => {
                out.push(&text[start..i]);
                if bytes.get(i + 1) == Some(&b'\n') {
                    i += 1;
                }
                start = i + 1;
            }
            _ => {}
        }
        i += 1;
    }
    if start < bytes.len() {
        out.push(&text[start..]);
    }
    out
}

/// `text.splitlines()`.
pub fn splitlines(text: &str) -> Vec<&str> {
    let mut out = Vec::new();
    let mut start = 0;
    let mut chars = text.char_indices().peekable();
    while let Some((i, c)) = chars.next() {
        if c == '\r' {
            out.push(&text[start..i]);
            start = i + c.len_utf8();
            if let Some(&(j, '\n')) = chars.peek() {
                chars.next();
                start = j + 1;
            }
        } else if LINE_BREAKS.contains(&c) {
            out.push(&text[start..i]);
            start = i + c.len_utf8();
        }
    }
    if start < text.len() {
        out.push(&text[start..]);
    }
    out
}

/// `zlib.crc32(bytes)`.
#[must_use]
pub fn crc32(bytes: &[u8]) -> u32 {
    let mut crc = CRC32_MASK;
    for &b in bytes {
        crc ^= u32::from(b);
        for _ in 0..u8::BITS {
            let low = crc & 1;
            crc >>= 1;
            if low != 0 {
                crc ^= CRC32_POLY;
            }
        }
    }
    crc ^ CRC32_MASK
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fsum_is_compensated_as_python_3_12() {
        // python3 -c 'print(repr(sum([0.1] * 10)), repr(sum([1e100, 1.0, -1e100, 1.0])))' gives 1.0 and 2.0
        assert_eq!(fsum([0.1; 10]), 1.0);
        assert_eq!(fsum([1e100, 1.0, -1e100, 1.0]), 1.0 + 1.0);
        assert_eq!(fsum(std::iter::empty()), 0.0);
    }

    #[test]
    fn repr_matches_python() {
        let cases = [
            (0.1, "0.1"),
            (1.0, "1.0"),
            (-0.0, "-0.0"),
            (0.001, "0.001"),
            (0.0001, "0.0001"),
            (0.000_01, "1e-05"),
            (123.456, "123.456"),
            (1e16, "1e+16"),
            (1.5e300, "1.5e+300"),
            (1e15, "1000000000000000.0"),
            (f64::INFINITY, "inf"),
            (f64::NAN, "nan"),
        ];
        for (x, text) in cases {
            assert_eq!(repr(x), text, "{x}");
        }
    }

    #[test]
    fn fixed_matches_percent_formatting() {
        // '%.2f|%.1f|%.0f|%+.2f' % (x, x, x, x) for each x, from CPython
        let cases = [
            (0.125, "0.12|0.1|0|+0.12"),
            (0.375, "0.38|0.4|0|+0.38"),
            (2.5, "2.50|2.5|2|+2.50"),
            (-0.001, "-0.00|-0.0|-0|-0.00"),
            (0.0, "0.00|0.0|0|+0.00"),
        ];
        for (x, text) in cases {
            let got = [
                fixed(x, 2, false),
                fixed(x, 1, false),
                fixed(x, 0, false),
                fixed(x, 2, true),
            ]
            .join("|");
            assert_eq!(got, text, "{x}");
        }
        assert_eq!(fixed(f64::NAN, 2, true), "+nan");
    }

    #[test]
    fn float_reads_as_python() {
        assert_eq!(float(" 1.5 "), Some(1.5));
        assert_eq!(float("1_000.5"), Some(1000.5));
        assert_eq!(float("1__0"), None);
        assert_eq!(float("_1"), None);
        assert_eq!(float("-Infinity"), Some(f64::NEG_INFINITY));
        assert!(float("nan").is_some_and(f64::is_nan));
        assert_eq!(float(".5e-1"), Some(0.05));
        assert_eq!(float(""), None);
        assert_eq!(float("t"), None);
        assert_eq!(float("0x10"), None);
    }

    #[test]
    fn lines_split_as_python() {
        assert_eq!(file_lines("a\r\nb\rc\n\nd"), vec!["a", "b", "c", "", "d"]);
        assert_eq!(splitlines("a\r\nb\u{1c}c\n"), vec!["a", "b", "c"]);
        assert_eq!(strip("\u{1f} x \t"), "x");
    }

    #[test]
    fn rounding_is_half_even() {
        assert_eq!(round(2.5), 2);
        assert_eq!(round(3.5), 4);
        assert_eq!(round(-0.5), 0);
        assert_eq!(int(-0.9), 0);
        assert_eq!(round_to(0.0625, 3), 0.062);
    }

    #[test]
    fn crc32_matches_zlib() {
        // python3 -c 'import zlib; print(zlib.crc32(b"hello"))'
        assert_eq!(crc32(b"hello"), 907_060_870);
        assert_eq!(crc32(b""), 0);
    }
}
