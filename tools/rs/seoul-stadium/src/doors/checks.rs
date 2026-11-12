//! The closure's checks, run on the pages as written (decoded back from the rendered tree), each a blocking tier row
//! in `tools/rs/checks/tables/seoul.tiers`:
//! - `stadium.door_leaves`, per doored opening: its 4 `DoorLeaf` models, one per side and track, each under the model
//!   its Entrance names, Atomic, tagged, with every attribute, its world pivot its OpenPivot. A leaf naming an
//!   entrance that isn't a doored opening fails too.
//! - `stadium.door_gate_point`, per doored opening: its `entrances` record (x, y at the slab's top) lies within
//!   `Kit.StadiumDoors.Radius` of its leaves' ClosedPivot centre, in 3-D, as the doors runtime measures it.
//! - `core.show-data-identical`, the Stadium's part (S1): the show keys' text on the written section module equals
//!   the committed module's, byte for byte.

use std::collections::{BTreeMap, BTreeSet};

use ::checks::{CheckId, ElementId as CheckElement, Outcome};
use geom::Vec3;
use luaupage::Value;
use seoul_core::Frames;
use seoul_core::rows::{AttrValue, CFrame, Model, Ref, Stream};

use super::DoorsError;
use super::page::Pages;
use super::spec::{Joint, SLAB_TOP};
use crate::names::doors::{
    CLOSED_PIVOT, ENTRANCE, LEAF, LEAVES_PER_ENTRANCE, OPEN_PIVOT, SIDE, SIDES, TAG, TRACK, TRACK_INNER, TRACK_OUTER,
};

/// `stadium.door_leaves`.
pub const DOOR_LEAVES: &str = "stadium.door_leaves";
/// `stadium.door_gate_point`.
pub const DOOR_GATE_POINT: &str = "stadium.door_gate_point";
/// `core.show-data-identical`.
pub const SHOW_DATA: &str = "core.show-data-identical";
/// The Stadium's show keys (decision S1 of `docs/detail-notes/62/rust-production-stadium.md`).
pub const SHOW_KEYS: [&str; 4] = ["entrances", "StageRecord", "DrumRecord", "interfaces"];
/// The element a show-data outcome names.
const SHOW_ELEMENT: &str = "seoul.stadium";
/// An `entrances` record's key, x and y fields (`seoul_stadium_entrances.py:85`, `R_*`).
const RECORD_FIELDS: [&str; 3] = ["key", "x", "y"];
/// Kit's path to the doors runtime's radius.
pub const RADIUS_PATH: [&str; 2] = ["StadiumDoors", "Radius"];

/// One leaf as written: its parent's name, stream, tags, Side, Track, pivots and world pivot.
struct Leaf<'m> {
    /// The model row.
    model: &'m Model,
    /// Its parent's name.
    parent: Option<&'m str>,
}

impl Leaf<'_> {
    /// An attribute.
    fn attr(&self, name: &str) -> Option<&AttrValue> {
        self.model.attrs.iter().find(|(k, _)| k == name).map(|(_, v)| v)
    }

    /// A number attribute.
    fn number(&self, name: &str) -> Option<f64> {
        match self.attr(name)? {
            AttrValue::Number(m) => Some(m.to_f64()),
            _ => None,
        }
    }

    /// A CFrame attribute.
    fn cframe(&self, name: &str) -> Option<CFrame> {
        match self.attr(name)? {
            AttrValue::CFrame(f) => Some(*f),
            _ => None,
        }
    }

    /// What is wrong with it against the contract, if anything.
    fn fault(&self, key: &str) -> Option<String> {
        let open = self.cframe(OPEN_PIVOT);
        let side_ok = self
            .number(SIDE)
            .is_some_and(|s| SIDES.iter().any(|v| f64::from(*v) == s));
        let track_ok = self
            .number(TRACK)
            .is_some_and(|t| [TRACK_OUTER, TRACK_INNER].iter().any(|v| f64::from(*v) == t));
        [
            (self.parent != Some(key), "isn't under its entrance's model"),
            (self.model.stream != Stream::Atomic, "isn't Atomic"),
            (!self.model.tags.iter().any(|t| t == TAG), "isn't tagged"),
            (!side_ok, "has no Side of -1 or 1"),
            (!track_ok, "has no Track of 1 or 2"),
            (
                open.is_none() || self.cframe(CLOSED_PIVOT).is_none(),
                "lacks a pivot CFrame",
            ),
            (
                open.is_none() || self.model.world_pivot != open,
                "isn't built at its OpenPivot",
            ),
        ]
        .into_iter()
        .find(|(bad, _)| *bad)
        .map(|(_, why)| why.to_owned())
    }
}

/// A CFrame's position, plan studs.
fn position(f: &CFrame) -> Vec3 {
    Vec3::new(f.0[0].to_f64(), f.0[1].to_f64(), f.0[2].to_f64())
}

/// The check element for an entrance, `seoul.stadium.entrance.<Key>`.
fn element(key: &str) -> Result<CheckElement, DoorsError> {
    let id = crate::entrances::id(key).map_err(|e| DoorsError::Value(e.to_string()))?;
    Ok(CheckElement::new(id.as_str())?)
}

