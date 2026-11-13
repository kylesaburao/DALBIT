//! The garden detail on the towers' parks and terraces (brief 64 item 31.3), one of the detail pass's three packages.
//! Its contract:
//!
//! - **Additive rows only, in its own elements:** every row is a new part in an element of [`KIND`]
//!   (`towers.<Tower>.garden_fit.<b>.<f>.<t>`, the `b`, `f` and `t` of the study piece the part details, a park
//!   piece's `b` its section past [`PARK_BLOCK`]; [`element_of`]), Atomic. It
//!   never adds a row to an element another package or the lowering makes, and never moves, resizes or removes a row.
//!   Its elements hold no other row but one: the jeongja's tea table, which the lowering writes in its cushions'
//!   element (`game::elements::ElementMap`'s tea-table override).
//!   The study pieces the game builds properly instead (pine trunks, culms, stepping stones, the jeongja's posts and
//!   roof) are `game::park`'s and `game::planting`'s, not this package's.
//! - **Decor, but for what a player sits on or stands against:** a row is decor that never collides ([`FLAGS`]),
//!   except the Seats ([`SEAT`]) and the pieces a player stands on or against ([`SOLID`]: the seating wall, kerbs,
//!   copings, nosings, the jeongja's rails, bench legs and backs).
//! - **Never the show:** it adds nothing to a show run's element (`towers.<Tower>.show.*`) and lays nothing on the lip
//!   rings and chamfer lines the show plays.
//! - **Placed by layer against what stands:** its parts are placed once against [`DetailInputs::fixed`] (the lowered
//!   rows, the earlier game packages' and the glazing's, which never move) and one another by each part's
//!   [`DetailLayer`] (`game::layers`), in [`detail_rows_seated`], standing on the floors its plants stand on
//!   ([`Fit::floor`]: GUST's planted steps' tops under the understorey shrubs): a face lying in one of them, facing
//!   down into it, is on that floor and never steps.
//! - **Keep-outs first:** a part whose centre a stop's reserved volume holds ([`DetailInputs::stops`]), or that comes
//!   near a row the show plays (`game::played`), is not made, and its item counts it ([`Tally::kept_out`]). A part
//!   whose host piece is no piece of the tower, or whose host's rows are missing, is an error ([`NO_HOST`]), never a
//!   skip.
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
use spatial::{Grid3, SpatialError};

use super::ceiling::finish as finish_of_key;
use super::elements::{ElementMap, Kind, Slot};
use super::layers::{DetailLayer, Seat};
use super::park::solids::Local;
use super::park::{DECOR, WALK_FLAGS, seats::SEAT_FINISH};
use super::planting::plants::{Mass, PlantKind, plants as all_plants};
use super::played::Played;
use super::strips::Keep;
use super::{DetailInputs, DetailKind, DetailPart, GameLight, GameOut, RowFlags, detail_rows_seated};
use crate::Result;
use crate::keep::column::INDEX_CELL;
use crate::lower::LowerError;
use crate::lower::Placement;
use crate::lower::finish::finish as finish_of_mat;
use crate::lower::limits::EPS;
use crate::lower::row::PartRow;
use crate::lower::solid::Solid;
use crate::names::{ElementId, Mat};
use crate::study::{PieceTag, Tower};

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
/// The jeongja's four cushion Seats' row names, in the order [`pavilion`] places them: the centre block's +x side,
/// its -x side, its +z side, its -z side (the study's axes).
pub const TEA_CUSHIONS: [&str; 4] = ["TeaCushion1", "TeaCushion2", "TeaCushion3", "TeaCushion4"];
/// The least size the package gives a part where it could be thinner: over the lowering's thinnest part
/// (`lower::limits::MIN_THICKNESS`) by enough that a face stepping back by the coplanar set, even twice, leaves it
/// no thinner.
pub const THIN: f64 = 0.2;
/// How far a foot plate round a drawn post (a table's pedestal, a telescope's base) is let into the floor it stands
/// on: its foot lies inside the floor, never in the plane of the post's foot, whatever their finishes. Less than any
/// floor is thick, and short of the study's own let-ins (an umbrella's pole goes half the package's least size into
/// its deck), so the foot meets none of theirs either.
pub const FOOT_SINK: f64 = THIN / 4.0;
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
/// Why the package fails on a host piece that is no piece of the tower, or whose rows it reads are missing.
pub const NO_HOST: &str = "the garden detail's host piece has no element or none of the rows the detail reads";
/// Why the package fails on a light whose part has no row.
pub const NO_LAMP_PART: &str = "the garden detail hangs a light on a part that has no row";

