//! The part compaction (`seoul_rows_compact.py`, brief 43), per element: run inside the element's node before its
//! checks (arch-fable's proposal 1), so the element's fingerprint, its checks and its page rows are the same parts.
//! Every comparison is on the lattice values the element already holds.
//!
//! 1. Protect: a row another row of the element names, a Seat, a row in a moving model ([`Spec::moving`] and the
//!    element's Gates' models) and a row with a size that isn't positive are never removed, joined or containers; a
//!    row whose Meta component is in [`Spec::keep_components`] is never removed or joined, but may be a container.
//! 2. Duplicates: rows equal in shape, centre, size, angles, finish, flags and model; the first (the first protected
//!    one where any is) stays.
//! 3. Hidden: a row inside a larger opaque box of the element (within HIDDEN_TOL), unless flush with a different
//!    finish, colliding inside decor, or equal but for flags or model.
//! 4. Join: touching boxes of one finish, flags, model and angles, repeated until nothing joins.
//! 5. Remap: the element's per-part rows' local part references follow the rows; each must name a row unchanged.
//!
//! Against the Python, which compacts a whole section after its checks: containers and joins are found inside the
//! element only, and the section's `ranges` (ModuleRows, built) have no use here, since an element is never cut.
//! A foreign reference into this element is never remapped: other elements read the element after its compaction.

pub mod hidden;
pub mod join;

use std::collections::{BTreeMap, BTreeSet};

use geom::Milli;

use crate::element::{ElementRows, count_u32};
use crate::error::{Result, SeoulError};
use crate::rows::geometry::AXIS_SIZE;
use crate::rows::names::FLAG_SEAT;
use crate::rows::{Cell, Col, Finish, Part, Ref, RowKey, Shape, Target};
use crate::tolerance::JOIN_GAP;
use hidden::{CRow, Grid, NearKey, dot, hides, inside};
use join::{Joiner, QUANTUM};

/// Float slack on every comparison against a tolerance (`EPS`, `seoul_rows_compact.py:58`).
pub const EPS: f64 = 1e-9;
/// The join check's tolerance in quanta (`tol = 3 * q` in `_check_join`).
const CHECK_QUANTA: f64 = 3.0;

/// Why a row is protected (`PROTECT_*`), in the order the reasons are tried.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Protect {
    /// `size`: a size that isn't positive.
    Size,
    /// `referenced`: another row names it.
    Referenced,
    /// `seat`: a Seat.
    Seat,
    /// `moving`: in a moving model.
    Moving,
    /// `kept`: its component is kept (may still be a container).
    Kept,
}

/// What the element's compaction needs from its node.
pub struct Spec<'a> {
    /// Whether a finish can hide another row (`Finishes.opaque`: no transparency, not see-through, not self-lit).
    pub opaque: &'a dyn Fn(&Finish) -> bool,
    /// Meta components never removed or joined (the section's `COMPACT_KEEP`).
    pub keep_components: BTreeSet<String>,
    /// Local part indices other keys of the section hold (the Towers' ShowLines).
    pub extra_refs: Vec<u32>,
    /// The models whose parts move at runtime, sub-models included (the Show's rig and runs); the element's Gates'
    /// models are added.
    pub moving: BTreeSet<Ref>,
}

/// The counts (`Stats`).
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Stats {
    /// Parts before.
    pub before: usize,
    /// Parts after.
    pub after: usize,
    /// Rows absorbed by a join.
    pub joined: usize,
    /// Rows removed as hidden.
    pub hidden: usize,
    /// Rows removed as duplicates.
    pub duplicates: usize,
    /// Pairs equal but for their flags or model, left.
    pub near_duplicates: usize,
    /// Protected rows by reason.
    pub protected: BTreeMap<Protect, usize>,
    /// Per component: [joined, hidden, duplicates].
    pub components: BTreeMap<String, [usize; 3]>,
}

/// The compacted element, each old part's new index (0 gone; index 0 unused) and the counts.
#[derive(Clone, Debug)]
pub struct Compacted {
    /// The element.
    pub rows: ElementRows,
    /// `new_index[old]`.
    pub new_index: Vec<u32>,
    /// The counts.
    pub stats: Stats,
}

/// Why a row went.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Gone {
    Duplicate(usize),
    Hidden(usize),
}

/// The duplicate key: the geometry key, then flags and model.
type DupKey = (NearKey, String, Ref);

/// An error of the compaction's own invariants.
fn invariant(e: &ElementRows, reason: String) -> SeoulError {
    SeoulError::Compact {
        element: e.id.to_string(),
        reason,
    }
}

