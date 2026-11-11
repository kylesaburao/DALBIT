//! [`TierTable`]: the checked-in table of check tiers and accepted exceptions, one entry per line.
//!
//! The format (a generator's table file holds only these lines):
//!
//! ```text
//! # A comment line; blank lines are skipped.
//! <check id> blocking            # an optional comment
//! <check id> warning
//! <check id> retired
//! except <check id> <element a> <element b>  # the reason, required
//! ```
//!
//! A tier line gives a check its [`Tier`]; a check the table doesn't list is [`DEFAULT_TIER`]. A `retired` line
//! ([`RETIRED_WORD`]) names a check that is never reported: [`TierTable::tier_of`] and [`crate::Report::add`] refuse it
//! with [`Error::Retired`], so a ported generator can't keep a retired check by accident. An `except` line accepts one
//! check's failure between two named elements (arch-fable's proposal 7, accepted by the director): the pair matches in
//! either order, and its failure prints `EXCEPTED` and fails nothing. The excepted check needn't have a tier line, but
//! can't be retired. Errors name the line: a line without its kind's fields, an unknown tier word, an invalid id, a
//! check given a tier (or retired) twice, a pair excepted twice for one check (in either order), an exception without
//! a reason, an element paired with itself, and an exception of a retired check.

use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

use crate::error::{Error, TableProblem};
use crate::id::{CheckId, ElementId};
use crate::tier::{DEFAULT_TIER, Tier, TierOf, TierSource};

/// Starts a comment, to the line's end.
pub const COMMENT: char = '#';
/// The first word of an exception line.
pub const EXCEPT_WORD: &str = "except";
/// The table word of a retired check, in a tier line's place for the tier: a check that is never reported.
pub const RETIRED_WORD: &str = "retired";

/// An exception's two elements, the lesser first, so a pair matches in either order.
type Pair = (ElementId, ElementId);

/// What a tier line gives its check.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Listing {
    /// The check is reported at this tier.
    Tier(Tier),
    /// The check is never reported.
    Retired,
}

/// The tiers, retired checks and accepted exceptions of a generator's checks.
#[derive(Clone, Debug, Default)]
pub struct TierTable {
    /// Each listed check's tier, with its line.
    tiers: BTreeMap<CheckId, (Tier, usize)>,
    /// Each retired check's line.
    retired: BTreeMap<CheckId, usize>,
    /// Each excepted check's pairs, with their lines.
    exceptions: BTreeMap<CheckId, BTreeMap<Pair, usize>>,
}

impl TierTable {
    /// Reads and parses the table file at `path`.
    pub fn load(path: &Path) -> Result<Self, Error> {
        let text = fs::read_to_string(path).map_err(|source| Error::Read {
            path: path.to_path_buf(),
            source,
        })?;
        Self::parse(&text)
    }

    /// Parses a table's text, stopping at the first line in error.
    pub fn parse(text: &str) -> Result<Self, Error> {
        let mut table = Self::default();
        for (index, raw) in text.lines().enumerate() {
            let line = index + 1;
            table
                .parse_line(raw, line)
                .map_err(|problem| Error::Table { line, problem })?;
        }
        table.refuse_retired_exceptions()?;
        Ok(table)
    }

    /// The tier of `check` and its source: the table's line, or [`DEFAULT_TIER`] for a check it doesn't list. A
    /// retired check has no tier: [`Error::Retired`].
    pub fn tier_of(&self, check: &CheckId) -> Result<TierOf, Error> {
        if let Some(&line) = self.retired.get(check) {
            return Err(Error::Retired {
                check: check.clone(),
                line,
            });
        }
        Ok(match self.tiers.get(check) {
            Some(&(tier, line)) => TierOf {
                tier,
                source: TierSource::Table { line },
            },
            None => TierOf {
                tier: DEFAULT_TIER,
                source: TierSource::Default,
            },
        })
    }

    /// The line that retires `check`, if the table retires it.
    pub fn retired_line(&self, check: &CheckId) -> Option<usize> {
        self.retired.get(check).copied()
    }

    /// Whether the table excepts `check`'s failure between `a` and `b`, in either order.
    pub fn is_excepted(&self, check: &CheckId, a: &ElementId, b: &ElementId) -> bool {
        self.exceptions
            .get(check)
            .is_some_and(|pairs| pairs.contains_key(&ordered(a, b)))
    }

