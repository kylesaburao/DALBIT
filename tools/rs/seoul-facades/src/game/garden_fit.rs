//! The garden detail on the towers' parks and terraces (brief 64 item 31.3), one of the detail pass's three packages.
//! Its contract:
//!
//! - **Additive rows only, in its own elements:** every row is a new part in an element of [`KIND`]
//!   (`towers.<Tower>.garden_fit.<b>.<f>.<t>`, the `b`, `f` and `t` of the study piece the part details, a park
//!   piece's `b` its section past [`PARK_BLOCK`]), Atomic. It
//!   never adds a row to an element another package or the lowering makes, and never moves, resizes or removes a row.
//!   The study pieces the game builds properly instead (pine trunks, culms, stepping stones, the jeongja's posts and
//!   roof) are `game::park`'s and `game::planting`'s, not this package's.
//! - **Decor, but for what a player sits on or stands against:** a row is decor that never collides ([`FLAGS`]),
//!   except the Seats ([`SEAT`]) and the pieces a player stands on or against ([`SOLID`]: the seating wall, kerbs,
//!   copings, nosings, the jeongja's rails, bench legs and backs).
//! - **Never the show:** it adds nothing to a show run's element (`towers.<Tower>.show.*`) and lays nothing on the lip
//!   rings and chamfer lines the show plays.
//! - **Set back against what stands:** its parts are placed against [`DetailInputs::fixed`] (the lowered rows and the
//!   earlier game packages', which never move) by `lower::set_back::set_back_against`, in [`detail_rows`], and a part
//!   whose centre a stop's reserved volume holds ([`DetailInputs::stops`]) is not made.
//! - **Inset strips** come from [`super::strips`], the one owner of that detail.
//! - **Finishes:** each part takes the finish of the study piece it details ([`Fit::finish`], the lowering's table);
//!   joints are [`JOINT`], a Seat is invisible ([`SEAT_FINISH`]). **Lights** are Kit.Light kinds on the part that
//!   glows ([`Fit::light`]): `GardenLantern` and `GardenStep`.
//!
//! What it makes, by module: [`stone`] (stone coursing, paving and deck joints, bed kerbs, the pool's coping),
//! [`pavilion`] (the jeongja's lintel, brackets, railing, lanterns, tea set and cushions), [`fittings`] (guard posts,
//! the seating wall, tower plates and telescope detail, stair nosings and step lights), [`plants`] (bamboo node rings,
//! rock pieces, moss pads, and the trees' extra limbs, lobes, soil rings and understorey shrubs) and [`terrace`] (SKY
//! GATE's six sky terraces).

pub mod fittings;
pub mod pavilion;
pub mod plants;
pub mod stone;
pub mod terrace;

use std::collections::BTreeMap;

use seoul_core::finishes::FinishKey;
use seoul_core::rows::names::LIGHT_KIT;

use super::ceiling::finish as finish_of_key;
use super::elements::Kind;
use super::park::solids::Local;
use super::park::{DECOR, WALK_FLAGS, seats::SEAT_FINISH};
use super::{DetailInputs, DetailKind, DetailPart, GameLight, GameOut, RowFlags, detail_rows};
use crate::Result;
use crate::lower::finish::finish as finish_of_mat;
use crate::lower::row::PartRow;
use crate::lower::solid::Solid;
use crate::names::{ElementId, Mat};
use crate::study::PieceTag;

/// The package's kind: the element kind its rows go in.
pub const KIND: DetailKind = DetailKind::GardenFit;
/// Its decor rows' flags: no collision.
pub const FLAGS: RowFlags = DECOR;
/// A piece a player stands on or against: it collides.
pub const SOLID: RowFlags = WALK_FLAGS;
/// A Seat: players sit on it and stand on it; it casts no shadow.
pub const SEAT: RowFlags = RowFlags {
    collide: true,
    seat: true,
    shadow: false,
};
/// The least size the package gives a part where it could be thinner: over the lowering's thinnest part
/// (`lower::limits::MIN_THICKNESS`) by enough that a face stepping back by the coplanar set, even twice, leaves it
/// no thinner.
pub const THIN: f64 = 0.2;
/// A park part's `b` is its host's park section past this: past every tower's block index, so a park element shares
/// no id with a terrace's or a facade's.
pub const PARK_BLOCK: u32 = 1000;
/// The joints' finish (`Kit.SeoulTowers.Finish.TowerJoint`).
pub const JOINT: &str = "K:SeoulTowers.TowerJoint";
/// The jeongja lanterns' Kit.Light kind.
pub const LANTERN_KIND: &str = "GardenLantern";
/// The step lights' Kit.Light kind.
pub const STEP_KIND: &str = "GardenStep";
/// A part's face along its `+v` (`geom::frame`: a row's `v` is Roblox's `-Z`, the part's Front).
pub const FRONT: &str = "Front";

/// A light on one of the package's parts.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Lamp {
    /// The part's index in [`Fit::parts`].
    pub part: usize,
    /// The Kit.Light kind.
    pub kind: &'static str,
    /// The face, for a surface light ("" none).
    pub face: &'static str,
}

/// The package's parts as they are collected, with their lights.
pub struct Fit<'a> {
    /// What the package reads.
    pub inputs: &'a DetailInputs<'a>,
    /// The parts, before their set-back.
    pub parts: Vec<DetailPart>,
    /// The lights.
    pub lamps: Vec<Lamp>,
    /// The items made so far, each with the parts made up to its end ([`Fit::mark`]).
    pub marks: Vec<(&'static str, usize)>,
    /// The fixed rows by their source, the first of each.
    rows: BTreeMap<PieceTag, &'a PartRow>,
}

