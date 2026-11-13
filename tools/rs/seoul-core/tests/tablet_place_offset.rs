//! The TabletPlaces row's optional offset (`rows::names::TABLET_PLACE_COLUMNS_OFFSET`): a row written without it keeps
//! the fields' five cells, one written with it (`ElementWriter::tablet_place_at`) holds the six offset cells after them;
//! both assemble, page as text, parse and decode back the same, and split and assemble again unchanged. A row with part
//! of the offset doesn't fit its key, and SeoulNames.Rows.TabletPlaceTail.offset (studio/context/SeoulNames.luau, read
//! as text) names the first offset cell, right after the fields. Catches an offset that a page drops or misreads, or a
//! Luau reader looking for it in another column. Run:
//! `CARGO_BUILD_JOBS=2 cargo test -p seoul-core --test tablet_place_offset` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use geom::Vec3;
use luaupage::{Map, Value, parse_page, resolve};
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::decode::{Grouping, decode_section, section_segment, split};
use seoul_core::rows::names::{KEY_TABLET_PLACES, PIVOT_LEN, TABLET_PLACE_COLUMNS_OFFSET};
use seoul_core::rows::{Cell, ElementWriter, PartSpec, Ref, RowKey, Shape, Stream};
use seoul_core::{ElementId, ElementRows};

/// The section the test pages are written as.
const SECTION: &str = "Roof";
/// SeoulNames' source, from tools/rs/seoul-core.
const SEOUL_NAMES: &str = "../../../studio/context/SeoulNames.luau";
/// The offset written: on the lattice, every cell non-zero.
const OFFSET: [f64; PIVOT_LEN] = [0.75, -0.5, 1.25, 90.0, 2.5, -1.5];

/// One element with a part and two tablet places on it, the second at [`OFFSET`].
fn element() -> ElementRows {
    let mut w = ElementWriter::new(ElementId::of("roof", "garden", "t").unwrap());
    let model = w
        .model("Table", Ref::None, Stream::Atomic, vec![], vec![], None)
        .unwrap();
    let meta = w.meta("roof.garden.t", "garden", "table", "roof").unwrap();
    let top = w
        .part(&PartSpec {
            shape: Shape::Box,
            centre: Vec3::new(1.0, 2.0, 3.0),
            size: Vec3::new(3.0, 3.0, 1.0),
            angles: [30.0, 0.0, 0.0],
            finish: "P:Invisible",
            meta,
            flags: "s",
            model,
        })
        .unwrap();
    w.tablet_place(Ref::Local(top), "Grill", "Plain_1", "PLAIN", true)
        .unwrap();
    w.tablet_place_at(Ref::Local(top), "Grill", "Offset_1", "OFFSET", true, OFFSET)
        .unwrap();
    w.finish()
}

/// The section's modules as text, parsed and resolved back into its table.
fn written_and_read(elements: Vec<ElementRows>) -> Map {
    let assembly = Assembly::new(SECTION, elements).unwrap();
    let pages = assembly.write(&SectionExtras::default(), false).unwrap();
    let modules = &pages.pages.modules;
    let page = parse_page(&modules[0].text).unwrap();
    let mut load = |path: &str| {
        let name = path.trim_start_matches("./");
        let m = modules.iter().find(|m| m.name == name).expect("a page module");
        parse_page(&m.text)
    };
    let Value::Map(table) = resolve(page, &modules[0].name, &mut load).unwrap() else {
        panic!("not a map");
    };
    table
}

#[test]
fn a_tablet_place_round_trips_with_and_without_its_offset() {
    let written = element();
    let rows = written.rows(RowKey::TabletPlaces).to_vec();
    let fields = RowKey::TabletPlaces.fields().len();
    assert_eq!(rows[0].len(), fields, "no offset: the fields only");
    assert_eq!(rows[1].len(), fields + TABLET_PLACE_COLUMNS_OFFSET.len());
    let table = written_and_read(vec![written]);
    let paged = table.get(KEY_TABLET_PLACES).unwrap().to_rows().unwrap();
    let widths: Vec<usize> = paged.iter().map(Vec::len).collect();
    assert_eq!(widths, [fields, fields + PIVOT_LEN]);
    let offset: Vec<f64> = paged[1][fields..].iter().map(|n| n.value()).collect();
    assert_eq!(offset, OFFSET);
    let back = decode_section(SECTION, &table).unwrap();
    assert_eq!(back.rows.rows(RowKey::TabletPlaces), rows.as_slice());
    let seg = section_segment(SECTION);
    let elements = split(&seg, &back.rows, Grouping::Source).unwrap();
    let again = decode_section(SECTION, &written_and_read(elements.clone())).unwrap();
    assert_eq!(split(&seg, &again.rows, Grouping::Source).unwrap(), elements);
}

#[test]
fn part_of_an_offset_doesnt_fit() {
    let mut row = element().rows(RowKey::TabletPlaces)[1].clone();
    row.pop();
    assert!(!RowKey::TabletPlaces.fits(&row));
    assert!(matches!(row.last(), Some(Cell::Num(_))));
}

#[test]
fn seoul_names_reads_the_offset_after_the_fields() {
    let text = std::fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join(SEOUL_NAMES)).unwrap();
    let first = RowKey::TabletPlaces.fields().len() + 1;
    let line = format!("\tTabletPlaceTail = table.freeze({{ offset = {first} }}),");
    assert!(
        text.lines().any(|l| l == line),
        "SeoulNames.Rows.TabletPlaceTail: {line}"
    );
}
