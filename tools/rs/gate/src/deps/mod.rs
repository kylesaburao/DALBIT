//! The require graph that decides which analyze results a change can move: what each require can reach
//! ([`requires`]), Rojo's sourcemap ([`sourcemap`]), Luau string constants ([`strings`]) and the graph with each
//! target's closure ([`graph`]).

pub mod graph;
pub mod requires;
pub mod sourcemap;
pub mod strings;
