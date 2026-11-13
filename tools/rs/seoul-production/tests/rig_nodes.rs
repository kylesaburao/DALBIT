//! The rig members' node builds through the graph's codec (package PR3): each ring's `production.ring.<id>`, the
//! cross members', each PA hang's and the hangers' nodes run on inputs encoded as their producers write them (the
//! frames' datum items, the archive objects and Kit's travel as source items, the rings' outputs, and the Roof's spine
//! curves as `roof.spine_curve.<T>` writes them), and their outputs decode as the direct computations'.
//!
//! `cargo test -p seoul-production --test rig_nodes`
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "rig/mod.rs"]
mod rig;
#[path = "../../seoul-roof/tests/spines/mod.rs"]
mod spines;
mod support;

use std::collections::BTreeMap;
use std::sync::Arc;

use graph::{BuildInputs, InputId, NodeId, Output, SourceId, decode, encode};
use kit::Kit;
use seoul_core::ElementRows;
use seoul_core::archive::Object;
use seoul_core::facts::production::PaHang;
use seoul_core::facts::{Hanger, RigBar, RigRing, SpineCurve};
use seoul_core::sources::{frames_sources, kit_number_source, object_source};
use seoul_production::names::ids::{self, link};
use seoul_production::names::kinds::Layer;
use seoul_production::rig::cross::{ROLE_CROSS, cross_node};
use seoul_production::rig::hangers::{ROLE_PRIMARY_HANGER, hangers_node};
use seoul_production::rig::pa::{ROLE_PA_CARRIER, ROLE_PA_HANGER, ROLE_PA_MODULE, ROLE_STAGE, pa_hangs, pa_node};
use seoul_production::rig::rams::TRAVEL_PATH;
use seoul_production::rig::rings::{RING_ROLES, rig_rings, ring_id, ring_node};
use seoul_production::{ElementOut, NodeCtx};
use seoul_roof::names::keepout::{FIXTURE, class};
use seoul_roof::spines::curve::spine_curve;

use rig::{page_cross, page_rig};

/// The Roof's committed spines dump.
const SPINES: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../seoul-roof/tests/fixtures/spines.json");

type Values = BTreeMap<InputId, Arc<[u8]>>;

fn bytes(out: Output) -> Arc<[u8]> {
    out.into_bytes().into()
}

/// Adds source items; returns their ids.
fn add(values: &mut Values, items: Vec<(SourceId, graph::Fingerprint, Output)>) -> Vec<SourceId> {
    items
        .into_iter()
        .map(|(id, _, out)| {
            values.insert(InputId::Source(id.clone()), bytes(out));
            id
        })
        .collect()
}

/// The archive objects of `roles` as source items.
fn objects(archive: &[Object], roles: &[&str]) -> Vec<(SourceId, graph::Fingerprint, Output)> {
    archive
        .iter()
        .filter(|o| roles.contains(&o.role.as_str()))
        .map(|o| object_source(o).unwrap())
        .collect()
}

/// The Rust spine curves on the Roof dump's Shell.
fn curves() -> Vec<SpineCurve> {
    let d: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(SPINES).unwrap()).unwrap();
    let sh = spines::shell(&d);
    let owner = NodeId::new("seoul.roof.keepoff.test").unwrap();
    let fixture = class(FIXTURE).unwrap();
    sh.seats
        .iter()
        .enumerate()
        .map(|(i, seat)| {
            let members: Vec<_> = spines::arr(&d["seats"][i]["tower_members"])
                .iter()
                .map(spines::member)
                .collect();
            let keep = spines::fixture_keep_outs(&owner, &members);
            spine_curve(&sh, seat, keep.as_slice(), &fixture).unwrap()
        })
        .collect()
}

