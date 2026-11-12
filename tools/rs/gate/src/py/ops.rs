//! Python's operators on decoded values, as the ratchet applies them to baseline entries: truthiness, `==`, `>`
//! and `in`. Where Python raises `TypeError` these return [`TypeError`], which the gate reports as a crash would.

use std::cmp::Ordering;
use std::fmt;

use super::json::Value;

/// Python's `TypeError` for an operator on values it doesn't support.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TypeError(pub String);

impl fmt::Display for TypeError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "TypeError: {}", self.0)
    }
}

impl std::error::Error for TypeError {}

/// Python's type name of a value.
pub fn type_name(value: &Value) -> &'static str {
    match value {
        Value::Null => "NoneType",
        Value::Bool(_) => "bool",
        Value::Int(_) => "int",
        Value::Float(_) => "float",
        Value::Str(_) => "str",
        Value::Array(_) => "list",
        Value::Object(_) => "dict",
    }
}

/// Python's `bool(value)`.
pub fn truthy(value: &Value) -> bool {
    match value {
        Value::Null => false,
        Value::Bool(b) => *b,
        Value::Int(n) => *n != 0,
        Value::Float(x) => *x != 0.0,
        Value::Str(text) => !text.is_empty(),
        Value::Array(items) => !items.is_empty(),
        Value::Object(pairs) => !pairs.is_empty(),
    }
}

/// A number's value (`bool` is an `int` in Python).
fn number(value: &Value) -> Option<f64> {
    match value {
        Value::Bool(b) => Some(f64::from(u8::from(*b))),
        Value::Int(n) => Some(*n as f64),
        Value::Float(x) => Some(*x),
        _ => None,
    }
}

/// An integer's exact value (`bool` included).
fn integer(value: &Value) -> Option<i128> {
    match value {
        Value::Bool(b) => Some(i128::from(*b)),
        Value::Int(n) => Some(*n),
        _ => None,
    }
}

/// Python's `a == b`.
pub fn eq(a: &Value, b: &Value) -> bool {
    if let (Some(x), Some(y)) = (integer(a), integer(b)) {
        return x == y;
    }
    if let (Some(x), Some(y)) = (number(a), number(b)) {
        return x == y;
    }
    match (a, b) {
        (Value::Array(x), Value::Array(y)) => x.len() == y.len() && x.iter().zip(y).all(|(p, q)| eq(p, q)),
        (Value::Object(x), Value::Object(y)) => {
            x.len() == y.len() && x.iter().all(|(k, v)| y.iter().any(|(k2, v2)| k == k2 && eq(v, v2)))
        }
        _ => a == b,
    }
}

/// Python's `a > b` for the values a count can hold: numbers with numbers, strings with strings.
pub fn gt(a: &Value, b: &Value) -> Result<bool, TypeError> {
    if let (Some(x), Some(y)) = (integer(a), integer(b)) {
        return Ok(x > y);
    }
    if let (Some(x), Some(y)) = (number(a), number(b)) {
        return Ok(x.partial_cmp(&y) == Some(Ordering::Greater));
    }
    if let (Value::Str(x), Value::Str(y)) = (a, b) {
        return Ok(x > y);
    }
    Err(TypeError(format!(
        "'>' not supported between instances of '{}' and '{}'",
        type_name(a),
        type_name(b)
    )))
}

/// Python's `a < b`, as [`gt`] with the operands swapped.
pub fn lt(a: &Value, b: &Value) -> Result<bool, TypeError> {
    gt(b, a).map_err(|_| {
        TypeError(format!(
            "'<' not supported between instances of '{}' and '{}'",
            type_name(a),
            type_name(b)
        ))
    })
}

/// Python's `key in container` for a string key: a dict's keys, a list's items, a string's substrings.
pub fn contains(container: &Value, key: &str) -> Result<bool, TypeError> {
    match container {
        Value::Object(pairs) => Ok(pairs.iter().any(|(k, _)| k == key)),
        Value::Array(items) => Ok(items.iter().any(|item| item.as_str() == Some(key))),
        Value::Str(text) => Ok(text.contains(key)),
        other => Err(TypeError(format!(
            "argument of type '{}' is not iterable",
            type_name(other)
        ))),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn python_comparisons() {
        assert!(eq(&Value::Bool(false), &Value::Int(0)));
        assert!(eq(&Value::Float(3.0), &Value::Int(3)));
        assert!(!eq(&Value::Str("too-complex".into()), &Value::Int(0)));
        assert_eq!(gt(&Value::Int(2), &Value::Bool(true)), Ok(true));
        assert!(gt(&Value::Int(2), &Value::Null).is_err());
        assert!(truthy(&Value::Float(f64::NAN)));
        assert_eq!(contains(&Value::Str("profile".into()), "file"), Ok(true));
    }
}
