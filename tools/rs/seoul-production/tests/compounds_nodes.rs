//! The compounds' graph nodes on the repo's archive give what the direct computation gives: layer 1's index, floors
//! (their keep-outs and layouts) and risers, and layer 4's compound rows, which read layer 1's outputs as source items
//! under their output hashes (as the binary links the layers) and the Plan values and finishes as datum and finish
//! sources.
//!
//! `cargo test -p seoul-production --release --test compounds_nodes`
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use common::machine_lock::Pool;
use datum::Datum;
use graph::{Executor, Graph, NodeId, Output, SourceId};
use seoul_core::archive::{Archive, Object};
use seoul_core::facts::production::{CompoundIndex, RiserBox};
use seoul_core::finishes::Finishes;
use seoul_core::sources::{archive_object, frames_sources, object_source};
use seoul_core::{ElementId, ElementOut, Frames};
use seoul_production::NodeCtx;
use seoul_production::compound_index::{
    CompoundObjects, compound_index, compound_index_id, compound_index_node, compounds,
};
use seoul_production::compounds::detail::role;
use seoul_production::compounds::floor::{
    CompoundFloorSpec, FloorOut, compound_floor, compound_floor_id, compound_floor_node,
};
use seoul_production::compounds::ladder::{AVATAR_H, BALUSTRADE_H, HouseValues};
use seoul_production::compounds::rows::{
    CompoundSpec, compound_id, compound_node, compound_rows, finish_keys, house_use,
};
use seoul_production::compounds::writer::HouseSerial;
use seoul_production::risers::{RiserArchive, riser, riser_id, riser_node, risers_id, risers_node};

/// The test pool's size.
const POOL_SIZE: usize = 2;

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn run(g: &Graph, name: &str) -> graph::RunReport {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join(name);
    std::fs::create_dir_all(&dir).unwrap();
    let pool = Pool::new(dir.join("pool.lock"), Some(POOL_SIZE), 0).unwrap();
    Executor::new(&pool, None, POOL_SIZE).run(g, &g.select_all()).unwrap()
}

fn add_objects(g: &mut Graph, objs: &[&Object]) -> Vec<SourceId> {
    objs.iter()
        .map(|o| {
            let (id, fp, value) = object_source(o).unwrap();
            g.add_source(id.clone(), fp, value).unwrap();
            id
        })
        .collect()
}

#[test]
fn the_nodes_give_the_direct_index_floors_risers_and_rows() {
    let repo = repo();
    let archive = Archive::load(&repo).unwrap();
    let frames = Frames::load(&repo).unwrap();
    let datum = Datum::load(&repo).unwrap();
    let finishes = Finishes::load(&repo).unwrap();
    let ctx = NodeCtx::new().unwrap();
    let index = compound_index(&archive).unwrap();
    let ns = compounds(&index);

    let mut g1 = Graph::new();
    for (id, fp, value) in frames_sources(&datum).unwrap() {
        g1.add_source(id, fp, value).unwrap();
    }
    let members: Vec<&Object> = index.members.iter().map(|m| archive.object(&m.id).unwrap()).collect();
    let member_ids = add_objects(&mut g1, &members);
    let others: Vec<&Object> = [role::SHAFT, role::CABLE_ROUTE, role::STAGE]
        .iter()
        .flat_map(|r| archive.role(r))
        .collect();
    let riser_sources = add_objects(&mut g1, &others);
    g1.add_node(compound_index_node(&ctx, &member_ids).unwrap()).unwrap();
    for &n in &ns {
        let sources = index
            .members
            .iter()
            .filter(|m| m.compound == n)
            .map(|m| archive_object(&m.id).unwrap())
            .collect();
        g1.add_node(compound_floor_node(&ctx, &CompoundFloorSpec { n, sources }).unwrap())
            .unwrap();
        g1.add_node(riser_node(&ctx, n, &riser_sources).unwrap()).unwrap();
    }
    g1.add_node(risers_node(&ctx, &ns).unwrap()).unwrap();
    let r1 = run(&g1, "seoul-production-compounds-1");

    let got_index: ElementOut<CompoundIndex> = r1.decode(&compound_index_id().unwrap()).unwrap().unwrap();
    assert_eq!(got_index.facts, index);
    let reads = RiserArchive {
        shafts: &archive.role(role::SHAFT),
        routes: &archive.role(role::CABLE_ROUTE),
        stage: archive.role(role::STAGE)[0],
    };
    let mut direct = Vec::new();
    for &n in &ns {
        let objs = CompoundObjects::from_archive(&frames, &index, &archive, n).unwrap();
        let floor = compound_floor(n, &frames, &objs).unwrap();
        let got: FloorOut = r1.decode(&compound_floor_id(n).unwrap()).unwrap().unwrap();
        assert_eq!(got, floor, "compound {n}: floor");
        let r = riser(n, &frames, &reads, &floor).unwrap();
        let got: ElementOut<RiserBox> = r1.decode(&riser_id(n).unwrap()).unwrap().unwrap();
        assert_eq!(got.facts, r, "compound {n}: riser");
        direct.push((floor, r));
    }
    let all: ElementOut<Vec<RiserBox>> = r1.decode(&risers_id().unwrap()).unwrap().unwrap();
    assert_eq!(all.facts, direct.iter().map(|(_, r)| r.clone()).collect::<Vec<_>>());

    let mut g4 = Graph::new();
    let link = |g: &mut Graph, id: &NodeId| {
        let res = &r1.nodes()[id];
        let source = SourceId::new(id.as_str()).unwrap();
        g.add_source(source, res.output_hash, Output::from_bytes(res.output.to_vec()))
            .unwrap();
    };
    for &n in &ns {
        link(&mut g4, &compound_floor_id(n).unwrap());
        link(&mut g4, &riser_id(n).unwrap());
    }
    for key in [AVATAR_H, BALUSTRADE_H] {
        let s = datum.plan_source(key).unwrap();
        g4.add_source(s.id, s.fingerprint, s.value).unwrap();
    }
    for (id, fp, value) in finishes.sources(&finish_keys().unwrap()).unwrap() {
        g4.add_source(id, fp, value).unwrap();
    }
    for &n in &ns {
        g4.add_node(compound_node(&ctx, &CompoundSpec { n, sources: vec![] }).unwrap())
            .unwrap();
    }
    let r4 = run(&g4, "seoul-production-compounds-4");
    let house = HouseValues {
        avatar_h: datum.plan().value(AVATAR_H).unwrap(),
        balustrade_h: datum.plan().value(BALUSTRADE_H).unwrap(),
    };
    let mut base = HouseSerial::default();
    for (floor, r) in &direct {
        let parts = &floor.layout.parts;
        let id = compound_id(parts.index).unwrap();
        let owner = ElementId::new(id.as_str()).unwrap();
        let want = compound_rows(owner, parts, r, house, base.clone(), &finishes).unwrap();
        base = base.add(&house_use(parts, house).unwrap());
        let got: ElementOut<()> = r4.decode(&id).unwrap().unwrap();
        assert_eq!(got.rows, want.rows, "compound {}", parts.index);
    }
    println!(
        "{} compounds: the nodes' index, floors, risers and rows are the direct ones",
        ns.len()
    );
}
