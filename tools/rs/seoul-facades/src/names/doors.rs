//! The door leaves' names: `SeoulNames.StadiumDoors` (b3's `b3-65-doors` a55ddbc3e, `studio/context/SeoulNames.luau`
//! lines 320 to 336; b5's `seoul-stadium` `names::doors` mirrors it too), which the stadium doors runtime reads. Each
//! leaf is a child Model [`LEAF`], tagged [`TAG`], built in its open pose (its world pivot the [`OPEN_PIVOT`]), with the
//! attributes below; a tower door's entrance is named [`entrance`].

/// `Leaf`: the leaf model's name.
pub const LEAF: &str = "DoorLeaf";
/// `Tag`: its CollectionService tag.
pub const TAG: &str = "SeoulStadiumDoorLeaf";
/// `Attr.Entrance`: its entrance's name (string): the runtime moves the leaves of one entrance together.
pub const ENTRANCE: &str = "Entrance";
/// `Attr.Side`: the side it closes on, -1 or 1.
pub const SIDE: &str = "Side";
/// `Attr.Track`: 1 the outer, 2 the inner.
pub const TRACK: &str = "Track";
/// `Attr.OpenPivot`: the open pose's world CFrame, the built pivot.
pub const OPEN_PIVOT: &str = "OpenPivot";
/// `Attr.ClosedPivot`: the closed pose's world CFrame.
pub const CLOSED_PIVOT: &str = "ClosedPivot";
/// The outer track's value.
pub const TRACK_OUTER: u8 = 1;
/// The inner track's value.
pub const TRACK_INNER: u8 = 2;
/// The word between a tower's key and a door's number in its entrance's name.
pub const DOOR_WORD: &str = "Door";

/// The entrance name of `tower_key`'s tower door `n` (from 1, the seat's doors in order): `NeedleDoor1`.
#[must_use]
pub fn entrance(tower_key: &str, n: usize) -> String {
    format!("{tower_key}{DOOR_WORD}{n}")
}
