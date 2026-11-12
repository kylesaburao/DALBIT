//! The tower joints' closure values and its openings (brief 64 items 30.1 and 34.4).
//!
//! Each joint (`GALLERIES`: GalleryA NEEDLE, GalleryB SKY GATE, GalleryC GUST) gets three doored openings, each
//! centred on its `entrances` record. The exit before the bearing and the exit after it sit at the bearing less and
//! plus [`joint_exit_offset`]; the gallery sits on the bearing. The values are the doored exits'
//! (`seoul_stadium_entrances.py`, `seoul_stadium_dims.py`), read only, cited by line. The closure's transom is the
//! accepted drawing's (`docs/detail-notes/64/facade-3d.html` `doors.frame`, the director's call, brief 64 item 34.4).
//!
//! Units: archive metres and degrees; plan studs only through [`Frames`]. A point "at (t, r) on axis theta" is r
//! metres out along archive angle theta and t metres across it (CCW positive).

use geom::pymath::radians;
use seoul_core::Frames;
use seoul_core::consts::stadium::{
    BAY_DEG, EXIT_CLEAR, EXIT_COUNT, GALLERIES, GLAZING_R, GLAZING_T, Gallery, OPENING_FRAME, exit_deg,
};
use seoul_core::consts::wall::{PIER_SHOE_MARGIN, pier_r};

use crate::names::doors::exit_key;

/// `SLAB_TOP` (`seoul_stadium_dims.py:12`): the street and the audience floor meet at z 0.
pub const SLAB_TOP: f64 = 0.0;
/// `EXIT_HEAD` (`seoul_stadium_dims.py:43`): the doors' head.
pub const EXIT_HEAD: f64 = 3.6;
/// `JOINT_HEAD = CONCOURSE_CLEAR` (`seoul_stadium_dims.py:48`, `:30`): a joint's head, its head bar's top.
pub const JOINT_HEAD: f64 = 8.0;
/// `ANGLE_TOL` (`seoul_stadium_entrances.py:124`): degrees, an archive object on an axis.
pub const ANGLE_TOL: f64 = 1e-3;
/// `MULLION_W` (`seoul_stadium_entrances.py:128`): a slim mullion's face.
pub const MULLION_W: f64 = 0.08;
/// `PANE_T` (`:129`): glass.
pub const PANE_T: f64 = 0.03;
/// `LEAF_T` (`:130`): a sliding leaf's frame depth.
pub const LEAF_T: f64 = 0.08;
/// `LEAF_STILE` (`:131`): its stiles' width.
pub const LEAF_STILE: f64 = 0.08;
/// `LEAF_RAIL` (`:132`): its top and bottom rails' height.
pub const LEAF_RAIL: f64 = 0.12;
/// `LEAF_LAP` (`:133`): each leaf overlaps its neighbour by this when the pairs close.
pub const LEAF_LAP: f64 = 0.05;
/// `LEAVES_PER_SIDE` (`:134`): a pair of leaves each side, stacked on two tracks when parked.
pub const LEAVES_PER_SIDE: usize = 2;
/// `LEAF_STANDOFF` (`:135`): the outer track off the frame's inner face.
pub const LEAF_STANDOFF: f64 = 0.02;
/// `LEAF_GAP` (`:136`): between the two tracks.
pub const LEAF_GAP: f64 = 0.02;
/// `LEAF_SWEEP` (`:137`): the leaves clear the floor.
pub const LEAF_SWEEP: f64 = 0.01;
/// `TRACK_H` (`:138`): the head track the leaves hang from.
pub const TRACK_H: f64 = 0.12;
/// `THRESHOLD_PROUD` (`:139`): the brass threshold's top over the slab; the closure stands on it.
pub const THRESHOLD_PROUD: f64 = 0.01;
/// `SIGN_W` (`:150`): an exit's sign panel's width.
pub const SIGN_W: f64 = 1.6;
/// `SIGN_H` (`:150`): its height; a joint's exit hangs it under the head bar (`_joint_sign`).
pub const SIGN_H: f64 = 0.35;
/// `LENGTH_EPS` (`:179`).
pub const LENGTH_EPS: f64 = 1e-6;
/// The closure's transom bar at the door head: the accepted drawing's `doors.frame`, one opening frame (1 stud).
pub const CLOSURE_TRANSOM_H: f64 = OPENING_FRAME;
/// A quarter turn, degrees (`QUARTER_TURN`, `:120`).
pub const QUARTER_TURN: f64 = 90.0;
/// A full turn, degrees (`FULL_TURN`, `:120`).
pub const FULL_TURN: f64 = 360.0;

