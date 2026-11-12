//! The Seoul plan's Below section, node by node on its committed pages (`studio/context/SeoulPlanBelow*.luau`, written
//! by the frozen Python until a Rust Below section replaces it).
//!
//! Today one node, `seoul.below.service_lift.Needle` ([`node::run`], brief 64 item 34.5): NEEDLE's service lift A
//! moves east until its shaft and landing stand `CLEAR_PRIMARY` behind the inner face of the north tower door
//! ([`rule`], reading the doors through [`doors::needle_doors`]). The shaft, landing, door and leaves translate; the B1
//! lobby shortens from its shaft end, rebuilt through the port of the kit's room shell ([`shell`]); passage A,
//! Gallery A's opening and the raft slots stay. The tables that name the lift move with its rows ([`tables`]), the
//! pages keep their committed paging ([`pages`]), and the heads Below owns are published for the Towers ([`fact`]).

pub mod block;
pub mod doors;
pub mod error;
pub mod fact;
pub mod house;
pub mod names;
pub mod node;
pub mod pages;
pub mod passage;
pub mod place;
pub mod rule;
pub mod shell;
pub mod tables;

pub use error::{BelowError, Result};
