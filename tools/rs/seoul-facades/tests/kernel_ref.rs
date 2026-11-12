//! The kernel's random numbers, JS math and matrices against the study's own code run under node
//! (`oracle/kernel_ref.js`, which writes `tests/fixtures/kernel_{rng,math,mat4}.json`). The draws and `Math.round`
//! are exact; values through `Math.hypot`, `Math.pow`, `sin` and `cos` are held to [`TOL`].
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::path::Path;

use seoul_facades::SPEC_SHA256;
use seoul_facades::study::jsmath::{js_hypot, js_pow, js_round};
use seoul_facades::study::mat4::Mat4;
use seoul_facades::study::rng::{Lcg, SEED_START};
use serde::Deserialize;
use support::TOL;

/// The draws' fixture.
const RNG_FIXTURE: &str = "kernel_rng.json";
/// The JS math fixture.
const MATH_FIXTURE: &str = "kernel_math.json";
/// The matrices' fixture.
const MAT4_FIXTURE: &str = "kernel_mat4.json";

/// Whether `got` is within the parity bound ([`TOL`]) of `want`.
fn close(got: f64, want: f64) -> bool {
    (got - want).abs() <= TOL
}

fn fixture<T: for<'de> Deserialize<'de>>(name: &str) -> T {
    let path = Path::new(support::FIXTURES).join(name);
    serde_json::from_value(support::read_json(&path)).unwrap()
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct RngFixture {
    spec_sha256: String,
    seed_start: u32,
    seeds: Vec<u32>,
    draws: Vec<f64>,
}

#[test]
fn the_draws_are_the_studys() {
    let fx: RngFixture = fixture(RNG_FIXTURE);
    assert_eq!(fx.spec_sha256, SPEC_SHA256);
    assert_eq!(fx.seed_start, SEED_START);
    let mut rng = Lcg::new();
    assert_eq!(rng.seed(), SEED_START);
    for (i, (seed, draw)) in fx.seeds.iter().zip(&fx.draws).enumerate() {
        assert_eq!(rng.rnd().to_bits(), draw.to_bits(), "draw {i}");
        assert_eq!(rng.seed(), *seed, "seed after draw {i}");
    }
    assert_eq!(fx.seeds.len(), fx.draws.len());
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct MathFixture {
    spec_sha256: String,
    round: Vec<(f64, f64)>,
    hypot: Vec<(Vec<f64>, f64)>,
    pow: Vec<((f64, f64), f64)>,
}

#[test]
fn js_math_matches_v8() {
    let fx: MathFixture = fixture(MATH_FIXTURE);
    assert_eq!(fx.spec_sha256, SPEC_SHA256);
    for (x, want) in fx.round {
        assert_eq!(js_round(x), want, "Math.round({x})");
    }
    for (args, want) in fx.hypot {
        assert!(close(js_hypot(&args), want), "Math.hypot({args:?})");
    }
    for ((base, exp), want) in fx.pow {
        assert!(close(js_pow(base, exp), want), "Math.pow({base}, {exp})");
    }
}

#[test]
fn js_round_keeps_the_sign_of_zero() {
    for x in [-0.2, -0.5, -0.0] {
        let r = js_round(x);
        assert!(r == 0.0 && r.is_sign_negative(), "Math.round({x}) is -0");
    }
    assert!(js_round(f64::NAN).is_nan());
    assert_eq!(js_round(f64::INFINITY), f64::INFINITY);
    assert_eq!(js_round(f64::NEG_INFINITY), f64::NEG_INFINITY);
}

/// One composition: `boxW`'s `T·S` (no basis, no angles) or `fbox`'s `basis·T·[Rx]·[Rz]·[Ry]·S`.
#[derive(Deserialize)]
struct MatCase {
    basis: Option<[f64; 16]>,
    t: [f64; 3],
    pitch: f64,
    lean: f64,
    yaw: f64,
    s: [f64; 3],
    m: [f64; 16],
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct MatFixture {
    spec_sha256: String,
    mats: Vec<MatCase>,
}

/// `_m.set(...)` from its sixteen arguments (row-major).
fn set(args: &[f64; 16]) -> Mat4 {
    Mat4::set([
        [args[0], args[1], args[2], args[3]],
        [args[4], args[5], args[6], args[7]],
        [args[8], args[9], args[10], args[11]],
        [args[12], args[13], args[14], args[15]],
    ])
}

#[test]
fn matrices_compose_as_three_r128() {
    let fx: MatFixture = fixture(MAT4_FIXTURE);
    assert_eq!(fx.spec_sha256, SPEC_SHA256);
    assert!(!fx.mats.is_empty());
    for (i, c) in fx.mats.iter().enumerate() {
        let [x, y, z] = c.t;
        let mut m = match &c.basis {
            Some(basis) => set(basis).multiply(&Mat4::make_translation(x, y, z)),
            None => Mat4::make_translation(x, y, z),
        };
        if c.pitch != 0.0 {
            m = m.multiply(&Mat4::make_rotation_x(c.pitch));
        }
        if c.lean != 0.0 {
            m = m.multiply(&Mat4::make_rotation_z(c.lean));
        }
        if c.yaw != 0.0 {
            m = m.multiply(&Mat4::make_rotation_y(c.yaw));
        }
        let [w, h, d] = c.s;
        m = m.multiply(&Mat4::make_scale(w, h, d));
        for (k, (got, want)) in m.elements().iter().zip(&c.m).enumerate() {
            assert!(close(*got, *want), "case {i} element {k}: {got} against {want}");
        }
    }
}

#[test]
fn the_identity_is_a_new_matrix4() {
    let m = Mat4::make_translation(1.0, 2.0, 3.0);
    assert_eq!(Mat4::IDENTITY.multiply(&m), m);
    assert_eq!(m.multiply(&Mat4::default()), m);
    assert_eq!(&m.elements()[12..15], &[1.0, 2.0, 3.0]);
}
