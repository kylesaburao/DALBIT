//! The game layer (the plan's sections 6 and 8): what the study only stands in for, made as game rows beside the
//! lowered study pieces. Each submodule is one wave-2 package's, in its own files: [`rooms`] (L3), [`planting`] (L4),
//! [`park`] and [`ceiling`] (L5), [`seal`] (L6), [`elements`] (L7) and [`show`] (L8). Every package returns a
//! [`GameOut`]; the run merges them with the lowering's rows by element.
//!
//! The detail pass (brief 64 item 31.3) is three more packages, [`glazing`], [`garden_fit`] and [`trim`], each adding
//! rows only in elements of its own kind ([`DetailKind`]) from what [`DetailInputs`] holds, through the one step
//! [`detail_rows`], run in order by [`detail_pass`]; [`strips`] is their shared inset-strip helper, [`played`] their
//! shared keep-out round the rows the show plays and [`layers`] the one table of how their parts leave a plane shared
//! with another finish.
//!
//! [`light_face`] is the one owner of a light's or sign's face on its host's lowered frame.
//!
//! GUST's junction storey under MOONLIGHT's move (brief 66) is [`junction`], behind its one switch; the sky car's bays
//! (brief 68) are [`skycar`], behind its own.
//!
//! The fit-out (brief 64 item 32) is one package per tower floor in [`fitout`], each adding rows, lights and signs
//! only in elements of kind `Fitout`, from what [`fitout::FitoutInputs`] holds, with the shared furniture of
//! [`fitout::pieces`].

pub mod ceiling;
pub mod elements;
pub mod fitout;
pub mod garden_fit;
pub mod glazing;
pub mod ground;
pub mod hall;
pub mod junction;
pub mod layers;
pub mod light_face;
pub mod park;
pub mod planting;
pub mod played;
pub mod rooms;
pub mod seal;
pub mod show;
pub mod skycar;
pub mod strips;
pub mod trim;

use std::collections::{BTreeMap, BTreeSet};

use geom::Vec3;
use seoul_core::finishes::FinishKey;

use crate::game::elements::ElementMap;
use crate::game::ground::StopVolume;
use crate::lower::row::PartRow;
use crate::lower::solid::Solid;
use crate::lower::{Coplanar, Placed, Placement};
use crate::names::{Builder, ElementId, ElementKind};
use crate::study::{PieceTag, Tower};
use crate::{FacadeError, Result};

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

/// One sign, as `seoul_core`'s sign rows take it (`ElementWriter::sign`, the `Signs` table), owned: a SurfaceGui on
/// one face of the part it hangs on (an index into its element's rows), its label fitted to that face's height, so the
/// plate sets the sign's size (`SeoulRowsRead.signLine`). Bilingual text is two signs on two plates, or one text
/// holding both.
#[derive(Clone, Debug, PartialEq)]
pub struct GameSign {
    /// The index of the row it hangs on, in its element's rows.
    pub part: usize,
    /// The face of that part it shows on (an `Enum.NormalId` name).
    pub face: String,
    /// The text, UTF-8 (Hangul included), never the middle dot.
    pub text: String,
    /// A `Kit.Display` family key or an `Enum.Font` name.
    pub font: String,
    /// The text's colour, as a finish key's colour.
    pub colour: String,
    /// Its line rule and light (`seoul_core::rows::names::SIGN_STYLES`).
    pub style: String,
}

/// A package's rows, lights and signs by element.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct GameOut {
    /// The rows of each element.
    pub rows: BTreeMap<ElementId, Vec<GameRow>>,
    /// The lights of each element.
    pub lights: BTreeMap<ElementId, Vec<GameLight>>,
    /// The signs of each element.
    pub signs: BTreeMap<ElementId, Vec<GameSign>>,
}

impl GameOut {
    /// Adds `other`'s rows, lights and signs after this one's, element by element. A light's or sign's row index is
    /// moved by the rows already in its element, whether or not `other` has rows there.
    pub fn merge(&mut self, other: GameOut) {
        let GameOut { rows, lights, signs } = other;
        for (id, lights) in lights {
            let before = self.rows.get(&id).map_or(0, Vec::len);
            let moved = lights.into_iter().map(|mut light| {
                light.part += before;
                light
            });
            self.lights.entry(id).or_default().extend(moved);
        }
        for (id, signs) in signs {
            let before = self.rows.get(&id).map_or(0, Vec::len);
            let moved = signs.into_iter().map(|mut sign| {
                sign.part += before;
                sign
            });
            self.signs.entry(id).or_default().extend(moved);
        }
        for (id, rows) in rows {
            self.rows.entry(id).or_default().extend(rows);
        }
    }
}

