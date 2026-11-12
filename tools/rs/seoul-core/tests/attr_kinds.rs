//! The CFrame and Color3 attribute kinds and a Models row's world pivot: written by the element writer (ModelAttrs and
//! PartAttrs alike), assembled and paged as text, parsed and decoded back the same; the Python's kinds keep their
//! codes and two-cell values; a malformed value is an error. Run:
//! `CARGO_BUILD_JOBS=2 cargo test -p seoul-core --test attr_kinds` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec3;
use luaupage::{Map, Number, Value, parse_page, resolve};
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::decode::decode_section;
use seoul_core::rows::names::{
    ATTR_KIND_BOOLEAN, ATTR_KIND_CFRAME, ATTR_KIND_COLOR3, ATTR_KIND_NUMBER, ATTR_KIND_STRING, COLOR3_LEN,
    KEY_MODEL_ATTRS, KEY_MODELS, KEY_PART_ATTRS, KEY_STRINGS, MODEL_COLUMNS, PIVOT_LEN,
};
use seoul_core::rows::{
    AttrValue, ElementWriter, LevelOfDetail, PartSpec, Ref, RowKey, Shape, Stream, attr_cframe, attr_number,
};
use seoul_core::{ElementId, ElementRows};

/// The section the test pages are written as.
const SECTION: &str = "Stadium";
/// A leaf's open and closed pivots, as a door leaf carries them.
const OPEN: [f64; PIVOT_LEN] = [12.5, -40.25, 3.0, 97.14, 0.0, 0.0];
const CLOSED: [f64; PIVOT_LEN] = [11.75, -41.5, 3.0, 90.0, 0.0, 0.0];
/// A swatch colour on `Color3.fromRGB`'s scale.
const RGB: [u8; COLOR3_LEN] = [228, 96, 34];

/// One element: a leaf with CFrame, Color3 and the Python's kinds of attribute and a world pivot; a model with a world
/// pivot and a level of detail; a plain model; one part with a CFrame and a Color3 attribute.
fn element() -> ElementRows {
    let mut w = ElementWriter::new(ElementId::of("stadium", "entrance", "Arrival").unwrap());
    let attrs = vec![
        ("OpenPivot".to_owned(), attr_cframe(OPEN).unwrap()),
        ("ClosedPivot".to_owned(), attr_cframe(CLOSED).unwrap()),
        ("Tint".to_owned(), AttrValue::Color3(RGB)),
        ("Track".to_owned(), attr_number(2.0).unwrap()),
        ("Side".to_owned(), AttrValue::Str("L".to_owned())),
        ("Open".to_owned(), AttrValue::Bool(true)),
    ];
    let leaf = w
        .model(
            "DoorLeaf01",
            Ref::None,
            Stream::Atomic,
            attrs,
            vec!["DoorLeaf".to_owned()],
            None,
        )
        .unwrap();
    w.world_pivot(&leaf, OPEN).unwrap();
    let lod = w
        .model("Far", Ref::None, Stream::Default, vec![], vec![], None)
        .unwrap();
    w.level_of_detail(&lod, LevelOfDetail::StreamingMesh).unwrap();
    w.world_pivot(&lod, CLOSED).unwrap();
    w.model("Plain", Ref::None, Stream::Default, vec![], vec![], None)
        .unwrap();
    let part = w
        .part(&PartSpec {
            shape: Shape::Box,
            centre: Vec3::new(12.5, -40.25, 3.0),
            size: Vec3::new(2.0, 0.1, 6.0),
            angles: [0.0; 3],
            finish: "P:Concrete",
            meta: 0,
            flags: "",
            model: leaf,
        })
        .unwrap();
    let part = Ref::Local(part);
    w.attr(part.clone(), "Aim", attr_cframe(CLOSED).unwrap()).unwrap();
    w.attr(part.clone(), "Glow", AttrValue::Color3(RGB)).unwrap();
    w.attr(part, "Level", attr_number(1.5).unwrap()).unwrap();
    w.finish()
}

