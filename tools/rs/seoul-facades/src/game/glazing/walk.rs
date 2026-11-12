//! The walk over the glass faces with rooms, as [`crate::game::rooms`] takes them (every glass prism's side faces but
//! clear glass's), for the two items behind the glass: per face its frame, its rooms' element and its lit rectangles,
//! given to [`blind`] and [`silhouette`]. The lit-room grids are the study's first draws, made again from its start
//! seed ([`lit_textures`]), so they are the grids the rooms were laid from.

use seoul_core::finishes::FinishKey;

use super::pieces::{Basis, UP};
use super::sink::Sink;
use super::{blind, silhouette};
use crate::Result;
use crate::game::elements::Slot;
use crate::game::rooms::clear::is_clear;
use crate::game::rooms::{BACKING_FINISH, ROOM_SET, face_frame, outline_sense};
use crate::lower::error::LowerError;
use crate::lower::finish::finish;
use crate::lower::limits::PANEL_DEPTH;
use crate::names::Mat;
use crate::study::rng::Lcg;
use crate::study::rooms::faces::GlassFace;
use crate::study::rooms::lit_textures;
use crate::study::{PieceTag, Prim};

/// How far inside its face's ends a blind or a silhouette stays: the lit panels' reach behind the glass plane, where
/// the next face's rooms stand at a corner.
pub const CORNER: f64 = ROOM_SET + PANEL_DEPTH;
/// How far under its face's top a blind or a silhouette stays, studs: clear of what closes the face's head (a course
/// joint's closer, [`super::closer`]).
pub const HEAD: f64 = 0.5;

/// One glass face with rooms, as the two items read it.
pub struct Face<'a> {
    /// The glass prism's tag.
    pub tag: PieceTag,
    /// The face's side in its prism.
    pub side: usize,
    /// The face.
    pub face: &'a GlassFace,
    /// The bottom edge's length, studs.
    pub len: f64,
    /// The frame new boxes are placed in: its origin the bottom edge's first point at the street's height, `out`
    /// away from the tower's inside, so a depth behind the glass plane is negative.
    pub basis: Basis,
    /// Its rooms' element's slot.
    pub slot: Slot,
}

/// The blinds (W2) and silhouettes (W3) of every glass face with rooms.
pub fn rooms(sink: &mut Sink<'_>) -> Result<()> {
    let inputs = sink.inputs;
    let place = inputs.place;
    let grids = lit_textures(&mut Lcg::new());
    let open = blind::unblinded(&grids);
    let blind_finish = finish(Mat::Canopy, place.tower);
    for prim in &inputs.t.prims {
        let Prim::Prism { pb, tag, .. } = prim else {
            continue;
        };
        let faces = prim.glass_faces();
        if faces.is_empty() || is_clear(tag) {
            continue;
        }
        let sense = outline_sense(pb);
        let dark = FinishKey::parse(BACKING_FINISH).map_err(|_| LowerError::Unmapped {
            tag: *tag,
            why: "the backing's finish key",
        })?;
        for (side, face) in faces.iter().enumerate() {
            let Some(frame) = face_frame(face, sense, place) else {
                continue;
            };
            let basis = Basis {
                origin: place.point([face.a[0], 0.0, face.a[1]]),
                along: frame.along,
                up: place.vector(UP),
                out: frame.inward * -1.0,
            };
            let at = Face {
                tag: *tag,
                side,
                face,
                len: frame.len,
                basis,
                slot: Slot::of_id(&inputs.map.rooms(tag, side)?),
            };
            blind::blinds(sink, &at, &grids, &open, &blind_finish);
            silhouette::silhouettes(sink, &at, &grids, &dark);
        }
    }
    Ok(())
}
