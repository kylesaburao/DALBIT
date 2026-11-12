//! The lowered portal against Production's committed page (the user, "Lower the rig columns"), at page precision: the
//! Rig table's Footings, Columns (with `Top` and `Cap`) and Beams rows equal `nodes::lowered_portal`'s, and every
//! portal member's Frame parts on the page (its Meta, chunk model, shape, centre, size, angles, finish and flags, in
//! the page's order) equal the parts its portal element writes (`frame::portal_rows`).
//!
//! `cargo test -p seoul-production --test portal_page`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use seoul_core::ElementId;
use seoul_core::decode::read_section;
use seoul_core::element::ElementRows;
use seoul_core::facts::{PeerSection, RigPortal};
use seoul_core::peers::{At, PageTree, tables};
use seoul_core::rows::{Part, Ref};
use seoul_production::frame::{portal_id, portal_rows};
use seoul_production::names::rows::model;
use seoul_production::nodes::{lowered_portal, members, portal_top_of};
use seoul_production::portal::{PortalRow, RETURN_COLUMN};

/// Production's committed pages, under the repo.
const PAGES: &str = "studio/context";

fn page_portal() -> RigPortal {
    let section = PeerSection::Production;
    let tree = PageTree::read(&support::repo().join(PAGES), section).unwrap();
    tables::portal(At::new(section.key()), &tree.table).unwrap()
}

/// A member's parts with their Meta tuple and chunk model's name, in order.
fn parts_of<'r>(rows: &'r ElementRows, source_id: &str) -> Vec<(String, &'r Part)> {
    rows.parts
        .iter()
        .filter(|p| p.meta > 0 && rows.meta[p.meta as usize - 1].source_id == source_id)
        .map(|p| {
            let Ref::Local(m) = &p.model else {
                panic!("{source_id}: a part with no model")
            };
            (rows.models[*m as usize - 1].name.clone(), p)
        })
        .collect()
}

#[test]
fn the_rig_table_is_the_pages() {
    let (archive, frames, trusses) = support::load();
    let top = portal_top_of(&frames, &trusses, archive.object(RETURN_COLUMN).unwrap()).unwrap();
    let page = page_portal();
    let mut got = RigPortal::default();
    for row in lowered_portal(&archive, &frames, &top).unwrap() {
        match row {
            PortalRow::Footing(f) => got.footings.push(f),
            PortalRow::Column(c) => got.columns.push(c),
            PortalRow::Beam(b) => got.beams.push(b),
        }
    }
    assert_eq!(got, page);
    println!(
        "portal: {} footings, {} columns, {} beams as the page",
        got.footings.len(),
        got.columns.len(),
        got.beams.len()
    );
}

#[test]
fn the_frame_parts_are_the_pages() {
    let (archive, frames, trusses) = support::load();
    let top = portal_top_of(&frames, &trusses, archive.object(RETURN_COLUMN).unwrap()).unwrap();
    let page = read_section(&support::repo().join(PAGES), "Production").unwrap().rows;
    let mut count = 0;
    for (m, row) in members(&archive, &frames)
        .unwrap()
        .iter()
        .zip(lowered_portal(&archive, &frames, &top).unwrap())
    {
        let id = portal_id(&m.id).unwrap();
        let rows = portal_rows(ElementId::new(id.as_str()).unwrap(), &row).unwrap().rows;
        let (got, want) = (parts_of(&rows, &m.id), parts_of(&page, &m.id));
        assert_eq!(got.len(), want.len(), "{}: parts", m.id);
        for (k, ((gm, g), (wm, w))) in got.iter().zip(&want).enumerate() {
            assert_eq!(gm, wm, "{} part {k}: chunk", m.id);
            assert_eq!(
                (g.shape, g.centre, g.size, g.angles, &g.finish, &g.flags),
                (w.shape, w.centre, w.size, w.angles, &w.finish, &w.flags),
                "{} part {k}",
                m.id
            );
        }
        let meta = &rows.meta[0];
        let page_meta = &page.meta[want[0].1.meta as usize - 1];
        assert_eq!(meta, page_meta, "{}: Meta", m.id);
        assert!([model::FOOTINGS, model::COLUMNS, model::BEAMS].contains(&got[0].0.as_str()));
        count += got.len();
    }
    println!("{count} portal parts as the page's");
}
