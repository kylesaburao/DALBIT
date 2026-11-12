//! Layer 4: the pieces that read every fill's tops through the `paved` and `lawn` keep-outs (package S6). Each is one
//! node because each is one seeded draw: [`ring_furniture`] (the ring's running seed), [`path_lamps`], [`groves`]
//! (one `random.Random(D["seed"])` stream, kept draw for draw: b5, 2026-11-12). [`kinds`] holds the piece kinds by name;
//! [`ground`] the grounds the lamps and groves test. Each writes its pieces through `fills::out::Out` (`Out::put` is the
//! placement rule: a candidate within its reach of an owner or block isn't placed).

pub mod ground;
pub mod groves;
pub mod kinds;
pub mod path_lamps;
pub mod ring_furniture;