/// The frames' finish (`OAK`, `:108`).
pub const OAK: &str = "P:Oak";
/// The leaves', mullions' and tracks' finish (`FIN`, `:107`).
pub const FIN: &str = "P:Fin";
/// The closure's glass, panes and leaves alike (`GLASS`, `:107`): a placeholder for brief 65's black glass, which
/// waits on its Palette entry and its trial; this is the one place it changes.
pub const CLOSURE_GLASS: &str = "P:Glass";
/// A solid member's flags (`SOLID`, `:110`).
pub const SOLID: &str = "s";
/// Glass's flags (`GLAZED`, `:111`): structural, no shadow.
pub const GLAZED: &str = "sn";

/// `HALF_FACET` (`:143`), radians.
#[must_use]
pub fn half_facet() -> f64 {
    radians(BAY_DEG / 2.0)
}

/// `R_IN` (`:144`): the glazing's inner face, a vertex radius.
#[must_use]
pub fn r_in() -> f64 {
    GLAZING_R - GLAZING_T / 2.0
}

/// `R_OUT` (`:145`): its outer face, `FIN_R0`.
#[must_use]
pub fn r_out() -> f64 {
    GLAZING_R + GLAZING_T / 2.0
}

/// `INNER_APOTHEM` (`:146`): the inner face mid-facet, the circle the stacks stay inside.
#[must_use]
pub fn inner_apothem() -> f64 {
    r_in() * half_facet().cos()
}

/// `MULLION_INSET` (`:147`): a bay-line mullion stops this short of the outer chords.
#[must_use]
pub fn mullion_inset() -> f64 {
    MULLION_W / 2.0 * half_facet().tan()
}

/// `STACK_D` (`:406`): a parked stack's depth, outer face to inner.
#[must_use]
pub fn stack_d() -> f64 {
    // LEAVES_PER_SIDE is 2, so the casts are exact
    #[allow(clippy::cast_precision_loss)]
    let n = LEAVES_PER_SIDE as f64;
    n * LEAF_T + (n - 1.0) * LEAF_GAP
}

/// `JOINT_EXIT_OFFSET` (`seoul_stadium_dims.py:74`): a joint's exits stand this far either side of its bearing.
#[must_use]
pub fn joint_exit_offset() -> f64 {
    (exit_deg(2) - exit_deg(1)) / 2.0
}

/// Which posts an opening adds: an exit adds only its inner post, toward the gallery (its outer post is the joint's
/// end post); the gallery adds both.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Posts {
    /// The post on the CCW side (t > 0) only.
    Ccw,
    /// The post on the CW side (t < 0) only.
    Cw,
    /// Both.
    Both,
}

/// Where an exit opening's doors park. Its outer pier stands just past the joint's end post, through the glazing line,
/// so a stack on that side can't park at the glass.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ExitPark {
    /// Both stacks park toward the gallery, behind the infill glass, at the glazing's inner face, as the gallery's do.
    /// The pier side's leaves take the near stack and the gallery side's the far one, so on each track the two leaves
    /// keep their order as they slide, and every leaf closes at the glass (Q3-B), as the accepted drawing draws them.
    GlassLine,
    /// Both stacks park inside the outer piers' shoes, one each side, as the doored exits' do (`Spec.park`). Their
    /// leaves close about 6 studs inboard of the glass.
    PierShoe,
}

