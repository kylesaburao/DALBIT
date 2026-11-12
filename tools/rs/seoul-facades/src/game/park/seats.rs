//! The benches' Seats (the plan's section 6 item 4): the study draws each bench as an oak seat board on dark legs
//! (html line 1217); the game seats a sitter every [`ParkValues::seat_pitch`] along it, as today's Sky Garden benches do
//! (`studio/context/SkyGarden.luau`'s `bench`): `floor(length / pitch)` invisible Seats of equal width, each
//! [`ParkValues::seat_t`] thick with its top on the board's top, across the board's whole depth. The study board keeps
//! its place and size.
//!
//! A Seat faces the way its sitter looks (its `v`, the part's look vector). The garden plan gives the facings
//! (`studio/context/skygarden_plan.py`, `BENCHES`): the deck's benches, long along plan y, face west (plan -x), out over
//! the deck's guard; the garden walk's, long along plan x, face south (plan -y), across the pool. The study lays plan
//! x on its -z and plan y on its -x (`gZ`, `gX`), so a board long along the study's x faces +z and one long along its z
//! faces +x.

use super::ParkValues;
use super::pieces::{ParkBox, facing_row, tag};
use crate::Result;
use crate::game::ceiling::finish;
use crate::game::{GameRow, RowFlags};
use crate::lower::Placement;
use crate::names::Mat;
use crate::study::park::site;

/// The Seats' finish: invisible (today's bench Seats, `Kit.Palette.Invisible`).
pub const SEAT_FINISH: &str = "P:Invisible";
/// The material of a bench's seat board (html line 1217: oak, its legs dark).
const BOARD: Mat = Mat::Oak;
/// A Seat: players sit on it and stand on it; invisible, it casts no shadow.
const SEAT_FLAGS: RowFlags = RowFlags {
    collide: true,
    seat: true,
    shadow: false,
};

/// The Seats on every bench board among `boxes`.
pub fn seats(place: &Placement, boxes: &[ParkBox], v: &ParkValues) -> Result<Vec<GameRow>> {
    let fin = finish(SEAT_FINISH)?;
    let mut out = Vec::new();
    for b in boxes.iter().filter(|b| b.site() == site::BENCHES && b.mat == BOARD) {
        let (dx, dz) = (b.hi[0] - b.lo[0], b.hi[2] - b.lo[2]);
        // Long along x: seats step along x and face +z; long along z: they step along z and face +x.
        let along_x = dx >= dz;
        let (len, depth) = if along_x { (dx, dz) } else { (dz, dx) };
        let facing = if along_x { [0.0, 0.0, 1.0] } else { [1.0, 0.0, 0.0] };
        let n = (len / v.seat_pitch).floor().max(1.0);
        let step = len / n;
        let mid = b.centre();
        let y = b.top() - v.seat_t / 2.0;
        for k in 0..n as usize {
            let at = (k as f64 + 0.5) * step;
            let centre = if along_x {
                [b.lo[0] + at, y, mid[2]]
            } else {
                [mid[0], y, b.lo[2] + at]
            };
            let part = facing_row(
                place,
                centre,
                facing,
                [step, depth, v.seat_t],
                fin.clone(),
                tag(site::BENCHES, out.len()),
            );
            out.push(GameRow {
                part,
                flags: SEAT_FLAGS,
                name: None,
            });
        }
    }
    Ok(out)
}
