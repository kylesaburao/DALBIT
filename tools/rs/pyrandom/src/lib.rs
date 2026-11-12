//! CPython 3.9's `random.Random`, reproduced exactly, so a Rust plan generator draws the same seeded values as the
//! Python one it replaces and seeded parts don't move (brief 62, the director's answer 2).
//!
//! The reference is CPython 3.9's `Lib/random.py` and `Modules/_randommodule.c`; the parity tests hold its draws
//! as a committed snapshot (`tests/fixtures/programs.tsv`). [`Random`] carries:
//! - seeding from an int ([`Random::new`], [`Random::seed`]): MT19937's `init_by_array` over the 32-bit words of
//!   `abs(seed)`, least significant first (seed 0 gives the key `[0]`);
//! - seeding from a str ([`Random::new_str`], [`Random::seed_str`]), 3.9's default version 2: the int
//!   `int.from_bytes(s.encode() + sha512(s.encode()).digest(), 'big')`, then seeded as an int;
//! - [`Random::random`] (53 bits from two words), [`Random::getrandbits`] and [`Random::randbelow`]
//!   (`_randbelow_with_getrandbits`);
//! - the methods the plan generators in `studio/context/*.py` call: [`Random::uniform`], [`Random::randrange`] and
//!   [`Random::randrange_below`] (its one-argument form), [`Random::randint`], [`Random::choice`], and
//!   [`Random::sample`] with [`Random::sample_indices`] (`sample(range(n), k)`), with 3.9's two strategies.
//!
//! Each method draws the same words in the same order as its Python namesake and checks its arguments the same way,
//! before drawing; the refusals are [`Error`]s, with CPython's messages where CPython raises the same refusal. Not
//! carried: bytes, bytearray and float seeds, version-1 seeding, the `counts` argument of `sample`, `shuffle`,
//! `choices` and the distributions.
//! Integers are i64 arguments (Python's are unbounded); int seeds are i128.

mod error;
mod mt;
mod random;
mod sample;
mod seed;

pub use error::Error;
pub use random::{GETRANDBITS_MAX, Random};
