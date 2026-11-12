//! The broad phase, on `spatial`'s grid (no second index): element bounds first, then part bounds inside each
//! candidate element pair, so exact tests run only on parts whose boxes come within the check's reach.
//!
//! - Element bounds are axis-aligned boxes, the union of their parts' boxes ([`crate::Element::bounds`]). No oriented
//!   box or hull: the parts' boxes are already built ([`geom::Prepared::aabb`]), a union is cheap, and a hull would
//!   cost a hull build per element per run for a tighter fit only on turned elements.
//! - [`element_pairs`]: each element's bounds grown by the reach go in one [`Grid3`]; its overlapping pairs
//!   ([`Grid3::pairs`], sorted, each once) are the candidate pairs. With [`Scope::BetweenAndWithin`] each element with
//!   two or more parts is also paired with itself, so its own parts are tested against each other.
//! - [`PartIndex`]: one element's part boxes in a [`Grid3`], built once per run and queried by the other element's
//!   parts' boxes grown by the reach ([`pair_findings`]).
//!
//! Every answer is sorted, so the same input gives the same pairs and findings in the same order.

use geom::Aabb3;
use serde::{Deserialize, Serialize};
use spatial::Grid3;

use crate::check::{Check, Kind, part_finding};
use crate::error::{Result, positive};
use crate::model::Element;

/// The fewest parts an element needs to be paired with itself.
pub const MIN_PARTS_WITHIN: usize = 2;

/// The grids' cell sizes, studs: the caller's named values (about the size of a typical element and a typical part).
/// They change how fast a run is, never what it finds, so they aren't in a cached pair's key.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Cells {
    /// The element grid's cell.
    pub element: f64,
    /// Each element's part grid's cell.
    pub part: f64,
}

impl Cells {
    /// An error unless both cells are finite and above zero.
    pub fn validate(&self) -> Result<()> {
        positive("Cells element", self.element)?;
        positive("Cells part", self.part)?;
        Ok(())
    }
}

/// Which part pairs a run tests.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Scope {
    /// Only parts of two different elements.
    Between,
    /// Those, and two parts of one element (an element is a candidate pair with itself).
    BetweenAndWithin,
}

/// One finding of a pair, by part index: `a` in the pair's first element, `b` in its second (`a < b` within one
/// element). The cached form of a pair's result.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct PairFinding {
    /// The part of the first element.
    pub a: usize,
    /// The part of the second element.
    pub b: usize,
    /// What the narrow phase found.
    pub kind: Kind,
}

/// The broad phase's answer: the grid of grown element bounds and the candidate pairs it gave.
#[derive(Clone, Debug)]
pub struct Candidates {
    /// Each element's bounds grown by the reach, by its index.
    pub grid: Grid3<usize>,
    /// The candidate pairs `(i, j)`, `i <= j`, sorted.
    pub pairs: Vec<(usize, usize)>,
}

/// The candidate element pairs `(i, j)`, `i <= j`, as indices into `elements` (module doc), sorted, with the grid of
/// grown bounds they came from (ids are the same indices). An element with no parts is in no pair.
pub fn element_pairs<K, F>(elements: &[&Element<K, F>], reach: f64, cell: f64, scope: Scope) -> Result<Candidates> {
    let mut grid = Grid3::new(cell)?;
    for (i, e) in elements.iter().enumerate() {
        if let Some(b) = e.bounds() {
            grid.insert(i, b.expand(reach)?)?;
        }
    }
    let mut pairs = grid.pairs();
    if scope == Scope::BetweenAndWithin {
        let within = elements
            .iter()
            .enumerate()
            .filter(|(_, e)| e.parts.len() >= MIN_PARTS_WITHIN)
            .map(|(i, _)| (i, i));
        pairs.extend(within);
        pairs.sort_unstable();
    }
    Ok(Candidates { grid, pairs })
}

/// One element's part boxes in a grid (module doc).
#[derive(Clone, Debug)]
pub struct PartIndex {
    grid: Grid3<usize>,
}

impl PartIndex {
    /// The index of `element`'s parts, by part index, with cells `cell` studs on a side.
    pub fn new<K, F>(element: &Element<K, F>, cell: f64) -> Result<Self> {
        let mut grid = Grid3::new(cell)?;
        for (i, part) in element.parts.iter().enumerate() {
            grid.insert(i, *part.aabb())?;
        }
        Ok(Self { grid })
    }

    /// The parts whose boxes meet `aabb`, sorted.
    pub fn query(&self, aabb: &Aabb3) -> Result<Vec<usize>> {
        Ok(self.grid.query(aabb)?)
    }
}

/// The findings of one element pair under `check`, sorted by part `(a, b)`, and how many part pairs were tested
/// exactly. `second` is `None` for an element paired with itself. Each of `first`'s parts queries the second
/// element's index with its box grown by the check's reach; only those hits are tested ([`part_finding`]).
///
/// Pure: the result depends only on the two elements' parts and `check`, so it is what a pair caches, and what a
/// graph node over the two elements would compute.
pub fn pair_findings<K, F>(
    first: &Element<K, F>,
    second: Option<(&Element<K, F>, &PartIndex)>,
    first_index: &PartIndex,
    check: &Check,
) -> Result<(Vec<PairFinding>, u64)> {
    let reach = check.reach();
    let (other, index, within) = match second {
        Some((e, ix)) => (e, ix, false),
        None => (first, first_index, true),
    };
    let mut out = Vec::new();
    let mut tests = 0u64;
    for (a, part) in first.parts.iter().enumerate() {
        for b in index.query(&part.aabb().expand(reach)?)? {
            if within && b <= a {
                continue;
            }
            let Some(other_part) = other.parts.get(b) else {
                continue;
            };
            tests += 1;
            if let Some(kind) = part_finding(part, other_part, check)? {
                out.push(PairFinding { a, b, kind });
            }
        }
    }
    Ok((out, tests))
}
