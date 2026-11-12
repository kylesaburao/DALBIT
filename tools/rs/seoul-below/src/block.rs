//! A service lift's rows in the decoded section (one element, global indices): selected by model (the
//! `ServiceLift<letter>` subtree, never by sourceId, since some of its house ids are other models' too), then rebuilt in
//! place. The lift's own pieces (house ids of role `lift`: the shaft, the landing wall, its door and leaves, the plate)
//! move by dx; the B1 lobby's shell is rebuilt from its shortened Room record through the kit's port; the block keeps
//! its place in Parts, and every per-part row follows its part.

use std::collections::{BTreeMap, BTreeSet};

use geom::Milli;
use seoul_core::rows::schema::{Col, Target};
use seoul_core::rows::{Cell, Meta, Ref, Row, RowKey};
use seoul_core::{ElementId, ElementRows};

use crate::error::{Result, page, rule};
use crate::names::{Lift, PAGE, kit::GROUP, lift, role};

/// The house ids' role of the lift's own pieces (`seoul_below_lifts.ROLE`, `seoul_below_lifts.py:102`).
pub const LIFT_ROLE: &str = "lift";
/// A house id's head, `house.basement.`.
const ID_PARTS: usize = 4;

/// The lift's block of Parts rows (0-based indices into the whole set).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Block {
    /// Its first row.
    pub first: usize,
    /// The lobby shell's rows, in order (they come first).
    pub lobby: Vec<usize>,
    /// The lift's own rows, in order (after the lobby's).
    pub lift: Vec<usize>,
    /// The lobby's model, 1-based.
    pub room_model: u32,
    /// Its leaf models, 1-based, in order.
    pub leaf_models: Vec<u32>,
}

/// The element id the port's references to the committed rows go by.
pub fn page_id() -> Result<ElementId> {
    Ok(ElementId::of(PAGE.0, PAGE.1, PAGE.2)?)
}

/// A house id's role and number (`house.basement.<role>.<nnn>`).
fn house_role(sid: &str) -> Option<(&str, u32)> {
    let parts: Vec<&str> = sid.split('.').collect();
    match parts.as_slice() {
        [_, group, r, n] if parts.len() == ID_PARTS && *group == GROUP => Some((r, n.parse().ok()?)),
        _ => None,
    }
}

/// The 1-based index of the model named `name` whose parent is `parent`.
fn model_of(rows: &ElementRows, name: &str, parent: &Ref) -> Result<u32> {
    let hits: Vec<usize> = (0..rows.models.len())
        .filter(|&i| rows.models[i].name == name && rows.models[i].parent == *parent)
        .collect();
    match hits.as_slice() {
        [i] => Ok(u32::try_from(i + 1).map_err(|_| page("a model index past u32"))?),
        _ => Err(page(format!("{} models {name} under {parent:?}, not one", hits.len()))),
    }
}

/// A top model's subtree, 1-based.
fn subtree(rows: &ElementRows, top: u32) -> Result<BTreeSet<u32>> {
    let mut tree = BTreeSet::from([top]);
    loop {
        let before = tree.len();
        for (i, m) in rows.models.iter().enumerate() {
            if let Ref::Local(p) = m.parent
                && tree.contains(&p)
            {
                tree.insert(u32::try_from(i + 1).map_err(|_| page("a model index past u32"))?);
            }
        }
        if tree.len() == before {
            return Ok(tree);
        }
    }
}

/// The rows of a tree of models, one run of Parts (indices, 0-based).
fn rows_of(rows: &ElementRows, tree: &BTreeSet<u32>, what: &str) -> Result<(usize, usize)> {
    let mine: Vec<usize> = (0..rows.parts.len())
        .filter(|&i| matches!(rows.parts[i].model, Ref::Local(m) if tree.contains(&m)))
        .collect();
    match (mine.first(), mine.last()) {
        (Some(&a), Some(&b)) if b + 1 - a == mine.len() => Ok((a, b)),
        _ => Err(page(format!("{what}'s rows aren't one block"))),
    }
}

/// Selects the block of the top model `name` whose rows are all replaced (a passage's run): every row is a lobby row,
/// none moves.
pub fn select_model(rows: &ElementRows, name: &str) -> Result<Block> {
    let top = model_of(rows, name, &Ref::None)?;
    let tree = subtree(rows, top)?;
    let (first, last) = rows_of(rows, &tree, name)?;
    Ok(Block {
        first,
        lobby: (first..=last).collect(),
        lift: Vec::new(),
        room_model: top,
        leaf_models: Vec::new(),
    })
}

