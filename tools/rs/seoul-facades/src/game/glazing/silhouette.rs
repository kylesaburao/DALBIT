//! W3: a partition or a piece of furniture as a dark silhouette in about a third of the lit rooms, standing in the
//! free depth between the glass's back face and the lit panel, so a room reads as a space and not a flat card.
//!
//! Measured behind the glass plane: the glass is [`PANEL_DEPTH`] thick, a piece's front is [`FRONT_CLEAR`] behind its
//! back face, and its rear stops the coplanar set short of the lit panel's front ([`ROOM_SET`]). A piece stands on its
//! room's foot inside the lit rectangle, keeps [`SIDE`] inside the rectangle's ends, [`CORNER`] inside its face's
//! ends and [`HEAD`] under its face's top. Which rooms, which
//! kind, where and how big come from the room's own draws ([`seed`]). A room with no row (under the part limit, or in
//! a stop's volume) gets none.

use seoul_core::finishes::FinishKey;

use super::pieces::HALF;
use super::seed::{Use, between, generator};
use super::sink::{Item, Sink};
use super::walk::{CORNER, Face, HEAD};
use crate::game::rooms::ROOM_SET;
use crate::lower::limits::{MIN_THICKNESS, PANEL_DEPTH};
use crate::study::rng::Lcg;
use crate::study::rooms::RoomGrid;
use crate::study::rooms::faces::{RoomRect, face_rooms};

/// The share of rooms with a silhouette (the detail plan's section 2, W3: "about a third").
pub const CHANCE: f64 = 1.0 / 3.0;
/// A piece's front behind the glass's back face, studs.
pub const FRONT_CLEAR: f64 = 0.25;
/// A piece's distance inside its lit rectangle's ends, studs.
const SIDE: f64 = 0.3;
/// The smallest lit rectangle (width and height, studs) that takes a piece.
const MIN_ROOM: f64 = 3.0;
/// The share of pieces that are partitions; the rest are furniture.
const PARTITION_SHARE: f64 = 0.4;
/// A partition's width along the face, studs.
const PARTITION_W: f64 = 0.5;
/// Where a partition stands along its room, as shares of the room's width.
const PARTITION_AT: [f64; 2] = [0.2, 0.8];
/// A piece of furniture's width and height, as shares of its room's.
const FURNITURE_W: [f64; 2] = [0.25, 0.55];
const FURNITURE_H: [f64; 2] = [0.3, 0.55];
/// A piece of furniture's depth, studs: it stands against the lit panel.
const FURNITURE_D: f64 = 1.4;

/// A piece's extents in its face's frame: along the face, in height, and in depth behind the glass plane.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Piece {
    /// From and to along the bottom edge.
    pub s: [f64; 2],
    /// Bottom and top.
    pub y: [f64; 2],
    /// Front and rear behind the glass plane.
    pub d: [f64; 2],
}

/// The free depth behind the glass plane a piece may stand in: its front and rear, with the coplanar set `set`.
pub fn free_depth(set: f64) -> [f64; 2] {
    [PANEL_DEPTH + FRONT_CLEAR, ROOM_SET - set]
}

/// The piece `rng` draws for `room` on a face `len` long with its top at `top`, or `None` for a room too small or
/// too near a face's end.
pub fn piece(rng: &mut Lcg, room: &RoomRect, len: f64, top: f64, set: f64) -> Option<Piece> {
    let room_top = room.y[1].min(top - HEAD);
    let (width, height) = (room.s[1] - room.s[0], room_top - room.y[0]);
    if width < MIN_ROOM || height < MIN_ROOM {
        return None;
    }
    let [front, rear] = free_depth(set);
    let partition = rng.rnd() < PARTITION_SHARE;
    let (s, y, d) = if partition {
        let at = room.s[0] + width * between(rng, PARTITION_AT[0], PARTITION_AT[1]);
        (
            [at - PARTITION_W / HALF, at + PARTITION_W / HALF],
            [room.y[0], room_top],
            [front, rear],
        )
    } else {
        let wide = width * between(rng, FURNITURE_W[0], FURNITURE_W[1]);
        let high = height * between(rng, FURNITURE_H[0], FURNITURE_H[1]);
        let from = between(rng, room.s[0] + SIDE, room.s[1] - SIDE - wide);
        (
            [from, from + wide],
            [room.y[0], room.y[0] + high],
            [rear - FURNITURE_D, rear],
        )
    };
    (s[0] >= CORNER && s[1] <= len - CORNER).then_some(Piece { s, y, d })
}

/// The silhouettes of `face`'s rooms, in `finish`.
pub fn silhouettes(sink: &mut Sink<'_>, face: &Face<'_>, grids: &[RoomGrid; 3], finish: &FinishKey) {
    let set = sink.inputs.coplanar.set;
    for (i, room) in (0u32..).zip(face_rooms(face.face, grids)) {
        if !has_row(sink, face, &room) {
            continue;
        }
        let side = u32::try_from(face.side).unwrap_or(u32::MAX);
        let mut rng = generator(Use::Silhouette, &face.tag, [side, i]);
        if rng.rnd() >= CHANCE {
            continue;
        }
        let Some(p) = piece(&mut rng, &room, face.len, face.face.y1, set) else {
            continue;
        };
        let centre = [
            (p.s[0] + p.s[1]) / HALF,
            (p.y[0] + p.y[1]) / HALF,
            -(p.d[0] + p.d[1]) / HALF,
        ];
        let solid = face
            .basis
            .boxed(centre, [p.s[1] - p.s[0], p.y[1] - p.y[0], p.d[1] - p.d[0]]);
        sink.add(Item::Silhouette, &face.slot, solid, finish, face.tag);
    }
}

/// Whether `room` has a lit panel (`game::rooms`' rule): not under the part limit, its panel's centre in no stop.
fn has_row(sink: &Sink<'_>, face: &Face<'_>, room: &RoomRect) -> bool {
    let (width, height) = (room.s[1] - room.s[0], room.y[1] - room.y[0]);
    if width.min(height) < MIN_THICKNESS {
        return false;
    }
    let centre = [
        (room.s[0] + room.s[1]) / HALF,
        (room.y[0] + room.y[1]) / HALF,
        -(ROOM_SET + PANEL_DEPTH / HALF),
    ];
    let at = face.basis.boxed(centre, [width, height, PANEL_DEPTH]).centre;
    !sink.inputs.stops.iter().any(|s| s.holds(at))
}
