//! The matching: each blank upload gets the id of the export row that is certainly its own, in three steps, and any
//! other upload is reported, never guessed.
//!
//! 1. **Exact.** The unfiltered row of the same name and the same type (a Mesh upload takes the `Mesh` row, never the
//!    `Model` row a bulk import makes beside it). Two rows of one name, or one row wanted by two uploads, are ambiguous.
//! 2. **Studio.** A Mesh upload whose `Mesh` row is missing but whose exact-name `Model` row exists is the case the
//!    filter made: the Model's id is no Mesh id. It is read in Studio (`studio::snippet`) and the read-back is the id.
//! 3. **Filtered.** The rows whose name the filter replaced (`#` for each character) match an upload of the same type
//!    and length whose every other character is equal. An upload takes a row only when that row has no other candidate
//!    upload and the upload no other candidate row, counting every upload still open (the ones waiting for Studio
//!    too), so a row two uploads could own fills neither. The rule runs again as each fill frees the others. When the
//!    export holds more such rows of a type than the list has open uploads of it, some are another list's, and no
//!    upload of that type is filled by length: its length matches are reported.
//!
//! A row is never used twice and an id the list already has is kept (and counts as used).

use std::collections::{BTreeMap, BTreeSet, HashMap};

use crate::csv::{Asset, FILTER_MARK, MODEL};
use crate::list::Entry;
use crate::studio::Studio;

/// How an id was found.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum How {
    /// The row of the same name and type.
    Exact,
    /// The row the filter replaced the name of.
    Filtered,
    /// The Studio read-back.
    Studio,
}

/// An upload that got no id.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Problem {
    /// No row is its own.
    Unmatched {
        /// The entry's index.
        entry: usize,
    },
    /// Its Mesh row is missing but its Model's id is known: Studio reads the Mesh id from the Model.
    NeedsStudio {
        /// The entry's index.
        entry: usize,
        /// The Model's asset id.
        model: String,
    },
    /// Two or more ids could be its own.
    Ambiguous {
        /// The entry's index.
        entry: usize,
        /// The candidates (the ids a filtered match is shared between, or the rows of one name).
        ids: Vec<String>,
    },
    /// Its id is already another upload's.
    Taken {
        /// The entry's index.
        entry: usize,
        /// The id.
        id: String,
    },
}

impl Problem {
    /// The entry's index.
    pub fn entry(&self) -> usize {
        match self {
            Self::Unmatched { entry }
            | Self::NeedsStudio { entry, .. }
            | Self::Ambiguous { entry, .. }
            | Self::Taken { entry, .. } => *entry,
        }
    }
}

/// What the fill found.
#[derive(Debug, Default)]
pub struct Outcome {
    /// The ids found, by entry index.
    pub ids: BTreeMap<usize, String>,
    /// How many ids each step found: exact, filtered, Studio.
    pub counts: [usize; 3],
    /// The uploads with no id, in list order.
    pub problems: Vec<Problem>,
    /// The Studio read-back's names that no upload was waiting for.
    pub unused_studio: Vec<String>,
}

impl Outcome {
    /// The Models Studio must read: (upload name, Model id).
    pub fn needs_studio<'a>(&self, entries: &'a [Entry]) -> Vec<(&'a str, &str)> {
        self.problems
            .iter()
            .filter_map(|problem| match problem {
                Problem::NeedsStudio { entry, model } => Some((entries[*entry].name.as_str(), model.as_str())),
                _ => None,
            })
            .collect()
    }
}

/// The ids of the unfiltered rows of `kind` and `name`, once each, in export order.
fn exact(assets: &[Asset], name: &str, kind: &str) -> Vec<String> {
    let mut ids: Vec<String> = Vec::new();
    for asset in assets
        .iter()
        .filter(|a| !a.filtered() && a.name == name && a.kind == kind)
    {
        if !ids.contains(&asset.id) {
            ids.push(asset.id.clone());
        }
    }
    ids
}

/// Whether the filtered row `row` can be the upload `entry`: the same type and length, every character that isn't a
/// filter mark equal.
fn candidate(entry: &Entry, row: &Asset) -> bool {
    entry.kind == row.kind
        && entry.name.chars().count() == row.name.chars().count()
        && entry
            .name
            .chars()
            .zip(row.name.chars())
            .all(|(a, b)| a == b || b == FILTER_MARK)
}

struct State<'a> {
    entries: &'a [Entry],
    outcome: Outcome,
    /// Each id in use, with the entry that has it.
    claimed: HashMap<String, usize>,
}

impl State<'_> {
    fn assign(&mut self, entry: usize, id: &str, how: How) {
        self.claimed.insert(id.to_owned(), entry);
        self.outcome.ids.insert(entry, id.to_owned());
        self.outcome.counts[how as usize] += 1;
    }
}

/// Fills the blank uploads of `entries` from the export `assets`, and from `studio` where it has a name.
pub fn fill(entries: &[Entry], assets: &[Asset], studio: &Studio) -> Outcome {
    let mut state = State {
        entries,
        outcome: Outcome::default(),
        claimed: HashMap::new(),
    };
    for (index, entry) in entries.iter().enumerate() {
        if let Some(id) = &entry.id {
            state.claimed.insert(id.clone(), index);
        }
    }
    let mut open = exact_step(&mut state, assets);
    let waiting = studio_step(&mut state, assets, studio, &mut open);
    filtered_step(&mut state, assets, &open, &waiting);
    open.retain(|index| !state.outcome.ids.contains_key(index));
    for &index in &open {
        let ids: Vec<String> = candidates(&state, assets, index)
            .iter()
            .map(|row| row.id.clone())
            .collect();
        let problem = if let Some(model) = waiting.get(&index) {
            Problem::NeedsStudio {
                entry: index,
                model: model.clone(),
            }
        } else if ids.is_empty() {
            Problem::Unmatched { entry: index }
        } else {
            Problem::Ambiguous { entry: index, ids }
        };
        state.outcome.problems.push(problem);
    }
    state.outcome.problems.sort_by_key(Problem::entry);
    state.outcome
}

