//! Grouped pages (`seoul_core::assemble::grouped`, brief 62 item 7a): a section written as self-contained pages, one
//! per group of elements, reads back as the section paged by size does (every row, reference and string the same;
//! the Elements rows' ids, hashes and Parts ranges the same), with a model whose parent is another page's element (a
//! link) and an extra naming a model by its element (an anchor); a part added to one element rewrites only its page;
//! a group start that begins no element, an element before the first start and a page past the cap are errors.
//! Run: `cargo test -p seoul-core --test grouped` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec3;
use luaupage::{ModuleText, Value, parse_page, resolve};
use seoul_core::assemble::grouped::anchor;
use seoul_core::assemble::{Assembly, ELEMENTS_KEY, MODULE_CAP, SectionExtras, SectionPages};
use seoul_core::decode::decode_section;
use seoul_core::rows::names::KEY_MODELS;
use seoul_core::rows::{AttrValue, ElementWriter, LightSpec, PartSpec, Ref, Shape, Stream, attr_number};
use seoul_core::{ElementId, ElementRows};

/// The section the test pages are written as.
const SECTION: &str = "Roof";
/// Its id segment and the elements' kind.
const SEGMENT: &str = "roof";
/// See [`SEGMENT`].
const KIND: &str = "bay";
/// The extra that names a model by its element.
const RUN: &str = "Run";
/// Fewer bytes than any of the test's Parts rows takes on a page (`{ 1, 2, 2, 3, 1, 2, 3, 0, 0, 0, 2, 1, 3, 1 },` and
/// its tabs), so a page of `MODULE_CAP / PART_ROW_LEAST` of them is past the cap.
const PART_ROW_LEAST: usize = 40;

fn id(key: &str) -> ElementId {
    ElementId::of(SEGMENT, KIND, key).unwrap()
}

fn spec(model: Ref, meta: u32, x: f64) -> PartSpec<'static> {
    PartSpec {
        shape: Shape::Box,
        centre: Vec3::new(x, 2.0, 3.0),
        size: Vec3::new(1.0, 2.0, 3.0),
        angles: [0.0, 0.0, 0.0],
        finish: "P:Brass",
        meta,
        flags: "s",
        model,
    }
}

/// The tower's container: one model, no parts.
fn container() -> ElementRows {
    let mut w = ElementWriter::new(id("a"));
    w.model("Tower", Ref::None, Stream::Persistent, vec![], vec![], None)
        .unwrap();
    w.finish()
}

/// An element whose model sits in the container: `parts` parts, a string and a number attribute on its model and on
/// its first part, a name, and a light with a tag.
fn element(key: &str, parts: usize) -> ElementRows {
    let mut w = ElementWriter::new(id(key));
    let attrs = vec![
        ("Kind".to_owned(), AttrValue::Str(format!("kind-{key}"))),
        ("Size".to_owned(), attr_number(2.5).unwrap()),
    ];
    let model = w
        .model(
            &format!("M-{key}"),
            Ref::Foreign(id("a"), 1),
            Stream::Atomic,
            attrs,
            vec![],
            None,
        )
        .unwrap();
    let meta = w.meta(&format!("roof.bay.{key}"), "bay", "pad", "roof").unwrap();
    for i in 0..parts {
        w.part(&spec(model.clone(), meta, f64::from(u32::try_from(i).unwrap())))
            .unwrap();
    }
    if parts > 0 {
        w.name(Ref::Local(1), &format!("first-{key}")).unwrap();
        w.attr(Ref::Local(1), "Tone", AttrValue::Str(format!("tone-{key}")))
            .unwrap();
        w.attr(Ref::Local(1), "Width", attr_number(1.0).unwrap()).unwrap();
        let light = LightSpec {
            class: "point",
            face: "",
            range: 8.0,
            angle: 0.0,
            brightness: 1.0,
            colour: "P:LedWhite",
            shadows: false,
            enabled: true,
        };
        let l = w.light(Ref::Local(1), &light).unwrap();
        w.light_tag(Ref::Local(l), &format!("lit-{key}")).unwrap();
    }
    w.finish()
}

/// The container and elements b to e (d has no parts), in two groups: a and b, then c to e.
fn elements(c_parts: usize) -> Vec<ElementRows> {
    vec![
        container(),
        element("b", 3),
        element("c", c_parts),
        element("d", 0),
        element("e", 2),
    ]
}

