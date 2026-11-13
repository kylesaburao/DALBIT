//! GUST's junction storey under MOONLIGHT's move (brief 66; `docs/detail-notes/66/move-plan.md` sections 4 and 5): the
//! study's warm prism gives way to clear glazing in GUST's sky-section design at near-view detail, round the
//! building's plate, which becomes the storey's keep-out (`keep::plate`).
//!
//! Everything the move changes in the Towers stands behind one switch, [`GLAZING`], off until gust-sky moves Kit's
//! building frame to the move's site (at today's frame the plate keep-out stands at the old site): with it off, the
//! run is today's. With it on:
//!
//! - the lowering replaces the warm prism (`game::ground::check::is_junction_glow`) by [`GameObject::JunctionGlazing`]
//!   and lowers no rows for it (`lower::lower_switched`);
//! - [`junction`] makes the glazing's rows in GUST's junction element ([`JunctionInputs::element_of`] of the warm
//!   prism's tag, as `game::planting` places its plants), each part placed by its layer against every row made before
//!   it (`game::layers::place`), never moving one; no row of the show's elements changes (the roof lip, html 841, and
//!   the chamfer lines stay as they are).
//!
//! **The spec** is b7's near-view design, which the user accepted (brief 66 answer 20;
//! `docs/detail-notes/66/facade-detail.md`): its artifact's table, piece for piece. The shared surface the class
//! packages build from:
//!
//! - [`table`]: the table (`data/junction_pieces.json`) parsed and checked, [`table::table`] giving
//!   [`table::JunctionTable`]: every [`table::Piece`] and [`table::TableLight`], the finishes as drawn and `K`;
//! - [`keys`]: its names: [`keys::ClassId`], [`keys::Phase`], [`keys::PieceShape`] and the element key
//!   [`keys::JunctionKey`] (`study`, or `junction.<group>.<face>` as [`keys::Group`] and [`keys::Face`]);
//! - [`classes`]: the class map, [`classes::ClassInfo`]: each class's finish, phase, `DetailLayer`, flags and shapes;
//! - [`frame`]: J's frame to the plan through `lower::place` ([`frame::point`], [`frame::solid`]);
//! - [`lights`]: the `kit:Soffit` light kind ([`lights::soffit`]);
//! - [`finish`]: the panes' clear finish, `Kit.SeoulTowers.Finish.TowerClearGlass`, read from Kit.
//!
//! The classes, one submodule each: [`bays`] (the panes and their frame), [`kerb_head`] (the kerb at the slab and the
//! head under the roof), [`posts`] (the posts' shoes and caps), [`braces`] (the braces' gussets and pins), [`ceiling`]
//! (the court's ceiling) and [`doorways`] (the court's phase). Each places against [`Ctx::plate`], the building's plate,
//! so it clears it by construction. None makes a part yet.
//!
//! [`GameObject::JunctionGlazing`]: crate::lower::GameObject::JunctionGlazing

pub mod bays;
pub mod braces;
pub mod ceiling;
pub mod classes;
pub mod doorways;
pub mod finish;
pub mod frame;
pub mod kerb_head;
pub mod keys;
pub mod lights;
pub mod posts;
pub mod table;

use seoul_core::finishes::FinishKey;

use crate::game::ground::check::is_junction_glow;
use crate::game::layers::{self, DetailLayer};
use crate::game::{GameOut, GameRow, RowFlags};
use crate::keep::Junction;
use crate::lower::solid::Solid;
use crate::lower::{Coplanar, PartRow, Placed, Placement};
use crate::names::ElementId;
use crate::study::{PieceTag, Prim, Tower};
use crate::{FacadeError, Result};

/// Whether the move's junction stands in the Towers.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Switch {
    /// Today's junction: the study's warm prism and its whole storey as the keep-out.
    Off,
    /// The move's: the warm prism replaced by the glazing, the building's plate as the keep-out.
    On,
}

impl Switch {
    /// Whether it is on.
    #[must_use]
    pub const fn is_on(self) -> bool {
        matches!(self, Self::On)
    }
}

/// The run's switch: off until gust-sky moves Kit's building frame to the move's site, where the plate keep-out stands
/// (`keep::plate`).
pub const GLAZING: Switch = Switch::Off;
/// Why [`junction`] fails with the switch on and no plate.
pub const NO_PLATE: &str = "the move's junction has no building plate to keep out";

