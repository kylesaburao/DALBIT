//! W2: a real blind in each lit cell's unlit strip. The study paints a blind as the top of a cell's lit area left
//! dark ([`crate::study::rooms::faces`]); here it is a thin opaque panel filling that strip, its front in the lit
//! panels' front plane ([`ROOM_SET`] behind the glass plane).
//!
//! The strip is read from the room mapping itself: a face's lit rectangles on the study's grids, and again on the
//! same grids with every blind taken off ([`unblinded`]). A cell's two rectangles share their foot and their extent
//! along the face, and the strip is what the second has above the first (all of it, where the blind covers every part
//! of the cell the face shows). A blind keeps [`CORNER`] inside its face's ends and [`HEAD`] under its top, so it
//! enters no other face's rooms and nothing that closes the face's head.

use seoul_core::finishes::FinishKey;

use super::pieces::HALF;
use super::sink::{Item, Sink};
use super::walk::{CORNER, Face, HEAD};
use crate::game::rooms::ROOM_SET;
use crate::lower::limits::EPS;
use crate::study::rooms::faces::{RoomRect, face_rooms};
use crate::study::rooms::{Room, RoomGrid};

/// A blind's thickness, studs (the detail plan's section 2, W2).
pub const BLIND_T: f64 = 0.3;

/// `grids` with every lit cell's blind taken off.
pub fn unblinded(grids: &[RoomGrid; 3]) -> [RoomGrid; 3] {
    grids.clone().map(|grid| RoomGrid {
        cells: grid
            .cells
            .into_iter()
            .map(|cell| cell.map(|room| Room { blind: 0, ..room }))
            .collect(),
    })
}

/// Whether `lit` is the lit rectangle of the cell whose whole rectangle is `whole`.
fn same_cell(lit: &RoomRect, whole: &RoomRect) -> bool {
    (lit.s[0] - whole.s[0]).abs() <= EPS && (lit.s[1] - whole.s[1]).abs() <= EPS && (lit.y[0] - whole.y[0]).abs() <= EPS
}

/// The blind strips of a face: each `[s0, s1, y0, y1]`, from the face's lit rectangles `lit` and its rectangles with
/// no blinds `whole` (both in [`face_rooms`]' order).
pub fn strips(lit: &[RoomRect], whole: &[RoomRect]) -> Vec<[f64; 4]> {
    let mut out = Vec::new();
    let mut next = lit.iter().peekable();
    for w in whole {
        let foot = match next.peek() {
            Some(l) if same_cell(l, w) => {
                let top = l.y[1];
                next.next();
                top
            }
            _ => w.y[0],
        };
        if w.y[1] - foot > EPS {
            out.push([w.s[0], w.s[1], foot, w.y[1]]);
        }
    }
    out
}

/// The blinds of `face`, in `finish`.
pub fn blinds(sink: &mut Sink<'_>, face: &Face<'_>, grids: &[RoomGrid; 3], open: &[RoomGrid; 3], finish: &FinishKey) {
    let lit = face_rooms(face.face, grids);
    let whole = face_rooms(face.face, open);
    for [s0, s1, y0, y1] in strips(&lit, &whole) {
        let (s0, s1) = (s0.max(CORNER), s1.min(face.len - CORNER));
        let y1 = y1.min(face.face.y1 - HEAD);
        if s1 - s0 <= EPS || y1 - y0 <= EPS {
            continue;
        }
        let centre = [(s0 + s1) / HALF, (y0 + y1) / HALF, -(ROOM_SET + BLIND_T / HALF)];
        let solid = face.basis.boxed(centre, [s1 - s0, y1 - y0, BLIND_T]);
        sink.add(Item::Blind, &face.slot, solid, finish, face.tag);
    }
}
