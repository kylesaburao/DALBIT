//! The sky car's two bays (brief 68 items 77 to 80): MOONLIGHT's lobby, deck, brackets and pads on GUST's south face,
//! and the Sky Garden's ledge deck beyond SKY GATE's park guard. The package stands behind one switch, [`BAYS`]
//! (`docs/ops/rules.md` "Construction architecture" point 7): every change it makes to another package's element is
//! keyed to it here, so with it off the Towers hold none of it.
//!
//! **The spec** is the accepted bays page's model, part for part: [`table`] (`data/skycar_pieces.json`, made from
//! `docs/detail-notes/68/bays/bays.js` by `oracle/skycar_bays.js`). MOONLIGHT's pad set is U, under the overhang, its
//! lobby 36 tall; the Sky Garden's deck is the ledge deck (brief 68 items 77 to 80).
//!
//! - [`frame`]: each bay's page frame to the plan;
//! - [`keep`]: the keep-outs reserved first (GUST's roof posts and braces) and the cuts round them;
//! - [`parts`]: each page part as Roblox parts, their flags and layers;
//! - [`marks`] and [`values`]: what the runtime finds (the pads, the posts, the desk site, the pad lights, the stand
//!   boxes, the bar's tablet place) and the names it finds them by;
//! - [`build`]: the bays built, placed against every row made before them ([`bays`]).
//!
//! **The changes it keys in other packages:**
//!
//! - [`hall_cut`]: the hall's south balcony (`hall.balcony.S`), whose place the lobby takes, comes out after the hall
//!   is placed (`game::hall::hall`), so no other hall element moves; the facade's opening and its sub-mullion jambs stay
//!   as the lobby's bridge door.
//! - [`park_gate`]: the gate the Sky Garden deck opens in the park's guard toward GUST: `game::park` ships the guard's
//!   study pieces there as runs either side of the gate, and `game::garden_fit` stands no guard post in it. The study
//!   is not cut, so its closers, the park page and the updraft's inputs are as with the switch off.

pub mod build;
pub mod frame;
pub mod keep;
pub mod marks;
pub mod parts;
pub mod table;
pub mod values;

pub use build::{BaysInputs, BaysOut, bays};

use crate::Result;
use crate::game::hall::keys::{Group, HallKey, Sub};
use crate::game::junction::Switch;
use crate::game::junction::keys::Face;

/// The run's sky car switch: whether the towers run builds the bays. It acts only with the hall on (`game::hall::HALL`):
/// with the hall off there is no balcony to cut and no hall row to read.
pub const BAYS: Switch = Switch::On;

/// The hall element the bay replaces with `bays` on: the south balcony's (module doc); `None` with it off.
#[must_use]
pub fn hall_cut(bays: Switch) -> Option<HallKey> {
    bays.is_on().then_some(HallKey::Hall {
        group: Group::Balcony,
        sub: Some(Sub::Face(Face::S)),
    })
}

/// Why [`park_gate`] fails: a gate post with no stone block under it on the page.
pub const NO_GATE_BLOCK: &str = "the bays page draws no stone block under a gate post";

/// The side of the park the gate opens on: the guard on the study's +z line, toward GUST (the bays page's Sky Garden
/// frame, "z out toward GUST").
pub const GATE_SIDE: f64 = 1.0;

/// The gate in the park's guard toward GUST ([`GATE_SIDE`]): the x of its two posts' centres along the guard (the bays
/// table's `K.GATE`), the opening between them, and where its stone blocks under the posts begin, the kerb's ends.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ParkGate {
    /// The posts' x, west then east.
    pub x: [f64; 2],
    /// The gate's blocks' outer faces' x, west then east (the page's stone block under each post).
    pub kerb: [f64; 2],
}

impl ParkGate {
    /// Whether a guard on the study's z line `line` is the gated one.
    #[must_use]
    pub fn on_line(&self, line: f64) -> bool {
        line * GATE_SIDE > 0.0
    }

    /// Whether the span `lo` to `hi` along the guard reaches into the gate, posts included.
    #[must_use]
    pub fn meets(&self, lo: f64, hi: f64) -> bool {
        hi > self.x[0] && lo < self.x[1]
    }
}

/// The gate with `bays` on (module doc); `None` with it off.
pub fn park_gate(bays: Switch) -> Result<Option<ParkGate>> {
    if !bays.is_on() {
        return Ok(None);
    }
    let t = table::table()?;
    let x = t.k.gate;
    // Each post's block: the page's gate stone whose span holds the post's centre.
    let block = |at: f64| {
        t.sky_garden
            .parts
            .iter()
            .filter(|p| p.group == table::group::GATE && p.finish == table::Finish::TowerStone)
            .find_map(|p| match p.shape {
                table::Shape::Box { c, s } if (c[0] - at).abs() < s[0] / 2.0 => {
                    Some([c[0] - s[0] / 2.0, c[0] + s[0] / 2.0])
                }
                _ => None,
            })
            .ok_or(crate::FacadeError::SkyCar(NO_GATE_BLOCK))
    };
    Ok(Some(ParkGate {
        x,
        kerb: [block(x[0])?[0], block(x[1])?[1]],
    }))
}