    /// The checks the table gives a tier, in id order (not the retired ones).
    pub fn checks(&self) -> impl Iterator<Item = (&CheckId, Tier)> {
        self.tiers.iter().map(|(id, &(tier, _))| (id, tier))
    }

    /// The checks the table retires, in id order.
    pub fn retired(&self) -> impl Iterator<Item = &CheckId> {
        self.retired.keys()
    }

    /// Every excepted pair, by check id, then pair (the lesser element first).
    pub fn exceptions(&self) -> impl Iterator<Item = (&CheckId, &ElementId, &ElementId)> {
        self.exceptions
            .iter()
            .flat_map(|(id, pairs)| pairs.keys().map(move |(a, b)| (id, a, b)))
    }

    /// Adds one line's entry, if it has one; `line` is its number.
    fn parse_line(&mut self, raw: &str, line: usize) -> Result<(), TableProblem> {
        let (body, comment) = match raw.split_once(COMMENT) {
            Some((body, comment)) => (body, Some(comment.trim())),
            None => (raw, None),
        };
        let fields: Vec<&str> = body.split_whitespace().collect();
        match fields.split_first() {
            None => Ok(()),
            Some((&EXCEPT_WORD, rest)) => self.add_exception(rest, comment, line),
            Some(_) => self.add_tier(&fields, line),
        }
    }

    /// A tier line's two fields: the check id and the tier word or [`RETIRED_WORD`].
    fn add_tier(&mut self, fields: &[&str], line: usize) -> Result<(), TableProblem> {
        let [id, word] = fields else {
            return Err(TableProblem::Malformed(
                "a tier line is `<check id> <blocking|warning|retired>`",
            ));
        };
        let id = check_id(id)?;
        let listing = match Tier::from_word(word) {
            Some(tier) => Listing::Tier(tier),
            None if *word == RETIRED_WORD => Listing::Retired,
            None => return Err(TableProblem::UnknownTier((*word).to_string())),
        };
        let earlier = self.tiers.get(&id).map(|&(_, first)| first);
        if let Some(first) = earlier.or_else(|| self.retired.get(&id).copied()) {
            return Err(TableProblem::DuplicateCheck { first });
        }
        match listing {
            Listing::Tier(tier) => {
                self.tiers.insert(id, (tier, line));
            }
            Listing::Retired => {
                self.retired.insert(id, line);
            }
        }
        Ok(())
    }

    /// Refuses an exception of a retired check, naming the exception's first line.
    fn refuse_retired_exceptions(&self) -> Result<(), Error> {
        let first = self
            .exceptions
            .iter()
            .filter_map(|(id, pairs)| Some((pairs.values().min()?, self.retired.get(id)?)))
            .min();
        match first {
            Some((&line, &retired)) => Err(Error::Table {
                line,
                problem: TableProblem::ExceptsRetired { retired },
            }),
            None => Ok(()),
        }
    }

    /// An exception line's three fields after [`EXCEPT_WORD`] (the check id and the two elements) and its comment.
    fn add_exception(&mut self, fields: &[&str], reason: Option<&str>, line: usize) -> Result<(), TableProblem> {
        let [id, a, b] = fields else {
            return Err(TableProblem::Malformed(
                "an exception is `except <check id> <element a> <element b>`",
            ));
        };
        let id = check_id(id)?;
        let (a, b) = (element_id(a)?, element_id(b)?);
        if reason.is_none_or(str::is_empty) {
            return Err(TableProblem::MissingReason);
        }
        if a == b {
            return Err(TableProblem::SelfPair);
        }
        let pairs = self.exceptions.entry(id).or_default();
        let pair = ordered(&a, &b);
        if let Some(&first) = pairs.get(&pair) {
            return Err(TableProblem::DuplicateException { first });
        }
        pairs.insert(pair, line);
        Ok(())
    }
}

/// `a` and `b` as a [`Pair`], the lesser first.
fn ordered(a: &ElementId, b: &ElementId) -> Pair {
    if a <= b {
        (a.clone(), b.clone())
    } else {
        (b.clone(), a.clone())
    }
}

fn check_id(text: &str) -> Result<CheckId, TableProblem> {
    CheckId::new(text).map_err(|e| TableProblem::BadId(e.to_string()))
}

fn element_id(text: &str) -> Result<ElementId, TableProblem> {
    ElementId::new(text).map_err(|e| TableProblem::BadId(e.to_string()))
}