/// Compacts one element (module doc).
pub fn compact(e: &ElementRows, spec: &Spec<'_>) -> Result<Compacted> {
    let rows: Vec<CRow> = e
        .parts
        .iter()
        .enumerate()
        .map(|(i, p)| {
            let component = usize::try_from(p.meta)
                .ok()
                .and_then(|m| m.checked_sub(1))
                .and_then(|m| e.meta.get(m))
                .map(|m| m.component.clone())
                .unwrap_or_default();
            CRow::new(i + 1, p.clone(), component)
        })
        .collect();
    let guard = protect(e, &rows, spec);
    let mut removed: BTreeMap<usize, Gone> = BTreeMap::new();
    let near = duplicates(&rows, &guard, &mut removed);
    hidden_rows(&rows, &guard, &mut removed, spec);
    let (joined, absorbed) = join_rows(e, &rows, &guard, &removed)?;
    check_removed(e, &rows, &removed)?;
    let mut parts: Vec<Part> = Vec::with_capacity(rows.len());
    let mut new_index = vec![0u32; rows.len() + 1];
    for r in &rows {
        if removed.contains_key(&r.index) || absorbed.contains_key(&r.index) {
            continue;
        }
        parts.push(joined.get(&r.index).cloned().unwrap_or_else(|| r.part.clone()));
        new_index[r.index] = count_u32(parts.len())?;
    }
    let mut out = e.clone();
    remap(&mut out, &parts, &new_index, spec)?;
    let stats = stats(&rows, &guard, &removed, &absorbed, near, parts.len());
    out.parts = parts;
    Ok(Compacted {
        rows: out,
        new_index,
        stats,
    })
}

/// The local part indices the element's per-part rows and `extra_refs` name.
fn referenced(e: &ElementRows, spec: &Spec<'_>) -> BTreeSet<usize> {
    let mut out: BTreeSet<usize> = spec
        .extra_refs
        .iter()
        .filter_map(|i| usize::try_from(*i).ok())
        .collect();
    for key in RowKey::ALL {
        for row in e.rows(key) {
            for ((_, col), cell) in key.fields().iter().zip(row) {
                if let (Col::Ref(Target::Part), Cell::Ref(Ref::Local(i))) = (col, cell) {
                    out.extend(usize::try_from(*i).ok());
                }
            }
        }
    }
    out
}

/// Each protected row's first reason (`_protect`).
fn protect(e: &ElementRows, rows: &[CRow], spec: &Spec<'_>) -> BTreeMap<usize, Protect> {
    let refs = referenced(e, spec);
    let mut moving = spec.moving.clone();
    for g in e.rows(RowKey::Gates) {
        if let Some(Cell::Ref(m)) = g.first() {
            moving.insert(m.clone());
        }
    }
    let mut out = BTreeMap::new();
    for r in rows {
        let why = if r.degenerate() {
            Some(Protect::Size)
        } else if refs.contains(&r.index) {
            Some(Protect::Referenced)
        } else if r.part.flags.has(FLAG_SEAT) {
            Some(Protect::Seat)
        } else if !r.part.model.is_none() && moving.contains(&r.part.model) {
            Some(Protect::Moving)
        } else if spec.keep_components.contains(&r.component) {
            Some(Protect::Kept)
        } else {
            None
        };
        if let Some(w) = why {
            out.insert(r.index, w);
        }
    }
    out
}

/// The duplicate key of a row.
fn dup_key(r: &CRow) -> DupKey {
    (
        r.near_key.clone(),
        r.part.flags.as_str().to_owned(),
        r.part.model.clone(),
    )
}

/// Marks duplicates removed; returns the pairs equal but for flags or model (`_duplicates`).
fn duplicates(rows: &[CRow], guard: &BTreeMap<usize, Protect>, removed: &mut BTreeMap<usize, Gone>) -> usize {
    let mut groups: BTreeMap<DupKey, Vec<usize>> = BTreeMap::new();
    let mut near: BTreeMap<NearKey, BTreeMap<DupKey, usize>> = BTreeMap::new();
    for (at, r) in rows.iter().enumerate() {
        if guard.get(&r.index) != Some(&Protect::Size) {
            let k = dup_key(r);
            *near
                .entry(r.near_key.clone())
                .or_default()
                .entry(k.clone())
                .or_default() += 1;
            groups.entry(k).or_default().push(at);
        }
    }
    for members in groups.values().filter(|m| m.len() > 1) {
        let keep = members
            .iter()
            .find(|&&m| guard.contains_key(&rows[m].index))
            .unwrap_or(&members[0]);
        for &m in members {
            if m != *keep && !guard.contains_key(&rows[m].index) {
                removed.insert(rows[m].index, Gone::Duplicate(rows[*keep].index));
            }
        }
    }
    near.values()
        .map(|counts| {
            let n: usize = counts.values().sum();
            n * (n - 1) / 2 - counts.values().map(|k| k * (k - 1) / 2).sum::<usize>()
        })
        .sum()
}

