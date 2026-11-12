//! Layer 4: the pieces that read every fill's tops through the `paved` and `lawn` keep-outs (package S6). Each is one
//! node because each is one seeded draw: [`ring_furniture`] (the ring's running seed), [`path_lamps`], [`groves`]
//! (one `random.Random(D["seed"])` stream, kept draw for draw: b5, 2026-11-12). [`put`] holds the piece kinds and the
//! placement rule they share with the yard's bollards and lamps; [`ground`] the grounds the lamps and groves test.

pub mod ground;
pub mod groves;
pub mod path_lamps;
pub mod put;
pub mod ring_furniture;

/// `frange(a, b, step)` (`seoul_landscape_geom.py:552`): a, a + step, ... up to b and a hair.
#[must_use]
pub fn frange(a: f64, b: f64, step: f64) -> Vec<f64> {
    let mut out = Vec::new();
    let mut x = a;
    while x <= b + 1e-9 {
        out.push(x);
        x += step;
    }
    out
}
