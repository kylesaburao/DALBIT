//! The page peers (package P7) on the committed pages and on a hand-built section.
//!
//! - The committed Stadium, Towers and Production pages: every Parts row is a peer, as many as seoul-core's decode
//!   reads; the tables' spot rows (a terrace, a ring, a hanger with its saddle, a fixture) hold what the page text
//!   says; the node's build gives what `peers` gives. Prints its timings and class counts (`-- --nocapture`).
//! - A hand-built section written by seoul-core's page writer: the classes (the fork family through a parent model, a
//!   row with no Meta, every Production class), a truss, a hanger with no saddle, and the solids' corners.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::Instant;

use geom::{Solid, Vec3};
use graph::{BuildInputs, InputId};
use luaupage::{Value, parse_page};
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::consts::RoofDims;
use seoul_core::consts::forks::FAMILY;
use seoul_core::consts::seat::SHOE_ROLE;
use seoul_core::consts::towers::{BEARER_BEAM_ROLE, COMPONENT_CAP};
use seoul_core::decode::read_section;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{PagePeers, PeerSection};
use seoul_core::rows::geometry::corners;
use seoul_core::rows::{ElementWriter, PartSpec, Ref, Shape, Stream};
use seoul_core::{ElementId, ElementRows};
use seoul_roof::ElementOut;
use seoul_roof::names::ids::peer_key;
use seoul_roof::names::peers::class::*;
use seoul_roof::peers::rows::{role_of, solid_of, tower_tag};
use seoul_roof::peers::{self, PageTexts, PageTree};

/// The pages' folder under the repo.
const PAGES: &str = "studio/context";
/// The corners' agreement.
const CORNER_TOL: f64 = 1e-9;
/// A hand-built row's finish.
const FINISH: &str = "P:Concrete";

fn folder() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..").join(PAGES)
}

fn read(section: PeerSection) -> (PageTexts, PagePeers) {
    let t = Instant::now();
    let texts = PageTexts::read(&folder(), section).unwrap();
    let read = t.elapsed();
    let tree = texts.tree().unwrap();
    let resolved = t.elapsed();
    let peers = peers::peers(&tree, section).unwrap();
    let mut classes: BTreeMap<&str, usize> = BTreeMap::new();
    for r in &peers.rows {
        *classes.entry(r.class.as_str()).or_default() += 1;
    }
    println!(
        "{section:?}: {} files, {} bytes; read {read:?}, resolved {:?}, peers {:?}; {} rows {classes:?}",
        texts.modules.len(),
        texts.modules.iter().map(|m| m.text.len()).sum::<usize>(),
        resolved - read,
        t.elapsed() - resolved,
        peers.rows.len()
    );
    (texts, peers)
}

fn classes(p: &PagePeers) -> BTreeSet<&str> {
    p.rows.iter().map(|r| r.class.as_str()).collect()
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

#[test]
fn every_committed_row_is_a_peer() {
    for section in [PeerSection::Stadium, PeerSection::Towers, PeerSection::Production] {
        let (texts, peers) = read(section);
        let decoded = read_section(&folder(), peer_key(section)).unwrap();
        assert_eq!(peers.rows.len(), decoded.rows.parts.len(), "{section:?}");
        assert_eq!(texts.modules[0].name, format!("SeoulPlan{}", peer_key(section)));
        assert!(peers.rows.iter().all(|r| r.section == section));
        let first = &decoded.rows.parts[0];
        assert_eq!(peers.rows[0].solid, solid_of(first).unwrap());
    }
}

#[test]
fn each_section_has_its_classes() {
    let (_, stadium) = read(PeerSection::Stadium);
    assert_eq!(
        classes(&stadium),
        BTreeSet::from([PEER_DRUM, PEER_FORK, PEER_FORK_SHOE])
    );
    let (_, towers) = read(PeerSection::Towers);
    assert_eq!(
        classes(&towers),
        BTreeSet::from([PEER_TOWER, PEER_SHOE, PEER_STONE, PEER_BEARER])
    );
    let (_, production) = read(PeerSection::Production);
    assert!(classes(&production).is_superset(&BTreeSet::from([PEER_RIG, PEER_RING, PEER_HANGER])));
    assert!(towers.rings.is_empty() && stadium.terraces.is_empty() && production.terraces.is_empty());
}

#[test]
fn the_spot_rows_hold_the_page_text() {
    let (texts, towers) = read(PeerSection::Towers);
    let entry_text = &texts.modules[0].text;
    let terrace = &towers.terraces[0];
    let table = entry_text.find("\n\tTerraces = {").unwrap();
    let start = table
        + entry_text[table..]
            .find(&format!("\n\t\t{} = {{", terrace.key.key()))
            .unwrap();
    let block = &entry_text[start..start + entry_text[start..].find("\n\t\t},").unwrap()];
    assert!(block.contains(&format!("z = {},", terrace.z)));
    for p in [terrace.outline[0], terrace.ends[0].inner, terrace.ends[1].outer] {
        assert!(block.contains(&format!("x = {},\n", p.x)) && block.contains(&format!("y = {},\n", p.y)));
    }
    println!(
        "terrace {}: z {}, {} outline points",
        terrace.key.key(),
        terrace.z,
        terrace.outline.len()
    );

    let (texts, production) = read(PeerSection::Production);
    let text = &texts.modules[0].text;
    let ring = &production.rings[0];
    let r = entry(text, &ring.id, 3);
    for (k, v) in [("InnerR", ring.inner_r), ("OuterR", ring.outer_r), ("ZMax", ring.z_max)] {
        assert!(r.contains(&format!("{k} = {v},")), "{k}");
    }
    let hanger = &production.hangers[0];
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
    let fixture = &production.fixtures[0];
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
        production.rings.len(),
        production.hangers.len(),
        production.hangers.iter().filter(|h| h.saddle.is_some()).count(),
        production.trusses.len(),
        production.fixtures.len()
    );
}

