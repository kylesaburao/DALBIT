//! `towers.lift-paths`: every `Lifts` path names a model the pages build (`LiftTowerRows` turns a bank off on a
//! missing path; the plan's section 10). One line per tower with stops.

use std::collections::{BTreeMap, BTreeSet};

use ::checks::Outcome;
use seoul_core::facts::tower_key::TowerKey;

use crate::checks::{LIST_MAX, check_id, tower_element};
use crate::keep::Result;
use crate::names::check;

/// One lift stop of the `Lifts` table: its tower, its stop key and its path
/// (`Workspace.DalbitSeoul.Towers.<Key>.<Stop>.LiftLobby`).
#[derive(Clone, Copy, Debug)]
pub struct LiftStop<'a> {
    /// The tower.
    pub tower: TowerKey,
    /// The stop's key.
    pub stop: &'a str,
    /// The path.
    pub path: &'a str,
}

/// The check: each stop's path is one of `models` (the full paths of the models the pages build).
pub fn lift_paths(stops: &[LiftStop<'_>], models: &BTreeSet<String>) -> Result<Vec<Outcome>> {
    let mut by_tower: BTreeMap<TowerKey, (usize, Vec<String>)> = BTreeMap::new();
    for s in stops {
        let entry = by_tower.entry(s.tower).or_default();
        entry.0 += 1;
        if !models.contains(s.path) {
            entry.1.push(format!("{} {}", s.stop, s.path));
        }
    }
    let id = check_id(check::LIFT_PATHS)?;
    by_tower
        .into_iter()
        .map(|(tower, (count, missing))| {
            let shown: Vec<&str> = missing.iter().take(LIST_MAX).map(String::as_str).collect();
            let message = format!(
                "{count} lift stops, {} naming no model [{}]",
                missing.len(),
                shown.join(", ")
            );
            Ok(Outcome::new(
                id.clone(),
                tower_element(tower)?,
                missing.is_empty(),
                &message,
            )?)
        })
        .collect()
}