/// The indices `[b, f, t]` of the package's element for the parts that detail a piece at `slot`: the slot's, a park
/// piece's `b` past [`PARK_BLOCK`].
pub fn at_of(slot: &Slot) -> [u32; 3] {
    let b = if slot.kind == Kind::Park {
        PARK_BLOCK + slot.b
    } else {
        slot.b
    };
    [b, slot.f, slot.t]
}

/// The package's element for the parts that detail a piece at `slot` ([`at_of`]).
pub fn element_of(slot: &Slot) -> ElementId {
    let [b, f, t] = at_of(slot);
    ElementId::new(slot.tower, KIND.element_kind(), b, f, t)
}

/// The error for a host piece the package can't read ([`NO_HOST`]).
pub(crate) fn no_host(tag: PieceTag) -> LowerError {
    LowerError::Unmapped { tag, why: NO_HOST }
}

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
    /// The parts, before their placing by layer.
    pub parts: Vec<DetailPart>,
    /// The lights.
    pub lamps: Vec<Lamp>,
    /// The items made so far, each with the parts made and the parts kept out up to its end ([`Fit::mark`]).
    pub marks: Vec<(&'static str, usize, usize)>,
    /// The floors the parts stand on, each once ([`Fit::floor`]).
    pub floors: Vec<Seat>,
    /// The parts kept out so far (a stop's volume, the show's rows).
    kept_out: usize,
    /// The fixed rows by their source, the first of each.
    rows: BTreeMap<PieceTag, &'a PartRow>,
    /// The rows the show plays.
    played: Played,
    /// The fixed rows' bounds, indexed: what stands near a strip ([`Fit::keeps`]).
    index: Grid3<usize>,
}

impl<'a> Fit<'a> {
    fn new(inputs: &'a DetailInputs<'a>) -> Result<Self> {
        let mut rows = BTreeMap::new();
        let failed = |e: SpatialError| LowerError::Index { why: e.to_string() };
        let mut index = Grid3::new(INDEX_CELL).map_err(failed)?;
        for (i, row) in inputs.fixed.iter().enumerate() {
            rows.entry(row.tag).or_insert(*row);
            let at = Keep::of_row(row, 0.0)
                .bounds()
                .map_err(|e| LowerError::Index { why: e.to_string() })?;
            index.insert(i, at).map_err(failed)?;
        }
        Ok(Self {
            inputs,
            parts: Vec::new(),
            lamps: Vec::new(),
            marks: Vec::new(),
            floors: Vec::new(),
            kept_out: 0,
            rows,
            played: Played::of(inputs),
            index,
        })
    }

    /// What a joint strip laid on `host` keeps clear of where it lies at `strip` ([`super::strips::cut`]): every
    /// fixed row near it of another piece and another finish than the joints', kept the coplanar set clear, so a
    /// strip enters none and ends in none of its faces' planes.
    pub fn keeps(&self, host: PieceTag, strip: &Solid) -> Result<Vec<Keep>> {
        let set = self.inputs.coplanar.set;
        let joint = joint()?;
        let near = Keep::of_solid(strip, 0.0)
            .bounds()
            .and_then(|b| b.expand(set))
            .map_err(|e| LowerError::Index { why: e.to_string() })?;
        let mut ids = self
            .index
            .query(&near)
            .map_err(|e| LowerError::Index { why: e.to_string() })?;
        ids.sort_unstable();
        Ok(ids
            .into_iter()
            .map(|i| self.inputs.fixed[i])
            .filter(|r| r.tag != host && r.finish != joint)
            .map(|r| Keep::of_row(r, set))
            .collect())
    }