#[test]
fn the_node_builds_what_peers_reads_and_the_tree_is_read_trees() {
    let section = PeerSection::Stadium;
    let (texts, peers) = read(section);
    let (id, fingerprint, value) = texts.source(section).unwrap();
    assert_eq!(fingerprint, texts.fingerprint());
    let inputs = BuildInputs::new(BTreeMap::from([(
        InputId::Source(id.clone()),
        Arc::from(value.into_bytes()),
    )]));
    let out: ElementOut<PagePeers> = peers::build(&inputs, section, &id).unwrap();
    assert_eq!(out.facts, peers);
    assert!(out.rows.parts.is_empty() && out.keep_outs.is_empty());
    assert_eq!(PageTree::read(&folder(), section).unwrap(), texts.tree().unwrap());
}

// ------------------------------------------------------------------------------------------------ a hand-built section

/// The rig and fixtures tables of the hand-built Production section.
const PRODUCTION_TABLES: &str = r#"return {
    Rig = {
        Rings = { { Id = "r.ring.001", InnerR = 87.5, OuterR = 98, ZMax = 109.333 } },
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

fn spec(shape: Shape, meta: u32, model: Ref) -> PartSpec<'static> {
    PartSpec {
        shape,
        centre: Vec3::new(10.0, 20.0, 5.0),
        size: Vec3::new(4.0, 2.0, 6.0),
        angles: [30.0, 15.0, -10.0],
        finish: FINISH,
        meta,
        flags: "",
        model,
    }
}

/// A section of one element: a part per (source id, component, model), "" source for a part with no Meta.
fn section_texts(section: PeerSection, rows: &[(&str, &str, Ref)], models: &[(&str, Ref)], tables: &str) -> PageTexts {
    let key = peer_key(section);
    let mut w = ElementWriter::new(ElementId::of(&key.to_lowercase(), "hand", "all").unwrap());
    for (name, parent) in models {
        w.model(name, parent.clone(), Stream::Atomic, Vec::new(), Vec::new(), None)
            .unwrap();
    }
    for (i, (source, component, model)) in rows.iter().enumerate() {
        let meta = if source.is_empty() {
            0
        } else {
            w.meta(source, "g", component, "p").unwrap()
        };
        let shape = [Shape::Box, Shape::Wedge, Shape::Cyl, Shape::Ball][i % 4];
        w.part(&spec(shape, meta, model.clone())).unwrap();
    }
    let before = match parse_page(tables).unwrap().ret {
        Value::Map(m) => m.into_entries(),
        v if v.is_empty_table() => Vec::new(),
        v => panic!("the tables aren't a map: {v:?}"),
    };
    let extras = SectionExtras {
        before,
        ..SectionExtras::default()
    };
    let pages = Assembly::new(key, vec![w.finish()])
        .unwrap()
        .write(&extras, false)
        .unwrap();
    PageTexts {
        modules: pages
            .pages
            .modules
            .iter()
            .map(|m| peers::PageText {
                name: m.name.clone(),
                text: m.text.clone(),
            })
            .collect(),
    }
}

fn hand_peers(section: PeerSection, rows: &[(&str, &str, Ref)], models: &[(&str, Ref)], tables: &str) -> PagePeers {
    peers::peers(&section_texts(section, rows, models, tables).tree().unwrap(), section).unwrap()
}

fn class_list(p: &PagePeers) -> Vec<&str> {
    p.rows.iter().map(|r| r.class.as_str()).collect()
}

