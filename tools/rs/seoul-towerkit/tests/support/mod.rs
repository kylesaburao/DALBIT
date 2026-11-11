//! Hand-built specs and a test kit for the evaluator's tests.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use geom::Vec2;
use seoul_core::facts::form::{Block, FaceKind, PlacedForm, Shape};
use seoul_core::facts::stone::{FaceKit, Proud, ProudKind, ProudLaw, TowerStoneSpec, Zone};
use seoul_core::facts::tower_key::TowerKey;

/// Test values, small and round so the expected geometry is worked by hand (not Kit's).
pub fn kit() -> FaceKit {
    FaceKit {
        band_h: 10.0,
        band_proud: 2.0,
        band_lift: 5.0,
        band_lift_run: 20.0,
        band_tip: 1.0,
        eave_segs: 2,
        glass_set: 3.0,
        pier_slots: 2,
        slot_w: 4.0,
        set: 0.5,
    }
}

pub fn v(x: f64, y: f64) -> Vec2 {
    Vec2::new(x, y)
}

/// An axis-aligned rectangle, counter-clockwise from its least corner.
pub fn rect(x0: f64, y0: f64, x1: f64, y1: f64) -> Vec<Vec2> {
    vec![v(x0, y0), v(x1, y0), v(x1, y1), v(x0, y1)]
}

pub fn shape(points: Vec<Vec2>) -> Shape {
    let kinds = vec![FaceKind::Main; points.len()];
    Shape { points, kinds }
}

/// A prism of `points` from z0 to z1.
pub fn prism(points: Vec<Vec2>, z0: f64, z1: f64) -> Block {
    let s = shape(points);
    Block {
        bottom: s.clone(),
        top: s,
        z0,
        z1,
    }
}

pub fn spec(blocks: Vec<Block>, bands: Vec<f64>, proud: Vec<Proud>, zones: Vec<Zone>) -> TowerStoneSpec {
    TowerStoneSpec {
        key: TowerKey::Gust,
        form: PlacedForm {
            centre: Vec2::ZERO,
            bearing_deg: 0.0,
            blocks,
            collar: (0.0, 0.0),
            collar_outline: Vec::new(),
        },
        bands,
        collar: None,
        proud,
        zones,
        kit: kit(),
    }
}

pub fn fixed(kind: ProudKind, z0: f64, z1: f64, outlines: Vec<Vec<Vec2>>) -> Proud {
    Proud {
        kind,
        z0,
        z1,
        law: ProudLaw::Fixed(outlines),
    }
}

/// Twice the signed area (positive counter-clockwise).
pub fn area2(o: &[Vec2]) -> f64 {
    (0..o.len()).map(|i| o[i].cross(o[(i + 1) % o.len()])).sum()
}

pub fn near(a: f64, b: f64) -> bool {
    (a - b).abs() < 1e-9
}
