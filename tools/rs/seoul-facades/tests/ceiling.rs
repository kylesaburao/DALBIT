//! `ceiling_art` against the study's export (SKY GATE's fixture keeps its `ceiling` whole): the decoded tiles equal the
//! export's rows letter for letter, the palette equals the export's within `Math.round`'s half step (the export rounds
//! each channel, html line 1512), and the plane's corners and texture coordinates equal the export's within half a
//! step of its 4 decimals (`r4`, line 1469).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use seoul_facades::names::StudyTower;
use seoul_facades::study::ceiling::{CeilingGrid, N, PALETTE_LEN, ceiling_art};
use serde_json::Value;
use support::{field, read_json, tower_fixture};

/// The export's palette channels are `Math.round`ed (html line 1512): within half a unit.
const ROUND_HALF: f64 = 0.5;
/// Half a step of the export's 4 decimals (`r4`, html line 1469), with floating-point slack.
const EXPORT_HALF: f64 = 0.5e-4 + 1e-9;
/// The plane's centre in texture coordinates.
const HALF: f64 = 0.5;
/// The export's names for the plane's corners and texture coordinates and its palette (html lines 1511 and 1512).
const POSITIONS: &str = "positions";
const UVS: &str = "uvs";
const PALETTE: &str = "palette";

fn ceiling() -> Value {
    read_json(&tower_fixture(StudyTower::Gate.as_str()))[field::CEILING].clone()
}

fn floats(v: &Value) -> Vec<f64> {
    v.as_array().unwrap().iter().map(|x| x.as_f64().unwrap()).collect()
}

fn assert_within(name: &str, got: &[f64], want: &[f64], bound: f64) {
    assert_eq!(got.len(), want.len(), "{name}: length");
    for (i, (g, w)) in got.iter().zip(want).enumerate() {
        assert!((g - w).abs() <= bound, "{name}[{i}]: {g} against the export's {w}");
    }
}

#[test]
fn the_tiles_equal_the_exports_rows() {
    let grid: CeilingGrid = ceiling_art();
    let fx = ceiling();
    let want: Vec<&str> = fx[field::ROWS]
        .as_array()
        .unwrap()
        .iter()
        .map(|r| r.as_str().unwrap())
        .collect();
    assert_eq!(want.len(), N);
    assert_eq!(grid.rows.len(), N);
    for (y, (row, want)) in grid.rows.iter().zip(want).enumerate() {
        let got: String = row.iter().map(|t| t.letter()).collect();
        assert_eq!(got, want, "row {y}");
    }
    for row in &grid.rows {
        for tile in row {
            assert!(tile.palette_index() < PALETTE_LEN);
        }
    }
}

#[test]
fn the_palette_and_plane_equal_the_exports() {
    let grid = ceiling_art();
    let fx = ceiling();
    let palette: Vec<f64> = fx[PALETTE].as_array().unwrap().iter().flat_map(floats).collect();
    let got: Vec<f64> = grid.palette.iter().flatten().copied().collect();
    assert_within(PALETTE, &got, &palette, ROUND_HALF);
    let got: Vec<f64> = grid.positions.iter().flatten().copied().collect();
    assert_within(POSITIONS, &got, &floats(&fx[POSITIONS]), EXPORT_HALF);
    let got: Vec<f64> = grid.uvs.iter().flatten().copied().collect();
    assert_within(UVS, &got, &floats(&fx[UVS]), EXPORT_HALF);
}

#[test]
fn the_plane_is_centred_square_and_spans_its_corners() {
    let grid = ceiling_art();
    // Each corner lies half the side from the centre along u and v, back for a 0 coordinate and on for a 1.
    for (p, uv) in grid.positions.iter().zip(&grid.uvs) {
        let want: [f64; 3] = std::array::from_fn(|k| {
            grid.centre[k] + grid.size * ((uv[0] - HALF) * grid.u_dir[k] + (uv[1] - HALF) * grid.v_dir[k])
        });
        assert_within("a corner", p, &want, EXPORT_HALF);
    }
}
