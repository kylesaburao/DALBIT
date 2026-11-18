//! The hall's Seats (`docs/detail-notes/66/hall-park.md` section 7): one invisible Seat for each of the table's
//! `seats`, on the piece it names (`on`, a bench or a cushion) in its element, as the garden's Seats are (`garden_fit`'s
//! [`SEAT`] flags and its invisible finish), in a layer of their own (`HallSeat`), since the cushions they lie in take
//! the table's `Seat` layer.
//!
//! A Seat's host is the one piece of its class in its element whose top holds the row's place (`frame::holds` within
//! the coplanar tolerance), and it takes the host's status. Its top is the row's place, its thickness
//! `Kit.Detail.SEAT_T` (the caller's), its footprint the host's share: the host's length over the Seats on it, by the
//! host's depth. Its sitter looks along the row's `facing`, which must be square to the host's sides; the table must
//! give it, and a Seat without one is an error ([`NO_FACING`]), never a guessed facing.
//!
//! [`SEAT`]: crate::game::garden_fit::SEAT

use geom::Vec3;

use super::frame::{axes, holds, piece_local};
use super::status::{Status, status};
use super::table::{HallTable, Piece, SeatRow};
use crate::game::park::solids::Local;
use crate::{FacadeError, Result};

/// Why [`seat`] fails: the table gives the Seat no facing.
pub const NO_FACING: &str = "a hall Seat whose row gives no facing";
/// Why [`seat`] fails: no one piece of its class in its element holds the Seat.
pub const NO_SEAT_HOST: &str = "a hall Seat that no one piece of its class holds";
/// Why [`seat`] fails: the facing is not square to its host's sides.
pub const NOT_SQUARE: &str = "a hall Seat's facing is not square to its host's sides";
/// Why [`seat`] fails: the Seat's place is not on its host's top.
pub const OFF_TOP: &str = "a hall Seat's place is not on its host's top";

/// The host's along and across sizes in the table's sizes.
const ALONG: usize = 0;
const ACROSS: usize = 2;
/// Up, in the table's sizes.
const UP: usize = 1;

/// One Seat to make: its row in the table and its part in J's frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SeatPart {
    /// Its row in [`HallTable::seats`].
    pub row: usize,
    /// Its host's row in [`HallTable::pieces`].
    pub host: usize,
    /// Its part, J's frame.
    pub local: Local,
}

/// The host of the Seat `s`: its row in `t`'s pieces.
pub fn seat_host(t: &HallTable, s: &SeatRow, tol: f64) -> Result<usize> {
    let at = point(s.at);
    let mut hosts = t
        .pieces
        .iter()
        .enumerate()
        .filter(|(_, p)| p.key == s.key && p.class == s.on && holds(&piece_local(p), at, tol));
    match (hosts.next(), hosts.next()) {
        (Some((row, _)), None) => Ok(row),
        _ => Err(FacadeError::Junction(NO_SEAT_HOST)),
    }
}

/// Every Seat whose host is built, `seat_t` thick, in the table's order (module doc).
pub fn seats(t: &HallTable, seat_t: f64, tol: f64) -> Result<Vec<SeatPart>> {
    let hosts = t
        .seats
        .iter()
        .map(|s| seat_host(t, s, tol))
        .collect::<Result<Vec<_>>>()?;
    let mut out = Vec::new();
    for (row, (s, &host)) in t.seats.iter().zip(&hosts).enumerate() {
        let piece = &t.pieces[host];
        match status(piece.class, piece.key) {
            Status::Built(_) => {}
            Status::NotYet => continue,
            Status::Junction | Status::RuntimeOwned => return Err(FacadeError::Junction(NO_SEAT_HOST)),
        }
        let on_host = hosts.iter().filter(|h| **h == host).count();
        out.push(SeatPart {
            row,
            host,
            local: seat(s, piece, on_host, seat_t, tol)?,
        });
    }
    Ok(out)
}

/// The Seat `s` on `host`, one of `on_host` Seats there, `seat_t` thick (module doc).
pub fn seat(s: &SeatRow, host: &Piece, on_host: usize, seat_t: f64, tol: f64) -> Result<Local> {
    let facing = s.facing.ok_or(FacadeError::Junction(NO_FACING))?;
    let top = host.centre[UP] + host.size[UP] / 2.0;
    if (s.at[UP] - top).abs() > tol {
        return Err(FacadeError::Junction(OFF_TOP));
    }
    let (sin, cos) = facing.to_radians().sin_cos();
    let look = Vec3::new(cos, 0.0, sin);
    let [along, _, _] = axes(host);
    // `on_host` counts this Seat, so it is at least 1.
    let share = host.size[ALONG] / on_host as f64;
    let depth = host.size[ACROSS];
    // The Seat's size across its look, along it, and up.
    let cross = along.dot(look).abs();
    let size = if (cross - 1.0).abs() <= tol {
        [depth, share, seat_t]
    } else if cross <= tol {
        [share, depth, seat_t]
    } else {
        return Err(FacadeError::Junction(NOT_SQUARE));
    };
    Ok(Local::facing(point(s.at) - Vec3::Y * (seat_t / 2.0), look, size))
}

/// A point of the table.
fn point([x, y, z]: [f64; 3]) -> Vec3 {
    Vec3::new(x, y, z)
}