/// A detail package's kind: the one [`ElementKind`] its rows go in.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum DetailKind {
    /// [`glazing`]'s.
    Glazing,
    /// [`garden_fit`]'s.
    GardenFit,
    /// [`trim`]'s.
    Trim,
}

impl DetailKind {
    /// Its element kind.
    pub const fn element_kind(self) -> ElementKind {
        match self {
            Self::Glazing => ElementKind::Glazing,
            Self::GardenFit => ElementKind::GardenFit,
            Self::Trim => ElementKind::Trim,
        }
    }
}

/// What a detail package reads: one tower after its lowering and the game packages before the detail pass.
#[derive(Clone, Copy)]
pub struct DetailInputs<'a> {
    /// The tower as the study built it (its boxes, blobs and primitive records).
    pub t: &'a Tower,
    /// The tower's placement: the study's frame in plan.
    pub place: &'a Placement,
    /// Every study piece's element, slot, flags and material, and the glass slices.
    pub map: &'a ElementMap,
    /// Every row made before the package (the lowering's, the earlier game packages' and, in [`detail_pass`], the
    /// earlier detail packages'), which never move: a package's parts are placed against them by layer.
    pub fixed: &'a [&'a PartRow],
    /// The keep-outs: each ground-level stop's reserved volume, which no detail part may enter.
    pub stops: &'a [StopVolume],
    /// The coplanar set-back's Kit values.
    pub coplanar: Coplanar,
    /// The sky car's gate in the park's guard (`skycar::park_gate`), where no guard post stands; `None` with its switch
    /// off.
    pub gate: Option<skycar::ParkGate>,
}

