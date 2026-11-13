//! The armchair (`Hall.luau` `waitingLounge`'s): the house lounge chair ([`super::lounge_chair`]) with the waiting
//! lounge's armchair seats and arm width, and a throw on each back cushion.

use super::lounge_chair::{Lounge, LoungeFinish, lounge_chair};
use super::{Frame, PieceOut, PieceValues};
use crate::Result;
use crate::study::PieceTag;

/// An armchair `width` along local x centred on the frame's origin and `depth` along local y, its back at
/// `-depth / 2` and its sitter facing `+y` (the lounge chair's frame and footprint): [`LoungeValues::armchair_seats`]
/// seats between [`LoungeValues::armchair_arm_w`] arms, with throws and no tufts.
///
/// [`LoungeValues::armchair_seats`]: super::LoungeValues::armchair_seats
/// [`LoungeValues::armchair_arm_w`]: super::LoungeValues::armchair_arm_w
pub fn armchair(
    frame: &Frame,
    width: f64,
    depth: f64,
    finish: &LoungeFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let opts = Lounge {
        seats: v.lounge.armchair_seats,
        arm_w: v.lounge.armchair_arm_w,
        throw: true,
        tuft: false,
    };
    lounge_chair(frame, width, depth, &opts, finish, v, source)
}
