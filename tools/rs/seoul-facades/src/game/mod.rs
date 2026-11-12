//! The game layer (the plan's sections 6 and 8): what the study only stands in for, made as game rows beside the
//! lowered study pieces. Each submodule is one wave-2 package's, in its own files: [`rooms`] (L3), [`planting`] (L4),
//! [`park`] and [`ceiling`] (L5), [`seal`] (L6), [`elements`] (L7) and [`show`] (L8). Every package returns a
//! [`GameOut`]; the run merges them with the lowering's rows by element.

pub mod ceiling;
pub mod elements;
pub mod park;
pub mod planting;
pub mod rooms;
pub mod seal;
pub mod show;

use std::collections::BTreeMap;

use geom::Vec3;

use crate::lower::row::PartRow;
use crate::names::ElementId;

/// A row's role in play: whether it collides, whether it is a Seat and whether it casts a shadow. Every part under
/// `DalbitSeoul` is locked (brief 64 item 22), so locking is not a flag here.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct RowFlags {
    /// Players and the updraft meet it.
    pub collide: bool,
    /// A Seat players can sit on.
    pub seat: bool,
    /// It casts a shadow.
    pub shadow: bool,
}

/// One game row: a part, its flags and the part name a runtime reader looks for (a constant from [`crate::names`]),
/// if any.
#[derive(Clone, Debug, PartialEq)]
pub struct GameRow {
    /// The part.
    pub part: PartRow,
    /// Its flags.
    pub flags: RowFlags,
    /// The name a runtime reader looks for, or `None`.
    pub name: Option<&'static str>,
}

/// One light, as `seoul_core`'s light rows take it, owned: its class (`spot`, `surface`, `point` or `kit:<kind>`), the
/// part it hangs on (an index into its element's rows), and its values.
#[derive(Clone, Debug, PartialEq)]
pub struct GameLight {
    /// The class.
    pub class: String,
    /// The index of the row it hangs on, in its element's rows.
    pub part: usize,
    /// The face, for a spot or surface light ("" none).
    pub face: String,
    /// The range.
    pub range: f64,
    /// The angle, for a spot or surface light.
    pub angle: f64,
    /// The brightness.
    pub brightness: f64,
    /// The colour, as a finish key's colour.
    pub colour: String,
    /// It casts shadows.
    pub shadows: bool,
    /// It is on at build.
    pub enabled: bool,
    /// Where it sits, for checks (the part's centre unless the light is offset).
    pub at: Vec3,
}

/// A package's rows and lights by element.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct GameOut {
    /// The rows of each element.
    pub rows: BTreeMap<ElementId, Vec<GameRow>>,
    /// The lights of each element.
    pub lights: BTreeMap<ElementId, Vec<GameLight>>,
}

impl GameOut {
    /// Adds `other`'s rows and lights after this one's, element by element. A light's row index is moved by the rows
    /// already in its element.
    pub fn merge(&mut self, other: GameOut) {
        for (id, rows) in other.rows {
            let before = self.rows.get(&id).map_or(0, Vec::len);
            self.rows.entry(id).or_default().extend(rows);
            if let Some(lights) = other.lights.get(&id) {
                let moved = lights.iter().cloned().map(|mut light| {
                    light.part += before;
                    light
                });
                self.lights.entry(id).or_default().extend(moved);
            }
        }
        for (id, lights) in other.lights {
            if !self.rows.contains_key(&id) {
                self.lights.entry(id).or_default().extend(lights);
            }
        }
    }
}
