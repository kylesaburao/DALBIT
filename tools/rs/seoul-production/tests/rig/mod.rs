//! What the rig's page tests share (tests only): Production's committed page (its Rig table and its decoded rows),
//! the element id of a node, and the comparison of one member's parts with the page's.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use graph::NodeId;
use luaupage::Map;
use seoul_core::ElementId;
use seoul_core::decode::read_section;
use seoul_core::element::ElementRows;
use seoul_core::facts::production::PaHang;
use seoul_core::facts::production::compounds::ArrayModule;
use seoul_core::facts::{PeerSection, RigBar, RigBox};
use seoul_core::peers::{At, PageTree, tables};
use seoul_core::rows::{AttrValue, Cell, Meta, Part, Ref, RowKey};

use crate::support;

/// Production's committed pages, under the repo.
pub const PAGES: &str = "studio/context";

/// The section's key.
pub const SECTION: PeerSection = PeerSection::Production;

/// The page's table.
pub fn page_table() -> Map {
    PageTree::read(&support::repo().join(PAGES), SECTION).unwrap().table
}

/// A reader over the page's table.
pub fn at() -> At<'static> {
    At::new(SECTION.key())
}

/// The page's Rig tables (`Rings`, `Hangers`, `Trusses`).
pub fn page_rig() -> tables::Rig {
    tables::rig(at(), &page_table()).unwrap()
}

/// The page's rows, decoded.
pub fn page_rows() -> ElementRows {
    read_section(&support::repo().join(PAGES), SECTION.key()).unwrap().rows
}

/// The element id of a node.
pub fn element(id: &NodeId) -> ElementId {
    ElementId::new(id.as_str()).unwrap()
}

/// One part as compared: its chunk model's name, its Meta, the part and its attributes in order.
#[derive(Debug, PartialEq)]
pub struct Seen<'r> {
    pub model: String,
    pub meta: Meta,
    pub part: &'r Part,
    pub attrs: Vec<(String, AttrValue)>,
}

/// Every part whose Meta's sourceId is `source_id`, in order, as [`Seen`].
pub fn parts_of<'r>(rows: &'r ElementRows, source_id: &str) -> Vec<Seen<'r>> {
    let attrs = rows.rows(RowKey::PartAttrs);
    rows.parts
        .iter()
        .enumerate()
        .filter(|(_, p)| p.meta > 0 && rows.meta[p.meta as usize - 1].source_id == source_id)
        .map(|(i, p)| {
            let Ref::Local(m) = &p.model else {
                panic!("{source_id}: a part with no model")
            };
            let index = u32::try_from(i + 1).unwrap();
            let attrs = attrs
                .iter()
                .filter(|row| row[0] == Cell::Ref(Ref::Local(index)))
                .map(|row| match (&row[1], &row[2]) {
                    (Cell::Str(name), Cell::Attr(v)) => (name.clone(), v.clone()),
                    other => panic!("{source_id}: an attribute row {other:?}"),
                })
                .collect();
            Seen {
                model: rows.models[*m as usize - 1].name.clone(),
                meta: rows.meta[p.meta as usize - 1].clone(),
                part: p,
                attrs,
            }
        })
        .collect()
}

/// Asserts `source_id`'s parts in `got` are the page's in the chunk model `chunk` (the page holds other packages'
/// parts under some of the same sourceIds: the rings' underside lines), part for part (model, Meta, shape, centre,
/// size, angles, finish, flags, attributes); returns their count.
pub fn assert_parts(got: &ElementRows, page: &ElementRows, source_id: &str, chunk: &str) -> usize {
    let mut w = parts_of(page, source_id);
    w.retain(|s| s.model == chunk);
    let g = parts_of(got, source_id);
    assert_eq!(g.len(), w.len(), "{source_id}: parts");
    assert!(!g.is_empty(), "{source_id}: no parts");
    for (k, (g, w)) in g.iter().zip(&w).enumerate() {
        assert_eq!(g.model, w.model, "{source_id} part {k}: chunk");
        assert_eq!(g.meta, w.meta, "{source_id} part {k}: Meta");
        let (gp, wp) = (g.part, w.part);
        assert_eq!(
            (gp.shape, gp.centre, gp.size, gp.angles, &gp.finish, &gp.flags),
            (wp.shape, wp.centre, wp.size, wp.angles, &wp.finish, &wp.flags),
            "{source_id} part {k}"
        );
        assert_eq!(g.attrs, w.attrs, "{source_id} part {k}: attributes");
    }
    g.len()
}

/// A beam row `{Id, A, B, W, H}`.
pub fn bar(m: &Map, place: &str) -> RigBar {
    let at = at();
    RigBar {
        id: at.string_at(m, "Id", place).unwrap(),
        a: at.vec3_at(m, "A", place).unwrap(),
        b: at.vec3_at(m, "B", place).unwrap(),
        w: at.number_at(m, "W", place).unwrap(),
        h: at.number_at(m, "H", place).unwrap(),
    }
}

/// The page's `Rig.<key>` list, each row a map.
pub fn rig_list(table: &Map, key: &str) -> Vec<Map> {
    let at = at();
    let rig = at.map(at.get(table, "Rig", "Production").unwrap(), "Rig").unwrap();
    at.list_or_none(rig, key, "Rig")
        .unwrap()
        .iter()
        .map(|v| at.map(v, key).unwrap().clone())
        .collect()
}

/// The page's `Rig.CrossMembers`.
pub fn page_cross() -> Vec<RigBar> {
    rig_list(&page_table(), "CrossMembers")
        .iter()
        .map(|m| bar(m, "CrossMembers"))
        .collect()
}

/// The page's `Rig.Pa`.
pub fn page_pa() -> Vec<PaHang> {
    let at = at();
    rig_list(&page_table(), "Pa")
        .iter()
        .map(|h| {
            let place = "Pa";
            let carrier = bar(at.map(at.get(h, "Carrier", place).unwrap(), place).unwrap(), place);
            let hanger = bar(at.map(at.get(h, "Hanger", place).unwrap(), place).unwrap(), place);
            let modules = at
                .list_or_none(h, "Modules", place)
                .unwrap()
                .iter()
                .map(|m| {
                    let m = at.map(m, place).unwrap();
                    ArrayModule {
                        row: RigBox {
                            id: at.string_at(m, "Id", place).unwrap(),
                            c: at.vec3_at(m, "C", place).unwrap(),
                            s: at.vec3_at(m, "S", place).unwrap(),
                            yaw: at.number_at(m, "Yaw", place).unwrap(),
                        },
                        index: at.count_at(m, "Index", place).unwrap(),
                        aim: at.number_at(m, "Aim", place).unwrap(),
                    }
                })
                .collect();
            PaHang {
                carrier,
                hanger,
                modules,
            }
        })
        .collect()
}
