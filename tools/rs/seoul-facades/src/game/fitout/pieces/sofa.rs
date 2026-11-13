//! The sofa (`Hall.luau` `waitingLounge`'s): the house lounge chair ([`super::lounge_chair`]) with a seat per whole
//! seat pitch between its arms, each back cushion tufted and with a throw.

use super::lounge_chair::{Lounge, LoungeFinish, lounge_chair};
use super::{Frame, PieceOut, PieceValues};
use crate::Result;
use crate::study::PieceTag;

/// The arms at a sofa's two ends.
const ARMS: f64 = 2.0;

/// A sofa `length` along local x centred on the frame's origin and `depth` along local y, its back at `-depth / 2`
/// and its sitters facing `+y` (the lounge chair's frame and footprint): [`LoungeValues::arm_w`] arms and one seat per
/// whole [`PieceValues::seat_pitch`] between them (at least one), tufted, with throws.
///
/// [`LoungeValues::arm_w`]: super::LoungeValues::arm_w
pub fn sofa(
    frame: &Frame,
    length: f64,
    depth: f64,
    finish: &LoungeFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let arm_w = v.lounge.arm_w;
    let seats = ((length - ARMS * arm_w) / v.seat_pitch).floor().max(1.0) as u32;
    let opts = Lounge {
        seats,
        arm_w,
        throw: true,
        tuft: true,
    };
    lounge_chair(frame, length, depth, &opts, finish, v, source)
}
