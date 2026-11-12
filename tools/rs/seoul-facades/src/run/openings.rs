//! The lobby's openings as the `LobbyOpenings` table writes them (brief 64 item 6(b), the director's ruling: derived
//! from G3b's hall, no data from today's towers): each tower's street entrance, the band's cut
//! ([`StudyChange::EntranceCut`]) with the foot and head of the opening it needs in the hall's glass. A tower's index
//! keeps them, so a tower read from the cache writes its row too; `game::ground::places` reads the entrance's middle
//! back.

use serde::{Deserialize, Serialize};

use crate::game::ground::StudyChange;
use crate::game::ground::places::key::ENTRANCE;

/// One opening: its kind, its plan outline (counter-clockwise) and its foot and head.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct LobbyOpeningFact {
    /// Its kind.
    pub kind: String,
    /// Its plan outline.
    pub poly: Vec<[f64; 2]>,
    /// Its foot and head.
    pub z: [f64; 2],
}

/// One doorway into the hall (the facts' `doors`): its kind, its middle on the glass line, its clear width, frame and
/// head, and the glass line's inner face across it, in plan studs.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DoorFact {
    /// `stadium` or `street`.
    pub kind: String,
    /// Its middle.
    pub centre: Xy,
    /// Its clear width.
    pub clear: f64,
    /// Its frame's width.
    pub frame: f64,
    /// Its head.
    pub head: f64,
    /// The glass line's inner face across it.
    pub glass: Segment,
}

/// A plan point.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Xy {
    /// Plan x.
    pub x: f64,
    /// Plan y.
    pub y: f64,
}

/// A plan segment.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Segment {
    /// One end.
    pub a: Xy,
    /// The other.
    pub b: Xy,
}

/// The doorways the ground level's `changes` record, in their order, on the output lattice.
pub fn doors_of_changes(changes: &[StudyChange]) -> crate::run::error::Result<Vec<DoorFact>> {
    let xy = |v: geom::Vec2| -> crate::run::error::Result<Xy> {
        Ok(Xy {
            x: snap(v.x)?,
            y: snap(v.y)?,
        })
    };
    changes
        .iter()
        .filter_map(|c| match c {
            StudyChange::Doorway {
                kind,
                centre,
                clear,
                frame,
                head,
                glass,
            } => Some((kind, centre, clear, frame, head, glass)),
            _ => None,
        })
        .map(|(kind, centre, clear, frame, head, glass)| {
            Ok(DoorFact {
                kind: (*kind).to_owned(),
                centre: xy(*centre)?,
                clear: snap(*clear)?,
                frame: snap(*frame)?,
                head: snap(*head)?,
                glass: Segment {
                    a: xy(glass[0])?,
                    b: xy(glass[1])?,
                },
            })
        })
        .collect()
}

/// `v` on the output lattice.
fn snap(v: f64) -> crate::run::error::Result<f64> {
    geom::lattice::snap(v).map_err(|e| crate::run::error::RunError::Value(format!("{v} is off the lattice: {e}")))
}

/// The openings the ground level's `changes` record, in their order.
pub fn of_changes(changes: &[StudyChange]) -> Vec<LobbyOpeningFact> {
    changes
        .iter()
        .filter_map(|c| match c {
            StudyChange::EntranceCut { poly, z, .. } => Some(LobbyOpeningFact {
                kind: ENTRANCE.to_owned(),
                poly: poly.iter().map(|p| [p.x, p.y]).collect(),
                z: *z,
            }),
            _ => None,
        })
        .collect()
}
