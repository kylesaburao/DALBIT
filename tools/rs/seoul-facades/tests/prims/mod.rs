//! The primitives' oracle fixture (`tests/fixtures/prims_ref.json`, from `oracle/prims_ref.js`), read for the
//! `prims_ref` and `prims_site` tests, with their comparisons: numbers within [`TOL`], an infinity exactly.
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use std::collections::BTreeMap;
use std::path::Path;

use seoul_facades::SPEC_SHA256;
use seoul_facades::study::poly::{EdgeTag, Poly};
use serde::Deserialize;
use serde_json::Value;

use super::support::{self, TOL};

/// The fixture.
pub const FIXTURE: &str = "prims_ref.json";

/// Whether `got` is within the parity bound ([`TOL`]) of `want`.
pub fn close(got: f64, want: f64) -> bool {
    (got - want).abs() <= TOL
}

/// A number the fixture writes as null when infinite: `sign` says which infinity.
pub fn inf_or(v: Option<f64>, sign: f64) -> f64 {
    v.unwrap_or(sign * f64::INFINITY)
}

/// Whether `got` equals an infinite `want`, or is within [`TOL`] of a finite one.
pub fn close_inf(got: f64, want: f64) -> bool {
    if want.is_infinite() {
        got == want
    } else {
        close(got, want)
    }
}

/// Whether `got` and `want` have the same length and each pair is within [`TOL`].
pub fn all_close(got: &[f64], want: &[f64]) -> bool {
    got.len() == want.len() && got.iter().zip(want).all(|(g, w)| close(*g, *w))
}

#[derive(Deserialize)]
pub struct PolyJs {
    pub pts: Vec<[f64; 2]>,
    pub tags: Vec<String>,
}

pub fn tag_of(letter: &str) -> EdgeTag {
    [
        EdgeTag::Main,
        EdgeTag::Chamfer,
        EdgeTag::Inner,
        EdgeTag::Return,
        EdgeTag::Open,
    ]
    .into_iter()
    .find(|t| t.letter().to_string() == letter)
    .unwrap_or_else(|| panic!("tag {letter}"))
}

impl PolyJs {
    pub fn poly(&self) -> Poly {
        Poly {
            pts: self.pts.clone(),
            tags: self.tags.iter().map(|t| tag_of(t)).collect(),
        }
    }
}

#[derive(Deserialize)]
pub struct OptJs {
    pub uv: Option<f64>,
    pub caps: Option<bool>,
}

#[derive(Deserialize)]
pub struct PieceJs {
    pub k: String,
    pub mat: String,
    pub h: String,
    pub m: Option<Vec<f64>>,
    pub v: Option<Vec<f64>>,
    pub p: Option<Vec<f64>>,
    pub n: Option<Vec<f64>>,
    pub uv: Option<Vec<f64>>,
}

#[derive(Deserialize)]
pub struct KeysJs {
    pub boxes: Vec<String>,
    pub tris: Vec<String>,
    pub blobs: Vec<String>,
}

#[derive(Deserialize)]
pub struct Case {
    #[serde(rename = "fn")]
    pub func: String,
    pub mat: Option<String>,
    pub edge: Option<usize>,
    #[serde(default)]
    pub a: Vec<f64>,
    pub q: Option<[[f64; 3]; 4]>,
    pub uvs: Option<[[f64; 2]; 4]>,
    pub pb: Option<String>,
    pub pt: Option<String>,
    pub poly: Option<String>,
    pub above: Option<String>,
    pub opt: Option<OptJs>,
    pub prof: Option<Vec<Value>>,
    pub ys: Option<Vec<f64>>,
    pub key: Option<String>,
    pub pieces: Vec<PieceJs>,
    pub seed: u32,
    pub count: usize,
    pub keys: KeysJs,
}

#[derive(Deserialize)]
pub struct ProfCase {
    pub prof: Vec<Value>,
    pub at: Vec<(f64, [[f64; 2]; 4])>,
}

#[derive(Deserialize)]
pub struct ClipCase {
    pub h: [f64; 4],
    pub out: PolyJs,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct EnvCase {
    pub p: [f64; 2],
    pub roof_in: bool,
    pub roof_s: f64,
    pub env_top: Option<f64>,
    pub hits: [bool; 3],
}

#[derive(Deserialize)]
pub struct SitePt {
    pub q: [f64; 2],
    pub plan: [f64; 2],
    pub local: [f64; 2],
    pub top: Option<f64>,
    pub hits: bool,
}

#[derive(Deserialize)]
pub struct SiteCase {
    pub key: String,
    pub pts: Vec<SitePt>,
}

#[derive(Deserialize)]
pub struct BayCase {
    pub key: String,
    pub i: usize,
    pub n: f64,
    pub j0: f64,
    pub j1: f64,
    pub ja: f64,
    pub jb: f64,
    pub h0: Option<f64>,
    pub h1: Option<f64>,
    pub ur0: f64,
    pub ur1: f64,
    pub r0: f64,
    pub r1: f64,
    pub ring: PolyJs,
    pub o: PolyJs,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Fixture {
    pub spec_sha256: String,
    pub seed_start: u32,
    pub polys: BTreeMap<String, PolyJs>,
    pub profiles: Vec<ProfCase>,
    pub clips: Vec<ClipCase>,
    pub env: Vec<EnvCase>,
    pub sites: Vec<SiteCase>,
    pub bays: Vec<BayCase>,
    pub cases: Vec<Case>,
}

pub fn fixture() -> Fixture {
    let path = Path::new(support::FIXTURES).join(FIXTURE);
    let fx: Fixture = serde_json::from_value(support::read_json(&path)).unwrap();
    assert_eq!(fx.spec_sha256, SPEC_SHA256);
    fx
}
