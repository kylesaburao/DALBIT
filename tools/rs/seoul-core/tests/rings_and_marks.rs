//! The ring shape and the marks keys (`rows::names::SHAPE_RING`, `KEY_RING_BORES`, `KEY_ATTACH_TAGS`,
//! `KEY_ATTACH_ATTRS`, `KEY_LIGHT_TAGS`, `KEY_LIGHT_ATTRS`): a ring written with its bore (`ElementWriter::ring`), and
//! a tag and an attribute on an Attachment and on a Light, assemble, page as text, parse and decode back the same, and
//! split and assemble again unchanged, a light reference across two elements included; the writer refuses a ring
//! through `part()`, a bore not under the outer diameter and a mark naming no row; and SeoulNames.Rows (read as text)
//! names each new key, its columns in the schema's order and the ring shape, so SeoulRows reads what the crate writes
//! (`studio/context/tests/seoul_rows.luau` builds them). Run:
//! `CARGO_BUILD_JOBS=2 cargo test -p seoul-core --test rings_and_marks` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use geom::Vec3;
use luaupage::{Map, Value, parse_page, resolve};
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::decode::{Grouping, decode_section, section_segment, split};
use seoul_core::rows::names::SHAPE_RING;
use seoul_core::rows::{AttrValue, Col, ElementWriter, LightSpec, PartSpec, Ref, RowKey, Shape, Stream, attr_number};
use seoul_core::{ElementId, ElementRows};

/// The section the test pages are written as.
const SECTION: &str = "Roof";
/// SeoulNames' source, from tools/rs/seoul-core.
const SEOUL_NAMES: &str = "../../../studio/context/SeoulNames.luau";
/// The ring's outer diameter, its bore and its length.
const OUTER: f64 = 13.6;
/// See [`OUTER`].
const BORE: f64 = 12.4;
/// See [`OUTER`].
const LONG: f64 = 0.08;
/// The marks' tag, attribute name and value.
const TAG: &str = "DalbitProbe";
/// See [`TAG`].
const NAME: &str = "Bay";
/// See [`TAG`].
const VALUE: &str = "Moonlight";

/// A part spec of `shape`, flat on the deck.
fn spec(shape: Shape, model: Ref, meta: u32) -> PartSpec<'static> {
    PartSpec {
        shape,
        centre: Vec3::new(1.0, 2.0, 3.0),
        size: Vec3::new(LONG, OUTER, OUTER),
        angles: [0.0, 90.0, 0.0],
        finish: "P:Brass",
        meta,
        flags: "sd",
        model,
    }
}

/// A light row's values.
fn point() -> LightSpec<'static> {
    LightSpec {
        class: "point",
        face: "",
        range: 8.0,
        angle: 0.0,
        brightness: 1.0,
        colour: "P:LedWhite",
        shadows: false,
        enabled: true,
    }
}

/// One element with a ring, a box with an Attachment and a Light, each Attachment and Light tagged and given an
/// attribute.
fn element(id: &str) -> ElementRows {
    let mut w = ElementWriter::new(ElementId::of("roof", "bay", id).unwrap());
    let model = w.model("Pad", Ref::None, Stream::Atomic, vec![], vec![], None).unwrap();
    let meta = w.meta(&format!("roof.bay.{id}"), "bay", "pad", "roof").unwrap();
    w.ring(&spec(Shape::Ring, model.clone(), meta), BORE).unwrap();
    let marker = w.part(&spec(Shape::Box, model, meta)).unwrap();
    let at = w.attach(Ref::Local(marker), "Pad", Vec3::new(0.0, 0.0, 0.5)).unwrap();
    let light = w.light(Ref::Local(marker), &point()).unwrap();
    w.attach_tag(Ref::Local(at), TAG).unwrap();
    w.attach_attr(Ref::Local(at), NAME, AttrValue::Str(VALUE.to_owned()))
        .unwrap();
    w.light_tag(Ref::Local(light), TAG).unwrap();
    w.light_attr(Ref::Local(light), NAME, attr_number(2.0).unwrap())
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
fn rings_and_marks_round_trip_across_elements() {
    let elements = vec![element("a"), element("b")];
    let table = written_and_read(elements.clone());
    let back = decode_section(SECTION, &table).unwrap();
    for key in [
        RowKey::RingBores,
        RowKey::AttachTags,
        RowKey::AttachAttrs,
        RowKey::LightTags,
        RowKey::LightAttrs,
    ] {
        assert_eq!(back.rows.rows(key).len(), 2, "{key:?}: one row per element");
    }
    assert_eq!(back.rows.parts[0].shape, Shape::Ring);
    let seg = section_segment(SECTION);
    let split_back = split(&seg, &back.rows, Grouping::Source).unwrap();
    for (e, written) in split_back.iter().filter(|e| !e.parts.is_empty()).zip(&elements) {
        for key in [RowKey::RingBores, RowKey::AttachTags, RowKey::LightAttrs] {
            assert_eq!(
                e.rows(key),
                written.rows(key),
                "{}: {key:?} names its own element's rows",
                e.id
            );
        }
    }
    let again = decode_section(SECTION, &written_and_read(split_back.clone())).unwrap();
    assert_eq!(split(&seg, &again.rows, Grouping::Source).unwrap(), split_back);
}

#[test]
fn the_writer_refuses_a_bad_ring_or_mark() {
    let mut w = ElementWriter::new(ElementId::of("roof", "bay", "x").unwrap());
    assert!(
        w.part(&spec(Shape::Ring, Ref::None, 0)).is_err(),
        "a ring goes through ring()"
    );
    assert!(
        w.ring(&spec(Shape::Ring, Ref::None, 0), OUTER).is_err(),
        "a bore as wide as the ring"
    );
    assert!(
        w.ring(&spec(Shape::Cyl, Ref::None, 0), BORE).is_err(),
        "ring() writes only rings"
    );
    assert!(w.attach_tag(Ref::Local(1), TAG).is_err(), "no Attachments row yet");
    assert!(w.light_tag(Ref::Local(1), TAG).is_err(), "no Lights row yet");
    assert!(w.ring(&spec(Shape::Ring, Ref::None, 0), BORE).is_ok());
}

#[test]
fn seoul_names_reads_the_new_keys_and_the_ring() {
    let text = std::fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join(SEOUL_NAMES)).unwrap();
    assert!(
        text.contains(&format!("Ring = \"{SHAPE_RING}\"")),
        "SeoulNames.Rows.Shape.Ring"
    );
    for key in [
        RowKey::RingBores,
        RowKey::AttachTags,
        RowKey::AttachAttrs,
        RowKey::LightTags,
        RowKey::LightAttrs,
    ] {
        let name = key.name();
        assert!(
            text.contains(&format!("\t\t{name} = \"{name}\",")),
            "SeoulNames.Rows.Key.{name}"
        );
        // each column's position from 1; an attribute takes two, its kind and its value (SeoulNames' names)
        let mut at = 0;
        let mut cols = Vec::new();
        for (field, col) in key.fields() {
            at += 1;
            if *col == Col::Attr {
                cols.push(format!("kind = {at}, value = {}", at + 1));
                at += 1;
            } else {
                cols.push(format!("{field} = {at}"));
            }
        }
        let line = text
            .lines()
            .find(|l| l.trim_start().starts_with(&format!("{name} = table.freeze({{")))
            .unwrap_or_else(|| panic!("SeoulNames.Rows.Columns.{name}"));
        for col in cols {
            assert!(line.contains(&col), "SeoulNames.Rows.Columns.{name} has {col}: {line}");
        }
    }
}