/// Marks hidden rows removed, the containers read before any removal (`_hidden`).
fn hidden_rows(rows: &[CRow], guard: &BTreeMap<usize, Protect>, removed: &mut BTreeMap<usize, Gone>, spec: &Spec<'_>) {
    let mut grid = Grid::default();
    let mut frames = BTreeMap::new();
    for (at, r) in rows.iter().enumerate() {
        let container_guard = guard.get(&r.index).is_none_or(|g| *g == Protect::Kept);
        if removed.contains_key(&r.index) || r.part.shape != Shape::Box || !(spec.opaque)(&r.part.finish) {
            continue;
        }
        if !container_guard {
            continue;
        }
        frames.insert(at, r.frame());
        grid.add(at, r);
    }
    for r in rows {
        if removed.contains_key(&r.index) || guard.contains_key(&r.index) || r.thin() {
            continue;
        }
        let centre = [0, 1, 2].map(|a| (r.lo[a] + r.hi[a]) / 2.0);
        let mut near = grid.near(centre);
        near.sort_unstable();
        for at in near {
            if hides(&rows[at], &frames[&at], r) {
                removed.insert(r.index, Gone::Hidden(rows[at].index));
                break;
            }
        }
    }
}

/// The join groups and their joined rows (`_join`): ({base index: joined part}, {absorbed index: base index}).
fn join_rows(
    e: &ElementRows,
    rows: &[CRow],
    guard: &BTreeMap<usize, Protect>,
    removed: &BTreeMap<usize, Gone>,
) -> Result<(BTreeMap<usize, Part>, BTreeMap<usize, usize>)> {
    type GroupKey = (String, String, Ref, [i64; 3]);
    let mut groups: BTreeMap<GroupKey, Vec<usize>> = BTreeMap::new();
    for (at, r) in rows.iter().enumerate() {
        if removed.contains_key(&r.index) || guard.contains_key(&r.index) || r.part.shape != Shape::Box {
            continue;
        }
        let key = (
            r.part.finish.as_str().to_owned(),
            r.part.flags.as_str().to_owned(),
            r.part.model.clone(),
            r.part.angles.map(|m| m.0),
        );
        groups.entry(key).or_default().push(at);
    }
    let (mut joined, mut absorbed) = (BTreeMap::new(), BTreeMap::new());
    for members in groups.values().filter(|m| m.len() > 1) {
        let joiner = Joiner::new(rows, members);
        let axes = joiner.axes;
        for piece in joiner.run() {
            if piece.members.len() < 2 {
                continue;
            }
            let mut part = rows[piece.base].part.clone();
            for (c, &col) in AXIS_SIZE.iter().enumerate() {
                part.centre[c] = Milli::from_f64(piece.centre[c])?;
                part.size[col] = Milli::from_f64(piece.size[c])?;
            }
            check_join(e, &axes, &part, &piece.members, rows)?;
            for m in &piece.members {
                if *m != piece.base_index {
                    absorbed.insert(*m, piece.base_index);
                }
            }
            joined.insert(piece.base_index, part);
        }
    }
    Ok((joined, absorbed))
}