/// A detail package: one tower's inputs to its rows.
type Package = fn(&DetailInputs<'_>) -> Result<GameOut>;

/// The detail pass on the inputs' tower: [`glazing`], [`garden_fit`] and [`trim`] in that order, each placed against
/// the inputs' fixed rows and the rows of the packages before it, which never move (the plan's section 1: "set back
/// against every earlier row"). Each package is placed once, so a later package's part yields to an earlier
/// package's as to any fixed row, and two packages' layers never meet in one placing.
///
/// First it checks that every study drawing call a package reads by site drew on the tower ([`drawn`]).
pub fn detail_pass(inputs: &DetailInputs<'_>) -> Result<GameOut> {
    let calls = glazing::CALLS
        .into_iter()
        .chain(garden_fit::terrace::gate_site::ALL.map(|site| (Builder::Gate, site)))
        .chain(trim::names::SITES.map(|site| (site.builder, site.line)));
    drawn(inputs.t, &calls.collect::<Vec<_>>())?;
    let mut out = GameOut::default();
    let packages: [Package; 3] = [glazing::glazing, garden_fit::garden_fit, trim::trim];
    for package in packages {
        let made = {
            let fixed: Vec<&PartRow> = inputs
                .fixed
                .iter()
                .copied()
                .chain(out.rows.values().flatten().map(|r| &r.part))
                .collect();
            package(&DetailInputs {
                fixed: &fixed,
                ..*inputs
            })?
        };
        out.merge(made);
    }
    Ok(out)
}

/// Checks that each study drawing call a detail package reads, by builder and html line, drew a piece in `t` when `t`
/// holds any of its builder's pieces: [`FacadeError::Undrawn`] for the first that drew none, so a call the package
/// names that the study no longer makes fails rather than leaving the package's parts out.
pub(crate) fn drawn(t: &Tower, calls: &[(Builder, u32)]) -> Result<()> {
    let tags: BTreeSet<(Builder, u32)> = t.pieces().map(|p| (p.tag.builder, p.tag.site)).collect();
    let builders: BTreeSet<Builder> = tags.iter().map(|&(builder, _)| builder).collect();
    match calls
        .iter()
        .find(|call| builders.contains(&call.0) && !tags.contains(*call))
    {
        Some(&(builder, site)) => Err(FacadeError::Undrawn { builder, site }),
        None => Ok(()),
    }
}

/// One part a detail package adds, before its placing by layer.
#[derive(Clone, Debug, PartialEq)]
pub struct DetailPart {
    /// Its element's indices `[b, f, t]` within its package's kind and the tower.
    pub at: [u32; 3],
    /// The solid, in plan space.
    pub solid: Solid,
    /// The finish.
    pub finish: FinishKey,
    /// Its source.
    pub tag: PieceTag,
    /// Its layer: how far its face steps off a plane shared with a different finish ([`layers`]).
    pub layer: layers::DetailLayer,
    /// Its flags.
    pub flags: RowFlags,
    /// The name a runtime reader looks for, or `None`.
    pub name: Option<&'static str>,
}

/// A detail package's parts as game rows, the one way they become rows: each in the element of `kind` at its
/// [`DetailPart::at`] in the inputs' tower (so never in another package's element, a lowered one or a show run's; the
/// lowering writes one row in a package's element, the jeongja's tea table, by `elements::ElementMap`'s tea-table
/// override),
/// placed against the inputs' fixed rows and one another by its layer ([`layers::place`]), then checked against the
/// part limits (`PartRow::of`). No parts give no elements.
///
/// - **The show's keep-out:** a part that comes near a fixed row the show plays ([`played::Played::meets`]) is not
///   made.
/// - **Layers, once:** a face in a plane with a different finish steps back by its part's layer past whatever stands
///   in that plane already, in one placement; no part is tested and moved again.
///
/// No seat is declared ([`detail_rows_seated`] takes them).
pub fn detail_rows(kind: DetailKind, parts: Vec<DetailPart>, inputs: &DetailInputs<'_>) -> Result<GameOut> {
    detail_rows_seated(kind, parts, inputs, &[])
}

/// [`detail_rows`], the parts standing on the package's declared floors `seats` ([`layers::place_seated`]): a part's
/// face lying in one of them, facing into it, is on that floor, so it neither steps nor counts as a shared plane.
pub fn detail_rows_seated(
    kind: DetailKind,
    parts: Vec<DetailPart>,
    inputs: &DetailInputs<'_>,
    seats: &[layers::Seat],
) -> Result<GameOut> {
    let mut out = GameOut::default();
    let played = played::Played::of(inputs);
    let parts: Vec<DetailPart> = parts.into_iter().filter(|p| !played.meets(&p.solid)).collect();
    if parts.is_empty() {
        return Ok(out);
    }
    let tower = inputs.place.tower;
    let mut placed: Vec<Placed> = parts
        .iter()
        .map(|p| {
            let [b, f, t] = p.at;
            Placed {
                element: ElementId::new(tower, kind.element_kind(), b, f, t),
                solid: p.solid,
                finish: p.finish.clone(),
                tag: p.tag,
            }
        })
        .collect();
    let layer_of: Vec<layers::DetailLayer> = parts.iter().map(|p| p.layer).collect();
    layers::place_seated(&mut placed, &layer_of, inputs.fixed, inputs.coplanar, seats)?;
    for (stepped, part) in placed.iter().zip(&parts) {
        out.rows.entry(stepped.element).or_default().push(GameRow {
            part: PartRow::of(&stepped.solid, &stepped.finish, stepped.tag)?,
            flags: part.flags,
            name: part.name,
        });
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::names::Mat;

    /// The made-up call the tower draws at.
    const SITE: u32 = 1;
    /// A call it doesn't make.
    const OTHER: u32 = 2;

    /// A tower with one SKY GATE box at [`SITE`].
    fn tower() -> Tower {
        let mut t = Tower::new();
        t.cursor.set_builder(Builder::Gate);
        t.cursor.set_site(SITE);
        t.box_w(Mat::Stone, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0).unwrap();
        t
    }

    #[test]
    fn a_call_that_drew_nothing_in_its_builders_tower_is_an_error() {
        let t = tower();
        assert_eq!(drawn(&t, &[(Builder::Gate, SITE)]), Ok(()));
        assert_eq!(
            drawn(&t, &[(Builder::Gate, SITE), (Builder::Gate, OTHER)]),
            Err(FacadeError::Undrawn {
                builder: Builder::Gate,
                site: OTHER
            })
        );
        // Another builder's calls aren't read in a tower it didn't draw.
        assert_eq!(drawn(&t, &[(Builder::Gust, OTHER)]), Ok(()));
    }
}
