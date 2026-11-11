//! Reading a resolved page table's values by key, each miss or wrong shape a [`SeoulError::Page`] naming the section and
//! the place: maps, lists (a list, flat numeric rows, or the empty table), numbers, strings and points (a numeric list
//! `{ x, y, z }` or a map with `x`, `y` and `z`).

use std::borrow::Cow;

use geom::{Vec2, Vec3};
use luaupage::{Map, Value};
use seoul_core::SeoulError;

use crate::error::RoofError;
use crate::names::peers::key::{X, Y, Z};

/// A point's coordinate count in plan.
const PLAN_DIMS: usize = 2;
/// A point's coordinate count in space.
const SPACE_DIMS: usize = 3;

/// One section's reader: the section names every error.
#[derive(Clone, Copy, Debug)]
pub struct At<'s> {
    /// The section's key.
    pub section: &'s str,
}

impl<'s> At<'s> {
    /// A reader for `section`.
    #[must_use]
    pub fn new(section: &'s str) -> Self {
        Self { section }
    }

    /// The error at `place`.
    pub fn error(&self, place: &str, reason: &str) -> RoofError {
        RoofError::Core(SeoulError::Page {
            section: self.section.to_owned(),
            reason: format!("{place}: {reason}"),
        })
    }

    /// `m[key]`, an error when absent.
    pub fn get<'v>(&self, m: &'v Map, key: &str, place: &str) -> Result<&'v Value, RoofError> {
        m.get(key).ok_or_else(|| self.error(place, &format!("no {key}")))
    }

    /// The value as a map.
    pub fn map<'v>(&self, v: &'v Value, place: &str) -> Result<&'v Map, RoofError> {
        v.as_map().ok_or_else(|| self.error(place, "isn't a table of keys"))
    }

    /// The value's entries as a list: a list's items, each flat numeric row as a list of numbers, or none for the empty
    /// table.
    pub fn list<'v>(&self, v: &'v Value, place: &str) -> Result<Vec<Cow<'v, Value>>, RoofError> {
        match v {
            Value::List(items) => Ok(items.iter().map(Cow::Borrowed).collect()),
            Value::Rows(rows) => Ok(rows
                .iter()
                .map(|r| Cow::Owned(Value::List(r.iter().copied().map(Value::Number).collect())))
                .collect()),
            _ if v.is_empty_table() => Ok(Vec::new()),
            _ => Err(self.error(place, "isn't a list")),
        }
    }

    /// `m[key]`'s entries as a list ([`Self::list`]), none when the key is absent.
    pub fn list_or_none<'v>(&self, m: &'v Map, key: &str, place: &str) -> Result<Vec<Cow<'v, Value>>, RoofError> {
        m.get(key)
            .map_or_else(|| Ok(Vec::new()), |v| self.list(v, &format!("{place}.{key}")))
    }

    /// The value as a number.
    pub fn number(&self, v: &Value, place: &str) -> Result<f64, RoofError> {
        match v {
            Value::Number(n) => Ok(n.value()),
            _ => Err(self.error(place, "isn't a number")),
        }
    }

    /// `m[key]` as a number.
    pub fn number_at(&self, m: &Map, key: &str, place: &str) -> Result<f64, RoofError> {
        self.number(self.get(m, key, place)?, &format!("{place}.{key}"))
    }

    /// `m[key]` as a string.
    pub fn string_at(&self, m: &Map, key: &str, place: &str) -> Result<String, RoofError> {
        match self.get(m, key, place)? {
            Value::Str(s) => Ok(s.clone()),
            _ => Err(self.error(&format!("{place}.{key}"), "isn't a string")),
        }
    }

    /// The value's coordinates: a flat numeric list of `dims`, or a map holding `x`, `y` (and `z` for 3).
    fn coords(&self, v: &Value, dims: usize, place: &str) -> Result<Vec<f64>, RoofError> {
        if let Some(m) = v.as_map() {
            return [X, Y, Z][..dims].iter().map(|k| self.number_at(m, k, place)).collect();
        }
        let items = self.list(v, place)?;
        if items.len() != dims {
            return Err(self.error(place, &format!("{} coordinates, not {dims}", items.len())));
        }
        items.iter().map(|x| self.number(x, place)).collect()
    }

    /// The value as a plan point.
    pub fn vec2(&self, v: &Value, place: &str) -> Result<Vec2, RoofError> {
        let c = self.coords(v, PLAN_DIMS, place)?;
        Ok(Vec2::new(c[0], c[1]))
    }

    /// The value as a point in space.
    pub fn vec3(&self, v: &Value, place: &str) -> Result<Vec3, RoofError> {
        let c = self.coords(v, SPACE_DIMS, place)?;
        Ok(Vec3::new(c[0], c[1], c[2]))
    }

    /// `m[key]` as a point in space.
    pub fn vec3_at(&self, m: &Map, key: &str, place: &str) -> Result<Vec3, RoofError> {
        self.vec3(self.get(m, key, place)?, &format!("{place}.{key}"))
    }
}