    /// The finish of the study material `mat` on the inputs' tower.
    pub fn finish(&self, mat: Mat) -> FinishKey {
        finish_of_mat(mat, self.inputs.place.tower)
    }

    /// The first fixed row whose source is `tag` (a study piece's lowered row, a game package's row); an error
    /// ([`NO_HOST`]) when there is none.
    pub fn row(&self, tag: &PieceTag) -> Result<&'a PartRow> {
        Ok(self.rows.get(tag).copied().ok_or_else(|| no_host(*tag))?)
    }

    /// Every fixed row.
    pub fn fixed(&self) -> &'a [&'a PartRow] {
        self.inputs.fixed
    }

    /// Adds a part of class `layer` in plan space that details the study piece `host`, in the element of the
    /// package's kind at the host's `b`, `f` and `t`: its index, or `None` when a keep-out holds it (a stop's volume
    /// holds its centre, or it comes near a row the show plays), which its item counts. An error ([`NO_HOST`]) when
    /// the host is no piece of the tower.
    pub fn solid(
        &mut self,
        host: PieceTag,
        solid: Solid,
        finish: FinishKey,
        flags: RowFlags,
        layer: DetailLayer,
    ) -> Result<Option<usize>> {
        let slot = self.inputs.map.placed(&host).ok_or_else(|| no_host(host))?.slot;
        if self.inputs.stops.iter().any(|s| s.holds(solid.centre)) || self.played.meets(&solid) {
            self.kept_out += 1;
            return Ok(None);
        }
        self.parts.push(DetailPart {
            at: at_of(&slot),
            solid,
            finish,
            tag: host,
            layer,
            flags,
            name: None,
        });
        Ok(Some(self.parts.len() - 1))
    }

    /// [`Fit::solid`] for a part in the study's frame.
    pub fn add(
        &mut self,
        host: PieceTag,
        part: Local,
        finish: FinishKey,
        flags: RowFlags,
        layer: DetailLayer,
    ) -> Result<Option<usize>> {
        let solid = part.placed(self.inputs.place);
        self.solid(host, solid, finish, flags, layer)
    }

    /// Ends the item `label`: the parts added and kept out since the last mark are its.
    pub fn mark(&mut self, label: &'static str) {
        self.marks.push((label, self.parts.len(), self.kept_out));
    }

    /// Declares the level floor at study height `y` as one the parts stand on (`game::layers::Seat`): its plane in plan
    /// space, facing down into it, once however many parts stand there.
    pub fn floor(&mut self, y: f64) {
        add_floor(&mut self.floors, floor_at(self.inputs.place, y));
    }

    /// Hangs a light of `kind` on part `part`, on its `face` ("" none).
    pub fn light(&mut self, part: usize, kind: &'static str, face: &'static str) {
        self.lamps.push(Lamp { part, kind, face });
    }
}

/// Down, the study's frame.
const DOWN: [f64; 3] = [0.0, -1.0, 0.0];

/// The level floor at study height `y` of a tower placed by `place`, as a declared seat (`game::layers::Seat`): its
/// plane in plan space, facing down into it.
fn floor_at(place: &Placement, y: f64) -> Seat {
    let normal = place.vector(DOWN);
    Seat {
        normal,
        offset: normal.dot(place.point([0.0, y, 0.0])),
    }
}

/// Adds `seat` to `floors` unless one of them is its plane already.
fn add_floor(floors: &mut Vec<Seat>, seat: Seat) {
    let same = |s: &Seat| s.normal == seat.normal && (s.offset - seat.offset).abs() <= EPS;
    if !floors.iter().any(same) {
        floors.push(seat);
    }
}

