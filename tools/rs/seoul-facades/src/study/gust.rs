//! Ports `buildGust` (html lines 750 to 864): GUST's four turned blocks under stone eaves, bronze blades leaning one
//! way then the other, its junction storey and seal (wave 1, package F4).
//!
//! The port keeps the study's order of drawing calls and every `rnd()` draw in place, so the pieces land in the
//! study's order under each material and the seed ends where the study's does. Before each drawing call it sets the
//! tag cursor's site to that call's html line (`at`); the builder is set once, at the start.
//!
//! - `blocks`: the junction head `JT` and the four blocks' table (lines 752 to 759) and each block's levels (line
//!   763).
//! - `block`: one block's build (lines 761 to 833): its slab, glass, tiers, plant louvres, crown, band, brackets and
//!   terrace trees.
//! - `tier`: one tier's eave rings and faces (lines 767 to 812): corner screens, piers, the core panel or loggia, the
//!   occasional bay and the leaning blades.
//! - `junction`: the junction storey and its roof (lines 835 to 859), the collar and the seal (860 to 862).
//! - `sites`: the html line of each drawing call, for the pieces' tags.
//!
//! The study's `T.accent = 'titan'` (line 751) is only ever set, never read by the geometry, so the port leaves it
//! out.

mod block;
mod blocks;
mod junction;
pub mod sites;
mod tier;

use super::Tower;
use super::fbox::fbox;
use super::poly::{Edge, Offset, offset};
use super::prism::PrismOpt;
use super::rng::Lcg;
use super::site::{SiteData, StadiumBay};
use crate::Result;
use crate::names::{Builder, Mat};

/// The turn of the block the junction storey stands on, degrees (html line 756, `B[2].rot`): the study's frame is J's
/// table frame turned by it (`rot2([x, z], rot)`, html line 80; `game::junction::frame`).
pub const JUNCTION_TURN_DEG: f64 = blocks::BLOCKS[blocks::JUNCTION_UNDER].rot;
/// Bearing of the first block above the junction, in the study frame.
pub const UPPER_TURN_DEG: f64 = blocks::BLOCKS[blocks::JUNCTION_UNDER + 1].rot;
/// The halving divisor of the study's centres and half-widths (`/ 2`).
const HALVE: f64 = 2.0;
/// The corner-lift length of the tiers' and the junction roof's eave rings (html lines 770, 771, 840 and 841).
const EAVE_LIFT_LEN: f64 = 80.0;
/// No turn: `fbox`'s yaw, lean or pitch left out (falsy in the study, so its factor is skipped).
const NO_TURN: f64 = 0.0;
/// A solid prism: no texture coordinates, both caps (the study's `prism` with no `opt`).
const SOLID: PrismOpt = PrismOpt { uv: None, caps: true };

/// `buildGust(T)`: GUST into `t`, drawing from `rng` (GUST's start seed), its collar stopping at the stadium as
/// `data` (the study's `SITES` and `STADIUM`) places it. Returns the collar's stadium bay (the study's `T.collarBay`).
pub fn build_gust(t: &mut Tower, rng: &mut Lcg, data: &SiteData) -> Result<StadiumBay> {
    t.cursor.set_builder(Builder::Gust);
    let blocks = blocks::plan();
    let junction = offset(
        &blocks[blocks::JUNCTION_UNDER].poly,
        Offset::Uniform(blocks::JUNCTION_INSET),
    );
    for k in 0..blocks.len() {
        block::build(t, rng, &blocks, &junction, k)?;
    }
    junction::build(t, rng, data, &blocks, &junction)
}

/// Sets the tag cursor's site to `site`, the html line of the drawing call that follows.
fn at(t: &mut Tower, site: u32) {
    t.cursor.set_site(site);
}

/// `fbox(T, mat, f, u, y, d, w, h, t)` with no turn: a box on `f` centred at `c` (along, up, out) and sized `s` (along,
/// up, deep).
fn face_box(t: &mut Tower, mat: Mat, f: &Edge, c: [f64; 3], s: [f64; 3]) -> Result<()> {
    turned_box(t, mat, f, c, s, [NO_TURN; 3])
}

/// `fbox(T, mat, f, u, y, d, w, h, t, yaw, lean, pitch)`: [`face_box`] turned by `turn` (yaw, lean, pitch).
fn turned_box(t: &mut Tower, mat: Mat, f: &Edge, c: [f64; 3], s: [f64; 3], turn: [f64; 3]) -> Result<()> {
    let ([u, y, d], [w, h, th], [yaw, lean, pitch]) = (c, s, turn);
    fbox(t, mat, f, u, y, d, w, h, th, yaw, lean, pitch)
}
