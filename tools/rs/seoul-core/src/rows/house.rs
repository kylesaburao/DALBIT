//! House-added objects' ids and the kit writer's chunk names, shared by every section that writes them
//! (`studio/context/seoul_towers_rows.py`'s `HouseIds`, `:44`; `seoul_towerkit_sink.py`'s `CHUNK_NAME`, `:42`).
//!
//! A house id is `house.<group>.<role>.<nnn>` (rows.md; `seoul_towers_rows.HOUSE_PREFIX` and `HOUSE_DIGITS` are the
//! show runs' [`HOUSE`] and [`NUMBER_DIGITS`]), counted per role from 1. An element writes its ids from a base it is
//! given ([`house_id`]): the serial a Python writer kept across elements becomes a per-element prefix sum.
//! [`HouseIds`] counts within one writer, as one Python `Sink`'s ids did.

use std::collections::BTreeMap;

use crate::consts::show_runs::{HOUSE, ID_SEP, NUMBER_DIGITS};
use crate::error::{Result, row_error};

/// The separator between a kit chunk model's prefix and its 1-based number (`CHUNK_NAME = "%s_%d"`).
pub const CHUNK_SEP: &str = "_";

/// The `n`th house id of `role` in `group` (`HouseIds.next(role)`'s text for count `n`).
#[must_use]
pub fn house_id(group: &str, role: &str, n: u32) -> String {
    format!("{HOUSE}{ID_SEP}{group}{ID_SEP}{role}{ID_SEP}{n:0NUMBER_DIGITS$}")
}

/// The `n`th (from 1) chunk model's name under `prefix` (`CHUNK_NAME % (prefix, n)`).
#[must_use]
pub fn chunk_name(prefix: &str, n: usize) -> String {
    format!("{prefix}{CHUNK_SEP}{n}")
}

/// Sequential house ids per role within one writer (`seoul_towers_rows.HouseIds`).
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct HouseIds {
    group: String,
    counts: BTreeMap<String, u32>,
}

impl HouseIds {
    /// No ids yet, in `group`.
    #[must_use]
    pub fn new(group: impl Into<String>) -> Self {
        Self {
            group: group.into(),
            counts: BTreeMap::new(),
        }
    }

    /// The next id of `role`; an error for an empty role (`HouseIds.next`'s ValueError).
    pub fn next(&mut self, role: &str) -> Result<String> {
        if role.is_empty() {
            return Err(row_error(
                "seoul_towers_rows.HouseIds",
                "role must be a non-empty string",
            ));
        }
        let n = self.counts.entry(role.to_owned()).or_insert(0);
        *n += 1;
        Ok(house_id(&self.group, role, *n))
    }

    /// The ids of `role` given so far.
    #[must_use]
    pub fn count(&self, role: &str) -> u32 {
        self.counts.get(role).copied().unwrap_or(0)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ids_count_per_role() {
        let mut ids = HouseIds::new("skyscrapers");
        assert_eq!(ids.next("shoe").unwrap(), "house.skyscrapers.shoe.001");
        assert_eq!(ids.next("fin").unwrap(), "house.skyscrapers.fin.001");
        assert_eq!(ids.next("shoe").unwrap(), house_id("skyscrapers", "shoe", 2));
        assert_eq!(ids.count("shoe"), 2);
        assert!(ids.next("").is_err());
        assert_eq!(chunk_name("Gust_Kit", 3), "Gust_Kit_3");
    }
}