/// Every element of the package's kind on `t` placed by `place` that holds a tree's detail, each standing on the
/// floors its shrubs stand on ([`Fit::floor`]: the feet of the trees [`plants::shrubbed`] names): the seats
/// `towers.coplanar` reads (`checks::coplanar::coplanar_seated`), as the junction's and the hall's. None on a tower with
/// no shrub.
pub fn seats(t: &Tower, place: &Placement) -> Result<BTreeMap<ElementId, Vec<Seat>>> {
    let all = all_plants(t)?;
    let trees: Vec<&Mass> = all
        .iter()
        .filter(|p| p.kind == PlantKind::Tree)
        .flat_map(|p| &p.masses)
        .collect();
    let mut floors = Vec::new();
    for mass in trees.iter().filter(|m| plants::shrubbed(place.tower, m)) {
        add_floor(&mut floors, floor_at(place, plants::tree_foot(mass).y));
    }
    if floors.is_empty() {
        return Ok(BTreeMap::new());
    }
    let map = ElementMap::of(place.tower, t, &t.prims)?;
    trees
        .iter()
        .map(|m| {
            let slot = map.placed(&m.tag).ok_or_else(|| no_host(m.tag))?.slot;
            Ok((element_of(&slot), floors.clone()))
        })
        .collect()
}

/// The joints' finish key.
pub(crate) fn joint() -> Result<FinishKey> {
    finish_of_key(JOINT)
}

/// A Seat's finish key.
pub(crate) fn seat_finish() -> Result<FinishKey> {
    finish_of_key(SEAT_FINISH)
}

/// The package's parts and lights before their placing by layer, with each item's mark.
fn collect<'a>(inputs: &'a DetailInputs<'a>) -> Result<Fit<'a>> {
    let mut fit = Fit::new(inputs)?;
    stone::stone(&mut fit)?;
    pavilion::pavilion(&mut fit)?;
    fittings::fittings(&mut fit)?;
    plants::plants(&mut fit)?;
    terrace::terraces(&mut fit)?;
    Ok(fit)
}

/// One item's tally: its label, its parts, its Seats and its lights, and the parts its keep-outs held back.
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
    /// The parts a keep-out held back (a stop's volume, the show's rows): not made.
    pub kept_out: usize,
}

/// The package's measured counts on the inputs' tower, item by item in the order they are made.
pub fn tally(inputs: &DetailInputs<'_>) -> Result<Vec<Tally>> {
    let fit = collect(inputs)?;
    let (mut from, mut held) = (0, 0);
    let mut out = Vec::new();
    for &(item, to, kept) in &fit.marks {
        out.push(Tally {
            item,
            parts: to - from,
            seats: fit.parts[from..to].iter().filter(|p| p.flags.seat).count(),
            lights: fit.lamps.iter().filter(|l| (from..to).contains(&l.part)).count(),
            kept_out: kept - held,
        });
        (from, held) = (to, kept);
    }
    Ok(out)
}

/// The garden detail on the towers' parks and terraces of the inputs' tower as game rows and lights, by element.
pub fn garden_fit(inputs: &DetailInputs<'_>) -> Result<GameOut> {
    let Fit {
        parts, lamps, floors, ..
    } = collect(inputs)?;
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
    let lit: Vec<(ElementId, &'static str, &'static str, usize, PieceTag)> = lamps
        .iter()
        .map(|l| {
            let [b, f, t] = parts[l.part].at;
            (
                ElementId::new(tower, KIND.element_kind(), b, f, t),
                l.kind,
                l.face,
                index[l.part],
                parts[l.part].tag,
            )
        })
        .collect();
    // Every part was made past its keep-outs (`Fit::solid`) and the layers move but never drop one, so each light's
    // part is its element's row at its index.
    let mut out = detail_rows_seated(KIND, parts, inputs, &floors)?;
    for (id, kind, face, part, tag) in lit {
        let row = out
            .rows
            .get(&id)
            .and_then(|rows| rows.get(part))
            .ok_or(LowerError::Unmapped { tag, why: NO_LAMP_PART })?;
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
