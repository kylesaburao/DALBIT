//! The fit-out of GUST's street lobby (`docs/detail-notes/64/fitout/gust-lobby/plan.md`): one package of [`super`],
//! in this file and its folder.
//!
//! - [`values`]: the hall's Kit values ([`values::HallValues`]), the package's [`Package::read`].
//! - [`frame`]: the one conversion from the plan's study frame to plan coordinates and a piece's
//!   [`super::pieces::Frame`].
//! - [`layout`]: the zones, routes, columns and the reserved block's layout as data, and the keep-outs, reserved first.
//! - [`north`]: the north side's walks and zones, placed round the stadium doors, the Below stair and the service shaft.
//! - `columns` and `tiles`: the twelve columns' cladding and the routes' tile fields, each zone its own elements.
//!
//! The hall is built only with [`BUILT`] on (the package's switch); off, the package makes nothing, so the pages don't
//! change until the hall's release. [`build_hall`] builds it whatever the switch, for the tests. The street lobby's
//! primary walk runs through [`layout::HALL_VIA`] either way.

mod columns;
pub mod frame;
pub mod layout;
pub mod north;
mod tiles;
pub mod values;

use std::collections::BTreeMap;

use seoul_core::facts::tower_key::TowerKey;

use super::{FitoutInputs, Package, Stop};
use crate::Result;
use crate::game::ground::{StudyChange, builder_of};
use crate::game::{GameOut, GameRow, RowFlags};
use crate::lower::LowerError;
use crate::lower::row::PartRow;
use crate::names::{Builder, ElementId, Helper};
use crate::study::PieceTag;
use frame::StudyFrame;
use layout::{KeepOuts, Zone};
use values::HallValues;

/// The package's name: its values' key.
pub const NAME: &str = "gust_lobby";
/// The package's switch: whether the hall is built into the pages.
pub const BUILT: bool = false;
/// Why the hall can't be built: the ground level states no hall.
const NO_HALL: &str = "GUST's ground level states no hall (its floor and ceiling)";

/// The package's registration.
pub const PACKAGE: Package = Package {
    name: NAME,
    tower: TowerKey::Gust,
    stops: &[Stop::Lobby],
    hall_via: &layout::HALL_VIA,
    read: values::read,
    build,
};

/// A part players meet and that casts a shadow.
const SOLID: RowFlags = RowFlags {
    collide: true,
    seat: false,
    shadow: true,
};
/// Trim proud of a solid part (a column's ring): seen, not met.
const TRIM: RowFlags = RowFlags {
    collide: false,
    seat: false,
    shadow: true,
};

/// The package's rows, lights and signs by element: none with [`BUILT`] off, else [`build_hall`] with its values.
fn build(inputs: &FitoutInputs<'_>) -> Result<GameOut> {
    if !BUILT {
        return Ok(GameOut::default());
    }
    build_hall(inputs, inputs.values.own::<HallValues>(NAME)?)
}

/// The hall's rows by element, with its values `v`: the keep-outs reserved first, then the columns and the routes'
/// tile fields.
pub fn build_hall(inputs: &FitoutInputs<'_>, v: &HallValues) -> Result<GameOut> {
    let frame = StudyFrame::new(inputs.place);
    let keep = KeepOuts::reserve(inputs, &frame, v)?;
    let mut rows = Rows::new(inputs.place.tower);
    let Some(hall) = hall_span(inputs) else {
        return Err(LowerError::Unmapped {
            tag: rows.tag(Zone::Structure),
            why: NO_HALL,
        }
        .into());
    };
    columns::build(&mut rows, &frame, &keep, v, hall)?;
    tiles::build(&mut rows, &frame, &keep, v)?;
    Ok(rows.out)
}

/// The hall's floor and ceiling, as the ground level states them.
fn hall_span(inputs: &FitoutInputs<'_>) -> Option<[f64; 2]> {
    inputs.ground.changes.iter().find_map(|c| match c {
        StudyChange::HallFacts { floor, ceiling, .. } => Some([*floor, *ceiling]),
        _ => None,
    })
}

/// The package's rows as they are built, and each zone's next source tag.
struct Rows {
    /// The tower.
    tower: TowerKey,
    /// Its builder, the rows' source.
    builder: Builder,
    /// The rows by element.
    out: GameOut,
    /// Each zone's next call.
    calls: BTreeMap<Zone, u32>,
}

impl Rows {
    /// None yet, for `tower`.
    fn new(tower: TowerKey) -> Self {
        Self {
            tower,
            builder: builder_of(tower),
            out: GameOut::default(),
            calls: BTreeMap::new(),
        }
    }

    /// The tower.
    fn tower(&self) -> TowerKey {
        self.tower
    }

    /// The next source tag of `zone`'s rows: its site the zone's index, its call counting up.
    fn tag(&mut self, zone: Zone) -> PieceTag {
        let call = self.calls.entry(zone).or_insert(0);
        let tag = PieceTag {
            builder: self.builder,
            helper: Helper::Inline,
            site: zone.index(),
            call: *call,
        };
        *call += 1;
        tag
    }

    /// Adds `part` to element `id` with `flags`.
    fn push(&mut self, id: ElementId, part: PartRow, flags: RowFlags) {
        self.out.rows.entry(id).or_default().push(GameRow {
            part,
            flags,
            name: None,
        });
    }
}
