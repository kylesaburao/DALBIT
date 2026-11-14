//! A small Seoul adapter for the tests (the real one will live in `seoul-core`): the committed SeoulPlan pages read
//! through `luaupage`, each section's Parts rows turned into [`Part`]s, the element id being the section, the Meta
//! row's `sourceId` and its `group` (`docs/detail-notes/seoul/rows.md`; the construction plan's "The diff report").
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use geom::{RowAngles, Vec3};
use luaupage::{Value, read_tree};
use plandiff::{Part, Shape};

/// The Seoul plan's folder and entry module.
pub const CONTEXT: &str = "studio/context";
pub const SEOUL_ENTRY: &str = "SeoulPlan.luau";
/// The plan's root table, which holds no parts.
pub const ROOT: &str = "Root";
/// A section's keys the adapter reads (`seoul_rows.KEY_*`).
pub const KEY_PARTS: &str = "Parts";
pub const KEY_META: &str = "Meta";
pub const KEY_STRINGS: &str = "Strings";
/// The Parts columns (`seoul_rows.COLUMNS["Parts"]`).
const SHAPE: usize = 0;
const CX: usize = 1;
const CY: usize = 2;
const CZ: usize = 3;
const SX: usize = 4;
const SY: usize = 5;
const SZ: usize = 6;
const YAW: usize = 7;
const PITCH: usize = 8;
const ROLL: usize = 9;
const FINISH: usize = 10;
const META: usize = 11;
const FLAGS: usize = 12;
/// The Meta columns (`seoul_rows.FIELDS["Meta"]`).
const SOURCE_ID: usize = 0;
const GROUP: usize = 1;
/// The Strings index of the empty string, and the Meta index of no Meta (`seoul_rows.NO_STRING`).
const NO_STRING: usize = 0;
/// The shape names (`seoul_rows.SHAPE_*`).
const SHAPE_BOX: &str = "box";
const SHAPE_WEDGE: &str = "wedge";
const SHAPE_CYL: &str = "cyl";
const SHAPE_BALL: &str = "ball";
const SHAPE_RING: &str = "ring";
/// Joins an element id's parts, and stands for a part with no Meta.
pub const ID_JOIN: &str = "/";
pub const NO_META: &str = "-";

/// The repo's root (this crate is `tools/rs/plandiff`).
pub fn repo_root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap()
}

/// Every part of the committed Seoul plan, section by section in the plan's order.
pub fn seoul_parts() -> Vec<Part> {
    let tree = read_tree(&repo_root().join(CONTEXT).join(SEOUL_ENTRY)).unwrap();
    let plan = tree.as_map().unwrap();
    let mut out = Vec::new();
    for (section, value) in plan.iter().filter(|(k, _)| *k != ROOT) {
        if let Some(tables) = value.as_map() {
            section_parts(section, tables, &mut out);
        }
    }
    out
}

/// A section's Parts rows as parts.
fn section_parts(section: &str, tables: &luaupage::Map, out: &mut Vec<Part>) {
    let Some(parts) = tables.get(KEY_PARTS) else { return };
    let strings: Vec<String> = match tables.get(KEY_STRINGS) {
        Some(Value::List(items)) => items
            .iter()
            .map(|v| match v {
                Value::Str(s) => s.clone(),
                other => panic!("{section}: a Strings entry {other:?}"),
            })
            .collect(),
        _ => Vec::new(),
    };
    let text = |i: f64| -> String {
        let i = index(i);
        if i == NO_STRING {
            String::new()
        } else {
            strings[i - 1].clone()
        }
    };
    let meta = tables.get(KEY_META).map(|m| m.to_rows().unwrap()).unwrap_or_default();
    for row in parts.to_rows().unwrap() {
        let v: Vec<f64> = row.iter().map(|n| n.value()).collect();
        let m = index(v[META]);
        let element = if m == NO_STRING {
            format!("{section}{ID_JOIN}{NO_META}")
        } else {
            let r = &meta[m - 1];
            format!(
                "{section}{ID_JOIN}{}{ID_JOIN}{}",
                text(r[SOURCE_ID].value()),
                text(r[GROUP].value())
            )
        };
        out.push(Part::from_row(
            element,
            shape(&text(v[SHAPE])),
            Vec3::new(v[CX], v[CY], v[CZ]),
            Vec3::new(v[SX], v[SY], v[SZ]),
            RowAngles {
                yaw: v[YAW],
                pitch: v[PITCH],
                roll: v[ROLL],
            },
            text(v[FINISH]),
            text(v[FLAGS]),
        ));
    }
}

/// A whole-number cell as an index.
fn index(v: f64) -> usize {
    assert!(v >= 0.0 && v.fract() == 0.0, "not an index: {v}");
    v as usize
}

/// A shape name's [`Shape`].
fn shape(name: &str) -> Shape {
    match name {
        SHAPE_BOX => Shape::Block,
        SHAPE_WEDGE => Shape::Wedge,
        SHAPE_CYL => Shape::Cylinder,
        SHAPE_BALL => Shape::Ball,
        SHAPE_RING => Shape::Ring,
        other => panic!("unknown shape {other:?}"),
    }
}