/// The joined box is its pieces' union and its volume their sum, within the gaps and rounding (`_check_join`).
fn check_join(e: &ElementRows, axes: &[[f64; 3]; 3], part: &Part, members: &[usize], rows: &[CRow]) -> Result<()> {
    let tol = CHECK_QUANTA * QUANTUM;
    let centre = part.centre_f64();
    let size_all = part.size_f64();
    let size = AXIS_SIZE.map(|c| size_all[c]);
    for a in 0..3 {
        let u = dot(centre, axes[a]);
        let ends = members.iter().map(|m| {
            let r = &rows[m - 1];
            let v = dot(r.part.centre_f64(), axes[a]);
            let h = r.part.size_f64()[AXIS_SIZE[a]] / 2.0;
            (v - h, v + h)
        });
        let lo = ends.clone().map(|x| x.0).fold(f64::INFINITY, f64::min);
        let hi = ends.map(|x| x.1).fold(f64::NEG_INFINITY, f64::max);
        if (u - size[a] / 2.0 - lo).abs() > tol || (u + size[a] / 2.0 - hi).abs() > tol {
            return Err(invariant(
                e,
                format!("joined row {} isn't its pieces' union on axis {a}", members[0]),
            ));
        }
    }
    let volume = size[0] * size[1] * size[2];
    let total: f64 = members.iter().map(|m| rows[m - 1].volume).sum();
    #[allow(clippy::cast_precision_loss)]
    let gaps = (members.len() - 1) as f64;
    let slack = (JOIN_GAP * gaps + tol) * (size[0] * size[1] + size[1] * size[2] + size[0] * size[2]);
    if (volume - total).abs() > slack {
        return Err(invariant(
            e,
            format!(
                "joined row {} holds volume {volume:.4} for its pieces' {total:.4}",
                members[0]
            ),
        ));
    }
    Ok(())
}

/// Every removed row equals or lies inside the row it names, down a chain ending at a kept row (`_check_removed`).
fn check_removed(e: &ElementRows, rows: &[CRow], removed: &BTreeMap<usize, Gone>) -> Result<()> {
    for &index in removed.keys() {
        let (mut at, mut steps) = (index, 0);
        while let Some(why) = removed.get(&at) {
            let row = &rows[at - 1];
            let target = match *why {
                Gone::Duplicate(t) => {
                    if dup_key(row) != dup_key(&rows[t - 1]) {
                        return Err(invariant(e, format!("row {at} isn't a duplicate of row {t}")));
                    }
                    t
                }
                Gone::Hidden(t) => {
                    if inside(row, &rows[t - 1].frame()).is_none() {
                        return Err(invariant(e, format!("row {at} isn't inside row {t}")));
                    }
                    t
                }
            };
            at = target;
            steps += 1;
            if steps > rows.len() {
                return Err(invariant(e, format!("row {index}'s removal chain loops")));
            }
        }
    }
    Ok(())
}

/// The per-part rows' local part references rewritten, each checked to name the row it named before (`_remap_refs`).
fn remap(out: &mut ElementRows, parts: &[Part], new_index: &[u32], spec: &Spec<'_>) -> Result<()> {
    let old = out.parts.clone();
    let id = out.id.to_string();
    let moved = |i: u32| -> Result<u32> {
        let n = usize::try_from(i)
            .ok()
            .and_then(|i| new_index.get(i))
            .copied()
            .unwrap_or(0);
        let same = usize::try_from(n)
            .ok()
            .and_then(|n| n.checked_sub(1))
            .and_then(|n| parts.get(n))
            .zip(
                usize::try_from(i)
                    .ok()
                    .and_then(|i| i.checked_sub(1))
                    .and_then(|i| old.get(i)),
            )
            .is_some_and(|(a, b)| a == b);
        if same {
            Ok(n)
        } else {
            Err(SeoulError::Compact {
                element: id.clone(),
                reason: format!("Parts row {i}, which another row names, didn't survive as it was"),
            })
        }
    };
    for (key, list) in &mut out.rows {
        for row in list.iter_mut() {
            for ((_, col), cell) in key.fields().iter().zip(row.iter_mut()) {
                if let (Col::Ref(Target::Part), Cell::Ref(Ref::Local(i))) = (col, &mut *cell) {
                    *i = moved(*i)?;
                }
            }
        }
    }
    for i in &spec.extra_refs {
        moved(*i)?;
    }
    Ok(())
}

/// The counts.
fn stats(
    rows: &[CRow],
    guard: &BTreeMap<usize, Protect>,
    removed: &BTreeMap<usize, Gone>,
    absorbed: &BTreeMap<usize, usize>,
    near: usize,
    after: usize,
) -> Stats {
    let mut s = Stats {
        before: rows.len(),
        after,
        joined: absorbed.len(),
        near_duplicates: near,
        ..Stats::default()
    };
    for why in guard.values() {
        *s.protected.entry(*why).or_default() += 1;
    }
    for i in absorbed.keys() {
        s.components.entry(rows[i - 1].component.clone()).or_default()[0] += 1;
    }
    for (i, why) in removed {
        let slot = match why {
            Gone::Hidden(_) => {
                s.hidden += 1;
                1
            }
            Gone::Duplicate(_) => {
                s.duplicates += 1;
                2
            }
        };
        s.components.entry(rows[i - 1].component.clone()).or_default()[slot] += 1;
    }
    s
}
