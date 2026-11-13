//! L7: the element of every piece and game row, its flags, and its Model and streaming (the plan's sections 3, 6 items
//! 5 and 6, and 10).
//!
//! [`ElementMap::of`] places every piece of one tower (its boxes, blobs and primitive records) once, by its tag and its
//! position in the study frame, and keeps each piece's [`Placed`] by tag; [`ElementMap::element_of`] and
//! [`ElementMap::flags`] are what the lowering and the game packages ask. A [`Slot`] is
//! `towers.<Tower>.<kind>.<b>.<f>.<t>` ([`kind`]; the tower's container is `towers.<Tower>`):
//!
//! - **kind** from the tag ([`classify::kind_of`]); the decor rows of a Persistent kind (a slice's, the collar's,
//!   a band's, a crown's, a fin's, the junction's, the seal's) go to [`Kind::Detail`] at the same `b`, `f` and `t`, so
//!   every Persistent element collides whole and every decor row streams Atomic;
//! - **b**, **t**: the glass slice nearest the piece ([`slices`]): `b` the block (GUST's four blocks, SKY GATE's two
//!   segments and two legs, NEEDLE's twenty courses and three crown tiers, by outline in draw order), `t` its tier;
//! - **f**: the slice outline's nearest edge plus one, or 0 for a prism that wraps the outline (glass, slabs, soffits,
//!   the junction storey);
//! - a park piece: `b` its section ([`classify::PARK_SECTIONS`]), `f` its side of the opening's axis (0 for x < 0, 1
//!   otherwise), `t` 0;
//! - the game packages' rows: a lit room behind glass side `i` goes to [`Kind::Rooms`] at its glass slice's `b` and `t`
//!   and `f = i + 1`, and behind any other glass piece (the collar's glass) at that piece's `b` and `t`, its face
//!   `f`, or `i + 1` when the piece wraps the outline ([`ElementMap::rooms`]); a tree or plant to its blob's element; a ceiling panel to
//!   [`ceiling_panel`]; a lobby to [`models::Floor::slot`].
//!
//! Two overrides of the rule above give a piece another element's id; the piece keeps its slot (where it sits):
//!
//! - a show run is its own element ([`crate::game::show`]): [`ElementMap::assign_runs`] moves each played line piece
//!   from its facade element to its run's, so its lowered parts ship in the run's Model;
//! - the jeongja's tea table goes in its cushions' `garden_fit` element ([`ElementMap::of`]'s tea-table override), as
//!   a tablet place's seats must be rows of its table's element.
//!
//! [`models`] writes each element's Models rows.

pub mod classify;
pub mod error;
pub mod kind;
pub mod models;
pub mod slices;

use std::collections::BTreeMap;

use seoul_core::facts::tower_key::TowerKey;

pub use error::ElementError;

use crate::Result;
pub use kind::{Kind, LevelOfDetail, Slot, StreamMode, Streaming};
pub use models::{ElementModels, Floor, Unwritten, lift_path, model_name, write_models, write_run_model};
pub use slices::{At, Slice, Slices};

use crate::game::RowFlags;
use crate::game::garden_fit::{self, pavilion};
use crate::game::park::jeongja::Frame;
use crate::game::show::{ShowOut, play_of_box, play_of_ring};
use crate::names::{ElementId, Mat};
use crate::study::{PieceTag, Prim, Tower};

/// Index of the plan's x in a study point.
const X: usize = 0;
/// The translation's first element in a box's column-major matrix.
const TRANSLATION: usize = 12;
/// The glass with lit rooms behind it: the prisms' own key and the three textures' (`glassBox` has none).
const ROOM_GLASS: [Mat; 4] = [Mat::Glass, Mat::Glass0, Mat::Glass1, Mat::Glass2];
/// The park's sides of the opening's axis (study x = 0): `f` 0 for x below it, 1 otherwise.
const PARK_SIDE: [u32; 2] = [0, 1];

/// One piece placed: its slot, id and flags.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Placed {
    /// The slot: where the piece sits.
    pub slot: Slot,
    /// The element id: its slot's, or its show run's ([`ElementMap::assign_runs`]).
    pub id: ElementId,
    /// The flags.
    pub flags: RowFlags,
    /// The material.
    pub mat: Mat,
}

/// Every piece of one tower placed, by tag.
#[derive(Clone, Debug, PartialEq)]
pub struct ElementMap {
    tower: TowerKey,
    slices: Slices,
    container: ElementId,
    placed: BTreeMap<PieceTag, Placed>,
}

