//! Ports `buildGate` (html lines 1026 to 1153): SKY GATE's deep frames, its legs, lintel, six terraces and seal; it calls
//! `buildPark` ([`super::park`]). The study's `T.meshes.push(ceilingArt())` (line 1129) adds a mesh outside the sink's
//! boxes, triangles and blobs and draws nothing from the sequence, so the port leaves the painting to
//! [`super::ceiling::ceiling_art`]'s caller.
//!
//! The port keeps the study's order of drawing calls and every `rnd()` draw in place, so the pieces land in the
//! study's order under each material and the seed ends where the study's does. Before each drawing call it sets the
//! tag cursor's builder and its site, the call's html line ([`at`]); setting the builder each time also takes it back
//! from the park and the ceiling once they return.
//!
//! - `segs`: the outlines A and Bp and the four segments' table (lines 1028 to 1034).
//! - `segment`: one segment (lines 1036 to 1040 and 1126): its glass, its faces and its band.
//! - `terrace`: an opening's inner face (lines 1042 to 1089): the mullions and the sky terraces.
//! - `furniture`: a terrace's tables, stools, umbrellas and pergola (lines 1058 to 1072).
//! - `lift_stop`: each terrace's lift stop (lines 1074 to 1086).
//! - `frames`: the other faces (lines 1090 to 1124): the corner masses and leg ends, the frames with their tteulsal,
//!   double frames, infill, hanji, blanks and loggias, the plant louvres, the band's brackets and the planter.
//! - `lintel`: lines 1130 to 1151: the lintel, its glass and light lines, its band, soffit, screens and brackets, the
//!   collar and the seal.
//! - `sites`: the html line of each drawing call, for the pieces' tags.
//!
//! The study's `T.accent = 'brass'` (line 1027) is only ever set, never read by the geometry, so the port leaves it
//! out.

mod frames;
mod furniture;
mod lift_stop;
mod lintel;
mod segment;
mod segs;
pub mod sites;
mod terrace;

pub use sites::lift_stop::PORTAL as LIFT_STOP_PORTAL;

use super::Tower;
use super::fbox::fbox;
use super::park::build_park;
use super::poly::Edge;
use super::rng::Lcg;
use super::site::{SiteData, StadiumBay};
use crate::Result;
use crate::names::{Builder, Mat};

/// The halving divisor of the study's centres and half-widths (`/ 2`).
const HALVE: f64 = 2.0;
/// No turn: `fbox`'s yaw, lean and pitch, which SKY GATE's calls leave out (falsy in the study, so skipped).
const NO_TURN: f64 = 0.0;

/// `buildGate(T)`: SKY GATE and its park into `t`, drawing from `rng` (SKY GATE's start seed), its collar stopping at
/// the stadium on its site from `data` (the study's `SITES` and `STADIUM`). Returns the collar's bay (`T.collarBay`).
pub fn build_gate(t: &mut Tower, rng: &mut Lcg, data: &SiteData) -> Result<StadiumBay> {
    build_gate_segments(t, rng)?;
    build_park(t, rng)?;
    lintel::build(t, rng, data)
}

/// The part of `buildGate` before it calls `buildPark` (html lines 1027 to 1127): the four segments' glass, faces,
/// terraces and bands. Each material's first pieces in a whole build are these, in this order.
pub fn build_gate_segments(t: &mut Tower, rng: &mut Lcg) -> Result<()> {
    let outlines = segs::Outlines::new();
    for (si, (spec, poly)) in segs::SEGS.iter().zip(&outlines.segs).enumerate() {
        segment::build(t, rng, si, spec, poly)?;
    }
    Ok(())
}

/// Sets the tag cursor to SKY GATE's call at html line `site`, for the drawing call that follows.
fn at(t: &mut Tower, site: u32) {
    t.cursor.builder = Some(Builder::Gate);
    t.cursor.site = site;
}

/// `fbox(T, mat, f, u, y, d, w, h, t)` with no turn, at html line `site`: `pos` is (u, y, d) and `size` (w, h, t).
fn face_box(t: &mut Tower, site: u32, mat: Mat, f: &Edge, pos: [f64; 3], size: [f64; 3]) -> Result<()> {
    at(t, site);
    let ([u, y, d], [w, h, th]) = (pos, size);
    fbox(t, mat, f, u, y, d, w, h, th, NO_TURN, NO_TURN, NO_TURN)
}
