//! The pool's stepping stones shaped as the Sky Garden's (brief 64 item 31.3.1), in place of the study's boxes
//! (`study::park::site::STONES`, html line 1197): each keeps its centre, its sizes, its height and its finish, and turns
//! about the vertical toward the route it lies on, as `SkyGarden.pool` turns each by its plan's yaw. The study's data
//! holds no yaw, so a stone's is the direction from the stone before it to the one after (the route's ends take their
//! one neighbour), folded to the nearest quarter turn (a stone is near square) and held within [`STONE_TURN`], so the
//! water between two stones stays what a step crosses (`tests/game_garden_walk.rs`).

use geom::Vec3;

use super::pieces::ParkBox;
use super::solids::Local;
use crate::names::Mat;
use crate::study::PieceTag;
use crate::study::park::site;

/// The most a stone turns off the study's axes, degrees: twice the Sky Garden's turn off its line
/// (`studio/context/skygarden_plan.py`'s `STONE_YAW`), enough to read as laid by hand with every gap of the chain
/// still within the garden plan's.
pub const STONE_TURN: f64 = 10.0;

/// The stones' boxes among `boxes`, in the study's draw order (the route's).
pub fn stone_boxes(boxes: &[ParkBox]) -> Vec<&ParkBox> {
    boxes.iter().filter(|b| b.site() == site::STONES).collect()
}

/// Each stone's turn about the vertical, radians from the study's x toward its z.
pub fn turns(stones: &[&ParkBox]) -> Vec<f64> {
    let quarter = std::f64::consts::FRAC_PI_2;
    let most = STONE_TURN.to_radians();
    (0..stones.len())
        .map(|i| {
            let (a, b) = (
                stones[i.saturating_sub(1)].centre(),
                stones[(i + 1).min(stones.len() - 1)].centre(),
            );
            let along = (b[2] - a[2]).atan2(b[0] - a[0]);
            // The nearest quarter turn's remainder, within half a quarter either way.
            let folded = along - (along / quarter).round() * quarter;
            folded.max(-most).min(most)
        })
        .collect()
}

/// The shaped stones, each with the study box it replaces and that box's material.
pub fn stones(boxes: &[ParkBox]) -> Vec<(Local, PieceTag, Mat)> {
    let all = stone_boxes(boxes);
    all.iter()
        .zip(turns(&all))
        .map(|(b, turn)| {
            let [x, y, z] = b.centre();
            let size = [b.hi[0] - b.lo[0], b.hi[2] - b.lo[2], b.hi[1] - b.lo[1]];
            (Local::turned(Vec3::new(x, y, z), turn, size), b.tag, b.mat)
        })
        .collect()
}
