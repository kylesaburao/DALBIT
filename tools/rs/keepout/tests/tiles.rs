//! Keep-out tiles: closed tiles at their edges and below the origin, the agreement the mechanism rests on (a producer is
//! an input of a tile exactly when the tile is among those its bounds touch), node ids, building and merging tiles'
//! lists, the typed errors, and determinism under shuffled producers.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use geom::{Aabb3, Vec3};
use graph::NodeId;
use keepout::{
    KeepOut, KeepOutError, MAX_TILE_KEY, MAX_TILES_PER_BOX, Registry, TILE_KIND, TileGrid, TileKeepOuts, TileKey,
    bounds_of, merge_tiles, tile_node_id,
};
use support::{FIXTURE, Lcg, SECTION, STRUCTURE, TOOL, aabb, keep_out, owner, random_keep_out};

const TILE: f64 = 16.0;
const SEED: u64 = 6_204;
const PRODUCERS: usize = 40;
const PER_PRODUCER: usize = 4;
const SHUFFLES: usize = 4;
const CELL: f64 = 8.0;

fn key(i: i64, j: i64, k: i64) -> TileKey {
    TileKey { i, j, k }
}

fn grid() -> TileGrid {
    TileGrid::new(Vec3::new(-0.5, 0.0, 0.0), TILE).unwrap()
}

#[test]
fn tiles_are_closed_at_their_edges_and_below_the_origin() {
    let g = TileGrid::new(Vec3::ZERO, TILE).unwrap();
    let inside = aabb(Vec3::new(1.0, 1.0, 1.0), Vec3::new(2.0, 2.0, 2.0));
    assert_eq!(g.tiles_touching(&inside).unwrap(), vec![key(0, 0, 0)]);
    let on_face = aabb(Vec3::new(TILE, 1.0, 1.0), Vec3::new(TILE + 1.0, 2.0, 2.0));
    assert_eq!(g.tiles_touching(&on_face).unwrap(), vec![key(0, 0, 0), key(1, 0, 0)]);
    let corner = aabb(Vec3::ZERO, Vec3::ZERO);
    assert_eq!(g.tiles_touching(&corner).unwrap().len(), 8);
    let below = aabb(Vec3::new(-20.0, -1.0, -1.0), Vec3::new(-17.0, -0.5, -0.5));
    assert_eq!(g.tiles_touching(&below).unwrap(), vec![key(-2, -1, -1)]);
    assert_eq!(
        g.tile_bounds(key(-2, -1, 3)).unwrap().min(),
        Vec3::new(-2.0 * TILE, -TILE, 3.0 * TILE)
    );
}

#[test]
fn a_producer_feeds_exactly_the_tiles_its_bounds_touch() {
    let g = grid();
    let mut rng = Lcg(SEED);
    let mut producers: Vec<(NodeId, Aabb3)> = Vec::new();
    for p in 0..PRODUCERS {
        let k = random_keep_out(&mut rng, &format!("p{p}"), STRUCTURE);
        producers.push((k.owner().clone(), k.aabb().unwrap()));
    }
    // Boxes lying exactly on tile edges, where rounding would show.
    let edge = Vec3::new(-0.5 + TILE, 2.0 * TILE, -TILE);
    producers.push((owner("edge"), aabb(edge, edge + Vec3::new(TILE, 0.0, 1.0))));
    let lo = Vec3::new(-60.0, -60.0, -60.0);
    let hi = Vec3::new(60.0, 60.0, 60.0);
    for tile in g.tiles_touching(&aabb(lo, hi)).unwrap() {
        let inputs = g.tile_producers(&producers, tile).unwrap();
        for (id, bounds) in &producers {
            let touched = g.tiles_touching(bounds).unwrap().contains(&tile);
            assert_eq!(inputs.contains(id), touched, "{id} and tile {tile:?}");
        }
    }
}

#[test]
fn tile_node_ids_name_the_tile() {
    let id = tile_node_id(TOOL, SECTION, key(-3, 0, 12)).unwrap();
    assert_eq!(id.kind(), TILE_KIND);
    assert_eq!(id.as_str(), format!("{TOOL}.{SECTION}.{TILE_KIND}.-3.0.12"));
    assert!(matches!(
        tile_node_id("a.b", SECTION, key(0, 0, 0)),
        Err(KeepOutError::BadTileIdPart { .. })
    ));
    assert!(matches!(
        tile_node_id("", SECTION, key(0, 0, 0)),
        Err(KeepOutError::Graph(_))
    ));
}

