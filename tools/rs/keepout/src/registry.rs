//! Where placement and checks find keep-outs: a [`Registry`] (one run's or one fill's keep-outs, indexed by
//! `spatial::Grid3`, each solid prepared once as a `geom::Prepared`), or a plain list. Both answer through
//! [`KeepOutSource`]: the keep-outs of the asked classes whose boxes meet a region (touching counts), in key order
//! (owner id, then index), never hash order.

use std::borrow::Cow;
use std::collections::BTreeMap;

use geom::{Aabb3, Prepared};
use graph::NodeId;
use spatial::Grid3;

use crate::error::{KeepOutError, Result};
use crate::keepout::{Entry, KeepOut, number, sort_unique};
use crate::name::KeepOutClass;

/// One keep-out a source found: its index among its owner's keep-outs, the keep-out, and its solid prepared when the
/// source holds it so (a [`Registry`]).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Hit<'a> {
    /// The index among the owner's keep-outs.
    pub index: usize,
    /// The keep-out.
    pub keep_out: &'a KeepOut,
    /// The keep-out's solid prepared by the source (a registry's), or `None` from a plain list.
    pub prepared: Option<&'a Prepared>,
}

impl<'a> Hit<'a> {
    /// The keep-out's solid prepared: the source's, or prepared now for a plain list. An error when it can't be
    /// prepared.
    pub fn prepare(&self) -> Result<Cow<'a, Prepared>> {
        Ok(match self.prepared {
            Some(p) => Cow::Borrowed(p),
            None => Cow::Owned(Prepared::new(self.keep_out.solid())?),
        })
    }
}

/// A source of keep-outs for placement and checks.
pub trait KeepOutSource {
    /// The keep-outs of `classes` whose boxes meet `region` (touching counts), sorted by key. An error when `classes`
    /// is empty ([`KeepOutError::NoClasses`]) or a box can't be made.
    fn near(&self, region: &Aabb3, classes: &[KeepOutClass]) -> Result<Vec<Hit<'_>>>;
}

/// An error when `classes` is empty, so a rule with no classes never passes by clearing nothing.
pub(crate) fn require_classes(what: &'static str, classes: &[KeepOutClass]) -> Result<()> {
    if classes.is_empty() {
        Err(KeepOutError::NoClasses { what })
    } else {
        Ok(())
    }
}

/// Keep-outs indexed by a uniform grid, sorted by key, each solid prepared once; queries answer in key order.
#[derive(Clone, Debug)]
pub struct Registry {
    entries: Vec<Entry>,
    prepared: Vec<Prepared>,
    grid: Grid3<usize>,
}

impl Registry {
    /// The registry of the producers' keep-out lists ([`number`] keys them), with grid cells `cell` studs on a side.
    /// The lists' order doesn't change it. An error when the cell size is bad, an owner's keep-outs are in two lists,
    /// or a box can't be made or indexed.
    pub fn from_lists<L: AsRef<[KeepOut]>>(lists: &[L], cell: f64) -> Result<Self> {
        Self::from_entries(number(lists)?, cell)
    }

    /// The registry of entries already keyed (for example [`crate::merge_tiles`]'s), with grid cells `cell` studs on a
    /// side, each solid prepared. An error when a key repeats, the cell size is bad, a box can't be made or indexed, or
    /// a solid can't be prepared.
    pub fn from_entries(entries: Vec<Entry>, cell: f64) -> Result<Self> {
        let entries = sort_unique(entries)?;
        let mut grid = Grid3::new(cell)?;
        let mut prepared = Vec::with_capacity(entries.len());
        for (position, entry) in entries.iter().enumerate() {
            let p = Prepared::new(entry.keep_out.solid())?;
            grid.insert(position, *p.aabb())?;
            prepared.push(p);
        }
        Ok(Self {
            entries,
            prepared,
            grid,
        })
    }

    /// Every entry, in key order.
    #[must_use]
    pub fn entries(&self) -> &[Entry] {
        &self.entries
    }

    /// How many keep-outs it holds.
    #[must_use]
    pub fn len(&self) -> usize {
        self.entries.len()
    }

    /// True when it holds none.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.entries.is_empty()
    }

    /// The keep-outs of `classes` whose boxes meet `region` (touching counts), in key order (owner id, then index).
    /// An error when `classes` is empty or the region lies beyond the grid's range.
    pub fn query(&self, region: &Aabb3, classes: &[KeepOutClass]) -> Result<Vec<&KeepOut>> {
        Ok(self.near(region, classes)?.into_iter().map(|h| h.keep_out).collect())
    }
}

impl KeepOutSource for Registry {
    fn near(&self, region: &Aabb3, classes: &[KeepOutClass]) -> Result<Vec<Hit<'_>>> {
        require_classes("Registry::near", classes)?;
        let positions = self.grid.query(region)?;
        Ok(positions
            .into_iter()
            .filter_map(|p| self.entries.get(p).zip(self.prepared.get(p)))
            .filter(|(e, _)| classes.contains(e.keep_out.class()))
            .map(|(e, p)| Hit {
                index: e.index,
                keep_out: &e.keep_out,
                prepared: Some(p),
            })
            .collect())
    }
}

impl KeepOutSource for [Entry] {
    fn near(&self, region: &Aabb3, classes: &[KeepOutClass]) -> Result<Vec<Hit<'_>>> {
        require_classes("[Entry]::near", classes)?;
        let mut hits = Vec::new();
        for e in self {
            if classes.contains(e.keep_out.class()) && e.keep_out.aabb()?.intersects(region) {
                hits.push(Hit {
                    index: e.index,
                    keep_out: &e.keep_out,
                    prepared: None,
                });
            }
        }
        hits.sort_by(|a, b| (a.keep_out.owner(), a.index).cmp(&(b.keep_out.owner(), b.index)));
        Ok(hits)
    }
}

/// A plain list: each keep-out's index counts its owner's keep-outs before it in the list.
impl KeepOutSource for [KeepOut] {
    fn near(&self, region: &Aabb3, classes: &[KeepOutClass]) -> Result<Vec<Hit<'_>>> {
        require_classes("[KeepOut]::near", classes)?;
        let mut counts: BTreeMap<&NodeId, usize> = BTreeMap::new();
        let mut hits = Vec::new();
        for k in self {
            let count = counts.entry(k.owner()).or_insert(0);
            let index = *count;
            *count += 1;
            if classes.contains(k.class()) && k.aabb()?.intersects(region) {
                hits.push(Hit {
                    index,
                    keep_out: k,
                    prepared: None,
                });
            }
        }
        hits.sort_by(|a, b| (a.keep_out.owner(), a.index).cmp(&(b.keep_out.owner(), b.index)));
        Ok(hits)
    }
}
