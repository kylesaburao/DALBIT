//! The diff itself: both plans' parts grouped by element, matched inside each element ([`crate::matching`]), and every
//! part added, removed, moved, turned or reflagged recorded as a [`Change`]; with the join on, again on the joined parts.

use std::collections::BTreeMap;

use crate::change::{Change, ChangeKind, Sides};
use crate::error::{PlanDiffError, Result, Side};
use crate::join::join;
use crate::matching::{Matching, match_element};
use crate::part::Part;
use crate::placed::Placed;
use crate::select::{Case, RegionGroup, cases_of, check_names, region_of};
use crate::{EPS, MOVE_TOL};

/// What the caller asks of the diff.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Options {
    /// What plan A is (a ref, a tool), for the report's first line.
    pub label_a: String,
    /// What plan B is.
    pub label_b: String,
    /// Whether to join touching blocks on both sides ([`crate::join`]) and diff the joined parts too.
    pub join: bool,
    /// Region groups, each its own section, left out of the main list.
    pub regions: Vec<RegionGroup>,
    /// Named acceptance cases.
    pub cases: Vec<Case>,
}

/// One element's diff.
#[derive(Clone, Debug, PartialEq)]
pub struct ElementDiff {
    /// The element.
    pub element: String,
    /// Its parts in A and in B.
    pub parts: [usize; 2],
    /// Its parts in A and in B once joined (with the join on).
    pub joined_parts: Option<[usize; 2]>,
    /// Its changes between the parts as given, sorted.
    pub raw: Vec<Change>,
    /// Its changes between the joined parts (with the join on), sorted.
    pub joined: Option<Vec<Change>>,
}

impl ElementDiff {
    /// The changes the report lists: the joined ones with the join on, else the raw ones.
    #[must_use]
    pub fn changes(&self) -> &[Change] {
        self.joined.as_deref().unwrap_or(&self.raw)
    }
}

/// The whole diff: every element present in either plan, by id.
#[derive(Clone, Debug, PartialEq)]
pub struct Diff {
    /// The options it ran with.
    pub options: Options,
    /// Every element, sorted by id.
    pub elements: Vec<ElementDiff>,
}

/// One side ready to match: its placed parts and each element's indices into them.
struct Prepared {
    placed: Vec<Placed>,
    by_element: Vec<Vec<usize>>,
}

/// One part to place: the part, its index in its plan (a joined part's base), its pieces, its element and group ids.
type Item<'p> = (&'p Part, usize, usize, usize, usize);

/// Diffs plan B against plan A (the crate doc says how).
pub fn diff(a: &[Part], b: &[Part], options: &Options) -> Result<Diff> {
    check_names(&options.regions, &options.cases)?;
    let (names, element_ids) = number(a.iter().chain(b).map(|p| p.element.as_str()));
    let (_, group_ids) = number(a.iter().chain(b).map(|p| (p.shape, p.finish.as_str())));
    let (ea, eb) = element_ids.split_at(a.len());
    let (ga, gb) = group_ids.split_at(a.len());
    let raw_a = prepare(Side::A, raw_items(a, ea, ga), names.len())?;
    let raw_b = prepare(Side::B, raw_items(b, eb, gb), names.len())?;
    let joined = if options.join {
        Some((
            join_side(Side::A, a, &raw_a, names.len())?,
            join_side(Side::B, b, &raw_b, names.len())?,
        ))
    } else {
        None
    };
    let mut elements = Vec::with_capacity(names.len());
    for (e, name) in names.iter().enumerate() {
        let sides = Pair {
            a,
            pa: &raw_a,
            b,
            pb: &raw_b,
        };
        let (joined_parts, joined_changes) = match &joined {
            Some((ja, jb)) => {
                let sides = Pair { a, pa: ja, b, pb: jb };
                (Some(sides.counts(e)), Some(sides.changes(name, e, options)?))
            }
            None => (None, None),
        };
        elements.push(ElementDiff {
            element: (*name).to_owned(),
            parts: sides.counts(e),
            joined_parts,
            raw: sides.changes(name, e, options)?,
            joined: joined_changes,
        });
    }
    Ok(Diff {
        options: options.clone(),
        elements,
    })
}

/// The distinct keys, sorted, and each given key's index among them. A run of equal keys (a plan lists an element's
/// parts together) costs one map lookup.
fn number<K: Ord + Copy>(keys: impl Iterator<Item = K>) -> (Vec<K>, Vec<usize>) {
    let mut first_seen: BTreeMap<K, usize> = BTreeMap::new();
    let mut provisional = Vec::new();
    let mut last: Option<(K, usize)> = None;
    for k in keys {
        let id = match last {
            Some((prev, id)) if prev == k => id,
            _ => {
                let next = first_seen.len();
                *first_seen.entry(k).or_insert(next)
            }
        };
        last = Some((k, id));
        provisional.push(id);
    }
    let mut rank = vec![0; first_seen.len()];
    let mut distinct = Vec::with_capacity(first_seen.len());
    for (r, (k, p)) in first_seen.into_iter().enumerate() {
        rank[p] = r;
        distinct.push(k);
    }
    (distinct, provisional.into_iter().map(|p| rank[p]).collect())
}