impl<'a> Fit<'a> {
    fn new(inputs: &'a DetailInputs<'a>) -> Self {
        let mut rows = BTreeMap::new();
        for row in inputs.fixed {
            rows.entry(row.tag).or_insert(*row);
        }
        Self {
            inputs,
            parts: Vec::new(),
            lamps: Vec::new(),
            marks: Vec::new(),
            rows,
        }
    }

    /// The finish of the study material `mat` on the inputs' tower.
    pub fn finish(&self, mat: Mat) -> FinishKey {
        finish_of_mat(mat, self.inputs.place.tower)
    }

    /// The first fixed row whose source is `tag` (a study piece's lowered row, a game package's row).
    pub fn row(&self, tag: &PieceTag) -> Option<&'a PartRow> {
        self.rows.get(tag).copied()
    }

    /// Every fixed row.
    pub fn fixed(&self) -> &'a [&'a PartRow] {
        self.inputs.fixed
    }

    /// Adds a part in plan space that details the study piece `host`, in the element of the package's kind at the
    /// host's `b`, `f` and `t`; its index, or `None` when the host is no piece of the tower or a stop's volume holds
    /// the part's centre.
    pub fn solid(&mut self, host: PieceTag, solid: Solid, finish: FinishKey, flags: RowFlags) -> Option<usize> {
        let slot = self.inputs.map.placed(&host)?.slot;
        if self.inputs.stops.iter().any(|s| s.holds(solid.centre)) {
            return None;
        }
        let b = if slot.kind == Kind::Park {
            PARK_BLOCK + slot.b
        } else {
            slot.b
        };
        self.parts.push(DetailPart {
            at: [b, slot.f, slot.t],
            solid,
            finish,
            tag: host,
            flags,
            name: None,
        });
        Some(self.parts.len() - 1)
    }

    /// [`Fit::solid`] for a part in the study's frame.
    pub fn add(&mut self, host: PieceTag, part: Local, finish: FinishKey, flags: RowFlags) -> Option<usize> {
        let solid = part.placed(self.inputs.place);
        self.solid(host, solid, finish, flags)
    }

    /// Ends the item `label`: the parts added since the last mark are its.
    pub fn mark(&mut self, label: &'static str) {
        self.marks.push((label, self.parts.len()));
    }

    /// Hangs a light of `kind` on part `part`, on its `face` ("" none).
    pub fn light(&mut self, part: usize, kind: &'static str, face: &'static str) {
        self.lamps.push(Lamp { part, kind, face });
    }
}

/// The joints' finish key.
pub(crate) fn joint() -> Result<FinishKey> {
    finish_of_key(JOINT)
}

/// A Seat's finish key.
pub(crate) fn seat_finish() -> Result<FinishKey> {
    finish_of_key(SEAT_FINISH)
}

/// The package's parts and lights before their set-back, with each item's mark.
fn collect<'a>(inputs: &'a DetailInputs<'a>) -> Result<Fit<'a>> {
    let mut fit = Fit::new(inputs);
    stone::stone(&mut fit)?;
    pavilion::pavilion(&mut fit)?;
    fittings::fittings(&mut fit)?;
    plants::plants(&mut fit)?;
    terrace::terraces(&mut fit)?;
    Ok(fit)
}

/// One item's tally: its label, its parts, its Seats and its lights.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Tally {
    /// The item ([`Fit::mark`]'s label).
    pub item: &'static str,
    /// Its parts.
    pub parts: usize,
    /// Its Seats among them.
    pub seats: usize,
    /// Its lights.
    pub lights: usize,
}

/// The package's measured counts on the inputs' tower, item by item in the order they are made.
pub fn tally(inputs: &DetailInputs<'_>) -> Result<Vec<Tally>> {
    let fit = collect(inputs)?;
    let mut from = 0;
    let mut out = Vec::new();
    for (item, to) in &fit.marks {
        out.push(Tally {
            item,
            parts: to - from,
            seats: fit.parts[from..*to].iter().filter(|p| p.flags.seat).count(),
            lights: fit.lamps.iter().filter(|l| (from..*to).contains(&l.part)).count(),
        });
        from = *to;
    }
    Ok(out)
}

/// The garden detail on the towers' parks and terraces of the inputs' tower as game rows and lights, by element.
pub fn garden_fit(inputs: &DetailInputs<'_>) -> Result<GameOut> {
    let Fit { parts, lamps, .. } = collect(inputs)?;
    // A part's row is its element's next: the parts keep their order within each element.
    let tower = inputs.place.tower;
    let mut next: BTreeMap<[u32; 3], usize> = BTreeMap::new();
    let index: Vec<usize> = parts
        .iter()
        .map(|p| {
            let n = next.entry(p.at).or_insert(0);
            *n += 1;
            *n - 1
        })
        .collect();
    let lit: Vec<(ElementId, &'static str, &'static str, usize)> = lamps
        .iter()
        .map(|l| {
            let [b, f, t] = parts[l.part].at;
            (
                ElementId::new(tower, KIND.element_kind(), b, f, t),
                l.kind,
                l.face,
                index[l.part],
            )
        })
        .collect();
    let mut out = detail_rows(KIND, parts, inputs)?;
    for (id, kind, face, part) in lit {
        let Some(row) = out.rows.get(&id).and_then(|rows| rows.get(part)) else {
            continue;
        };
        let light = GameLight {
            class: format!("{LIGHT_KIT}{kind}"),
            part,
            face: face.to_owned(),
            range: 0.0,
            angle: 0.0,
            brightness: 0.0,
            colour: String::new(),
            shadows: false,
            enabled: true,
            at: row.part.centre,
        };
        out.lights.entry(id).or_default().push(light);
    }
    Ok(out)
}
