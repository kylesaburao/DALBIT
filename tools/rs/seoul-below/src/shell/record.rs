//! The Room record the lobby shell builds from (contract "Layout records", the Below section's `Rooms` table): its
//! sides, doors and omitted sides, as `seoul_below_kit.room_shell` reads them, and a re-placed lift's lobby from the
//! rule's fit ([`Room::fitted`], [`Room::beside`] for the lobby beside its passage).

use serde::{Deserialize, Serialize};

use crate::place::LiftFit;

/// A Room record's side (`SIDES`): the walls at u = -w/2, u = +w/2, v = -d/2 and v = +d/2.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Side {
    /// `u-`.
    #[serde(rename = "u-")]
    UMinus,
    /// `u+`.
    #[serde(rename = "u+")]
    UPlus,
    /// `v-`.
    #[serde(rename = "v-")]
    VMinus,
    /// `v+`.
    #[serde(rename = "v+")]
    VPlus,
}

impl Side {
    /// `SIDES`, in order.
    pub const ALL: [Self; 4] = [Self::UMinus, Self::UPlus, Self::VMinus, Self::VPlus];

    /// The record's name for it.
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::UMinus => "u-",
            Self::UPlus => "u+",
            Self::VMinus => "v-",
            Self::VPlus => "v+",
        }
    }

    /// The side a record names.
    #[must_use]
    pub fn parse(text: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|s| s.name() == text)
    }

    /// Whether it is a v wall (running along u).
    #[must_use]
    pub fn is_v(self) -> bool {
        matches!(self, Self::VMinus | Self::VPlus)
    }
}

/// A Room door: its side, s from the wall's centre, width and kind.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoomDoor {
    /// The side.
    pub side: Side,
    /// s.
    pub s: f64,
    /// The width.
    pub width: f64,
    /// The kind ("" a house door, `DOOR_LIFT` a landing).
    pub kind: String,
}

/// A Room record (contract "Layout records"): w by d clear, h to the ceiling lining.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Room {
    /// The centre's x.
    pub cx: f64,
    /// Its y.
    pub cy: f64,
    /// The yaw.
    pub yaw: f64,
    /// Clear along u.
    pub w: f64,
    /// Clear along v.
    pub d: f64,
    /// The finished floor.
    pub z: f64,
    /// The clear height.
    pub h: f64,
    /// The doors.
    pub doors: Vec<RoomDoor>,
    /// The sides another element walls.
    pub omit: Vec<Side>,
}

impl Room {
    /// The lobby beside its passage (`seoul_below_slots._build_lift` with a `_passage_beside` passage): this record's
    /// rect with `near` (the shaft's landing wall) and `side` (the passage's wall, one wall between) omitted, and its
    /// one door `width` wide in the middle of `side`, as `door_to_corridor` adds it. The shell keeps `near`.
    #[must_use]
    pub fn beside(&self, near: Side, side: Side, width: f64) -> Self {
        Self {
            doors: vec![RoomDoor {
                side,
                s: 0.0,
                width,
                kind: String::new(),
            }],
            omit: vec![near, side],
            ..self.clone()
        }
    }

    /// The lobby `lift_fit` gives (`_build_lift`'s `room` and its door), at this record's floor and height: `fit`'s
    /// rect with its shaft side omitted and one door `width` wide where the passage leaves, [`Room::beside`] for a
    /// passage beside the lobby, else at the passage's s in its side.
    #[must_use]
    pub fn fitted(&self, fit: &LiftFit, width: f64) -> Self {
        let (l, p) = (&fit.lobby, &fit.passage);
        let rect = Self {
            cx: l.c.x.to_f64(),
            cy: l.c.y.to_f64(),
            yaw: l.yaw.to_f64(),
            w: l.w.to_f64(),
            d: l.d.to_f64(),
            ..self.clone()
        };
        if p.beside {
            return rect.beside(l.near, p.side, width);
        }
        Self {
            doors: vec![RoomDoor {
                side: p.side,
                s: p.s.to_f64(),
                width,
                kind: String::new(),
            }],
            omit: vec![l.near],
            ..rect
        }
    }
}
