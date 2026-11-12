//! The door leaves' names (intent 11 of `docs/builders/b5-rust-seoul.md`; `SeoulNames.StadiumDoors` on b3's
//! `b3-65-doors`, `studio/context/SeoulNames.luau:327-336`): each leaf is a child Model [`LEAF`] of its entrance's
//! model, tagged [`TAG`], built in its open pose, with the attributes below.

/// `Leaf`: the leaf model's name.
pub const LEAF: &str = "DoorLeaf";
/// `Tag`: its CollectionService tag.
pub const TAG: &str = "SeoulStadiumDoorLeaf";
/// `Attr.Entrance`: its entrance model's name (string).
pub const ENTRANCE: &str = "Entrance";
/// `Attr.Side`: -1 or 1.
pub const SIDE: &str = "Side";
/// `Attr.Track`: 1 the outer, 2 the inner.
pub const TRACK: &str = "Track";
/// `Attr.OpenPivot`: the open pose's world CFrame, the built pivot.
pub const OPEN_PIVOT: &str = "OpenPivot";
/// `Attr.ClosedPivot`: the closed pose's world CFrame.
pub const CLOSED_PIVOT: &str = "ClosedPivot";
/// The doored entrances (intent 11): the Arrival and Exits 01, 02, 05, 06, 09 and 10.
pub const DOORED: [&str; 7] = ["Arrival", "Exit01", "Exit02", "Exit05", "Exit06", "Exit09", "Exit10"];
/// Leaves per doored entrance (intent 11: two tracks a side).
pub const LEAVES_PER_ENTRANCE: usize = 4;
/// The sides' values.
pub const SIDES: [i8; 2] = [-1, 1];
/// The outer track's value.
pub const TRACK_OUTER: u8 = 1;
/// The inner track's value.
pub const TRACK_INNER: u8 = 2;

/// The tower joints' closure (brief 64 item 30.1): the house id role of every row the closure writes, frames, glass,
/// tracks and leaves alike (`house.stadium.joint_closure.<n>`, n the joint's place in `GALLERIES` from 1), so its rows
/// are known by their Meta.
pub const CLOSURE_ROLE: &str = "joint_closure";
/// The exit models' name start (`Exit%02d`, `seoul_stadium_dims.py:70`).
pub const EXIT_PREFIX: &str = "Exit";
/// Doored openings per tower joint: the exit at each end and the gallery between.
pub const OPENINGS_PER_JOINT: usize = 3;

/// An exit's key, `Exit<n:02>`.
#[must_use]
pub fn exit_key(n: usize) -> String {
    format!("{EXIT_PREFIX}{n:02}")
}
/// The closure's element kind (`seoul.stadium.doors.closure`).
pub const CLOSURE_KIND: &str = "doors";
/// Its key.
pub const CLOSURE_ELEMENT_KEY: &str = "closure";
/// The committed page's stand-in element kind (`seoul.stadium.page.committed`), whose rows a closure row references by
/// their index on the page.
pub const PAGE_KIND: &str = "page";
/// Its key.
pub const PAGE_ELEMENT_KEY: &str = "committed";