/// What the package reads: one tower after the game packages before it.
#[derive(Clone, Copy)]
pub struct JunctionInputs<'a> {
    /// The move's switch.
    pub switch: Switch,
    /// The tower as the study built it.
    pub t: &'a Tower,
    /// The tower's placement: the study's frame in plan.
    pub place: &'a Placement,
    /// Every study piece's element.
    pub element_of: &'a dyn Fn(&PieceTag) -> ElementId,
    /// Every row made before the package, which never moves: its parts are set back against them.
    pub fixed: &'a [&'a PartRow],
    /// The building's plate, the junction's keep-out under the move (`keep::plate`); `None` with the switch off.
    pub plate: Option<&'a Junction>,
    /// The coplanar set-back's Kit values.
    pub coplanar: Coplanar,
}

/// What each class reads: the inputs, the warm prism the glazing replaces, its element and the plate it keeps out of.
pub struct Ctx<'a> {
    /// The package's inputs.
    pub inputs: &'a JunctionInputs<'a>,
    /// GUST's warm junction prism (html 836): the storey's outline, floor and head.
    pub glow: &'a Prim,
    /// The junction element the warm prism stands in.
    pub home: ElementId,
    /// The building's plate.
    pub plate: &'a Junction,
}

/// One part a class makes, before its set-back.
#[derive(Clone, Debug, PartialEq)]
pub struct JunctionPart {
    /// Its element.
    pub element: ElementId,
    /// The solid, in plan space.
    pub solid: Solid,
    /// The finish.
    pub finish: FinishKey,
    /// Its source: the warm prism's tag.
    pub tag: PieceTag,
    /// Its layer ([`classes::ClassInfo::layer`]).
    pub layer: DetailLayer,
    /// Its flags.
    pub flags: RowFlags,
    /// The name a runtime reader looks for, or `None`.
    pub name: Option<&'static str>,
}

/// The junction's glazing of the inputs' tower as game rows, by element: none with the switch off or on a tower with
/// no warm junction prism; with it on, every class's parts (the module doc), set back against the fixed rows.
pub fn junction(inputs: &JunctionInputs<'_>) -> Result<GameOut> {
    if !inputs.switch.is_on() {
        return Ok(GameOut::default());
    }
    let Some(glow) = inputs.t.prims.iter().find(|p| is_junction_glow(p)) else {
        return Ok(GameOut::default());
    };
    let plate = inputs.plate.ok_or(FacadeError::Junction(NO_PLATE))?;
    let ctx = Ctx {
        inputs,
        glow,
        home: (inputs.element_of)(&glow.tag()),
        plate,
    };
    let mut parts = bays::parts(&ctx)?;
    parts.extend(kerb_head::parts(&ctx)?);
    parts.extend(posts::parts(&ctx)?);
    parts.extend(braces::parts(&ctx)?);
    parts.extend(ceiling::parts(&ctx)?);
    parts.extend(doorways::parts(&ctx)?);
    rows(parts, inputs)
}

/// The parts as game rows in their elements, placed against the inputs' fixed rows and one another by their layers
/// (`game::layers::place`, as `game::detail_rows` places a detail package's), then checked against the part limits
/// (`PartRow::of`). No parts give no elements.
fn rows(parts: Vec<JunctionPart>, inputs: &JunctionInputs<'_>) -> Result<GameOut> {
    let mut out = GameOut::default();
    if parts.is_empty() {
        return Ok(out);
    }
    let mut placed: Vec<Placed> = parts
        .iter()
        .map(|p| Placed {
            element: p.element,
            solid: p.solid,
            finish: p.finish.clone(),
            tag: p.tag,
        })
        .collect();
    let layers: Vec<DetailLayer> = parts.iter().map(|p| p.layer).collect();
    layers::place(&mut placed, &layers, inputs.fixed, inputs.coplanar)?;
    for (stepped, part) in placed.iter().zip(&parts) {
        out.rows.entry(stepped.element).or_default().push(GameRow {
            part: PartRow::of(&stepped.solid, &stepped.finish, stepped.tag)?,
            flags: part.flags,
            name: part.name,
        });
    }
    Ok(out)
}
