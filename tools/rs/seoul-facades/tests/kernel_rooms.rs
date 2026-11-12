//! The lit-room grids (`lit_textures`) against the study's own `litTexture` run by the node harness
//! (`tests/fixtures/rooms.json`, its format in `oracle/rooms.js`): each call's arguments, its grid cell for cell, its
//! tallies, and the seed the three leave, where SKY GATE starts.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::path::Path;

use seoul_facades::study::rng::Lcg;
use seoul_facades::study::rooms::{LIT, N, Room, lit_textures};
use serde::Deserialize;
use serde_json::Value;
use support::{FIXTURES, ROOMS_FILE, read_json, rooms};

/// One grid of the fixture.
#[derive(Deserialize)]
struct Grid {
    base: f64,
    span: f64,
    tones: Vec<String>,
    lit: usize,
    blinded: usize,
    rows: Vec<String>,
}

/// A cell's letter in the fixture's encoding (`oracle/rooms.js`).
fn letter(cell: Option<Room>) -> char {
    match cell {
        None => rooms::UNLIT,
        Some(room) => {
            let slot = if room.blind == 0 { 0 } else { u32::from(room.blind) - 1 };
            let tone = u32::try_from(room.tone).unwrap();
            char::from_u32(u32::from(rooms::FIRST) + tone * rooms::SLOTS + slot).unwrap()
        }
    }
}

#[test]
fn the_grids_and_the_seed_after_are_the_studys() {
    let doc = read_json(&Path::new(FIXTURES).join(ROOMS_FILE));
    assert_eq!(doc[rooms::N].as_u64().unwrap(), N as u64);
    let mut rng = Lcg(u32::try_from(doc[rooms::SEED_START].as_u64().unwrap()).unwrap());
    let grids = lit_textures(&mut rng);
    assert_eq!(
        Value::from(rng.seed()),
        doc[rooms::SEED_AFTER],
        "the seed after the textures"
    );
    let fixture: Vec<Grid> = serde_json::from_value(doc[rooms::GRIDS].clone()).unwrap();
    assert_eq!(fixture.len(), grids.len());
    for (k, (grid, want)) in grids.iter().zip(&fixture).enumerate() {
        assert_eq!(
            (LIT[k].base, LIT[k].span),
            (want.base, want.span),
            "grid {k}: base and span"
        );
        assert_eq!(LIT[k].tones.to_vec(), want.tones, "grid {k}: tones");
        assert_eq!(want.rows.len(), N);
        for (r, row) in want.rows.iter().enumerate() {
            let got: String = (0..N).map(|c| letter(grid.get(r, c))).collect();
            assert_eq!(&got, row, "grid {k} row {r}");
        }
        let lit = grid.cells.iter().flatten().count();
        let blinded = grid.cells.iter().flatten().filter(|room| room.blind != 0).count();
        assert_eq!((lit, blinded), (want.lit, want.blinded), "grid {k}: lit and blinded");
    }
}
