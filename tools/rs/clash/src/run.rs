//! A check run over a generator's elements: the broad phase, each candidate pair's findings from the store or the
//! narrow phase, then the declared contacts and the visibility classifier, into an [`Outcome`].
//!
//! Every finding lands in exactly one list: [`Outcome::declared`] (a declaration covers it), [`Outcome::hidden`] (the
//! classifier hides it) or [`Outcome::counted`] (what the check reports). Declarations that no finding met are
//! [`Outcome::unmet`], a note for the caller: a joint the builder recorded that doesn't touch. [`Stats`] counts the work,
//! so a test or a report can say how many pairs came from the store and how many part pairs were tested exactly.

use std::collections::BTreeSet;
use std::fmt;

use spatial::Grid3;

use crate::broad::{Candidates, Cells, PairFinding, PartIndex, Scope, element_pairs, pair_findings};
use crate::check::{Check, Kind};
use crate::contacts::{ContactKind, Contacts, Declaration};
use crate::error::{ClashError, Result};
use crate::model::{Element, Part, PartRef};
use crate::store::{PairStore, code_hash, decode, encode, item_name, pair_key};
use crate::visibility::{Visibility, buried_in, overlap_box};

/// What a run does: the check, the grids' cells and which part pairs it tests.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Params {
    /// The check and its tolerances.
    pub check: Check,
    /// The grids' cell sizes.
    pub cells: Cells,
    /// Between elements only, or within them too.
    pub scope: Scope,
}

/// One finding between two parts: `a` the lesser part (by element id, then index).
#[derive(Clone, Debug, PartialEq)]
pub struct Finding<K> {
    /// The first part.
    pub a: PartRef<K>,
    /// The second part.
    pub b: PartRef<K>,
    /// What was found.
    pub kind: Kind,
}

/// Why the classifier hid a finding.
#[derive(Clone, Debug, PartialEq)]
pub enum Hidden<K> {
    /// A coplanar pair of one finish.
    SameFinish,
    /// Its overlap box lies inside this opaque part.
    Buried {
        /// The covering part.
        by: PartRef<K>,
    },
}

/// The work a run did.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Stats {
    /// Elements given.
    pub elements: usize,
    /// Candidate element pairs from the broad phase (an element with itself included).
    pub element_pairs: usize,
    /// Pairs whose findings came from the store.
    pub cached_pairs: usize,
    /// Pairs tested by the narrow phase this run.
    pub computed_pairs: usize,
    /// Part pairs tested exactly ([`crate::part_finding`] calls).
    pub part_tests: u64,
}

/// A run's result (module doc), each list sorted by part pair.
#[derive(Clone, Debug, PartialEq)]
pub struct Outcome<K> {
    /// The findings the check reports: undeclared and visible.
    pub counted: Vec<Finding<K>>,
    /// Findings a declaration covers, with it and its kind (an [`ContactKind::Exception`] prints as excepted).
    pub declared: Vec<(Finding<K>, Declaration<K>, ContactKind)>,
    /// Undeclared findings the classifier hides, with why.
    pub hidden: Vec<(Finding<K>, Hidden<K>)>,
    /// Declarations no finding met, in [`Contacts::declarations`] order.
    pub unmet: Vec<(Declaration<K>, ContactKind)>,
    /// The work done.
    pub stats: Stats,
}

/// The elements and the indexes a run builds as it needs them.
struct Scene<'e, K, F> {
    elements: Vec<&'e Element<K, F>>,
    grid: Grid3<usize>,
    indexes: Vec<Option<PartIndex>>,
    cell: f64,
}

impl<K, F> Scene<'_, K, F> {
    /// Builds element `i`'s part index unless it is built.
    fn ensure(&mut self, i: usize) -> Result<()> {
        if let (Some(slot @ None), Some(e)) = (self.indexes.get_mut(i), self.elements.get(i)) {
            *slot = Some(PartIndex::new(e, self.cell)?);
        }
        Ok(())
    }

    /// Element `i` and its part index (built by [`Self::ensure`]).
    fn indexed(&self, i: usize) -> Option<(&Element<K, F>, &PartIndex)> {
        Some((*self.elements.get(i)?, self.indexes.get(i)?.as_ref()?))
    }
}

/// Runs `params.check` over `elements` (module doc), reading and writing pair results through `store` when given.
/// An error when a parameter is invalid, two elements share an id, or the geometry, index or store fails.
pub fn run<K, F>(
    elements: &[Element<K, F>],
    params: &Params,
    contacts: &Contacts<K>,
    visibility: &Visibility<'_, F>,
    store: Option<&dyn PairStore>,
) -> Result<Outcome<K>>
where
    K: Ord + Clone + fmt::Display,
    F: PartialEq,
{
    params.check.validate()?;
    params.cells.validate()?;
    let mut sorted: Vec<&Element<K, F>> = elements.iter().collect();
    sorted.sort_by(|a, b| a.id.cmp(&b.id));
    if let Some(w) = sorted
        .windows(2)
        .find(|w| w.first().map(|e| &e.id) == w.get(1).map(|e| &e.id))
        && let Some(e) = w.first()
    {
        return Err(ClashError::DuplicateElement(e.id.to_string()));
    }
    let Candidates { grid, pairs } = element_pairs(&sorted, params.check.reach(), params.cells.element, params.scope)?;
    let mut scene = Scene {
        indexes: vec![None; sorted.len()],
        elements: sorted,
        grid,
        cell: params.cells.part,
    };
    let mut stats = Stats {
        elements: elements.len(),
        element_pairs: pairs.len(),
        ..Stats::default()
    };
    let code = code_hash()?;
    let mut raw = Vec::new();
    for &(i, j) in &pairs {
        let found = pair_result(&mut scene, (i, j), &params.check, &code, store, &mut stats)?;
        let (Some(first), Some(second)) = (scene.elements.get(i), scene.elements.get(j)) else {
            continue;
        };
        raw.extend(found.into_iter().map(|f| Finding {
            a: PartRef::new(first.id.clone(), f.a),
            b: PartRef::new(second.id.clone(), f.b),
            kind: f.kind,
        }));
    }
    classify(&mut scene, raw, &params.check, contacts, visibility, stats)
}

