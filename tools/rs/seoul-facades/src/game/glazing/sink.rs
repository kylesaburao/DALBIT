//! Where the items put their parts: [`Sink::add`] gives a solid its element, finish, tag and flags, and counts each by
//! [`Item`]. It reads the keep-outs first and leaves out a part under the part limit, one with its centre or a corner
//! in a lift stop's reserved volume, and one that comes within [`SHOW_CLEAR`] of a row the show plays (the fixed rows
//! of the lip rings and chamfer lines, by their tags: `game::show::play`).

use geom::frame::{Frame, RowAngles};
use geom::sat::overlap;
use geom::solid::{Block, Polyhedron, Wedge};
use geom::{Aabb3, Mat3, Vec3};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use super::{FLAGS, Glazed};
use crate::game::elements::Slot;
use crate::game::show::{play_of_box, play_of_ring};
use crate::game::{DetailInputs, DetailPart};
use crate::lower::limits::MIN_THICKNESS;
use crate::lower::row::PartRow;
use crate::lower::solid::Solid;
use crate::study::PieceTag;

/// A box's two ends along one axis, as signs of its half size.
const ENDS: [f64; 2] = [-1.0, 1.0];
/// Half: a box's half size.
const HALF: f64 = 2.0;
/// The least distance between a part and a row the show plays, studs.
pub const SHOW_CLEAR: f64 = 0.5;
/// The overlap that counts as meeting a show row: any depth.
const ANY_DEPTH: f64 = 0.0;

/// One of the package's items (the detail plan's section 2).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Item {
    /// W2: a blind.
    Blind,
    /// W3: a partition or furniture silhouette.
    Silhouette,
    /// W4: a loggia balcony's infill, fascia or door frame member.
    Loggia,
    /// W5: a louvre stile.
    Stile,
    /// W6: a blade range's sill.
    Sill,
    /// W7: a course joint's closer.
    Closer,
    /// W8: a frame's transom.
    Transom,
}

impl Item {
    /// The items, in the plan's order.
    pub const ALL: [Item; 7] = [
        Item::Blind,
        Item::Silhouette,
        Item::Loggia,
        Item::Stile,
        Item::Sill,
        Item::Closer,
        Item::Transom,
    ];

    /// Its number in the plan.
    pub const fn label(self) -> &'static str {
        match self {
            Self::Blind => "W2",
            Self::Silhouette => "W3",
            Self::Loggia => "W4",
            Self::Stile => "W5",
            Self::Sill => "W6",
            Self::Closer => "W7",
            Self::Transom => "W8",
        }
    }

    /// Its place in [`Item::ALL`] and [`Counts::made`].
    pub const fn index(self) -> usize {
        self as usize
    }
}

/// What the package made and left out.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Counts {
    /// The parts made, by [`Item::index`].
    pub made: [usize; Item::ALL.len()],
    /// Parts under the part limit ([`MIN_THICKNESS`]), not made.
    pub thin: usize,
    /// Parts in a lift stop's reserved volume, not made.
    pub stopped: usize,
    /// Parts within [`SHOW_CLEAR`] of a row the show plays, not made.
    pub show: usize,
}

impl Counts {
    /// The parts made of `item`.
    pub const fn of(&self, item: Item) -> usize {
        self.made[item.index()]
    }

    /// Every part made.
    pub fn total(&self) -> usize {
        self.made.iter().sum()
    }
}

/// The parts so far, with the inputs every item reads.
pub struct Sink<'a> {
    /// The inputs.
    pub inputs: &'a DetailInputs<'a>,
    /// The rows the show plays: each one's bounds and solid.
    played: Vec<(Aabb3, Polyhedron)>,
    out: Glazed,
}

impl<'a> Sink<'a> {
    /// An empty sink over `inputs`.
    pub fn new(inputs: &'a DetailInputs<'a>) -> Self {
        let plays = |row: &&&PartRow| {
            inputs
                .map
                .placed(&row.tag)
                .is_some_and(|p| play_of_box(p.mat, &row.tag).is_some() || play_of_ring(p.mat, &row.tag).is_some())
        };
        let played = inputs
            .fixed
            .iter()
            .filter(plays)
            .filter_map(|row| {
                let [yaw, pitch, roll] = row.angles;
                let frame = Frame::from_row(row.centre, RowAngles { yaw, pitch, roll });
                let solid = match row.shape {
                    Shape::Wedge => Wedge::new(frame, row.size).and_then(|w| w.polyhedron()),
                    _ => Block::new(frame, row.size).and_then(|b| b.polyhedron()),
                }
                .ok()?;
                Some((solid.aabb().ok()?, solid))
            })
            .collect();
        Self {
            inputs,
            played,
            out: Glazed::default(),
        }
    }

    /// Adds `solid` as a part of `item` in the element at `slot`'s indices, unless it is under the part limit or in a
    /// stop's reserved volume (module doc).
    pub fn add(&mut self, item: Item, slot: &Slot, solid: Solid, finish: &FinishKey, tag: PieceTag) {
        let counts = &mut self.out.counts;
        let thinnest = solid.size.iter().copied().fold(f64::INFINITY, f64::min);
        if thinnest.is_nan() || thinnest < MIN_THICKNESS {
            counts.thin += 1;
            return;
        }
        if self
            .inputs
            .stops
            .iter()
            .any(|s| reach(&solid).iter().any(|p| s.holds(*p)))
        {
            counts.stopped += 1;
            return;
        }
        if meets_show(&self.played, &solid) {
            counts.show += 1;
            return;
        }
        counts.made[item.index()] += 1;
        let part = DetailPart {
            at: [slot.b, slot.f, slot.t],
            solid,
            finish: finish.clone(),
            tag,
            flags: FLAGS,
            name: None,
        };
        self.out.parts.push((item, part));
    }

    /// The parts and counts.
    pub fn done(self) -> Glazed {
        self.out
    }
}

/// A box's centre and eight corners.
fn reach(solid: &Solid) -> Vec<Vec3> {
    let [u, v, w] = solid.axes;
    let [su, sv, sw] = solid.size.map(|s| s / HALF);
    let mut points = vec![solid.centre];
    for a in ENDS {
        for b in ENDS {
            for c in ENDS {
                points.push(solid.centre + u * (a * su) + v * (b * sv) + w * (c * sw));
            }
        }
    }
    points
}

/// Whether `solid`, grown by [`SHOW_CLEAR`] every way, enters one of the `played` rows.
fn meets_show(played: &[(Aabb3, Polyhedron)], solid: &Solid) -> bool {
    let [u, v, w] = solid.axes;
    let frame = Frame {
        position: solid.centre,
        rotation: Mat3::from_columns(u, v, w),
    };
    let [su, sv, sw] = solid.size.map(|s| s + SHOW_CLEAR * HALF);
    let Ok(grown) = Block::new(frame, Vec3::new(su, sv, sw)).and_then(|b| b.polyhedron()) else {
        return false;
    };
    let Ok(bounds) = grown.aabb() else {
        return false;
    };
    played
        .iter()
        .any(|(b, row)| b.intersects(&bounds) && overlap(row, &grown, ANY_DEPTH).is_ok_and(|o| o.is_some()))
}
