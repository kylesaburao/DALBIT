//! The peer-page reader (`seoul_core::peers`) on the committed pages and on hand-written tables.
//!
//! - The committed Stadium, Towers and Production pages: every Parts row is a peer, as many as `decode` reads, with its
//!   Meta names handed to the classifier; Towers' Terraces table is empty and reads as no terraces; the tables' spot
//!   rows (a ring, a hanger with its saddle, a fixture) and every ring's centre, bottom and segment count hold what the
//!   page text says; the files resolve to the table `luaupage::read_tree` reads. Prints its timings (`-- --nocapture`).
//! - Hand-written tables: a rig with a hanger with no saddle and a truss, the fixtures, a terrace's two ends, and a
//!   ring's segment count a whole number.
//! - The Towers classifier (`peers::towers`) tags rows as `seoul_roof_tower_rules.tower_tag` does.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};
use std::time::Instant;

use geom::{Vec2, Vec3};
use luaupage::{Map, Value, parse_page};
use seoul_core::consts::seat::SHOE_ROLE;
use seoul_core::consts::towers::{BEARER_BEAM_ROLE, COMPONENT_CAP};
use seoul_core::decode::read_section;
use seoul_core::facts::PeerSection;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::peers::key::TERRACES;
use seoul_core::peers::rows::peer_rows;
use seoul_core::peers::tables::{Rig, fixtures, rig, terraces};
use seoul_core::peers::towers::{PEER_BEARER, PEER_SHOE, PEER_STONE, PEER_TOWER, role_of, tower_tag};
use seoul_core::peers::{At, PageTexts, PageTree};
use seoul_core::rows::geometry::solid_of;
use seoul_core::sources::page_source;

/// The pages' folder under the repo.
const PAGES: &str = "studio/context";

fn folder() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..").join(PAGES)
}

/// A section's page files and the table they resolve to.
fn read(section: PeerSection) -> (PageTexts, PageTree) {
    let t = Instant::now();
    let texts = PageTexts::read(&folder(), section).unwrap();
    let read = t.elapsed();
    let tree = texts.tree().unwrap();
    println!(
        "{section:?}: {} files, {} bytes; read {read:?}, resolved {:?}",
        texts.modules.len(),
        texts.modules.iter().map(|m| m.text.len()).sum::<usize>(),
        t.elapsed() - read
    );
    (texts, tree)
}

/// Production's rig tables, from its committed page.
fn production() -> (PageTexts, Rig, PageTree) {
    let (texts, tree) = read(PeerSection::Production);
    let at = At::new(PeerSection::Production.key());
    (texts, rig(at, &tree.table).unwrap(), tree)
}

/// The text of the entry whose `Id = "<id>"` starts it, to the end of its table at `indent` tabs.
fn entry<'t>(text: &'t str, id: &str, indent: usize) -> &'t str {
    let start = text.find(&format!("Id = \"{id}\"")).expect(id);
    let close = format!("\n{}}},", "\t".repeat(indent));
    let end = text[start..].find(&close).expect("the entry's end");
    &text[start..start + end]
}

fn point(v: Vec3) -> String {
    format!("{{ {}, {}, {} }}", v.x, v.y, v.z)
}

/// A hand-written table's keys.
fn table(text: &str) -> Map {
    match parse_page(text).unwrap().ret {
        Value::Map(m) => m,
        v if v.is_empty_table() => Map::new(),
        v => panic!("the table isn't a map: {v:?}"),
    }
}

#[test]
fn every_committed_row_is_a_peer() {
    for section in [PeerSection::Stadium, PeerSection::Towers, PeerSection::Production] {
        let (texts, tree) = read(section);
        let rows = peer_rows(&tree.table, section, |r| Ok(r.component.to_owned())).unwrap();
        let decoded = read_section(&folder(), section.key()).unwrap();
        assert_eq!(rows.len(), decoded.rows.parts.len(), "{section:?}");
        assert_eq!(texts.modules[0].name, format!("SeoulPlan{}", section.key()));
        assert!(rows.iter().all(|r| r.section == section && r.class == r.component));
        assert_eq!(rows[0].solid, solid_of(&decoded.rows.parts[0]).unwrap());
        assert!(rows.iter().any(|r| !r.source_id.is_empty()), "{section:?}");
    }
}

#[test]
fn the_files_resolve_to_read_trees_table_and_make_the_source_item() {
    let section = PeerSection::Stadium;
    let (texts, tree) = read(section);
    assert_eq!(PageTree::read(&folder(), section).unwrap(), tree);
    let (id, fingerprint, _) = texts.source(section).unwrap();
    assert_eq!(id, page_source(section).unwrap());
    assert_eq!(fingerprint, texts.fingerprint());
}

