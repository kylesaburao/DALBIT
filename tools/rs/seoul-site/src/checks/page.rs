//! The page checks (P; `check_chunks`, `check_count`, `seoul_landscape_checks.py:322`, `:331`, and `run`'s first line,
//! `:27`), run at page assembly on the written page: `site.chunk_parts` (every chunk model holds at most `CHUNK` parts
//! and none sits at the section's root), `site.part_count` (the rows and the pieces' estimated parts under the budget)
//! and `site.tables_fresh` (the written page decodes to the rows assembly wrote, part for part). Each outcome's element
//! is the check's own `.main` id.

use std::collections::BTreeMap;

use seoul_core::assemble::ledger::CHUNK;
use seoul_core::rows::{Part, Ref};
use seoul_core::{ElementId, ElementRows};

use crate::checks::main_id;
use crate::checks::outcome::SiteOutcome;
use crate::consts::checks::{BUDGET_TOP, PIECE_PARTS, SITE_SHARE};
use crate::error::SiteError;
use crate::facts::PieceRow;
use crate::names::rows::PIECE_KINDS;

/// The outcome of P check `id`.
fn outcome(id: &str, passed: bool, message: &str) -> Result<SiteOutcome, SiteError> {
    SiteOutcome::new(id, main_id(id)?.as_str(), passed, message)
}

/// `site.chunk_parts` on the decoded page's rows (`decode::read_section`'s `rows`, one element).
pub fn chunk_parts(page: &ElementRows) -> Result<SiteOutcome, SiteError> {
    let mut counts: BTreeMap<u32, usize> = BTreeMap::new();
    for p in &page.parts {
        let m = match p.model {
            Ref::Local(m) => m,
            Ref::None | Ref::Foreign(..) => 0,
        };
        *counts.entry(m).or_default() += 1;
    }
    let worst = counts.values().copied().max().unwrap_or(0);
    Ok(outcome(
        "chunk_parts",
        worst <= CHUNK && !counts.contains_key(&0),
        &format!(
            "every chunk model holds at most {CHUNK} parts (the most {worst}, {} models)",
            counts.len()
        ),
    )?)
}

/// `site.part_count` on the decoded page's rows and its Pieces.
pub fn part_count(page: &ElementRows, pieces: &[PieceRow]) -> Result<SiteOutcome, SiteError> {
    let n = page.parts.len();
    let mut by: Vec<(&str, usize)> = Vec::new();
    let mut est = 0;
    for p in pieces {
        let i = PIECE_KINDS
            .iter()
            .position(|k| *k == p.kind)
            .ok_or_else(|| SiteError::Name(format!("a piece of no kind in PIECE_KINDS: {}", p.kind)))?;
        est += PIECE_PARTS[i];
        match by.iter_mut().find(|(k, _)| *k == PIECE_KINDS[i]) {
            Some((_, c)) => *c += 1,
            None => by.push((PIECE_KINDS[i], 1)),
        }
    }
    let total = n + est;
    let [lo, hi] = SITE_SHARE;
    let outside = if (lo..=hi).contains(&total) { "" } else { ", OUTSIDE it" };
    Ok(outcome(
        "part_count",
        total <= BUDGET_TOP,
        &format!(
            "parts: {n} in rows + about {est} in {} pieces {by:?} = about {total} (the site's aim {lo} to {hi}{outside}; \
             the plaza, boulevard and landscaping budget tops at {BUDGET_TOP})",
            pieces.len()
        ),
    )?)
}

/// A part's key for the round trip: its own columns, its model's name and its Meta row, each resolved from the
/// element it lies in (`elements` for a foreign reference).
fn part_key(p: &Part, e: &ElementRows, elements: &[ElementRows]) -> Result<String, SiteError> {
    let model = match &p.model {
        Ref::None => String::new(),
        Ref::Local(m) => row(&e.models, *m, &e.id)?.name.clone(),
        Ref::Foreign(id, m) => {
            let other = owner(elements, id)?;
            row(&other.models, *m, id)?.name.clone()
        }
    };
    let meta = if p.meta == 0 {
        None
    } else {
        Some(row(&e.meta, p.meta, &e.id)?)
    };
    let own = Part {
        meta: 0,
        model: Ref::None,
        ..p.clone()
    };
    Ok(format!("{own:?} {model} {meta:?}"))
}

/// Row `n` (from 1) of `rows`, element `id`'s.
fn row<'r, T>(rows: &'r [T], n: u32, id: &ElementId) -> Result<&'r T, SiteError> {
    usize::try_from(n)
        .ok()
        .and_then(|n| n.checked_sub(1))
        .and_then(|i| rows.get(i))
        .ok_or_else(|| SiteError::Name(format!("{id} has no row {n}")))
}

/// The element `id` among `elements`.
fn owner<'e>(elements: &'e [ElementRows], id: &ElementId) -> Result<&'e ElementRows, SiteError> {
    elements
        .iter()
        .find(|e| e.id == *id)
        .ok_or_else(|| SiteError::Name(format!("no element {id}")))
}

/// Every part's key in `elements`, sorted.
fn keys(elements: &[ElementRows], all: &[ElementRows]) -> Result<Vec<String>, SiteError> {
    let mut out = Vec::new();
    for e in elements {
        for p in &e.parts {
            out.push(part_key(p, e, all)?);
        }
    }
    out.sort();
    Ok(out)
}

/// `site.tables_fresh`: the written page's rows (`written`, decoded) hold the parts the assembled elements (`built`,
/// what the page writer was given) do, each with its model's name and its Meta row, as multisets.
pub fn tables_fresh(written: &ElementRows, built: &[ElementRows]) -> Result<SiteOutcome, SiteError> {
    let page = keys(std::slice::from_ref(written), std::slice::from_ref(written))?;
    let want = keys(built, built)?;
    let same = page == want;
    let differ = if same {
        String::new()
    } else {
        let extra = page.iter().filter(|k| want.binary_search(k).is_err()).count();
        let missing = want.iter().filter(|k| page.binary_search(k).is_err()).count();
        format!(": {extra} page parts not built, {missing} built parts not on the page")
    };
    Ok(outcome(
        "tables_fresh",
        same,
        &format!(
            "the tables are what assembly wrote ({} parts on the page, {} built; the checks read the same rows){differ}",
            page.len(),
            want.len()
        ),
    )?)
}