#[test]
fn the_rig_member_nodes_build_from_encoded_inputs() {
    let repo = support::repo();
    let (archive, frames, _) = support::load();
    let datum = datum::Datum::load(&repo).unwrap();
    let kit = Kit::load(&repo).unwrap();
    let ctx = NodeCtx::new().unwrap();
    let mut values = Values::new();
    let frame_ids = add(&mut values, frames_sources(&datum).unwrap());
    let reads = |values: &mut Values, roles: &[&str]| {
        let mut ids = frame_ids.clone();
        ids.extend(add(values, objects(archive.objects(), roles)));
        ids
    };

    let ring_reads = reads(&mut values, &RING_ROLES);
    let want = rig_rings(&frames, archive.objects()).unwrap();
    let rings: Vec<String> = want.iter().map(|r| r.id.clone()).collect();
    for w in &want {
        let out = (ring_node(&ctx, &w.id, &ring_reads).unwrap().build_fn())(&BuildInputs::new(values.clone())).unwrap();
        let got: ElementOut<RigRing> = decode(out.as_bytes()).unwrap();
        assert_eq!(&got.facts, w);
        assert_eq!(got.rows.id.as_str(), ring_id(&w.id).unwrap().as_str());
        values.insert(InputId::Node(ring_id(&w.id).unwrap()), bytes(out));
    }

    let cross_reads = reads(&mut values, &[ROLE_CROSS]);
    let out = (cross_node(&ctx, &rings, &cross_reads).unwrap().build_fn())(&BuildInputs::new(values.clone())).unwrap();
    let got: ElementOut<Vec<RigBar>> = decode(out.as_bytes()).unwrap();
    assert_eq!(got.facts, page_cross());

    let mut pa_reads = reads(
        &mut values,
        &[ROLE_PA_CARRIER, ROLE_PA_HANGER, ROLE_PA_MODULE, ROLE_STAGE],
    );
    pa_reads.extend(add(&mut values, vec![kit_number_source(&kit, &TRAVEL_PATH).unwrap()]));
    let hangs = pa_hangs(&frames, archive.objects()).unwrap();
    for (n, hang) in (1..).zip(&hangs) {
        let node = pa_node(&ctx, n, &rings, &pa_reads).unwrap();
        let out = (node.build_fn())(&BuildInputs::new(values.clone())).unwrap();
        let got: ElementOut<PaHang> = decode(out.as_bytes()).unwrap();
        assert_eq!(&got.facts, hang);
        assert_eq!(got.keep_outs.len(), 1);
    }

    // Layer 2 reads the rings as source items of the same id text, and the Roof's curves as its own layer's nodes.
    let mut primary = Values::new();
    for r in &rings {
        let id = ring_id(r).unwrap();
        let input = link(Layer::Primary, &id).unwrap();
        primary.insert(input, values[&InputId::Node(id)].clone());
    }
    let curves = curves();
    let towers: Vec<_> = curves.iter().map(|c| c.tower).collect();
    for c in &curves {
        let id = ids::spine_curve(c.tower).unwrap();
        let out = ElementOut {
            rows: ElementRows::new(seoul_core::ElementId::new(id.as_str()).unwrap()),
            keep_outs: Vec::new(),
            facts: c.clone(),
            layout: (),
        };
        primary.insert(InputId::Node(id), bytes(encode(&out).unwrap()));
    }
    add(&mut primary, frames_sources(&datum).unwrap());
    let mut hanger_reads = frame_ids.clone();
    hanger_reads.extend(add(&mut primary, objects(archive.objects(), &[ROLE_PRIMARY_HANGER])));
    let node = hangers_node(&ctx, &towers, &rings, &hanger_reads).unwrap();
    let out = (node.build_fn())(&BuildInputs::new(primary)).unwrap();
    let got: ElementOut<Vec<Hanger>> = decode(out.as_bytes()).unwrap();
    let bars = |h: &[Hanger]| h.iter().map(|h| h.bar.clone()).collect::<Vec<_>>();
    assert_eq!(bars(&got.facts), bars(&page_rig().hangers));
    println!(
        "rig nodes: {} rings, the cross members, {} PA hangs and {} hangers built through the codec",
        want.len(),
        hangs.len(),
        got.facts.len()
    );
}
