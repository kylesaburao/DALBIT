//! Read-only and write helpers over the section page's record maps (luaupage values): a field as a string, a number
//! or a point, a list field's records, and a number put back on the lattice.

use geom::Milli;
use luaupage::{Map, Number, Value};

use crate::error::{Result, page, rule};

/// A map's field.
pub(crate) fn field<'m>(m: &'m Map, k: &str, what: &str) -> Result<&'m Value> {
    m.get(k).ok_or_else(|| page(format!("{what} has no {k}")))
}

/// A string field.
pub(crate) fn text(m: &Map, k: &str, what: &str) -> Result<String> {
    match field(m, k, what)? {
        Value::Str(s) => Ok(s.clone()),
        _ => Err(page(format!("{what}.{k} isn't a string"))),
    }
}

/// A number field.
pub(crate) fn num(m: &Map, k: &str, what: &str) -> Result<f64> {
    match field(m, k, what)? {
        Value::Number(n) => Ok(n.value()),
        _ => Err(page(format!("{what}.{k} isn't a number"))),
    }
}

/// A point field `{ x, y }`.
pub(crate) fn point(m: &Map, k: &str, what: &str) -> Result<(f64, f64)> {
    let v = field(m, k, what)?;
    let row = match v {
        Value::List(items) => items
            .iter()
            .map(|i| match i {
                Value::Number(n) => Some(n.value()),
                _ => None,
            })
            .collect::<Option<Vec<f64>>>(),
        Value::Rows(rows) => match rows.as_slice() {
            [r] => Some(r.iter().map(|n| n.value()).collect()),
            _ => None,
        },
        _ => None,
    };
    match row.as_deref() {
        Some([x, y]) => Ok((*x, *y)),
        _ => Err(page(format!("{what}.{k} isn't a point"))),
    }
}

/// The record maps of a list field (none when it is missing or empty).
pub(crate) fn maps<'m>(m: &'m Map, k: &str) -> impl Iterator<Item = &'m Map> {
    let items: &[Value] = match m.get(k) {
        Some(Value::List(items)) => items,
        _ => &[],
    };
    items.iter().filter_map(|i| match i {
        Value::Map(r) => Some(r),
        _ => None,
    })
}

/// A value on the lattice.
pub(crate) fn lat(v: f64) -> Result<f64> {
    Ok(Milli::from_f64(v)
        .map_err(|e| rule(format!("{v} off the lattice: {e}")))?
        .to_f64())
}

/// A lattice number value.
pub(crate) fn number(v: f64) -> Result<Value> {
    Ok(Value::Number(Number::lattice(v)?))
}
