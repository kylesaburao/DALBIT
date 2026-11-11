//! Keep-out tiles: how keep-outs reach fill nodes in the graph (`graph`'s "Keep-out tiles"). A coarse uniform
//! [`TileGrid`] cuts space into tiles; each tile is one node ([`tile_node_id`]) whose inputs are the producers whose
//! keep-out bounds touch it ([`TileGrid::tile_producers`], through `graph::tile_inputs`), and whose output is
//! [`TileKeepOuts`], the keep-outs touching it. A fill reads the tiles its own region touches
//! ([`TileGrid::tiles_touching`]) and merges their lists ([`merge_tiles`]), so a keep-out entering its region changes
//! its inputs' fingerprints and nothing else does.
//!
//! Tiles are closed boxes, as `graph::tile_inputs` reads them: a box touching a tile's face or corner touches the tile.
//! [`TileGrid::tiles_touching`] tests each tile with the same bounds [`TileGrid::tile_bounds`] gives, so a producer is
//! an input of exactly the tiles its bounds touch.

use geom::{Aabb3, Vec3};
use graph::{AXES, Bounds, NodeId, SEGMENT_SEPARATOR, tile_inputs};
use serde::{Deserialize, Serialize};

use crate::error::{KeepOutError, Result};
use crate::keepout::{Entry, KeepOut, number};

/// The kind segment of a tile node's id.
pub const TILE_KIND: &str = "keepout_tile";
/// The largest tile index on an axis: the largest integer an f64 holds exactly (2^53), so an index is exact.
pub const MAX_TILE_INDEX: f64 = 9_007_199_254_740_992.0;
/// The most tiles one box may touch: a guard against a box far larger than the grid was sized for, which is an
/// error rather than millions of tile inputs.
pub const MAX_TILES_PER_BOX: u64 = 1 << 20;
/// The largest tile key part, in magnitude, whose tile is valid: its far edge's index (the part plus one) stays within
/// [`MAX_TILE_INDEX`], where i64 to f64 is exact.
pub const MAX_TILE_KEY: i64 = (1 << 53) - 1;
/// Candidate tiles tried past each end of a box's computed index range, so rounding in the division can't miss a
/// tile the bounds test accepts.
const INDEX_SLACK: i64 = 1;

/// A tile's integer coordinates on the grid.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Debug, Serialize, Deserialize)]
pub struct TileKey {
    /// Along x.
    pub i: i64,
    /// Along y.
    pub j: i64,
    /// Along z.
    pub k: i64,
}

/// A coarse uniform grid of cubic tiles: tile `(i, j, k)` spans `origin + (i, j, k) * size` to
/// `origin + (i + 1, j + 1, k + 1) * size`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TileGrid {
    origin: Vec3,
    size: f64,
}

/// An `Aabb3` as `graph::Bounds`.
struct BoxBounds(Aabb3);

impl Bounds for BoxBounds {
    fn lower(&self) -> [f64; AXES] {
        self.0.min().to_array()
    }

    fn upper(&self) -> [f64; AXES] {
        self.0.max().to_array()
    }
}

impl TileGrid {
    /// The grid; an error when the origin isn't finite or the size isn't finite and above zero.
    pub fn new(origin: Vec3, size: f64) -> Result<Self> {
        if let Some(bad) = origin.to_array().into_iter().find(|v| !v.is_finite()) {
            return Err(KeepOutError::BadTileGrid {
                what: "the origin has a part that isn't finite:",
                value: bad,
            });
        }
        if !(size.is_finite() && size > 0.0) {
            return Err(KeepOutError::BadTileGrid {
                what: "the tile size isn't finite and above zero:",
                value: size,
            });
        }
        Ok(Self { origin, size })
    }

    /// The origin.
    #[must_use]
    pub fn origin(&self) -> Vec3 {
        self.origin
    }

    /// The tile size, studs.
    #[must_use]
    pub fn size(&self) -> f64 {
        self.size
    }

    /// Where tile edge `n` lies on an axis whose origin is `o`.
    fn edge(&self, o: f64, n: i64) -> f64 {
        // Edge indices stay within +-2^53 (`tile_bounds`, `index`), where i64 to f64 is exact.
        #[allow(clippy::cast_precision_loss)]
        let n = n as f64;
        o + n * self.size
    }

    /// The tile's box (closed). An error ([`KeepOutError::TileRange`]) when a part of `key` passes [`MAX_TILE_KEY`] in
    /// magnitude.
    pub fn tile_bounds(&self, key: TileKey) -> Result<Aabb3> {
        if [key.i, key.j, key.k]
            .iter()
            .any(|n| n.unsigned_abs() > MAX_TILE_KEY.unsigned_abs())
        {
            return Err(KeepOutError::TileRange);
        }
        let o = self.origin;
        let lo = Vec3::new(self.edge(o.x, key.i), self.edge(o.y, key.j), self.edge(o.z, key.k));
        let hi = Vec3::new(
            self.edge(o.x, key.i + 1),
            self.edge(o.y, key.j + 1),
            self.edge(o.z, key.k + 1),
        );
        Ok(Aabb3::new(lo, hi)?)
    }

    /// The index of the tile holding `v` on an axis whose origin is `o` (floor); an error when its candidates could pass
    /// [`MAX_TILE_KEY`].
    fn index(&self, o: f64, v: f64) -> Result<i64> {
        let i = ((v - o) / self.size).floor();
        // Room for the slack, so every candidate key stays within MAX_TILE_KEY.
        #[allow(clippy::cast_precision_loss)]
        let limit = (MAX_TILE_KEY - INDEX_SLACK) as f64;
        if i.is_nan() || i.abs() > limit {
            return Err(KeepOutError::TileRange);
        }
        // Within +-2^53 and integral, so the conversion is exact.
        #[allow(clippy::cast_possible_truncation)]
        Ok(i as i64)
    }