#[test]
fn a_module_reads_as_its_section_does_and_makes_a_source_item_under_any_id() {
    let section = PeerSection::Stadium;
    let (texts, _) = read(section);
    let module = PageTexts::read_module(&folder(), &seoul_core::assemble::section_module(section.key())).unwrap();
    assert_eq!(module, texts);
    let id = graph::SourceId::new("page.Elsewhere").unwrap();
    let (got, fingerprint, value) = module.source_as(id.clone()).unwrap();
    assert_eq!((got, fingerprint), (id, texts.fingerprint()));
    assert_eq!(value, texts.source(section).unwrap().2);
}

#[test]
fn the_spot_rows_hold_the_page_text() {
    // Towers' Terraces table is empty: the halls are built fresh and nothing reads it (brief 64 item 27).
    let (_, tree) = read(PeerSection::Towers);
    assert!(tree.table.get(TERRACES).is_some_and(Value::is_empty_table));
    assert!(
        terraces(At::new(PeerSection::Towers.key()), &tree.table)
            .unwrap()
            .is_empty()
    );

    let (texts, rig, tree) = production();
    let text = &texts.modules[0].text;
    let ring = &rig.rings[0];
    let r = entry(text, &ring.id, 3);
    assert!(r.contains(&format!("Role = \"{}\",", ring.role)) && !ring.role.is_empty());
    assert!(r.contains(&format!("Material = \"{}\",", ring.material)) && !ring.material.is_empty());
    for (k, v) in [("InnerR", ring.inner_r), ("OuterR", ring.outer_r), ("ZMax", ring.z_max)] {
        assert!(r.contains(&format!("{k} = {v},")), "{k}");
    }
    let hanger = &rig.hangers[0];
    let saddle = hanger.saddle.as_ref().unwrap();
    let h = entry(text, &hanger.bar.id, 3);
    assert!(
        h.contains(&format!("A = {},", point(hanger.bar.a))) && h.contains(&format!("B = {},", point(hanger.bar.b)))
    );
    assert!(h.contains(&format!("W = {},", hanger.bar.w)) && h.contains(&format!("H = {},", hanger.bar.h)));
    assert!(h.contains(&format!("Id = \"{}\",", saddle.id)));
    for (k, v) in [
        ("Seat", saddle.seat),
        ("C", saddle.c),
        ("Size", saddle.size),
        ("Angles", saddle.angles),
    ] {
        assert!(h.contains(&format!("{k} = {},", point(v))), "{k}");
    }
    let fixtures = fixtures(At::new(PeerSection::Production.key()), &tree.table).unwrap();
    let fixture = &fixtures[0];
    let f = entry(text, &fixture.id, 2);
    for v in [
        fixture.position.x,
        fixture.position.y,
        fixture.position.z,
        fixture.size.z,
    ] {
        assert!(f.contains(&format!(" = {v},\n")), "{v}");
    }
    println!(
        "{} rings, {} hangers ({} with saddles), {} trusses, {} fixtures",
        rig.rings.len(),
        rig.hangers.len(),
        rig.hangers.iter().filter(|h| h.saddle.is_some()).count(),
        rig.trusses.len(),
        fixtures.len()
    );
}

#[test]
fn every_ring_holds_its_centre_bottom_and_segments() {
    let (texts, rig, _) = production();
    let text = &texts.modules[0].text;
    assert!(!rig.rings.is_empty());
    for ring in &rig.rings {
        let r = entry(text, &ring.id, 3);
        let centre = format!("Centre = {{ {}, {} }},", ring.centre.x, ring.centre.y);
        assert!(r.contains(&centre), "{}: {centre}", ring.id);
        assert!(r.contains(&format!("ZMin = {},", ring.z_min)), "{}: ZMin", ring.id);
        assert!(
            r.contains(&format!("Segments = {},", ring.segments)),
            "{}: Segments",
            ring.id
        );
        println!(
            "{}: centre {:?}, z {}..{}, {} segments",
            ring.id, ring.centre, ring.z_min, ring.z_max, ring.segments
        );
    }
}