impl ElementMap {
    /// Places every box, blob and primitive record of `t` (`prims` its records) for `tower`. An error for a tag given
    /// twice, a tower with no glass slices, an unlisted helper or a park site outside the park's sections.
    pub fn of(tower: TowerKey, t: &Tower, prims: &[Prim]) -> Result<Self> {
        let mut map = Self {
            tower,
            slices: Slices::of(prims),
            container: Slot::container(tower).id()?,
            placed: BTreeMap::new(),
        };
        for (mat, values) in t.boxes.iter() {
            for v in values {
                let m = v.piece;
                let at = At::Point([m[TRANSLATION], m[TRANSLATION + 1], m[TRANSLATION + 2]]);
                map.place(&v.tag, mat, at)?;
            }
        }
        for (mat, values) in t.blobs.iter() {
            for v in values {
                let [x, y, z, ..] = v.piece;
                map.place(&v.tag, mat, At::Point([x, y, z]))?;
            }
        }
        for prim in prims {
            let at = match prim {
                Prim::Prism { pb, y0, y1, .. } => At::Outline {
                    outline: pb,
                    y: (y0 + y1) / 2.0,
                },
                Prim::RingSegment { corners, .. } => At::Point(centre(corners)),
                Prim::Quad { p, .. } => At::Point(centre(p)),
            };
            map.place(&prim.tag(), mat_of(prim), at)?;
        }
        map.seat_tea_table(t);
        Ok(map)
    }

    /// The tea-table override (module doc): the jeongja's centre block
    /// ([`TEA_TABLE`](crate::game::park::jeongja::TEA_TABLE)) takes the id of the element its cushions
    /// ([`TEA_CUSHIONS`](garden_fit::TEA_CUSHIONS)) are made in, the `garden_fit` element of their host's slot. Its
    /// tablet place (`page::hooks::Hook::TabletPlace`) is written on the table's element and lists the cushions as its
    /// seats, and a page grafts each element on its own, so a seat in another element could dangle: the place's seats
    /// must be rows of its own element. Nothing else moves; a tower with no jeongja keeps its map.
    fn seat_tea_table(&mut self, t: &Tower) {
        let Some(f) = Frame::of(t) else { return };
        let Some(host) = self.placed.get(&pavilion::host(&f)).map(|p| p.slot) else {
            return;
        };
        if let Some(table) = self.placed.get_mut(&f.block.tag) {
            table.id = garden_fit::element_of(&host);
        }
    }

    /// Places one piece.
    fn place(&mut self, tag: &PieceTag, mat: Mat, at: At<'_>) -> Result<()> {
        let flags = classify::flags(tag, mat)?;
        let kind = classify::kind_of(tag);
        let slot = if kind == Kind::Park {
            let x = match at {
                At::Point(p) => p[X],
                At::Outline { outline, .. } => slices::mean(outline).x,
            };
            Slot {
                tower: self.tower,
                kind,
                b: classify::park_section(tag)?,
                f: PARK_SIDE[usize::from(x >= 0.0)],
                t: 0,
            }
        } else {
            let found = self.slices.locate(at).ok_or(ElementError::NoSlices)?;
            let slice = &self.slices.all()[found.slice];
            let kind = if kind.streaming().mode == StreamMode::Persistent && !flags.collide {
                Kind::Detail
            } else {
                kind
            };
            Slot {
                tower: self.tower,
                kind,
                b: slice.block,
                f: found.face.map_or(0, |e| face_index(e + 1)),
                t: slice.tier,
            }
        };
        let placed = Placed {
            slot,
            id: slot.id()?,
            flags,
            mat,
        };
        if self.placed.insert(*tag, placed).is_some() {
            return Err(ElementError::Duplicate(*tag).into());
        }
        Ok(())
    }

    /// The tower.
    pub fn tower(&self) -> TowerKey {
        self.tower
    }

    /// The glass slices the pieces are placed on.
    pub fn slices(&self) -> &Slices {
        &self.slices
    }

    /// A piece's placing, or `None` for a tag this map's tower doesn't hold.
    pub fn placed(&self, tag: &PieceTag) -> Option<&Placed> {
        self.placed.get(tag)
    }

    /// Every piece's placing, by tag.
    pub fn all(&self) -> &BTreeMap<PieceTag, Placed> {
        &self.placed
    }