/// The section's modules as text, parsed and resolved back into its table.
fn written_and_read(element: ElementRows) -> Map {
    let assembly = Assembly::new(SECTION, vec![element]).unwrap();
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

fn widths(table: &Map, key: &str) -> Vec<usize> {
    table
        .get(key)
        .unwrap()
        .to_rows()
        .unwrap()
        .iter()
        .map(Vec::len)
        .collect()
}

#[test]
fn the_kinds_keep_and_add_their_codes() {
    assert_eq!(
        [
            ATTR_KIND_NUMBER,
            ATTR_KIND_STRING,
            ATTR_KIND_BOOLEAN,
            ATTR_KIND_CFRAME,
            ATTR_KIND_COLOR3
        ],
        [1, 2, 3, 4, 5]
    );
    assert_eq!(AttrValue::Color3(RGB).kind(), ATTR_KIND_COLOR3);
    assert_eq!(attr_cframe(OPEN).unwrap().kind(), ATTR_KIND_CFRAME);
}

#[test]
fn cframes_colours_and_world_pivots_round_trip_through_the_page_text() {
    let element = element();
    let (models, part_attrs) = (element.models.clone(), element.rows(RowKey::PartAttrs).to_vec());
    let table = written_and_read(element);
    let base = MODEL_COLUMNS.len();
    assert_eq!(
        widths(&table, KEY_MODELS),
        [base + 1 + PIVOT_LEN, base + 1 + PIVOT_LEN, base]
    );
    let (head, cframe, colour, scalar) = (2, 1 + PIVOT_LEN, 1 + COLOR3_LEN, 2);
    assert_eq!(
        widths(&table, KEY_MODEL_ATTRS),
        [
            head + cframe,
            head + cframe,
            head + colour,
            head + scalar,
            head + scalar,
            head + scalar
        ]
    );
    assert_eq!(
        widths(&table, KEY_PART_ATTRS),
        [head + cframe, head + colour, head + scalar]
    );
    let back = decode_section(SECTION, &table).unwrap();
    assert_eq!(back.rows.models, models);
    assert_eq!(back.rows.models[1].level_of_detail, Some(LevelOfDetail::StreamingMesh));
    assert_eq!(back.rows.models[2].world_pivot, None);
    let back_attrs = back.rows.rows(RowKey::PartAttrs);
    assert_eq!(back_attrs.len(), part_attrs.len());
    for (a, b) in back_attrs.iter().zip(&part_attrs) {
        // the part reference is global after the round trip; the name and value are the element's
        assert_eq!(a[1..], b[1..]);
    }
}

/// A one-model table with one ModelAttrs row of `attr` cells (after its model and name), and a Models row of
/// `model_extra` cells after the ten; Strings {Leaf, atomic, A, Automatic}.
fn one_model(model_extra: &[i64], attr: &[i64]) -> Map {
    let cells = |v: &[i64]| -> Vec<Number> { v.iter().map(|c| Number::int(*c).unwrap()).collect() };
    let model: Vec<i64> = [1, 0, 2, 0, 0, 0, 0, 0, 0, 0]
        .iter()
        .chain(model_extra)
        .copied()
        .collect();
    let attr_row: Vec<i64> = [1, 3].iter().chain(attr).copied().collect();
    let strings = ["Leaf", "atomic", "A", "Automatic"]
        .iter()
        .map(|s| Value::Str((*s).to_owned()))
        .collect();
    Map::from_entries([
        (KEY_MODELS.to_owned(), Value::Rows(vec![cells(&model)])),
        (KEY_MODEL_ATTRS.to_owned(), Value::Rows(vec![cells(&attr_row)])),
        (KEY_STRINGS.to_owned(), Value::List(strings)),
    ])
    .unwrap()
}

#[test]
fn a_malformed_value_is_an_error() {
    let colour = [ATTR_KIND_COLOR3, 1, 2, 3];
    let ok = decode_section(SECTION, &one_model(&[], &colour)).unwrap();
    assert_eq!(ok.rows.models[0].attrs[0].1, AttrValue::Color3([1, 2, 3]));
    let pivot = [0, 1, 2, 3, 4, 5, 6];
    let set = decode_section(SECTION, &one_model(&pivot, &colour)).unwrap();
    assert_eq!(set.rows.models[0].level_of_detail, None);
    assert!(set.rows.models[0].world_pivot.is_some());
    let with_level = [4, 1, 2, 3, 4, 5, 6];
    let set = decode_section(SECTION, &one_model(&with_level, &colour)).unwrap();
    assert_eq!(set.rows.models[0].level_of_detail, Some(LevelOfDetail::Automatic));
    for bad in [
        &[ATTR_KIND_COLOR3, 1, 2, 256][..],
        &[ATTR_KIND_COLOR3, 1, 2],
        &[ATTR_KIND_COLOR3, 1, 2, 3, 4],
        &[ATTR_KIND_CFRAME, 1, 2, 3, 4, 5],
        &[ATTR_KIND_COLOR3 + 1, 1],
        &[0, 1],
    ] {
        assert!(decode_section(SECTION, &one_model(&[], bad)).is_err(), "{bad:?}");
    }
    for bad in [
        &[0, 1, 2, 3, 4, 5][..],
        &[3, 1, 2, 3, 4, 5, 6, 7],
        &[9, 1, 2, 3, 4, 5, 6],
    ] {
        assert!(decode_section(SECTION, &one_model(bad, &colour)).is_err(), "{bad:?}");
    }
}
