//! A service lift's place (brief 64 item 34.5), the rule's output: the rung that placed it, the shaft's offset from
//! its committed place, the shaft and landing heads after it, and for a re-placed lift the B1 lobby and the passage
//! `lift_fit` gives there (`seoul_below_slots.lift_fit`'s `lobby` and `passage`). Every figure is on the page lattice
//! (`Milli`), as the Below pages hold them.

use geom::Milli;

use crate::rule::Rect;
use crate::shell::record::Side;

/// The rung that placed a lift, by least change; the first that clears every keep-out wins.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Rung {
    /// R0: the committed place clears every keep-out.
    Keep,
    /// R1: the lift slides along its own axis into its lobby, which shortens from its shaft end.
    Slide,
    /// R2: the shaft is re-placed by (dx, dy), and the lobby and passage are fitted there.
    Replace,
}

/// A plan point on the lattice.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub struct At {
    /// x.
    pub x: Milli,
    /// y.
    pub y: Milli,
}

/// The B1 lobby `lift_fit` gives: a Room's rect in front of the shaft's door (its `lob`), with the side on the shaft
/// (the landing wall's, omitted) and the far side. It is in the Room record's frame: the yaw is the `Rooms` row's
/// (plan degrees), and the sides, here and in [`Passage`], are the record's own side names.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Lobby {
    /// The centre.
    pub c: At,
    /// The Room's yaw, degrees.
    pub yaw: Milli,
    /// Clear along u (the shaft's width across its door).
    pub w: Milli,
    /// Clear along v, from the shaft's door (`LOBBY` or more).
    pub d: Milli,
    /// Its side on the shaft (`near`).
    pub near: Side,
    /// Its far side (`far`).
    pub far: Side,
}

/// The passage `lift_fit` gives (`_passage_from` or `_passage_beside`): a straight back-of-house corridor from the
/// lobby to the gallery's wall's outer face.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Passage {
    /// The lobby's side the passage leaves by (beside: the side it runs along, which the lobby omits; its door is in
    /// that wall).
    pub side: Side,
    /// The lobby door's s along that side, from its middle.
    pub s: Milli,
    /// The corridor's start (its `a`).
    pub start: At,
    /// Its end on the gallery's wall's outer face (its `b`).
    pub end: At,
    /// Its length.
    pub length: Milli,
    /// Its cosine to the gallery's normal.
    pub rate: f64,
    /// Whether it runs along the lobby's side (`PAS_BESIDE`).
    pub beside: bool,
}

/// The lobby and passage of a re-placed lift.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LiftFit {
    /// The lobby.
    pub lobby: Lobby,
    /// The passage.
    pub passage: Passage,
}

/// A lift's place (module doc).
#[derive(Clone, Debug, PartialEq)]
pub struct Place {
    /// The lift's letter (`names::Lift`).
    pub letter: String,
    /// The tower's key (`Needle`, `Gust`, `SkyGate`).
    pub tower: String,
    /// The rung.
    pub rung: Rung,
    /// The shaft's move along plan x.
    pub dx: Milli,
    /// Along plan y.
    pub dy: Milli,
    /// The shaft head after the move.
    pub shaft: Rect,
    /// The landing head after it.
    pub landing: Rect,
    /// +1 when the shaft's door faces plan +x, -1 when -x.
    pub door_x: i64,
    /// [`Rung::Replace`]'s lobby and passage; none for the other rungs, which keep the lobby's record (R1 shortens it).
    pub fit: Option<LiftFit>,
}