/// The exit openings' parking: the one switch between [`ExitPark::GlassLine`] and the fallback.
pub const EXIT_PARK: ExitPark = ExitPark::GlassLine;

/// One doored opening in a joint's closure.
#[derive(Clone, Debug, PartialEq)]
pub struct Opening {
    /// Its `entrances` record's key, its model's name and its leaves' Entrance (`Exit03`, `GalleryA`).
    pub key: String,
    /// Its axis, archive degrees.
    pub theta: f64,
    /// Its clear width (`EXIT_CLEAR`).
    pub clear: f64,
    /// Its door head (`EXIT_HEAD`).
    pub door_head: f64,
    /// The radius its parked stacks keep inside (`Spec.park`, metres): an exit's flanking outer piers' shoes under
    /// [`ExitPark::PierShoe`], as at the doored exits; none (infinite) otherwise, as at the Arrival.
    pub park: f64,
    /// The side both stacks park on (`Some(1)` CCW, `Some(-1)` CW), or `None` for a stack each side.
    pub one_side: Option<i8>,
    /// The posts it adds.
    pub posts: Posts,
    /// Whether the joint's exit sign panel hangs on its axis under the head bar (`_joint_sign`).
    pub signed: bool,
}

/// One joint's closure: its gallery, its number from 1 in `GALLERIES` order, and its openings CW to CCW (the exit
/// before the bearing, the gallery, the exit after it).
#[derive(Clone, Debug, PartialEq)]
pub struct Joint {
    /// The gallery.
    pub gallery: Gallery,
    /// Its place in `GALLERIES`, from 1.
    pub n: u32,
    /// The openings.
    pub openings: [Opening; 3],
}

/// The exit number on archive bearing `deg` (`EXITS`), if one stands there.
fn exit_at(deg: f64) -> Option<usize> {
    let deg = deg.rem_euclid(FULL_TURN);
    (1..=EXIT_COUNT).find(|&n| (exit_deg(n) - deg).abs() < ANGLE_TOL)
}

/// An exit's park radius (`_pier_shoe_inner`, `seoul_stadium_entrances.py:333`): the outer piers' shoes' inner face.
#[must_use]
pub fn exit_park(ctx: &Frames) -> f64 {
    (pier_r(ctx).0 - PIER_SHOE_MARGIN) / ctx.studs(1.0)
}

/// The three joints' closures, in `GALLERIES` order; `None` when a joint has no exit at either offset.
#[must_use]
pub fn joints(ctx: &Frames) -> Option<Vec<Joint>> {
    let off = joint_exit_offset();
    let exit = |deg: f64, posts: Posts| -> Option<Opening> {
        let toward_gallery = if posts == Posts::Ccw { 1 } else { -1 };
        let (park, one_side) = match EXIT_PARK {
            ExitPark::GlassLine => (f64::INFINITY, Some(toward_gallery)),
            ExitPark::PierShoe => (exit_park(ctx), None),
        };
        Some(Opening {
            key: exit_key(exit_at(deg)?),
            theta: deg,
            clear: EXIT_CLEAR,
            door_head: EXIT_HEAD,
            park,
            one_side,
            posts,
            signed: true,
        })
    };
    let mut out = Vec::new();
    for (i, g) in GALLERIES.iter().enumerate() {
        let gallery = Opening {
            key: g.key.to_owned(),
            theta: g.deg,
            clear: EXIT_CLEAR,
            door_head: EXIT_HEAD,
            park: f64::INFINITY,
            one_side: None,
            posts: Posts::Both,
            signed: false,
        };
        out.push(Joint {
            gallery: *g,
            n: u32::try_from(i + 1).ok()?,
            openings: [exit(g.deg - off, Posts::Ccw)?, gallery, exit(g.deg + off, Posts::Cw)?],
        });
    }
    Some(out)
}
