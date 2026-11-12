//! The Seoul plan's Below section, node by node on its committed pages (`studio/context/SeoulPlanBelow*.luau`, written
//! by the frozen Python until a Rust Below section replaces it).
//!
//! Today one node, `seoul.below.service_lift.<Tower>` ([`node::run`], brief 64 item 34.5): each tower's service lift
//! is placed by the rule's rungs ([`rule`]) clear of its hall's keep-outs (b6's towers fact, read through
//! [`doors::read`]): kept (R0), slid along its axis into its lobby (R1), or re-placed by (dx, dy) with its B1 lobby and
//! passage fitted there ([`fit`], against the Below blocks of [`keep`]) and its place published as a [`place::Place`]
//! (R2). The lift's rows move with it ([`block`]), an R1 lobby is rebuilt through the port of the kit's room shell
//! ([`shell`]), the tables that name the lift move with its rows ([`tables`], the raft slots in [`slots`]), the pages
//! keep their committed paging ([`pages`]), and the heads Below owns are published for the Towers ([`fact`]).

pub mod block;
pub mod doors;
pub mod error;
pub mod fact;
pub mod fit;
pub mod geo;
pub mod house;
pub mod keep;
pub mod names;
pub mod node;
pub mod pages;
pub mod passage;
pub mod place;
pub mod rule;
pub mod shell;
pub mod slots;
pub mod tables;

pub use error::{BelowError, Result};
