//! The Scripts rows (`docs/detail-notes/seoul/rows.md`): written by the element writer in two elements, assembled and
//! paged as text, parsed and decoded back the same, each row's model renumbered to its section-wide Models row; the
//! decoded section split into elements (a Scripts row, which names no part, going with its model) assembles and splits
//! again unchanged, as the committed pages' round trip does; the writer rejects a key outside the allowlist and a model that isn't a row; and the Rust source keys
//! (`rows::names::SCRIPT_KEYS`) and the key's name match SeoulNames.Scripts and SeoulNames.Rows in
//! studio/context/SeoulNames.luau, read as text. Run: `CARGO_BUILD_JOBS=2 cargo test -p seoul-core --test script_keys`
//! from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use luaupage::{Map, Number, Value, parse_page, resolve};
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::decode::{Grouping, decode_section, section_segment, split};
use seoul_core::rows::names::{KEY_SCRIPTS, KEY_STRINGS, SCRIPT_KEYS, SCRIPTS_SKY_GLOW};
use seoul_core::rows::{Cell, ElementWriter, Ref, RowKey, Stream};
use seoul_core::{ElementId, ElementRows};

/// The section the test pages are written as.
const SECTION: &str = "Roof";
/// SeoulNames' source, from tools/rs/seoul-core.
const SEOUL_NAMES: &str = "../../../studio/context/SeoulNames.luau";
/// The line that opens SeoulNames' allowlist.
const SCRIPTS_OPEN: &str = "local Scripts: { [string]: ScriptSource } = table.freeze({";
/// The line that opens SeoulNames.Rows' keys.
const ROW_KEYS_OPEN: &str = "\tKey = table.freeze({";
/// The line that closes a frozen table.
const CLOSE: &str = "})";

/// An element `n` with `models` models, a Scripts row on its last.
fn element(n: &str, models: usize) -> ElementRows {
    let mut w = ElementWriter::new(ElementId::of("roof", "garden", n).unwrap());
    let mut last = Ref::None;
    for i in 0..models {
        last = w
            .model(&format!("Model{i}"), Ref::None, Stream::Atomic, vec![], vec![], None)
            .unwrap();
    }
    w.script(last, SCRIPTS_SKY_GLOW).unwrap();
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
fn scripts_rows_round_trip_with_their_models_renumbered() {
    let table = written_and_read(vec![element("a", 2), element("b", 3)]);
    let rows = table.get(KEY_SCRIPTS).unwrap().to_rows().unwrap();
    let Some(Value::List(strings)) = table.get(KEY_STRINGS) else {
        panic!("no Strings");
    };
    let glow = strings
        .iter()
        .position(|s| *s == Value::Str(SCRIPTS_SKY_GLOW.to_owned()))
        .unwrap()
        + 1;
    let cell = |v: usize| Number::int(i64::try_from(v).unwrap()).unwrap();
    assert_eq!(rows, [vec![cell(2), cell(glow)], vec![cell(5), cell(glow)]]);
    let back = decode_section(SECTION, &table).unwrap();
    let decoded: Vec<_> = back.rows.rows(RowKey::Scripts).to_vec();
    let row = |m: u32| vec![Cell::Ref(Ref::Local(m)), Cell::Str(SCRIPTS_SKY_GLOW.to_owned())];
    assert_eq!(decoded, [row(2), row(5)]);
    let seg = section_segment(SECTION);
    let elements = split(&seg, &back.rows, Grouping::Source).unwrap();
    let again = decode_section(SECTION, &written_and_read(elements.clone())).unwrap();
    assert_eq!(split(&seg, &again.rows, Grouping::Source).unwrap(), elements);
}

#[test]
fn the_writer_rejects_a_key_outside_the_allowlist_and_a_missing_model() {
    let mut w = ElementWriter::new(ElementId::of("roof", "garden", "c").unwrap());
    let m = w
        .model("Garden", Ref::None, Stream::Atomic, vec![], vec![], None)
        .unwrap();
    assert!(w.script(m.clone(), "Unlisted").is_err());
    assert!(w.script(m, "").is_err());
    assert!(w.script(Ref::Local(2), SCRIPTS_SKY_GLOW).is_err());
}

/// The lines of `text` after the line `open`, up to the next line `close` at its indent.
fn block<'a>(text: &'a str, open: &str) -> Vec<&'a str> {
    let indent = &open[..open.len() - open.trim_start().len()];
    let close = format!("{indent}{CLOSE}");
    text.lines()
        .skip_while(|l| *l != open)
        .skip(1)
        .take_while(|l| !l.starts_with(&close))
        .collect()
}

/// The keys `<indent>Key = ` one tab deeper than `open` in its block.
fn keys(text: &str, open: &str) -> Vec<String> {
    let indent = format!("{}\t", &open[..open.len() - open.trim_start().len()]);
    block(text, open)
        .iter()
        .filter_map(|l| l.strip_prefix(&indent))
        .filter(|l| !l.starts_with(['\t', '-', '}']))
        .filter_map(|l| l.split_once(" = ").map(|(k, _)| k.to_owned()))
        .collect()
}

#[test]
fn the_source_keys_match_seoul_names() {
    let text = std::fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join(SEOUL_NAMES)).unwrap();
    assert_eq!(keys(&text, SCRIPTS_OPEN), SCRIPT_KEYS);
    let key_line = format!("\t\t{KEY_SCRIPTS} = \"{KEY_SCRIPTS}\",");
    assert!(
        block(&text, ROW_KEYS_OPEN).contains(&key_line.as_str()),
        "SeoulNames.Rows.Key.Scripts"
    );
}