    /// The tile indices on one axis whose closed span meets `[lo, hi]`.
    fn axis_tiles(&self, o: f64, lo: f64, hi: f64) -> Result<Vec<i64>> {
        let first = self.index(o, lo)?.saturating_sub(INDEX_SLACK);
        let last = self.index(o, hi)?.saturating_add(INDEX_SLACK);
        let span = last.abs_diff(first).saturating_add(1);
        if span > MAX_TILES_PER_BOX.saturating_add(2 * INDEX_SLACK.unsigned_abs()) {
            return Err(KeepOutError::TooManyTiles { count: span });
        }
        Ok((first..=last)
            .filter(|&n| self.edge(o, n) <= hi && lo <= self.edge(o, n + 1))
            .collect())
    }

    /// Every tile `aabb` touches (closed boxes: a shared face or corner counts), sorted. An error when the box lies
    /// beyond the index range or touches more than [`MAX_TILES_PER_BOX`] tiles.
    pub fn tiles_touching(&self, aabb: &Aabb3) -> Result<Vec<TileKey>> {
        let (lo, hi, o) = (aabb.min(), aabb.max(), self.origin);
        let xs = self.axis_tiles(o.x, lo.x, hi.x)?;
        let ys = self.axis_tiles(o.y, lo.y, hi.y)?;
        let zs = self.axis_tiles(o.z, lo.z, hi.z)?;
        let count = [xs.len(), ys.len(), zs.len()]
            .into_iter()
            .fold(1u64, |n, len| n.saturating_mul(u64::try_from(len).unwrap_or(u64::MAX)));
        if count > MAX_TILES_PER_BOX {
            return Err(KeepOutError::TooManyTiles { count });
        }
        let mut keys = Vec::new();
        for &i in &xs {
            for &j in &ys {
                keys.extend(zs.iter().map(|&k| TileKey { i, j, k }));
            }
        }
        Ok(keys)
    }

    /// The producers whose bounds touch tile `key`: its node's inputs, sorted and without repeats
    /// (`graph::tile_inputs`). A producer's bounds are the box of its keep-outs ([`crate::bounds_of`]).
    pub fn tile_producers(&self, producers: &[(NodeId, Aabb3)], key: TileKey) -> Result<Vec<NodeId>> {
        let tile = BoxBounds(self.tile_bounds(key)?);
        let boxed: Vec<(NodeId, BoxBounds)> = producers
            .iter()
            .map(|(id, aabb)| (id.clone(), BoxBounds(*aabb)))
            .collect();
        Ok(tile_inputs(&boxed, &tile))
    }
}

/// The id of tile `key`'s node: `<tool>.<section>.keepout_tile.<i>.<j>.<k>` ([`TILE_KIND`]). An error when the tool or
/// section isn't one id segment.
pub fn tile_node_id(tool: &str, section: &str, key: TileKey) -> Result<NodeId> {
    for part in [tool, section] {
        if part.contains(SEGMENT_SEPARATOR) {
            return Err(KeepOutError::BadTileIdPart { text: part.to_owned() });
        }
    }
    let parts = [
        tool.to_owned(),
        section.to_owned(),
        TILE_KIND.to_owned(),
        key.i.to_string(),
        key.j.to_string(),
        key.k.to_string(),
    ];
    Ok(NodeId::new(parts.join(&SEGMENT_SEPARATOR.to_string()))?)
}

/// A tile node's output: the keep-outs whose boxes touch the tile, as entries in key order.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct TileKeepOuts {
    /// The tile.
    pub key: TileKey,
    /// The keep-outs touching it, in key order.
    pub entries: Vec<Entry>,
}

impl TileKeepOuts {
    /// The tile's keep-outs from its producers' lists (its inputs' outputs, in any order): every keep-out whose box
    /// touches the tile, keyed by [`number`] over the whole lists so a keep-out has the same key in every tile. An
    /// error when an owner's keep-outs are in two lists or a box can't be made.
    pub fn build<L: AsRef<[KeepOut]>>(grid: &TileGrid, key: TileKey, lists: &[L]) -> Result<Self> {
        let tile = grid.tile_bounds(key)?;
        let mut entries = Vec::new();
        for entry in number(lists)? {
            if entry.keep_out.aabb()?.intersects(&tile) {
                entries.push(entry);
            }
        }
        Ok(Self { key, entries })
    }
}

/// The keep-outs of several tiles as one list in key order, each once (a keep-out touching several tiles is in each).
/// An error when two tiles hold different keep-outs under one key.
pub fn merge_tiles(tiles: &[TileKeepOuts]) -> Result<Vec<Entry>> {
    let mut all: Vec<&Entry> = tiles.iter().flat_map(|t| t.entries.iter()).collect();
    all.sort_by(|a, b| a.key().cmp(&b.key()));
    let mut out: Vec<Entry> = Vec::with_capacity(all.len());
    for entry in all {
        match out.last() {
            Some(last) if last.key() == entry.key() => {
                if last != entry {
                    let (owner, index) = entry.key();
                    return Err(KeepOutError::ConflictingEntry {
                        owner: owner.as_str().to_owned(),
                        index,
                    });
                }
            }
            _ => out.push(entry.clone()),
        }
    }
    Ok(out)
}