/// Step 1. Returns the uploads still open.
fn exact_step(state: &mut State, assets: &[Asset]) -> Vec<usize> {
    let mut open = Vec::new();
    let mut proposals: Vec<(usize, String)> = Vec::new();
    for (index, entry) in state.entries.iter().enumerate().filter(|(_, e)| e.id.is_none()) {
        let mut ids = exact(assets, &entry.name, &entry.kind);
        match ids.len() {
            0 => open.push(index),
            1 => proposals.push((index, ids.remove(0))),
            _ => state.outcome.problems.push(Problem::Ambiguous { entry: index, ids }),
        }
    }
    let mut wanted: HashMap<&str, usize> = HashMap::new();
    for (_, id) in &proposals {
        *wanted.entry(id).or_default() += 1;
    }
    let taken: Vec<bool> = proposals
        .iter()
        .map(|(_, id)| wanted[id.as_str()] > 1 || state.claimed.contains_key(id))
        .collect();
    for ((index, id), taken) in proposals.iter().zip(taken) {
        if taken {
            state.outcome.problems.push(Problem::Taken {
                entry: *index,
                id: id.clone(),
            });
        } else {
            state.assign(*index, id, How::Exact);
        }
    }
    open
}

/// Step 2. Fills what the read-back holds and returns the open uploads that wait for it, with their Model ids.
fn studio_step(state: &mut State, assets: &[Asset], studio: &Studio, open: &mut Vec<usize>) -> HashMap<usize, String> {
    let mut waiting = HashMap::new();
    let mut used = BTreeSet::new();
    let mut still_open = Vec::new();
    for &index in open.iter() {
        let entry = &state.entries[index];
        if entry.kind == MODEL {
            still_open.push(index);
            continue;
        }
        let mut models = exact(assets, &entry.name, MODEL);
        match models.len() {
            0 => still_open.push(index),
            1 => {
                let model = models.remove(0);
                let ids = studio.get(&entry.name).map(Vec::as_slice).unwrap_or_default();
                match ids {
                    [] => {
                        waiting.insert(index, model);
                        still_open.push(index);
                    }
                    [id] if state.claimed.contains_key(id) => {
                        used.insert(entry.name.clone());
                        state.outcome.problems.push(Problem::Taken {
                            entry: index,
                            id: id.clone(),
                        });
                    }
                    [id] => {
                        used.insert(entry.name.clone());
                        let id = id.clone();
                        state.assign(index, &id, How::Studio);
                    }
                    _ => {
                        used.insert(entry.name.clone());
                        state.outcome.problems.push(Problem::Ambiguous {
                            entry: index,
                            ids: ids.to_vec(),
                        });
                    }
                }
            }
            _ => state.outcome.problems.push(Problem::Ambiguous {
                entry: index,
                ids: models,
            }),
        }
    }
    *open = still_open;
    state.outcome.unused_studio = studio.keys().filter(|name| !used.contains(*name)).cloned().collect();
    waiting
}

/// The filtered rows not in use that could be upload `index`.
fn candidates<'a>(state: &State, assets: &'a [Asset], index: usize) -> Vec<&'a Asset> {
    let entry = &state.entries[index];
    let mut rows: Vec<&Asset> = Vec::new();
    for row in assets
        .iter()
        .filter(|row| row.filtered() && !state.claimed.contains_key(&row.id) && candidate(entry, row))
    {
        if !rows.iter().any(|seen| seen.id == row.id) {
            rows.push(row);
        }
    }
    rows
}

/// Whether the export holds more filtered rows of `kind` not in use than `open` has uploads of that type: some row is
/// another list's (an export covers every upload of the account), so a length match can't say which is this list's.
fn has_foreign_rows(state: &State, assets: &[Asset], open: &[usize], kind: &str) -> bool {
    let rows: BTreeSet<&str> = assets
        .iter()
        .filter(|row| row.filtered() && row.kind == kind && !state.claimed.contains_key(&row.id))
        .map(|row| row.id.as_str())
        .collect();
    rows.len() > open.iter().filter(|index| state.entries[**index].kind == kind).count()
}

/// Step 3: assigns, one forced pair at a time, until none is left. A type with foreign rows ([`has_foreign_rows`]) gets
/// no fill, and its length matches are reported.
fn filtered_step(state: &mut State, assets: &[Asset], open: &[usize], waiting: &HashMap<usize, String>) {
    let mut open: Vec<usize> = open.to_vec();
    loop {
        let found = open
            .iter()
            .copied()
            .filter(|index| !waiting.contains_key(index))
            .find_map(|index| {
                if has_foreign_rows(state, assets, &open, &state.entries[index].kind) {
                    return None;
                }
                let rows = candidates(state, assets, index);
                let [row] = rows.as_slice() else {
                    return None;
                };
                let rivals = open
                    .iter()
                    .filter(|other| candidate(&state.entries[**other], row))
                    .count();
                (rivals == 1).then(|| (index, row.id.clone()))
            });
        let Some((index, id)) = found else {
            return;
        };
        state.assign(index, &id, How::Filtered);
        open.retain(|other| *other != index);
    }
}
