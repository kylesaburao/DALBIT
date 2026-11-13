//! GUST's house elevator hall at G (brief 66 step 4; `docs/detail-notes/66/move-plan.md` sections 4 F4 and 7). GUST
//! has no core bank of its own (the user, answer 10: "Retire it"): the house's six lifts are its one way up, and their
//! G elevator hall (the house's own core constructor's, built by the Build, not here) stands in its ground hall. The
//! ground level keeps that hall's place:
//! - [`HALL`]: the hall's box (its own walls included), its core door in the box's -x face and the clear landing in
//!   front of the door, in the tower's study frame (x, z; the origin on the tower's axis), gust-sky's numbers;
//! - [`shell`]: the core shell round the box, the house's core walls ([`LobbyValues::core_wall`]) a set
//!   (`Kit.Detail.COPLANAR_SET`) outside it, from the hall's floor to the collar's slab, open at the core door up to the
//!   door's head (the house floor's finish, `Kit.Detail.FINISH_T`, plus `Plan.DOOR_H`), laid square to the tower; and
//!   the volume the hall reserves as the `Lobby` stop's ([`StopVolume`]): the shell's outline and the landing, each
//!   convex, from the floor to the slab;
//! - [`arrival`]: where the walks in end, the landing's middle, and the core door's middle they go on to.
//!
//! The hall's pave runs on under the box and the landing: the house's walls stand on it.

use geom::Vec2;

use super::hall::SLAB_FOOT;
use super::stops::{LOBBY, StopRole, StopVolume};
use super::{Acc, Ctx, geo};
use crate::Result;
use crate::game::park::LobbyValues;
use crate::game::park::lobby::{Frame, Out, Shell};
use crate::lower::place::Placement;
use crate::names::{ElementId, Helper};
use crate::study::PieceTag;

/// The house hall's place in the tower's study frame (x, z): its box, its core door's span and its landing.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct HallPlace {
    /// The box's extent along x, its own walls included; the core door is in its face at `box_x[0]`.
    pub box_x: [f64; 2],
    /// The box's extent along z.
    pub box_z: [f64; 2],
    /// The core door's span along z.
    pub door_z: [f64; 2],
    /// The landing's extent along x, from its outer edge to the box's door face.
    pub landing_x: [f64; 2],
    /// The landing's extent along z.
    pub landing_z: [f64; 2],
}

/// GUST's house elevator hall (gust-sky's G elevator hall, through b6, 2026-11-12): the 36 x 48 box with its lobby's
/// middle on the axis, the house's 12-wide core door facing local -x (where the core bank's lobby mouth faced), and the
/// 12 x 12 landing in front of it.
pub const HALL: HallPlace = HallPlace {
    box_x: [-18.0, 18.0],
    box_z: [-24.0, 24.0],
    door_z: [-6.0, 6.0],
    landing_x: [-30.0, -18.0],
    landing_z: [-6.0, 6.0],
};

/// Half: a middle.
const HALF: f64 = 2.0;

/// The shell's outer extent in the study frame (x, z): the box grown by a set and the house's core wall.
pub fn shell_extent(hall: &HallPlace, v: &LobbyValues) -> ([f64; 2], [f64; 2]) {
    let d = v.set + v.core_wall;
    (
        [hall.box_x[0] - d, hall.box_x[1] + d],
        [hall.box_z[0] - d, hall.box_z[1] + d],
    )
}

/// The study frame's point `p` (x, z) in plan: the frame [`HALL`]'s numbers are in.
pub fn at(place: &Placement, p: [f64; 2]) -> Vec2 {
    geo::plan2(place, p)
}

/// The rectangle `x` by `z` of the study frame in plan, counter-clockwise.
fn rect(ctx: &Ctx, x: [f64; 2], z: [f64; 2]) -> Vec<Vec2> {
    let pts = [[x[0], z[0]], [x[1], z[0]], [x[1], z[1]], [x[0], z[1]]];
    geo::ccw(pts.iter().map(|p| at(ctx.place, *p)).collect())
}

/// Where the walks in end: the landing's middle (`stand`), and the core door's middle in the box's face (`door`), plan.
pub(crate) struct Arrival {
    /// The landing's middle.
    pub stand: Vec2,
    /// The core door's middle.
    pub door: Vec2,
}

/// The hall's [`Arrival`].
pub(crate) fn arrival(ctx: &Ctx) -> Arrival {
    let mid = |s: [f64; 2]| (s[0] + s[1]) / HALF;
    Arrival {
        stand: at(ctx.place, [mid(HALL.landing_x), mid(HALL.landing_z)]),
        door: at(ctx.place, [HALL.box_x[0], mid(HALL.door_z)]),
    }
}

/// The core shell round the hall's box into the element `id` (its rows' sources at the study's html line `site`), and
/// the hall's reserved volumes (module doc).
pub(crate) fn shell(ctx: &Ctx, acc: &mut Acc, id: ElementId, site: u32) -> Result<()> {
    let v = ctx.lobby;
    let (x, z) = shell_extent(&HALL, v);
    // The shell's frame: its u along the study's -x, so its front (`u[1]`, where the door is) is the box's -x face;
    // its v along the study's z.
    let frame = Frame {
        origin: at(ctx.place, [0.0, 0.0]).at_z(0.0),
        u: geo::dir2(ctx.place, [-1.0, 0.0]).at_z(0.0),
        v: geo::dir2(ctx.place, [0.0, 1.0]).at_z(0.0),
    };
    let source = PieceTag {
        builder: acc.builder,
        helper: Helper::Inline,
        site,
        call: 0,
    };
    let mut out = Out::new(frame, source);
    let door_top = v.finish_t + v.door_h;
    Shell::new([-x[1], -x[0]], z, [0.0, SLAB_FOOT], HALL.door_z, door_top).build(&mut out, v)?;
    for row in out.rows {
        let mut part = row.part;
        part.tag = acc.tag(Helper::Inline, site);
        acc.push(id, part, row.flags, row.name);
    }
    let shell = (StopRole::Shell, rect(ctx, x, z));
    let landing = (StopRole::Landing, rect(ctx, HALL.landing_x, HALL.landing_z));
    for (role, poly) in [shell, landing] {
        acc.g.stops.push(StopVolume {
            floor: LOBBY,
            role,
            poly,
            z: [0.0, SLAB_FOOT],
        });
    }
    Ok(())
}