/// Selects lift `l`'s block (module doc).
pub fn select(rows: &ElementRows, l: &Lift) -> Result<Block> {
    let top = model_of(rows, &l.id(), &Ref::None)?;
    let room_model = model_of(rows, &l.service(), &Ref::Local(top))?;
    let tree = subtree(rows, top)?;
    let leaf_models: Vec<u32> = tree
        .iter()
        .copied()
        .filter(|&i| {
            rows.models[i as usize - 1].name == lift::LEAF
                && rows.models[i as usize - 1].parent == Ref::Local(room_model)
        })
        .collect();
    let (first, last) = rows_of(rows, &tree, &l.id())?;
    let is_lift = |i: usize| {
        let meta = rows.meta.get(rows.parts[i].meta as usize - 1);
        meta.and_then(|m| house_role(&m.source_id))
            .is_some_and(|(r, _)| r == LIFT_ROLE)
    };
    let lobby: Vec<usize> = (first..=last).filter(|&i| !is_lift(i)).collect();
    let lift: Vec<usize> = (first..=last).filter(|&i| is_lift(i)).collect();
    if lobby.last().zip(lift.first()).is_some_and(|(a, b)| a > b) {
        return Err(page(format!("{}'s lobby rows don't all come before its own", l.id())));
    }
    Ok(Block {
        first,
        lobby,
        lift,
        room_model,
        leaf_models,
    })
}

/// Each role's first house number among the lobby's rows: the seeds the port numbers from.
pub fn seeds(rows: &ElementRows, block: &Block) -> Result<BTreeMap<&'static str, u32>> {
    let metas = block
        .lobby
        .iter()
        .map(|&i| {
            rows.meta
                .get(rows.parts[i].meta as usize - 1)
                .ok_or_else(|| page("a part with no Meta row"))
        })
        .collect::<Result<Vec<_>>>()?;
    seeds_of(metas)
}

/// Each role's first house number among the given Meta rows.
pub fn seeds_of<'m>(metas: impl IntoIterator<Item = &'m Meta>) -> Result<BTreeMap<&'static str, u32>> {
    let mut out = BTreeMap::new();
    for m in metas {
        let (r, n) = house_role(&m.source_id).ok_or_else(|| page(format!("{} isn't a house id", m.source_id)))?;
        let key = role::ALL
            .iter()
            .copied()
            .find(|k| *k == r)
            .ok_or_else(|| page(format!("the lobby role {r}")))?;
        let e = out.entry(key).or_insert(n);
        *e = (*e).min(n);
    }
    Ok(out)
}

/// The global row a port reference names: a local part j at the block's first + j, a page row its own index.
fn global(r: &Ref, first1: u32, page: &ElementId, target: Target) -> Result<Ref> {
    match r {
        Ref::None => Ok(Ref::None),
        Ref::Local(j) if target == Target::Part => Ok(Ref::Local(first1 + j - 1)),
        Ref::Foreign(id, i) if id == page => Ok(Ref::Local(*i)),
        other => Err(rule(format!("a port reference {other:?} the splice can't place"))),
    }
}

/// Splices the rebuilt lobby (`port`, the port's element) and the lift's rows moved by `by` (dx, dy) into `rows`
/// (module doc).
pub fn splice(rows: &mut ElementRows, block: &Block, port: &ElementRows, by: (Milli, Milli)) -> Result<()> {
    let pid = page_id()?;
    let first1 = u32::try_from(block.first + 1).map_err(|_| page("a part index past u32"))?;
    let mut parts = Vec::with_capacity(port.parts.len() + block.lift.len());
    for p in &port.parts {
        let m = port
            .meta
            .get(p.meta as usize - 1)
            .ok_or_else(|| rule("a port part with no Meta row"))?;
        let at = rows.meta.iter().position(|g| g == m).ok_or_else(|| {
            rule(format!(
                "the rebuilt lobby needs Meta {} {} the page doesn't hold",
                m.source_id, m.component
            ))
        })?;
        let mut q = p.clone();
        q.meta = u32::try_from(at + 1).map_err(|_| page("a Meta index past u32"))?;
        q.model = global(&p.model, first1, &pid, Target::Model)?;
        parts.push(q);
    }
    for &i in &block.lift {
        let mut q = rows.parts[i].clone();
        q.centre[0] = Milli(q.centre[0].0 + by.0.0);
        q.centre[1] = Milli(q.centre[1].0 + by.1.0);
        parts.push(q);
    }
    let old_end = block.first + block.lobby.len() + block.lift.len();
    let delta = i64::try_from(parts.len()).unwrap_or(i64::MAX) - i64::try_from(old_end - block.first).unwrap_or(0);
    let lobby: BTreeSet<usize> = block.lobby.iter().map(|i| i + 1).collect();
    let lift_at: BTreeMap<usize, usize> = block.lift.iter().enumerate().map(|(k, &i)| (i + 1, k)).collect();
    let new_index = |old: u32| -> Result<u32> {
        let o = old as usize;
        let n = if o <= block.first {
            o
        } else if let Some(&k) = lift_at.get(&o) {
            block.first + port.parts.len() + k + 1
        } else if o > old_end {
            usize::try_from(i64::try_from(o).unwrap_or(0) + delta).map_err(|_| page("a part index under 1"))?
        } else {
            return Err(rule(format!("part {o} of the lobby is still named")));
        };
        u32::try_from(n).map_err(|_| page("a part index past u32"))
    };
    for (key, list) in &mut rows.rows {
        let fields = key.fields();
        let names_lobby = |row: &Row| {
            fields.iter().zip(row).any(|((_, c), cell)| {
                matches!((c, cell), (Col::Ref(Target::Part), Cell::Ref(Ref::Local(p))) if lobby.contains(&(*p as usize)))
            })
        };
        let at = list.iter().position(names_lobby);
        let mut out: Vec<Row> = Vec::with_capacity(list.len());
        for row in list.iter().filter(|r| !names_lobby(r)) {
            let mut r = row.clone();
            for ((_, c), cell) in fields.iter().zip(r.iter_mut()) {
                if let (Col::Ref(Target::Part), Cell::Ref(Ref::Local(p))) = (c, &mut *cell) {
                    *p = new_index(*p)?;
                }
            }
            out.push(r);
        }
        let fresh = port_rows(port, *key, first1, &pid)?;
        if !fresh.is_empty() || at.is_some() {
            let at = at.ok_or_else(|| rule(format!("the rebuilt lobby has {key:?} rows with no place")))?;
            let kept_before = list[..at].iter().filter(|r| !names_lobby(r)).count();
            out.splice(kept_before..kept_before, fresh);
        }
        *list = out;
    }
    if let Some(key) = port.rows.keys().find(|k| !rows.rows.contains_key(k)) {
        return Err(rule(format!(
            "the rebuilt lobby has {key:?} rows the page has no list for"
        )));
    }
    rows.parts.splice(block.first..old_end, parts);
    Ok(())
}