/// Pair `(i, j)`'s findings: from the store on a key match, else the narrow phase (then saved).
fn pair_result<K: fmt::Display, F>(
    scene: &mut Scene<'_, K, F>,
    (i, j): (usize, usize),
    check: &Check,
    code: &cache::Fingerprint,
    store: Option<&dyn PairStore>,
    stats: &mut Stats,
) -> Result<Vec<PairFinding>> {
    let (Some(first), Some(second)) = (scene.elements.get(i).copied(), scene.elements.get(j).copied()) else {
        return Ok(Vec::new());
    };
    let within = i == j;
    let item = item_name(check, &first.id.to_string(), &second.id.to_string());
    let key = pair_key(
        code,
        check,
        &first.fingerprint,
        (!within).then_some(&second.fingerprint),
    );
    if let Some(store) = store
        && let Some(found) = store.load(&item, &key)?.as_deref().and_then(decode)
    {
        stats.cached_pairs += 1;
        return Ok(found);
    }
    scene.ensure(i)?;
    scene.ensure(j)?;
    let (Some((_, first_index)), Some(other)) = (scene.indexed(i), scene.indexed(j)) else {
        return Ok(Vec::new());
    };
    let (found, tests) = pair_findings(first, (!within).then_some(other), first_index, check)?;
    stats.computed_pairs += 1;
    stats.part_tests += tests;
    if let Some(store) = store {
        store.save(&item, &key, &encode(&found)?)?;
    }
    Ok(found)
}

/// Sorts each finding into declared, hidden or counted, and lists the declarations no finding met.
fn classify<K, F>(
    scene: &mut Scene<'_, K, F>,
    mut raw: Vec<Finding<K>>,
    check: &Check,
    contacts: &Contacts<K>,
    visibility: &Visibility<'_, F>,
    stats: Stats,
) -> Result<Outcome<K>>
where
    K: Ord + Clone + fmt::Display,
    F: PartialEq,
{
    raw.sort_by(|x, y| (&x.a, &x.b).cmp(&(&y.a, &y.b)));
    let mut out = Outcome {
        counted: Vec::new(),
        declared: Vec::new(),
        hidden: Vec::new(),
        unmet: Vec::new(),
        stats,
    };
    let mut met = BTreeSet::new();
    for finding in raw {
        if let Some((declaration, kind)) = contacts.find(&finding.a, &finding.b) {
            met.insert(declaration.clone());
            out.declared.push((finding, declaration, kind));
        } else if let Some(why) = hidden_by(scene, &finding, check, visibility)? {
            out.hidden.push((finding, why));
        } else {
            out.counted.push(finding);
        }
    }
    out.unmet = contacts.declarations().filter(|(d, _)| !met.contains(d)).collect();
    Ok(out)
}

/// Why the classifier hides `finding`, or `None` when it counts.
fn hidden_by<K, F>(
    scene: &mut Scene<'_, K, F>,
    finding: &Finding<K>,
    check: &Check,
    visibility: &Visibility<'_, F>,
) -> Result<Option<Hidden<K>>>
where
    K: Ord + Clone,
    F: PartialEq,
{
    let (Some(a), Some(b)) = (part_of(scene, &finding.a), part_of(scene, &finding.b)) else {
        return Ok(None);
    };
    if visibility.same_finish_hides(&finding.kind, a.finish(), b.finish()) {
        return Ok(Some(Hidden::SameFinish));
    }
    let region = overlap_box(a.aabb(), b.aabb());
    for e in scene.grid.query(&region)? {
        scene.ensure(e)?;
        let Some((element, index)) = scene.indexed(e) else {
            continue;
        };
        for c in index.query(&region)? {
            let cover = PartRef::new(element.id.clone(), c);
            if cover == finding.a || cover == finding.b {
                continue;
            }
            let Some(part) = element.parts.get(c) else {
                continue;
            };
            if visibility.is_opaque(part.finish()) && buried_in(&region, part.solid(), check.tol()) {
                return Ok(Some(Hidden::Buried { by: cover }));
            }
        }
    }
    Ok(None)
}

/// The part a reference names, found by binary search on the sorted elements.
fn part_of<'s, K: Ord, F>(scene: &Scene<'s, K, F>, r: &PartRef<K>) -> Option<&'s Part<F>> {
    let at = scene.elements.binary_search_by(|e| e.id.cmp(&r.element)).ok()?;
    scene.elements.get(at).copied()?.parts.get(r.part)
}