#[test]
fn the_fork_family_runs_through_parent_models() {
    let fork_model = format!("{}sNeedleGust01", FAMILY.model_prefix);
    let models = [
        (fork_model.as_str(), Ref::None),
        ("Line", Ref::Local(1)),
        ("Bowl", Ref::None),
    ];
    let rows = [
        ("house.stadium.fork.001", FAMILY.top_shoe, Ref::Local(2)),
        ("house.stadium.fork.002", "fork_branch", Ref::Local(2)),
        ("house.stadium.drum.001", FAMILY.top_shoe, Ref::Local(3)),
        ("", "", Ref::Local(2)),
        ("house.stadium.drum.002", "drum", Ref::None),
    ];
    let p = hand_peers(PeerSection::Stadium, &rows, &models, "return {}");
    assert_eq!(
        class_list(&p),
        [PEER_FORK_SHOE, PEER_FORK, PEER_DRUM, PEER_DRUM, PEER_DRUM]
    );
    assert_eq!(p.rows[1].model, "Line");
    assert_eq!((p.rows[3].source_id.as_str(), p.rows[3].component.as_str()), ("", ""));
    assert_eq!(p.rows[4].model, "");
}

#[test]
fn production_rows_take_the_rig_tables_classes() {
    let dropped = RoofDims::DROPPED_RIG[0];
    let rows = [
        ("r.ring.001", "c", Ref::None),
        ("r.hanger.001", "c", Ref::None),
        ("h.saddle.001", "c", Ref::None),
        ("r.hanger.002", "c", Ref::None),
        ("r.chord.001", "c", Ref::None),
        ("r.vertical.001", "c", Ref::None),
        (dropped, "c", Ref::None),
        ("r.column.001", "c", Ref::None),
        ("", "", Ref::None),
    ];
    let p = hand_peers(PeerSection::Production, &rows, &[], PRODUCTION_TABLES);
    assert_eq!(
        class_list(&p),
        [
            PEER_RING,
            PEER_HANGER,
            PEER_HANGER,
            PEER_HANGER,
            PEER_TRUSS,
            PEER_TRUSS,
            PEER_DROPPED,
            PEER_RIG,
            PEER_RIG
        ]
    );
    assert_eq!(p.hangers.len(), 2);
    assert_eq!(p.hangers[0].saddle.as_ref().unwrap().seat, Vec3::new(1.0, 2.0, 30.5));
    assert!(p.hangers[1].saddle.is_none());
    let t = &p.trusses[0];
    assert_eq!((t.chords.len(), t.verticals.len(), t.diagonals.len()), (1, 1, 0));
    assert_eq!(t.chords[0].b, Vec3::new(9.0, 0.0, 40.0));
    assert_eq!(p.rings[0].z_max, 109.333);
    assert_eq!(p.fixtures[0].position, Vec3::new(1.0, 2.0, 3.0));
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

#[test]
fn a_terrace_needs_its_two_ends() {
    let terraces = |ends: &str| {
        format!(
            "return {{ Terraces = {{ Needle = {{ z = 67, outline = {{ {{ x = 1, y = 2 }}, {{ x = 3, y = 4 }} }}, \
             ends = {{ {ends} }} }} }} }}"
        )
    };
    let end = "{ inner = { x = 1, y = 2 }, outer = { x = 0, y = 2 } }";
    let two = terraces(&format!("{end}, {end}"));
    let p = hand_peers(PeerSection::Towers, &[("t.a.001", "c", Ref::None)], &[], &two);
    assert_eq!(p.terraces[0].key, TowerKey::Needle);
    assert_eq!(p.terraces[0].outline.len(), 2);
    assert_eq!(p.terraces[0].ends[1].outer.x, 0.0);
    let one = section_texts(PeerSection::Towers, &[("t.a.001", "c", Ref::None)], &[], &terraces(end));
    assert!(peers::peers(&one.tree().unwrap(), PeerSection::Towers).is_err());
}

#[test]
fn a_solid_has_the_rows_corners() {
    let mut w = ElementWriter::new(ElementId::of("towers", "hand", "all").unwrap());
    for shape in [Shape::Box, Shape::Wedge, Shape::Cyl, Shape::Ball] {
        w.part(&spec(shape, 0, Ref::None)).unwrap();
    }
    let rows: ElementRows = w.finish();
    for part in &rows.parts {
        let got = match solid_of(part).unwrap() {
            Solid::Block(b) => b.corners(),
            Solid::Wedge(w) => w.corners(),
            other => panic!("{other:?}"),
        };
        let want = corners(part);
        assert_eq!(got.len(), want.len(), "{:?}", part.shape);
        for c in &want {
            assert!(
                got.iter().any(|g| (*g - *c).length() < CORNER_TOL),
                "{:?}: {c:?}",
                part.shape
            );
        }
    }
}
