//! The tower doors the shaft stands back from, in the shape b6 publishes them (`facts/towers.json` SCHEMA 3, per
//! tower `doors`: kind, centre, clear, frame on each side, head, and the glass line's inner face as a plan segment),
//! and their one reader, [`needle_doors`].
//!
//! Until b6's fact carries them, [`needle_doors`] gives NEEDLE's three doors from the accepted drawing's numbers
//! (`docs/detail-notes/64/facade-3d.html`, the STADIUM view's CLOSE steps): each door square behind one of the
//! Stadium's entrance records, on the junction bay's glass. Switching to the fact changes only that function.

use serde::Deserialize;

/// A plan point.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
pub struct Point {
    /// x.
    pub x: f64,
    /// y.
    pub y: f64,
}

/// A plan segment.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
pub struct Segment {
    /// The start.
    pub a: Point,
    /// The end.
    pub b: Point,
}

/// A door's kind.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum DoorKind {
    /// A door from the Stadium's passage into the tower's hall.
    Stadium,
    /// A door from the street.
    Street,
}

/// One tower door.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
pub struct TowerDoor {
    /// The kind.
    pub kind: DoorKind,
    /// The opening's centre on the glass.
    pub centre: Point,
    /// The clear width.
    pub clear: f64,
    /// The frame on each side.
    pub frame: f64,
    /// The door's head.
    pub head: f64,
    /// The glass line's inner face, as a plan segment.
    pub glass: Segment,
}

/// `STADIUM.entrances.needle` (facade-3d.html:181): the Stadium's entrance records NEEDLE's doors centre on (an
/// exit, the gallery, an exit), plan x, y.
const NEEDLE_ENTRANCES: [(f64, f64); 3] = [(1940.194, -264.36), (1948.667, -200.0), (1940.194, -135.64)];
/// `STADIUM.doors.w` (facade-3d.html:178): a door's clear width.
const DOOR_W: f64 = 16.667;
/// `STADIUM.doors.frame` (facade-3d.html:178): the portal's posts, each side.
const DOOR_FRAME: f64 = 1.0;
/// `STADIUM.jointHead` (facade-3d.html:177): the portal's head (`PH = G.jointHead`, :540).
const DOOR_HEAD: f64 = 26.67;
/// NEEDLE's junction-bay glass, its inner (hall) face as plan x: the drawing's glass line `collarSeat.glass = -rec`
/// (facade-3d.html:730, drawn by `collarGlass` at :459) on NEEDLE's drum-side edge, with the glass panel behind it on
/// the hall side (the Towers page's `Needle.collar-0-7-0` TowerGlass). The glass runs along plan y there, so each
/// door's centre is its entrance record's y on it.
const NEEDLE_GLASS_INNER_X: f64 = 1995.567;

/// NEEDLE's tower doors (module doc).
#[must_use]
pub fn needle_doors() -> Vec<TowerDoor> {
    NEEDLE_ENTRANCES
        .iter()
        .map(|&(_, y)| {
            let half = DOOR_W / 2.0 + DOOR_FRAME;
            TowerDoor {
                kind: DoorKind::Stadium,
                centre: Point {
                    x: NEEDLE_GLASS_INNER_X,
                    y,
                },
                clear: DOOR_W,
                frame: DOOR_FRAME,
                head: DOOR_HEAD,
                glass: Segment {
                    a: Point {
                        x: NEEDLE_GLASS_INNER_X,
                        y: y - half,
                    },
                    b: Point {
                        x: NEEDLE_GLASS_INNER_X,
                        y: y + half,
                    },
                },
            }
        })
        .collect()
}