/// A plan's parts as items, each its own piece, with their element and group ids.
fn raw_items<'p>(parts: &'p [Part], elements: &[usize], groups: &[usize]) -> Vec<Item<'p>> {
    parts
        .iter()
        .zip(elements.iter().zip(groups))
        .enumerate()
        .map(|(i, (p, (&e, &g)))| (p, i, 1, e, g))
        .collect()
}

/// Places each item and lists them by element.
fn prepare(side: Side, items: Vec<Item<'_>>, elements: usize) -> Result<Prepared> {
    let mut placed = Vec::with_capacity(items.len());
    let mut by_element = vec![Vec::new(); elements];
    for (part, index, pieces, element, group) in items {
        let p = Placed::new(part, index, pieces, element, group).map_err(|source| PlanDiffError::Part {
            side,
            index,
            source,
        })?;
        by_element[element].push(placed.len());
        placed.push(p);
    }
    Ok(Prepared { placed, by_element })
}

/// One side's joined parts, placed; a joined part keeps its base part's element and group.
fn join_side(side: Side, parts: &[Part], raw: &Prepared, elements: usize) -> Result<Prepared> {
    let mut items: Vec<Item<'_>> = Vec::new();
    let mut joined = Vec::new();
    for indices in &raw.by_element {
        let sources: Vec<usize> = indices.iter().map(|&i| raw.placed[i].source).collect();
        joined.extend(join(parts, &sources));
    }
    // The raw side is placed in part order, so a part's index is its placed index.
    for j in &joined {
        let base = &raw.placed[j.base];
        items.push((&j.part, base.source, j.pieces.len(), base.element, base.group));
    }
    prepare(side, items, elements)
}

/// Both sides of one basis (raw or joined).
struct Pair<'s> {
    a: &'s [Part],
    pa: &'s Prepared,
    b: &'s [Part],
    pb: &'s Prepared,
}

impl Pair<'_> {
    /// Element `e`'s parts in A and in B.
    fn counts(&self, e: usize) -> [usize; 2] {
        [self.pa.by_element[e].len(), self.pb.by_element[e].len()]
    }

    /// Element `e`'s changes, sorted, with their regions and cases.
    fn changes(&self, name: &str, e: usize, options: &Options) -> Result<Vec<Change>> {
        let (pa, pb) = (&self.pa.placed, &self.pb.placed);
        let Matching { pairs, removed, added } = match_element(pa, &self.pa.by_element[e], pb, &self.pb.by_element[e])?;
        let finish = |parts: &[Part], p: &Placed| parts[p.source].finish.clone();
        let mut out = Vec::new();
        for i in removed {
            let p = &pa[i];
            out.push(Change::new(
                ChangeKind::Removed,
                name,
                &finish(self.a, p),
                Sides::Removed(p),
            ));
        }
        for j in added {
            let q = &pb[j];
            out.push(Change::new(
                ChangeKind::Added,
                name,
                &finish(self.b, q),
                Sides::Added(q),
            ));
        }
        for (i, j) in pairs {
            let (p, q) = (&pa[i], &pb[j]);
            let kind = if p.centre.distance(q.centre) > MOVE_TOL + EPS {
                Some(ChangeKind::Moved)
            } else if p.shape_shift(q) > MOVE_TOL + EPS {
                Some(ChangeKind::Turned)
            } else {
                None
            };
            if let Some(kind) = kind {
                out.push(Change::new(kind, name, &finish(self.a, p), Sides::Matched(p, q)));
            }
            let (fa, fb) = (&self.a[p.source].flags, &self.b[q.source].flags);
            if fa != fb {
                let mut c = Change::new(ChangeKind::Reflagged, name, &finish(self.a, p), Sides::Matched(p, q));
                c.flags = Some([fa.clone(), fb.clone()]);
                out.push(c);
            }
        }
        for c in &mut out {
            c.region = region_of(c, &options.regions);
            c.cases = cases_of(c, &options.cases);
        }
        out.sort_by(|x, y| {
            let key = |c: &Change| (c.kind, c.a.as_ref().map(|p| p.index), c.b.as_ref().map(|p| p.index));
            key(x).cmp(&key(y))
        });
        Ok(out)
    }
}