fn starts() -> Vec<String> {
    vec![id("a").to_string(), id("c").to_string()]
}

fn extras() -> SectionExtras {
    SectionExtras {
        before: Vec::new(),
        after: vec![(RUN.to_owned(), anchor(&id("e"), KEY_MODELS, 1))],
        typed: Vec::new(),
    }
}

/// The section's table, read back from its module texts.
fn read(modules: &[ModuleText]) -> luaupage::Map {
    let mut load = |path: &str| {
        let name = path.trim_start_matches("./");
        parse_page(&modules.iter().find(|m| m.name == name).expect("a page module").text)
    };
    let Value::Map(table) = resolve(parse_page(&modules[0].text).unwrap(), &modules[0].name, &mut load).unwrap() else {
        panic!("not a map");
    };
    table
}

fn grouped(c_parts: usize) -> SectionPages {
    Assembly::new(SECTION, elements(c_parts))
        .unwrap()
        .write_grouped(&extras(), &starts())
        .unwrap()
}

#[test]
fn grouped_pages_read_as_the_section_paged_by_size() {
    let assembly = Assembly::new(SECTION, elements(2)).unwrap();
    let whole = assembly.write(&SectionExtras::default(), true).unwrap();
    let pages = grouped(2);
    assert_eq!(pages.pages.modules.len(), 3, "the section module and two pages");
    let (a, b) = (read(&whole.pages.modules), read(&pages.pages.modules));
    let (da, db) = (
        decode_section(SECTION, &a).unwrap(),
        decode_section(SECTION, &b).unwrap(),
    );
    assert_eq!(da.rows, db.rows, "every row, reference and string");
    assert!(
        b.get("Strings").unwrap().len() > a.get("Strings").unwrap().len(),
        "each page has its own strings"
    );
    let ids = |s: &SectionPages| -> Vec<(String, String, usize, usize)> {
        s.elements
            .iter()
            .map(|e| (e.id.clone(), e.hash.to_hex(), e.first, e.last))
            .collect()
    };
    assert_eq!(ids(&whole), ids(&pages));
    assert_eq!(
        pages.elements.iter().map(|e| e.page).collect::<Vec<_>>(),
        [1, 1, 2, 2, 2]
    );
    let joined = b.get(ELEMENTS_KEY).unwrap().to_rows().unwrap();
    let firsts: Vec<f64> = joined.iter().map(|r| r[3].value()).collect();
    assert_eq!(firsts, [1.0, 1.0, 4.0, 6.0, 6.0], "first Parts rows; d has none");
    let e = assembly.numbering.position(&id("e")).unwrap();
    assert_eq!(
        b.get(RUN).unwrap(),
        &Value::Number(luaupage::Number::int(i64::from(assembly.numbering.first_model(e))).unwrap()),
        "the anchor names e's model"
    );
}

#[test]
fn a_change_to_one_element_rewrites_only_its_page() {
    let before = grouped(2).pages.modules;
    let after = grouped(5).pages.modules;
    let changed: Vec<&str> = before
        .iter()
        .zip(&after)
        .filter(|(a, b)| a.text != b.text)
        .map(|(a, _)| a.name.as_str())
        .collect();
    assert_eq!(changed, ["SeoulPlanRoof2"], "c sits on page 2");
}

#[test]
fn bad_groups_are_errors() {
    let assembly = Assembly::new(SECTION, elements(2)).unwrap();
    let write = |starts: Vec<String>| assembly.write_grouped(&extras(), &starts);
    assert!(
        write(vec![id("b").to_string()]).is_err(),
        "a comes before the first start"
    );
    assert!(
        write(vec![id("a").to_string(), id("bb").to_string(), id("c").to_string()]).is_err(),
        "bb begins no element"
    );
    assert!(
        write(vec![id("c").to_string(), id("a").to_string()]).is_err(),
        "starts out of order"
    );
    let mut huge = elements(2);
    huge[2] = element("c", MODULE_CAP / PART_ROW_LEAST);
    let big = Assembly::new(SECTION, huge)
        .unwrap()
        .write_grouped(&extras(), &starts());
    assert!(big.is_err(), "a page past MODULE_CAP");
}