/// A hand-written Production table: a ring, a hanger with a saddle and one without, a truss, a fixture.
const PRODUCTION_TABLES: &str = r#"return {
    Rig = {
        Rings = { { Id = "r.ring.001", Role = "production_annulus", Material = "structural", Centre = { 1700, -200 },
                    InnerR = 87.5, OuterR = 98, ZMin = 101.533, ZMax = 109.333, Segments = 50 } },
        Hangers = {
            { Id = "r.hanger.001", A = { 1, 2, 30 }, B = { 1, 2, 10 }, W = 1.2, H = 1.2,
              Saddle = { Id = "h.saddle.001", Seat = { 1, 2, 30.5 }, C = { 1, 2, 30.4 }, Size = { 1.7, 0.2, 1.7 },
                         Angles = { 90, 0, 90 } } },
            { Id = "r.hanger.002", A = { 5, 2, 30 }, B = { 5, 2, 10 }, W = 1.2, H = 1.2 },
        },
        Trusses = { { Chords = { { Id = "r.chord.001", A = { 0, 0, 40 }, B = { 9, 0, 40 }, W = 1, H = 1 } },
                      Verticals = { { Id = "r.vertical.001", A = { 0, 0, 38 }, B = { 0, 0, 40 }, W = 1, H = 1 } },
                      Diagonals = {} } },
    },
    Fixtures = { { Id = "f.head.001", Position = { x = 1, y = 2, z = 3 }, Size = { x = 2, y = 2, z = 3 } } },
}"#;

#[test]
fn the_rig_and_fixtures_read_from_a_hand_written_table() {
    let at = At::new(PeerSection::Production.key());
    let t = table(PRODUCTION_TABLES);
    let p = rig(at, &t).unwrap();
    let ring = &p.rings[0];
    assert_eq!(ring.centre, Vec2::new(1700.0, -200.0));
    assert_eq!(
        (ring.role.as_str(), ring.material.as_str()),
        ("production_annulus", "structural")
    );
    assert_eq!((ring.inner_r, ring.outer_r), (87.5, 98.0));
    assert_eq!((ring.z_min, ring.z_max, ring.segments), (101.533, 109.333, 50));
    assert_eq!(p.hangers.len(), 2);
    assert_eq!(p.hangers[0].saddle.as_ref().unwrap().seat, Vec3::new(1.0, 2.0, 30.5));
    assert!(p.hangers[1].saddle.is_none());
    let truss = &p.trusses[0];
    assert_eq!(
        (truss.chords.len(), truss.verticals.len(), truss.diagonals.len()),
        (1, 1, 0)
    );
    assert_eq!(truss.chords[0].b, Vec3::new(9.0, 0.0, 40.0));
    assert_eq!(fixtures(at, &t).unwrap()[0].position, Vec3::new(1.0, 2.0, 3.0));
    assert_eq!(rig(at, &table("return {}")).unwrap(), Rig::default());
}

#[test]
fn a_ring_s_segments_are_a_whole_count() {
    let at = At::new(PeerSection::Production.key());
    let ring = |segments: &str| {
        format!(
            "return {{ Rig = {{ Rings = {{ {{ Id = \"r\", Centre = {{ 0, 0 }}, InnerR = 1, OuterR = 2, ZMin = 0, \
             ZMax = 1, Segments = {segments} }} }} }} }}"
        )
    };
    assert_eq!(rig(at, &table(&ring("12"))).unwrap().rings[0].segments, 12);
    // a ring row with no Role or Material reads them as empty
    assert!(rig(at, &table(&ring("12"))).unwrap().rings[0].role.is_empty());
    assert!(rig(at, &table(&ring("12.5"))).is_err());
    assert!(rig(at, &table(&ring("-1"))).is_err());
    let missing = "return { Rig = { Rings = { { Id = \"r\", InnerR = 1, OuterR = 2, ZMax = 1 } } } }";
    assert!(rig(at, &table(missing)).is_err());
}

#[test]
fn a_terrace_needs_its_two_ends() {
    let at = At::new(PeerSection::Towers.key());
    let terraces_of = |ends: &str| {
        table(&format!(
            "return {{ Terraces = {{ Needle = {{ z = 67, outline = {{ {{ x = 1, y = 2 }}, {{ x = 3, y = 4 }} }}, \
             ends = {{ {ends} }} }} }} }}"
        ))
    };
    let end = "{ inner = { x = 1, y = 2 }, outer = { x = 0, y = 2 } }";
    let two = terraces(at, &terraces_of(&format!("{end}, {end}"))).unwrap();
    assert_eq!(two[0].key, TowerKey::Needle);
    assert_eq!(two[0].outline.len(), 2);
    assert_eq!(two[0].ends[1].outer.x, 0.0);
    assert!(terraces(at, &terraces_of(end)).is_err());
}

#[test]
fn towers_rows_are_tagged_as_tower_rules_does() {
    let shoe = format!("house.skyscrapers.{SHOE_ROLE}.001");
    assert_eq!(role_of(&shoe), SHOE_ROLE);
    assert_eq!(role_of("plain"), "");
    assert_eq!(tower_tag(&shoe, COMPONENT_CAP), PEER_SHOE);
    assert_eq!(tower_tag("house.skyscrapers.cap.001", COMPONENT_CAP), PEER_STONE);
    assert_eq!(tower_tag("x", BEARER_BEAM_ROLE), PEER_BEARER);
    assert_eq!(tower_tag("", ""), PEER_TOWER);
}
