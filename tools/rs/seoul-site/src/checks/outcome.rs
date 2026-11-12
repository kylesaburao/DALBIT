//! A check's result as a check node exports it ([`SiteOutcome`], serde for the graph's codec), the `checks::Outcome`
//! it stands for, and the report over the tier table ([`report`]): each check's tier is the table's
//! ([`TIER_TABLE`]), never written here.

use std::path::Path;

use ::checks::{CheckId, ElementId, Outcome, Report, TierTable};
use serde::{Deserialize, Serialize};

use crate::error::SiteError;
use crate::names::ids::SECTION;

/// The tier table the Site's rows live in, from the repo root.
pub const TIER_TABLE: &str = "tools/rs/checks/tables/seoul.tiers";

/// The offenders a message names at most (the Python's `bad[:6]`, `seoul_landscape_checks.py:74`).
pub const LIST_MAX: usize = 6;

/// One check's result on one element (or a pair), validated as a `checks::Outcome` when made.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct SiteOutcome {
    /// The check id, `site.<id>`.
    pub check: String,
    /// The element checked (its node id).
    pub element: String,
    /// The other element of a check between two.
    pub partner: Option<String>,
    /// Whether it passed.
    pub passed: bool,
    /// What it found, with its numbers.
    pub message: String,
}

/// `site.<id>`.
#[must_use]
pub fn check_id(id: &str) -> String {
    format!("{SECTION}.{id}")
}

impl SiteOutcome {
    /// The outcome of check `id` (after `site.`) on `element`; an error if the ids or the message aren't a check
    /// line's (a line break, a reserved word).
    pub fn new(id: &str, element: &str, passed: bool, message: &str) -> Result<Self, SiteError> {
        let o = Self {
            check: check_id(id),
            element: element.to_owned(),
            partner: None,
            passed,
            message: message.to_owned(),
        };
        o.outcome()?;
        Ok(o)
    }

    /// The `checks::Outcome` it stands for.
    pub fn outcome(&self) -> Result<Outcome, SiteError> {
        let check = CheckId::new(&self.check)?;
        let element = ElementId::new(&self.element)?;
        Ok(match &self.partner {
            Some(p) => Outcome::between(check, element, ElementId::new(p)?, self.passed, &self.message)?,
            None => Outcome::new(check, element, self.passed, &self.message)?,
        })
    }
}

/// The repo's tier table.
pub fn tier_table(repo: &Path) -> Result<TierTable, SiteError> {
    Ok(TierTable::load(&repo.join(TIER_TABLE))?)
}

/// The outcomes in a report over `table`.
pub fn report<'t>(table: &'t TierTable, outcomes: &[SiteOutcome]) -> Result<Report<'t>, SiteError> {
    let mut r = Report::new(table);
    for o in outcomes {
        r.add(o.outcome()?)?;
    }
    Ok(r)
}

/// Up to [`LIST_MAX`] of `items`, as the Python's list slice prints them: `[a, b, ...]`.
#[must_use]
pub fn listed<T: std::fmt::Debug>(items: &[T]) -> String {
    format!("{:?}", &items[..items.len().min(LIST_MAX)])
}
