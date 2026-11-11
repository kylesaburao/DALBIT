//! One 3D index for keep-outs and local checks (brief 62 item 3, the construction plan's `spatial`): [`Grid3`], a
//! uniform grid over axis-aligned boxes with its cell size set per use.
//!
//! It is deterministic: cells and items live in ordered maps, and every answer is sorted and de-duplicated, so no
//! hash order reaches a caller. An item whose box spans more than [`MAX_CELLS_PER_ITEM`] cells isn't put in cells; it
//! goes on an overflow list that every query and [`Grid3::pairs`] scans linearly, so a huge box costs one entry, not a
//! blow-up. A query box spanning more cells than that scans every item instead.

use std::collections::{BTreeMap, BTreeSet};
use std::fmt;

use geom::Aabb3;

/// The most cells an item (or a query) spans before it is kept on (or scans) the linear overflow list instead.
pub const MAX_CELLS_PER_ITEM: u64 = 64;
/// The largest cell index on an axis: the largest integer an f64 holds exactly (2^53), so a cell's index is exact.
pub const MAX_CELL_INDEX: f64 = 9_007_199_254_740_992.0;

/// What went wrong in the index.
#[derive(Clone, Debug, PartialEq)]
pub enum SpatialError {
    /// The cell size isn't finite and above zero.
    InvalidCellSize(f64),
    /// [`Grid3::insert`] got an id already in the grid.
    DuplicateId,
    /// A box lies beyond [`MAX_CELL_INDEX`] cells from the origin.
    CoordinateRange,
}

impl fmt::Display for SpatialError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::InvalidCellSize(c) => write!(f, "spatial: the cell size {c} isn't finite and above zero"),
            Self::DuplicateId => write!(f, "spatial: insert: the id is already in the grid (remove it first)"),
            Self::CoordinateRange => write!(f, "spatial: a box lies beyond the grid's cell range"),
        }
    }
}

impl std::error::Error for SpatialError {}

/// A cell's integer coordinates.
type Cell = (i64, i64, i64);

/// The cells a box spans, both corners included.
#[derive(Clone, Copy, Debug, PartialEq)]
struct CellRange {
    lo: [i64; 3],
    hi: [i64; 3],
}

impl CellRange {
    /// How many cells, saturating (so a huge box can't overflow the count).
    fn count(&self) -> u64 {
        (0..3).fold(1u64, |n, k| {
            let (lo, hi) = (
                self.lo.get(k).copied().unwrap_or(0),
                self.hi.get(k).copied().unwrap_or(0),
            );
            n.saturating_mul(hi.abs_diff(lo).saturating_add(1))
        })
    }

    /// Every cell, in order.
    fn cells(&self) -> impl Iterator<Item = Cell> + '_ {
        let [x0, y0, z0] = self.lo;
        let [x1, y1, z1] = self.hi;
        (x0..=x1).flat_map(move |x| (y0..=y1).flat_map(move |y| (z0..=z1).map(move |z| (x, y, z))))
    }
}

/// A uniform 3D grid over items' boxes (module doc).
#[derive(Clone, Debug)]
pub struct Grid3<Id: Ord + Copy> {
    cell: f64,
    items: BTreeMap<Id, Aabb3>,
    cells: BTreeMap<Cell, Vec<Id>>,
    overflow: BTreeSet<Id>,
}

impl<Id: Ord + Copy> Grid3<Id> {
    /// An empty grid with cells `cell` studs on a side; an error unless `cell` is finite and above zero.
    pub fn new(cell: f64) -> Result<Self, SpatialError> {
        if !(cell.is_finite() && cell > 0.0) {
            return Err(SpatialError::InvalidCellSize(cell));
        }
        Ok(Self {
            cell,
            items: BTreeMap::new(),
            cells: BTreeMap::new(),
            overflow: BTreeSet::new(),
        })
    }

    /// The cell size.
    #[must_use]
    pub fn cell_size(&self) -> f64 {
        self.cell
    }

    /// Adds an item; an error when the id is already in the grid or the box lies beyond the grid's range.
    pub fn insert(&mut self, id: Id, aabb: Aabb3) -> Result<(), SpatialError> {
        if self.items.contains_key(&id) {
            return Err(SpatialError::DuplicateId);
        }
        let range = self.range(&aabb)?;
        if range.count() > MAX_CELLS_PER_ITEM {
            self.overflow.insert(id);
        } else {
            for c in range.cells() {
                self.cells.entry(c).or_default().push(id);
            }
        }
        self.items.insert(id, aabb);
        Ok(())
    }

    /// Removes an item, returning its box (`None` when the id isn't in the grid).
    pub fn remove(&mut self, id: Id) -> Option<Aabb3> {
        let aabb = self.items.remove(&id)?;
        if !self.overflow.remove(&id)
            && let Ok(range) = self.range(&aabb)
        {
            for c in range.cells() {
                if let Some(ids) = self.cells.get_mut(&c) {
                    ids.retain(|x| *x != id);
                    if ids.is_empty() {
                        self.cells.remove(&c);
                    }
                }
            }
        }
        Some(aabb)
    }

    /// The ids whose boxes intersect `aabb` (touching counts, as [`Aabb3::intersects`]), sorted, each once.
    pub fn query(&self, aabb: &Aabb3) -> Result<Vec<Id>, SpatialError> {
        let range = self.range(aabb)?;
        let hits = |id: &Id| self.items.get(id).is_some_and(|b| b.intersects(aabb));
        if range.count() > MAX_CELLS_PER_ITEM {
            return Ok(self.items.keys().filter(|id| hits(id)).copied().collect());
        }
        let mut out = BTreeSet::new();
        for c in range.cells() {
            if let Some(ids) = self.cells.get(&c) {
                out.extend(ids.iter().filter(|id| hits(id)).copied());
            }
        }
        out.extend(self.overflow.iter().filter(|id| hits(id)).copied());
        Ok(out.into_iter().collect())
    }

    /// Every unordered pair of items whose boxes intersect, as `(low id, high id)`, sorted, each once.
    #[must_use]
    pub fn pairs(&self) -> Vec<(Id, Id)> {
        let mut out = BTreeSet::new();
        let meet = |a: &Id, b: &Id| match (self.items.get(a), self.items.get(b)) {
            (Some(x), Some(y)) => x.intersects(y),
            _ => false,
        };
        for ids in self.cells.values() {
            for (k, a) in ids.iter().enumerate() {
                for b in ids.iter().skip(k + 1) {
                    if meet(a, b) {
                        out.insert(((*a).min(*b), (*a).max(*b)));
                    }
                }
            }
        }
        for a in &self.overflow {
            for b in self.items.keys() {
                if a != b && meet(a, b) {
                    out.insert(((*a).min(*b), (*a).max(*b)));
                }
            }
        }
        out.into_iter().collect()
    }

    /// The cells a box spans; an error when an index would pass [`MAX_CELL_INDEX`].
    fn range(&self, aabb: &Aabb3) -> Result<CellRange, SpatialError> {
        let index = |v: f64| -> Result<i64, SpatialError> {
            let i = (v / self.cell).floor();
            if i.is_nan() || i.abs() > MAX_CELL_INDEX {
                return Err(SpatialError::CoordinateRange);
            }
            // Within +-2^53 and integral, so the conversion is exact.
            #[allow(clippy::cast_possible_truncation)]
            Ok(i as i64)
        };
        let (lo, hi) = (aabb.min(), aabb.max());
        Ok(CellRange {
            lo: [index(lo.x)?, index(lo.y)?, index(lo.z)?],
            hi: [index(hi.x)?, index(hi.y)?, index(hi.z)?],
        })
    }
}
