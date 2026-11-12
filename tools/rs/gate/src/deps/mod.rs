//! The require graph that decides which analyze results a change can move: what each require can reach
//! ([`requires`]), Rojo's sourcemap ([`sourcemap`]), Luau string constants ([`strings`]), the graph with each
//! target's closure ([`graph`]), the names a file can look an instance up by ([`names`]) and the part of the
//! sourcemap a target's analysis can read ([`view`]).

pub mod graph;
pub mod names;
pub mod requires;
pub mod sourcemap;
pub mod strings;
pub mod view;
