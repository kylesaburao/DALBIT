//! The canonical JSON the dump writes: compact, object keys in byte order, arrays in their order, numbers in one fixed
//! format. This writer is the one home of the number format, so the same model values give the same bytes on every run.

use serde_json::Value;

/// Digits after the point; a smaller value is rounded away, as `dump_specs.py`'s dump rounds to 1e-6.
pub const FRACTION_DIGITS: usize = 6;

/// The number in the one format: a whole number has no point, anything else at most [`FRACTION_DIGITS`] digits with the
/// trailing zeros dropped, and a value that rounds to zero (a negative one too) is `0`. A non-finite number has no form.
pub fn number(value: f64) -> Result<String, String> {
    if !value.is_finite() {
        return Err(format!("{value} is not a finite number"));
    }
    let text = format!("{value:.FRACTION_DIGITS$}");
    let trimmed = text.trim_end_matches('0').trim_end_matches('.');
    Ok(if trimmed == "-0" || trimmed.is_empty() {
        "0".to_owned()
    } else {
        trimmed.to_owned()
    })
}

fn write_value(value: &Value, out: &mut String) -> Result<(), String> {
    match value {
        Value::Null => out.push_str("null"),
        Value::Bool(b) => out.push_str(if *b { "true" } else { "false" }),
        Value::Number(n) => match (n.as_i64(), n.as_u64(), n.as_f64()) {
            (Some(i), _, _) => out.push_str(&i.to_string()),
            (_, Some(u), _) => out.push_str(&u.to_string()),
            (_, _, Some(f)) => out.push_str(&number(f)?),
            _ => return Err(format!("{n} is not a number")),
        },
        Value::String(s) => out.push_str(&serde_json::to_string(s).map_err(|e| e.to_string())?),
        Value::Array(items) => {
            out.push('[');
            for (i, item) in items.iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                write_value(item, out)?;
            }
            out.push(']');
        }
        Value::Object(map) => {
            let mut keys: Vec<&String> = map.keys().collect();
            keys.sort();
            out.push('{');
            for (i, key) in keys.into_iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                out.push_str(&serde_json::to_string(key).map_err(|e| e.to_string())?);
                out.push(':');
                write_value(&map[key], out)?;
            }
            out.push('}');
        }
    }
    Ok(())
}

/// The value as canonical JSON text, or why it has none (a non-finite number).
pub fn write(value: &Value) -> Result<String, String> {
    let mut out = String::new();
    write_value(value, &mut out)?;
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn numbers_have_one_format() {
        assert_eq!(number(0.0), Ok("0".to_owned()));
        assert_eq!(number(-0.0), Ok("0".to_owned()));
        assert_eq!(number(-1e-9), Ok("0".to_owned()));
        assert_eq!(number(3.0), Ok("3".to_owned()));
        assert_eq!(number(-3.0), Ok("-3".to_owned()));
        assert_eq!(number(0.5), Ok("0.5".to_owned()));
        assert_eq!(number(0.675), Ok("0.675".to_owned()));
        assert_eq!(number(1.0 / 3.0), Ok("0.333333".to_owned()));
        assert_eq!(number(-2.0 / 3.0), Ok("-0.666667".to_owned()));
        assert_eq!(number(0.000_001_4), Ok("0.000001".to_owned()));
        assert_eq!(number(0.999_999_6), Ok("1".to_owned()));
        assert_eq!(number(0.1 + 0.2), Ok("0.3".to_owned()));
        assert_eq!(number(12345.5), Ok("12345.5".to_owned()));
    }

    #[test]
    fn a_non_finite_number_has_no_form() {
        assert!(number(f64::NAN).is_err());
        assert!(number(f64::INFINITY).is_err());
    }

    #[test]
    fn keys_are_sorted_and_arrays_keep_their_order() {
        let value = json!({ "b": [3, 1, 2], "a": { "z": 1.5, "y": null }, "c": true });
        assert_eq!(
            write(&value),
            Ok(r#"{"a":{"y":null,"z":1.5},"b":[3,1,2],"c":true}"#.to_owned())
        );
    }

    #[test]
    fn whole_floats_and_integers_agree() {
        let parsed: Value = serde_json::from_str("[2.0, 2, 1e2, 0.25]").unwrap_or_default();
        assert_eq!(write(&parsed), Ok("[2,2,100,0.25]".to_owned()));
    }

    #[test]
    fn strings_are_escaped() {
        let value = json!({ "k\"": "a\"b\\c\nd\u{1}é" });
        assert_eq!(write(&value), Ok("{\"k\\\"\":\"a\\\"b\\\\c\\nd\\u0001é\"}".to_owned()));
    }

    #[test]
    fn writing_twice_gives_the_same_bytes() {
        let value = json!({ "x": [0.1, 0.2, { "q": 1.0 }], "a": "s" });
        assert_eq!(write(&value), write(&value));
    }
}
