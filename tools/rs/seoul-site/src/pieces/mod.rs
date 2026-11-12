//! Layer 4: the pieces that read every fill's tops through the `paved` and `lawn` keep-outs (package S6). Each is one
//! node because each is one seeded draw: [`ring_furniture`] (the ring's running seed), [`path_lamps`], [`groves`]
//! (one `random.Random(D["seed"])` stream, kept draw for draw: b5, 2026-11-12).

pub mod groves;
pub mod path_lamps;
pub mod ring_furniture;