    /// The element of a piece, as the lowering asks it. The map holds every tag of the tower and records the lowering
    /// reads, so a tag it lacks is from another tower: it goes to this tower's container, and [`ElementMap::placed`]
    /// shows it was never placed.
    pub fn element_of(&self, tag: &PieceTag) -> ElementId {
        self.placed.get(tag).map_or(self.container, |p| p.id)
    }

    /// The flags of a piece; a tag the map lacks ([`ElementMap::element_of`]) is decor.
    pub fn flags(&self, tag: &PieceTag) -> RowFlags {
        self.placed.get(tag).map_or_else(RowFlags::default, |p| p.flags)
    }

    /// The element of the lit rooms behind side `side` of the glass piece tagged `glass`: a glass slice's side, or
    /// another placed piece of glass with rooms (the collar's glass), whose rooms share the slice rooms' element of its `b`, `f` and
    /// `t`. A piece with one face takes side 0; a wrapping one, any side of its slice's outline.
    pub fn rooms(&self, glass: &PieceTag, side: usize) -> Result<ElementId> {
        let missing = ElementError::NoGlassFace { tag: *glass, side };
        let rooms = |b: u32, f: u32, t: u32| Slot {
            tower: self.tower,
            kind: Kind::Rooms,
            b,
            f,
            t,
        };
        if let Some(slice) = self.slices.by_tag(glass) {
            if side >= slice.outline.len() {
                return Err(missing.into());
            }
            return rooms(slice.block, face_index(side + 1), slice.tier).id();
        }
        let placed = self
            .placed
            .get(glass)
            .filter(|p| ROOM_GLASS.contains(&p.mat))
            .ok_or_else(|| missing.clone())?;
        let Slot { b, f, t, .. } = placed.slot;
        let sides = self
            .slices
            .all()
            .iter()
            .find(|s| s.block == b)
            .map_or(0, |s| s.outline.len());
        match (f, side) {
            (0, side) if side < sides => rooms(b, face_index(side + 1), t).id(),
            (f, 0) if f > 0 => rooms(b, f, t).id(),
            _ => Err(missing.into()),
        }
    }

    /// The number of pieces in each element.
    pub fn counts(&self) -> BTreeMap<ElementId, usize> {
        let mut out = BTreeMap::new();
        for p in self.placed.values() {
            *out.entry(p.id).or_insert(0) += 1;
        }
        out
    }

    /// Moves each piece of `show`'s runs to its run's element. A run's piece must be one this map placed, that
    /// [`play_of_box`] or [`play_of_ring`] gives the run's role, and in no other run; anything else is an error.
    pub fn assign_runs(&mut self, show: &ShowOut) -> Result<()> {
        for run in &show.runs {
            for part in &run.parts {
                let bad = ElementError::RunPiece {
                    tag: part.tag,
                    run: run.element,
                };
                let Some(placed) = self.placed.get_mut(&part.tag) else {
                    return Err(bad.into());
                };
                if placed.id == run.element {
                    continue;
                }
                let plays = play_of_box(placed.mat, &part.tag).or_else(|| play_of_ring(placed.mat, &part.tag));
                if plays != Some(run.role) || placed.id.kind().is_none() {
                    return Err(bad.into());
                }
                placed.id = run.element;
            }
        }
        Ok(())
    }
}

/// The slot of the ceiling painting's panel in seam-grid column `i` and row `j`.
pub fn ceiling_panel(tower: TowerKey, i: u32, j: u32) -> Slot {
    Slot {
        tower,
        kind: Kind::Ceiling,
        b: i,
        f: j,
        t: 0,
    }
}

/// A face's slot index (an outline has a handful of edges).
fn face_index(face: usize) -> u32 {
    u32::try_from(face).unwrap_or(u32::MAX)
}

/// The mean of points.
fn centre(points: &[[f64; 3]]) -> [f64; 3] {
    let n = points.len().max(1) as f64;
    let mut c = [0.0; 3];
    for p in points {
        for (a, v) in c.iter_mut().zip(p) {
            *a += v;
        }
    }
    c.map(|a| a / n)
}

/// A primitive record's material.
fn mat_of(prim: &Prim) -> Mat {
    match prim {
        Prim::Prism { mat, .. } | Prim::RingSegment { mat, .. } | Prim::Quad { mat, .. } => *mat,
    }
}