/// The `entrances` records' (x, y) by key.
fn records(tree: &Value) -> Result<BTreeMap<String, (f64, f64)>, DoorsError> {
    let list = match tree.as_map().and_then(|m| m.get(SHOW_KEYS[0])) {
        Some(Value::List(l)) => l,
        _ => return Err(DoorsError::Value("the Stadium page has no entrances list".to_owned())),
    };
    let mut out = BTreeMap::new();
    for r in list {
        let m = r
            .as_map()
            .ok_or_else(|| DoorsError::Value("an entrance record isn't a table".to_owned()))?;
        let [k, x, y] = RECORD_FIELDS.map(|f| m.get(f));
        if let (Some(Value::Str(k)), Some(Value::Number(x)), Some(Value::Number(y))) = (k, x, y) {
            out.insert(k.clone(), (x.value(), y.value()));
        }
    }
    Ok(out)
}

/// The text of a top-level key's entry in a section module's text: from its line to its closing line.
fn key_text<'t>(text: &'t str, key: &str) -> Option<&'t str> {
    let start = text.find(&format!("\n\t{key} = "))?;
    let rest = &text[start..];
    let end = rest.find("\n\t},")? + "\n\t},".len();
    Some(&rest[..end])
}

/// The outcomes (module doc): `written` the pages as written, `committed` the committed section module's text.
pub fn outcomes(
    written: &Pages,
    committed: &str,
    ctx: &Frames,
    radius: f64,
    joints: &[Joint],
) -> Result<Vec<Outcome>, DoorsError> {
    let tree = written.resolve()?;
    let decoded = written.decode()?;
    let models = &decoded.rows.models;
    let name_of = |r: &Ref| match r {
        Ref::Local(i) => usize::try_from(*i)
            .ok()
            .and_then(|i| i.checked_sub(1))
            .and_then(|i| models.get(i)),
        _ => None,
    };
    let mut by_entrance: BTreeMap<String, Vec<Leaf<'_>>> = BTreeMap::new();
    for m in models.iter().filter(|m| m.name == LEAF) {
        let leaf = Leaf {
            model: m,
            parent: name_of(&m.parent).map(|p| p.name.as_str()),
        };
        let key = match leaf.attr(ENTRANCE) {
            Some(AttrValue::Str(s)) => s.clone(),
            _ => String::new(),
        };
        by_entrance.entry(key).or_default().push(leaf);
    }
    let expected: BTreeSet<&str> = joints
        .iter()
        .flat_map(|j| j.openings.iter().map(|o| o.key.as_str()))
        .collect();
    let recs = records(&tree)?;
    let (leaves_id, gate_id) = (CheckId::new(DOOR_LEAVES)?, CheckId::new(DOOR_GATE_POINT)?);
    let mut out = vec![];
    for (key, leaves) in by_entrance.iter().filter(|(k, _)| !expected.contains(k.as_str())) {
        let why = format!("{} leaves name {key:?}, which is no doored opening", leaves.len());
        let el = if key.is_empty() {
            CheckElement::new(SHOW_ELEMENT)?
        } else {
            element(key)?
        };
        out.push(Outcome::new(leaves_id.clone(), el, false, &why)?);
    }
    for key in &expected {
        let leaves = by_entrance.get(*key).map_or(&[][..], Vec::as_slice);
        let pairs: BTreeSet<(i64, i64)> = leaves
            .iter()
            .filter_map(|l| Some((l.number(SIDE)? as i64, l.number(TRACK)? as i64)))
            .collect();
        let fault = leaves.iter().find_map(|l| l.fault(key));
        let ok = leaves.len() == LEAVES_PER_ENTRANCE && pairs.len() == LEAVES_PER_ENTRANCE && fault.is_none();
        let msg = format!(
            "{} DoorLeaf models, {} side and track pairs{}",
            leaves.len(),
            pairs.len(),
            fault.map_or(String::new(), |f| format!(": a leaf {f}"))
        );
        out.push(Outcome::new(leaves_id.clone(), element(key)?, ok, &msg)?);
        let closed: Vec<Vec3> = leaves
            .iter()
            .filter_map(|l| l.cframe(CLOSED_PIVOT))
            .map(|f| position(&f))
            .collect();
        let gate = recs.get(*key).map(|(x, y)| Vec3::new(*x, *y, ctx.z(SLAB_TOP)));
        let (ok, msg) = match (gate, closed.is_empty()) {
            (Some(g), false) => {
                #[allow(clippy::cast_precision_loss)]
                let n = closed.len() as f64;
                let sum = closed.iter().fold(Vec3::new(0.0, 0.0, 0.0), |a, p| a + *p);
                let centre = Vec3::new(sum.x / n, sum.y / n, sum.z / n);
                let d = g.distance(centre);
                (
                    d <= radius,
                    format!("the gate point is {d:.3} studs from the closed centre (radius {radius})"),
                )
            }
            (None, _) => (false, "no entrances record".to_owned()),
            (_, true) => (false, "no leaf with a ClosedPivot".to_owned()),
        };
        out.push(Outcome::new(gate_id.clone(), element(key)?, ok, &msg)?);
    }
    let texts = written.texts()?;
    let section = texts.first().map(|(_, t)| t.as_str()).unwrap_or_default();
    for key in SHOW_KEYS {
        let (a, b) = (key_text(committed, key), key_text(section, key));
        let ok = a.is_some() && a == b;
        let msg = format!(
            "the Stadium's {key} text {}",
            if ok { "is unchanged" } else { "differs or is missing" }
        );
        let el = CheckElement::new(&format!("{SHOW_ELEMENT}.{key}"))?;
        out.push(Outcome::new(CheckId::new(SHOW_DATA)?, el, ok, &msg)?);
    }
    Ok(out)
}