/// The port's rows of `key` with global references.
fn port_rows(port: &ElementRows, key: RowKey, first1: u32, pid: &ElementId) -> Result<Vec<Row>> {
    let fields = key.fields();
    port.rows(key)
        .iter()
        .map(|row| {
            fields
                .iter()
                .zip(row)
                .map(|((_, c), cell)| match (c, cell) {
                    (Col::Ref(t), Cell::Ref(r)) => Ok(Cell::Ref(global(r, first1, pid, *t)?)),
                    (_, other) => Ok(other.clone()),
                })
                .collect()
        })
        .collect()
}

/// The lobby's rows in the port's element form (the oracle's shape): its parts in order, their Meta rows in order of
/// first use, its models as the page's rows, and its per-part rows with local part references.
pub fn port_form(rows: &ElementRows, block: &Block, id: ElementId) -> Result<ElementRows> {
    let pid = page_id()?;
    let mut out = ElementRows::new(id);
    let local: BTreeMap<u32, u32> = block
        .lobby
        .iter()
        .enumerate()
        .map(|(k, &i)| Ok((u32::try_from(i + 1)?, u32::try_from(k + 1)?)))
        .collect::<std::result::Result<_, std::num::TryFromIntError>>()
        .map_err(|_| page("a part index past u32"))?;
    let mut metas: Vec<u32> = Vec::new();
    for &i in &block.lobby {
        let mut p = rows.parts[i].clone();
        let at = metas.iter().position(|&m| m == p.meta).unwrap_or_else(|| {
            metas.push(p.meta);
            metas.len() - 1
        });
        p.meta = u32::try_from(at + 1).map_err(|_| page("a Meta index past u32"))?;
        if let Ref::Local(m) = p.model {
            p.model = Ref::Foreign(pid.clone(), m);
        }
        out.parts.push(p);
    }
    for m in metas {
        out.meta.push(
            rows.meta
                .get(m as usize - 1)
                .ok_or_else(|| page("a part with no Meta row"))?
                .clone(),
        );
    }
    for (key, list) in &rows.rows {
        let fields = key.fields();
        for row in list {
            let mine = fields.iter().zip(row).any(|((_, c), cell)| {
                matches!((c, cell), (Col::Ref(Target::Part), Cell::Ref(Ref::Local(p))) if local.contains_key(p))
            });
            if !mine {
                continue;
            }
            let r: Row = fields
                .iter()
                .zip(row)
                .map(|((_, c), cell)| match (c, cell) {
                    (Col::Ref(Target::Part), Cell::Ref(Ref::Local(p))) => local
                        .get(p)
                        .map(|l| Cell::Ref(Ref::Local(*l)))
                        .ok_or_else(|| rule("a lobby row names a part outside it")),
                    (Col::Ref(_), Cell::Ref(Ref::Local(m))) => Ok(Cell::Ref(Ref::Foreign(pid.clone(), *m))),
                    (_, other) => Ok(other.clone()),
                })
                .collect::<Result<_>>()?;
            out.push_row(*key, r)?;
        }
    }
    Ok(out)
}
