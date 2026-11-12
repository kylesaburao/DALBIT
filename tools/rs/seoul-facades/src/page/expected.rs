//! The deploy driver's expected diff (`docs/ops/rules.md` "Construction architecture" point 5: it comes from the
//! elements), written by `--diff <ref>` to [`EXPECTED_PATH`] (gitignored): the elements whose output hash changed, those
//! added and those removed between the Elements table at the ref and the run's, ids sorted, and the deploy route.
//!
//! The route is [`ROUTE_SWAP`] when the section's class or root changed: the pages at the ref have no Elements table
//! (the Python's Towers, whose first Rust deploy is a whole swap) or a tower's container was added or removed; else
//! [`ROUTE_GRAFT`]. The driver's third route, [`ROUTE_PATCH`], is its own to choose: this file never names it.

use std::collections::{BTreeMap, BTreeSet};

use luaupage::{Map, Value};
use seoul_core::assemble::ELEMENTS_KEY;
use seoul_core::rows::names::KEY_STRINGS;
use serde::{Deserialize, Serialize};

use crate::names::{ElementId, ElementPart};
use crate::page::element::{ROWS_KIND, SECTION};
use crate::run::error::{Result, RunError};

/// The file in the repo.
pub const EXPECTED_PATH: &str = "tools/rs/seoul-facades/out/expected-Towers.json";
/// The route: the section rebuilt whole.
pub const ROUTE_SWAP: &str = "swap";
/// The route: the changed elements grafted into the section.
pub const ROUTE_GRAFT: &str = "graft";
/// The route the driver may choose for a change within elements.
pub const ROUTE_PATCH: &str = "patch";
/// An Elements row's id and hash cells.
const ID_CELL: usize = 0;
/// See [`ID_CELL`].
const HASH_CELL: usize = 1;

/// The file's content.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Expected {
    /// The section key.
    pub section: String,
    /// The route.
    pub route: String,
    /// Elements in both whose hash changed.
    pub changed: Vec<String>,
    /// Elements only in the run's.
    pub added: Vec<String>,
    /// Elements only at the ref.
    pub removed: Vec<String>,
}

/// A section table's Elements as `{ element id: hash }` (its `seoul_core` ids, the `towers` element id after the
/// section and kind), or `None` when it has no Elements table.
pub fn element_hashes(table: &Map) -> Result<Option<BTreeMap<String, String>>> {
    let Some(Value::Rows(rows)) = table.get(ELEMENTS_KEY) else {
        return Ok(None);
    };
    let strings: Vec<&str> = match table.get(KEY_STRINGS) {
        Some(Value::List(list)) => list
            .iter()
            .map(|v| match v {
                Value::Str(s) => Ok(s.as_str()),
                _ => Err(RunError::Value("a Strings entry isn't a string".to_owned())),
            })
            .collect::<Result<_>>()?,
        _ => Vec::new(),
    };
    let text = |row: &[luaupage::Number], cell: usize| -> Result<String> {
        let at = row.get(cell).map(|n| n.value()).unwrap_or_default();
        // A Strings index is a whole number from 1.
        #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
        let i = at as usize;
        i.checked_sub(1)
            .and_then(|i| strings.get(i))
            .map(|s| (*s).to_owned())
            .ok_or_else(|| RunError::Value(format!("an Elements row names no string ({at})")))
    };
    let prefix = format!("{}.{}.{ROWS_KIND}.", seoul_core::element::TOOL, SECTION.to_lowercase());
    let mut out = BTreeMap::new();
    for row in rows {
        let id = text(row, ID_CELL)?;
        let id = id.strip_prefix(&prefix).map_or(id.clone(), str::to_owned);
        out.insert(id, text(row, HASH_CELL)?);
    }
    Ok(Some(out))
}

/// The expected diff from the Elements at the ref (`None`: no table) to the run's.
pub fn expected(theirs: Option<&BTreeMap<String, String>>, ours: &BTreeMap<String, String>) -> Expected {
    let empty = BTreeMap::new();
    let before = theirs.unwrap_or(&empty);
    let changed = ours
        .iter()
        .filter(|(id, hash)| before.get(*id).is_some_and(|h| h != *hash))
        .map(|(id, _)| id.clone())
        .collect();
    let added: Vec<String> = ours.keys().filter(|id| !before.contains_key(*id)).cloned().collect();
    let removed: Vec<String> = before.keys().filter(|id| !ours.contains_key(*id)).cloned().collect();
    let containers = |ids: &BTreeMap<String, String>| -> BTreeSet<String> {
        ids.keys()
            .filter(|id| {
                id.parse::<ElementId>()
                    .is_ok_and(|e| e.part == ElementPart::Container)
            })
            .cloned()
            .collect()
    };
    let swap = theirs.is_none() || containers(before) != containers(ours);
    Expected {
        section: SECTION.to_owned(),
        route: if swap { ROUTE_SWAP } else { ROUTE_GRAFT }.to_owned(),
        changed,
        added,
        removed,
    }
}

/// The file's text.
pub fn to_json(e: &Expected) -> Result<String> {
    let mut text = serde_json::to_string_pretty(e)?;
    text.push('\n');
    Ok(text)
}
