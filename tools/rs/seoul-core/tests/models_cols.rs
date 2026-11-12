//! The Models row's nonatomic stream and optional levelOfDetail column: written by the element writer, assembled and
//! paged as text, parsed and decoded back the same; a model without a level of detail keeps the Python's ten-cell
//! row and decodes as unset; a levelOfDetail cell that names no level is an error. Run:
//! `CARGO_BUILD_JOBS=2 cargo test -p seoul-core --test models_cols` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use luaupage::{Map, Number, Value, parse_page, resolve};
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::decode::decode_section;
use seoul_core::rows::names::{
    KEY_MODELS, KEY_STRINGS, LEVELS_OF_DETAIL, MODEL_COLUMNS, STREAM_ATOMIC, STREAM_NONATOMIC,
};
use seoul_core::rows::{ElementWriter, LevelOfDetail, Ref, Stream};
use seoul_core::{ElementId, ElementRows};

/// The section the test pages are written as.
const SECTION: &str = "Roof";

/// One element with a nonatomic container holding a model per level of detail and one without.
fn element() -> ElementRows {
    let mut w = ElementWriter::new(ElementId::of("roof", "tower", "a").unwrap());
    let tower = w
        .model("Tower", Ref::None, Stream::Nonatomic, vec![], vec![], None)
        .unwrap();
    w.level_of_detail(&tower, LevelOfDetail::StreamingMesh).unwrap();
    for level in LevelOfDetail::ALL {
        let m = w
            .model(level.name(), tower.clone(), Stream::Atomic, vec![], vec![], None)
            .unwrap();
        w.level_of_detail(&m, level).unwrap();
    }
    w.model("Plain", tower, Stream::Default, vec![], vec![], None).unwrap();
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

#[test]
fn the_stream_and_level_of_detail_round_trip_through_the_page_text() {
    let element = element();
    let models = element.models.clone();
    let table = written_and_read(element);
    let rows = table.get(KEY_MODELS).unwrap().to_rows().unwrap();
    let widths: Vec<usize> = rows.iter().map(Vec::len).collect();
    let (base, with) = (MODEL_COLUMNS.len(), MODEL_COLUMNS.len() + 1);
    assert_eq!(widths, [with, with, with, with, base]);
    let back = decode_section(SECTION, &table).unwrap();
    assert_eq!(back.rows.models, models);
    assert_eq!(back.rows.models[0].stream.name(), STREAM_NONATOMIC);
    let Some(Value::List(strings)) = table.get(KEY_STRINGS) else {
        panic!("no Strings");
    };
    for name in LEVELS_OF_DETAIL {
        assert!(strings.contains(&Value::Str(name.to_owned())), "{name}");
    }
}

/// A one-model table: `extra` cells after the ten, with Strings {Tower, atomic, Automatic, other}.
fn one_model(extra: &[i64]) -> Map {
    let row: Vec<Number> = [1, 0, 2, 0, 0, 0, 0, 0, 0, 0]
        .iter()
        .chain(extra)
        .map(|v| Number::int(*v).unwrap())
        .collect();
    let strings = ["Tower", STREAM_ATOMIC, LEVELS_OF_DETAIL[0], "other"]
        .iter()
        .map(|s| Value::Str((*s).to_owned()))
        .collect();
    Map::from_entries([
        (KEY_MODELS.to_owned(), Value::Rows(vec![row])),
        (KEY_STRINGS.to_owned(), Value::List(strings)),
    ])
    .unwrap()
}

#[test]
fn an_absent_cell_is_unset_and_a_bad_one_an_error() {
    let unset = decode_section(SECTION, &one_model(&[])).unwrap();
    assert_eq!(unset.rows.models[0].level_of_detail, None);
    let set = decode_section(SECTION, &one_model(&[3])).unwrap();
    assert_eq!(set.rows.models[0].level_of_detail, Some(LevelOfDetail::Automatic));
    for bad in [&[0][..], &[4], &[5], &[3, 3]] {
        assert!(decode_section(SECTION, &one_model(bad)).is_err(), "{bad:?}");
    }
}