#[test]
fn grid_errors_are_typed() {
    for size in [0.0, -1.0, f64::NAN] {
        assert!(matches!(
            TileGrid::new(Vec3::ZERO, size),
            Err(KeepOutError::BadTileGrid { .. })
        ));
    }
    assert!(matches!(
        TileGrid::new(Vec3::new(f64::INFINITY, 0.0, 0.0), TILE),
        Err(KeepOutError::BadTileGrid { .. })
    ));
    let g = TileGrid::new(Vec3::ZERO, 1.0).unwrap();
    let huge = aabb(Vec3::ZERO, Vec3::new(1.0e9, 1.0, 1.0));
    assert!(matches!(
        g.tiles_touching(&huge),
        Err(KeepOutError::TooManyTiles { .. })
    ));
    let side = (MAX_TILES_PER_BOX as f64).cbrt();
    let wide = aabb(Vec3::ZERO, Vec3::new(side, side, side));
    assert!(matches!(
        g.tiles_touching(&wide),
        Err(KeepOutError::TooManyTiles { .. })
    ));
    for bad in [key(i64::MAX, 0, 0), key(0, i64::MIN, 0), key(0, 0, MAX_TILE_KEY + 1)] {
        assert!(matches!(g.tile_bounds(bad), Err(KeepOutError::TileRange)), "{bad:?}");
        assert!(matches!(
            TileKeepOuts::build(&g, bad, &[Vec::<KeepOut>::new()]),
            Err(KeepOutError::TileRange)
        ));
    }
    assert!(g.tile_bounds(key(-MAX_TILE_KEY, 0, MAX_TILE_KEY)).is_ok());
    let far = aabb(Vec3::new(1.0e300, 0.0, 0.0), Vec3::new(1.0e300, 0.0, 0.0));
    assert!(matches!(g.tiles_touching(&far), Err(KeepOutError::TileRange)));
}

/// Producer lists over two tiles along x, with one keep-out straddling the shared face.
fn straddling_lists() -> Vec<Vec<KeepOut>> {
    vec![
        vec![
            keep_out("a", STRUCTURE, Vec3::new(4.0, 4.0, 4.0), Vec3::new(1.0, 1.0, 1.0)),
            keep_out(
                "a",
                STRUCTURE,
                Vec3::new(TILE - 0.5, 4.0, 4.0),
                Vec3::new(2.0, 1.0, 1.0),
            ),
        ],
        vec![keep_out(
            "b",
            FIXTURE,
            Vec3::new(TILE + 6.0, 4.0, 4.0),
            Vec3::new(1.0, 1.0, 1.0),
        )],
    ]
}

#[test]
fn tiles_hold_their_keep_outs_and_merge_without_repeats() {
    let g = grid();
    let lists = straddling_lists();
    let left = TileKeepOuts::build(&g, key(0, 0, 0), &lists).unwrap();
    let right = TileKeepOuts::build(&g, key(1, 0, 0), &lists).unwrap();
    let idx = |t: &TileKeepOuts| {
        t.entries
            .iter()
            .map(|e| (e.keep_out.owner().clone(), e.index))
            .collect::<Vec<_>>()
    };
    assert_eq!(idx(&left), vec![(owner("a"), 0), (owner("a"), 1)]);
    assert_eq!(idx(&right), vec![(owner("a"), 1), (owner("b"), 0)]);
    let merged = merge_tiles(&[right.clone(), left.clone()]).unwrap();
    let keys: Vec<_> = merged.iter().map(|e| (e.keep_out.owner().clone(), e.index)).collect();
    assert_eq!(keys, vec![(owner("a"), 0), (owner("a"), 1), (owner("b"), 0)]);
    let reg = Registry::from_entries(merged, CELL).unwrap();
    assert_eq!(reg.len(), 3);

    let mut stale = right.clone();
    stale.entries[0].keep_out = keep_out("a", STRUCTURE, Vec3::new(TILE, 9.0, 4.0), Vec3::new(2.0, 1.0, 1.0));
    assert!(matches!(
        merge_tiles(&[left, stale]),
        Err(KeepOutError::ConflictingEntry { index: 1, .. })
    ));
}

#[test]
fn shuffled_producers_give_identical_tile_inputs_and_lists() {
    let g = grid();
    let mut rng = Lcg(SEED);
    let lists: Vec<Vec<KeepOut>> = (0..PRODUCERS)
        .map(|p| {
            let k = format!("p{p:02}");
            (0..PER_PRODUCER)
                .map(|_| random_keep_out(&mut rng, &k, STRUCTURE))
                .collect()
        })
        .collect();
    let bounds = |ls: &[Vec<KeepOut>]| -> Vec<(NodeId, Aabb3)> {
        ls.iter()
            .map(|l| (l[0].owner().clone(), bounds_of(l).unwrap().unwrap()))
            .collect()
    };
    let tiles = [key(0, 0, 0), key(-1, 2, -3), key(2, -1, 1)];
    let reference: Vec<(Vec<NodeId>, TileKeepOuts)> = tiles
        .iter()
        .map(|&t| {
            (
                g.tile_producers(&bounds(&lists), t).unwrap(),
                TileKeepOuts::build(&g, t, &lists).unwrap(),
            )
        })
        .collect();
    assert!(reference.iter().any(|(ids, _)| !ids.is_empty()));
    for _ in 0..SHUFFLES {
        let shuffled = rng.shuffled(&lists);
        for (&t, want) in tiles.iter().zip(&reference) {
            assert_eq!(g.tile_producers(&bounds(&shuffled), t).unwrap(), want.0);
            assert_eq!(TileKeepOuts::build(&g, t, &shuffled).unwrap(), want.1);
        }
    }
}
