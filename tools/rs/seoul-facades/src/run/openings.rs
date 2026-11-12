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
