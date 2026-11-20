//! Luau literals of the compiler's data (generate.py `literal`): exact double literals, explicit infinities for the
//! compiler's tagged sentinels, strings as Python's `json.dumps` writes them with `\u00xx` as Luau's `\u{00xx}`, tables
//! with their keys sorted.
//!
//! Numbers are written with 17 significant digits (`%.17g`: [`g17`]) and a negative zero as `-0.0`; a number that isn't
//! finite, a `null` and a non-data value fail.

use std::fmt::Write as _;
use std::sync::LazyLock;

use regex::Regex;
use serde_json::Value;

use crate::error::{self, Result};
use crate::names::{NUMBER_TAG, NUMBER_TAG_INFINITY};
use crate::pyjson::dumps_str_unicode;

/// Significant digits of a number.
const DIGITS: usize = 17;
/// A `%g` number is written with an exponent below this decimal exponent and from [`DIGITS`] up.
const EXP_LOW: i32 = -4;
/// The Luau for a negative zero (`%.17g` writes `-0`, which Luau reads as an integer zero).
const NEGATIVE_ZERO: &str = "-0.0";
/// A JSON `\uXXXX` escape in a dumped string, and its Luau form `\u{XXXX}`.
static UNICODE_ESCAPE: LazyLock<Option<Regex>> = LazyLock::new(|| Regex::new(r"\\u([0-9a-fA-F]{4})").ok());
const UNICODE_ESCAPE_LUAU: &str = r"\u{$1}";

/// C's `%.17g` of a finite number (Python's `format(x, ".17g")`).
#[must_use]
pub fn g17(x: f64) -> String {
    if x == 0.0 {
        return if x.is_sign_negative() { "-0" } else { "0" }.to_owned();
    }
    let sci = format!("{:.*e}", DIGITS - 1, x.abs());
    let (mantissa, exponent) = sci.split_once('e').unwrap_or((sci.as_str(), "0"));
    let exponent: i32 = exponent.parse().unwrap_or(0);
    let digits: String = mantissa.chars().filter(char::is_ascii_digit).collect();
    let sign = if x < 0.0 { "-" } else { "" };
    let trimmed = digits.trim_end_matches('0');
    let trimmed = if trimmed.is_empty() { "0" } else { trimmed };
    let digit_count = i32::try_from(DIGITS).unwrap_or(i32::MAX);
    if exponent < EXP_LOW || exponent >= digit_count {
        let (head, rest) = trimmed.split_at(1);
        let rest = if rest.is_empty() {
            String::new()
        } else {
            format!(".{rest}")
        };
        let esign = if exponent < 0 { '-' } else { '+' };
        return format!("{sign}{head}{rest}e{esign}{:02}", exponent.abs());
    }
    if exponent >= 0 {
        let point = usize::try_from(exponent + 1).unwrap_or(0);
        let (whole, fraction) = digits.split_at(point);
        let fraction = fraction.trim_end_matches('0');
        return if fraction.is_empty() {
            format!("{sign}{whole}")
        } else {
            format!("{sign}{whole}.{fraction}")
        };
    }
    format!(
        "{sign}0.{}{trimmed}",
        "0".repeat(usize::try_from(-exponent - 1).unwrap_or(0))
    )
}

/// A number as generate.py `literal` writes it.
fn number(x: f64) -> Result<String> {
    if !x.is_finite() {
        return error::value("untagged non-finite number");
    }
    Ok(if x == 0.0 && x.is_sign_negative() {
        NEGATIVE_ZERO.to_owned()
    } else {
        g17(x)
    })
}

/// A string as a Luau string literal.
#[must_use]
pub fn string(text: &str) -> String {
    let dumped = dumps_str_unicode(text);
    match UNICODE_ESCAPE.as_ref() {
        Some(re) => re.replace_all(&dumped, UNICODE_ESCAPE_LUAU).into_owned(),
        None => dumped,
    }
}

/// The Luau literal of `value`.
pub fn literal(value: &Value) -> Result<String> {
    let mut out = String::new();
    write_value(value, &mut out)?;
    Ok(out)
}

fn write_value(value: &Value, out: &mut String) -> Result<()> {
    match value {
        Value::Bool(flag) => out.push_str(if *flag { "true" } else { "false" }),
        Value::Number(n) => match n.as_f64() {
            Some(x) => out.push_str(&number(x)?),
            None => return error::value("untagged non-finite number"),
        },
        Value::String(text) => out.push_str(&string(text)),
        Value::Array(items) => {
            out.push('{');
            for (i, item) in items.iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                write_value(item, out)?;
            }
            out.push('}');
        }
        Value::Object(map) => {
            if map.len() == 1
                && let Some(tag) = map.get(NUMBER_TAG)
            {
                let infinity = if tag.as_str() == Some(NUMBER_TAG_INFINITY) {
                    "math.huge"
                } else {
                    "-math.huge"
                };
                out.push_str(infinity);
                return Ok(());
            }
            out.push('{');
            for (i, (key, item)) in map.iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                let _ = write!(out, "[{}]=", string(key));
                write_value(item, out)?;
            }
            out.push('}');
        }
        Value::Null => return error::value("non-data value: NoneType"),
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn lit(value: &Value) -> String {
        literal(value).unwrap_or_else(|e| panic!("{e}"))
    }

    /// Expected texts from Python 3: `format(x, ".17g")`.
    #[test]
    fn numbers_match_python_g17() {
        for (x, expected) in [
            (2f64.powi(-25), "2.9802322387695312e-08"),
            (1e16, "10000000000000000"),
            (0.1, "0.10000000000000001"),
            (5e-324, "4.9406564584124654e-324"),
            (1.797_693_134_862_315_7e308, "1.7976931348623157e+308"),
            (123_456_789_012_345_678.0, "1.2345678901234568e+17"),
            (1e-5, "1.0000000000000001e-05"),
            (0.0001, "0.0001"),
            (3.0, "3"),
            (100.0, "100"),
            (1e17, "1e+17"),
            (9.5, "9.5"),
            (-2.5e-7, "-2.4999999999999999e-07"),
            (0.0, "0"),
        ] {
            assert_eq!(g17(x), expected, "{x:e}");
        }
    }

    #[test]
    fn literals_keep_signed_zero_infinities_and_tables() {
        assert_eq!(lit(&json!(-0.0)), "-0.0");
        assert_eq!(lit(&json!(0.0)), "0");
        assert_eq!(lit(&json!({NUMBER_TAG: "positiveInfinity"})), "math.huge");
        assert_eq!(lit(&json!({NUMBER_TAG: "negativeInfinity"})), "-math.huge");
        assert_eq!(
            lit(&json!({"b": [1.5, true, "x"], "a": {"c": 2.0}})),
            r#"{["a"]={["c"]=2},["b"]={1.5,true,"x"}}"#
        );
        assert_eq!(
            lit(&json!("line\ncontrol\u{1} 달빛 \" \\ \\u1234")),
            "\"line\\ncontrol\\u{0001} 달빛 \\\" \\\\ \\\\u{1234}\""
        );
        assert!(literal(&Value::Null).is_err());
    }
}
