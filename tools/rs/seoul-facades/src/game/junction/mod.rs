//! GUST's junction storey under MOONLIGHT's move (brief 66; `docs/detail-notes/66/move-plan.md` sections 4 and 5): the
//! study's warm prism gives way to clear glazing in GUST's sky-section design at near-view detail, round the
//! building's plate, which becomes the storey's keep-out (`keep::plate`).
//!
//! Everything the move changes in the Towers stands behind one switch, [`GLAZING`], which is on, standing on
//! gust-sky's `Kit.Building` frame (the move's site, where the plate keep-out stands). With it off, the run is the
//! junction before the move. With it on:
//!
//! - the lowering replaces the warm prism (`game::ground::check::is_junction_glow`) by [`GameObject::JunctionGlazing`]
//!   and lowers no rows for it (`lower::lower_switched`);
//! - [`junction`] makes the glazing's rows, every built row of the table, in GUST's junction elements (one a key, below;
//!   on the tower of [`JunctionInputs::element_of`] of the warm prism's tag), each part placed by its layer against
//!   every row made before it (`game::layers::place`), never moving one, and the ceiling's lights; no row of the show's
//!   elements changes (the roof lip, html 841, and the chamfer lines stay as they are).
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
//! - [`lights`]: the `kit:Soffit` and `kit:ParkSoffit` light kinds ([`lights::soffit`], [`lights::park_soffit`]);
//! - [`finish`]: the panes' clear finish, `Kit.SeoulTowers.Finish.TowerClearGlass`, read from Kit.
//!
//! The classes, one submodule each, by [`Package::of`]: [`bays`] (the panes and their frame), [`kerb_head`] (the kerb
//! at the slab, the corner drums and the head under the roof), [`posts`] (the inner and corner posts with their shoes
//! and caps, and the roof posts' shoes and caps), [`braces`] (the braces' gussets and pins), [`ceiling`] (the court's
//! ceiling and its lights) and [`doorways`] (the court's phase). Each makes its classes' rows of
//! [`table::JunctionTable::built_for`] the inputs' hall switch as the table has them ([`table_parts`]): the solid
//! through [`frame::solid`], the finish, layer and flags its class's ([`classes::ClassInfo`]), in its key's element
//! ([`Ctx::element`]). The table was drawn against the building's plate ([`Ctx::plate`]), so every part clears it by
//! construction.
//!
//! **Elements:** each key `junction.<group>.<face>` is its own `Kind::Detail` element of GUST's, so one face's
//! fingerprint changes alone: `b` the group's ([`group_b`], from [`ELEMENT_B0`], past every block's `b`), `f` the face's
//! edge ([`keys::Face::edge`]), `t` [`ELEMENT_T`]. An element's rows are its key's built rows in the table's order
//! ([`junction`] sorts every part by its table row), which the lights' part indices and the checks read.
//!
//! [`GameObject::JunctionGlazing`]: crate::lower::GameObject::JunctionGlazing

pub mod bays;
pub mod braces;
pub mod ceiling;
pub mod ceiling_lights;
pub mod classes;
pub mod doorways;
pub mod finish;
pub mod frame;
pub mod kerb_head;
pub mod keys;
pub mod lights;
pub mod posts;
pub mod table;

use std::collections::BTreeMap;

use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;

use crate::game::ground::check::is_junction_glow;
use crate::game::layers::{self, DetailLayer, Seat};
use crate::game::{GameOut, GameRow, RowFlags};
use crate::keep::Junction;
use crate::lower::solid::Solid;
use crate::lower::{Coplanar, PartRow, Placed, Placement};
use crate::names::{DetailOwner, ElementId, ElementKind, detail_range};
use crate::study::{PieceTag, Prim, Tower};
use crate::{FacadeError, Result};
use keys::{ClassId, Group, JunctionKey};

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

/// The run's switch: on for turn 3, standing on gust-sky's `Kit.Building` frame (the move's site, where the plate
/// keep-out stands, `keep::plate`).
pub const GLAZING: Switch = Switch::On;
/// Why [`junction`] fails with the switch on and no plate.
pub const NO_PLATE: &str = "the move's junction has no building plate to keep out";
/// Why [`Ctx::element`] fails for the study's own key.
pub const STUDY_KEY: &str = "the study's own pieces have no element of the junction's";
/// The table's constant (`K`) for the slab's top, which every part standing on the slab stands on.
pub const FOOT: &str = "FOOT";
/// Why [`table_parts`] fails for a built class with no layer or flags.
pub const UNPLAYED_CLASS: &str = "a built class of the junction table has no layer or flags";

/// The junction elements' kind: decor of GUST's junction storey, streamed Atomic (`game::elements`'s rule for a
/// Persistent kind's decor), whose keys mix colliding and non-colliding rows.
pub const ELEMENT_KIND: ElementKind = ElementKind::Detail;
/// The first group's element `b`: the first of the junction's range of GUST's Detail `b` (`names::DETAIL_B`), past every
/// block's.
pub const ELEMENT_B0: u32 = detail_range(DetailOwner::Junction)[0];
/// Every junction element's `t`.
pub const ELEMENT_T: u32 = 0;

/// A group's element `b`: [`ELEMENT_B0`] and the group's place in [`Group::ALL`].
#[must_use]
pub const fn group_b(group: Group) -> u32 {
    ELEMENT_B0
        + match group {
            Group::Bay => 0,
            Group::Braces => 1,
            Group::Posts => 2,
            Group::Ceiling => 3,
            Group::Door => 4,
        }
}

// The groups fill the junction's range of `b`: the last group's is its last.
const _: () = assert!(group_b(Group::Door) == detail_range(DetailOwner::Junction)[1]);

/// The submodule that makes a class's rows.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Package {
    /// [`bays`].
    Bays,
    /// [`kerb_head`].
    KerbHead,
    /// [`posts`].
    Posts,
    /// [`braces`].
    Braces,
    /// [`ceiling`].
    Ceiling,
    /// [`doorways`].
    Doorways,
}

impl Package {
    /// The submodule that makes `class`'s rows; `None` for the study's own classes, which the crate lowers already.
    #[must_use]
    pub const fn of(class: ClassId) -> Option<Self> {
        use ClassId as C;
        Some(match class {
            C::FxMullion | C::FxRing | C::FxRingLine | C::FxBrace | C::FxBraceLine | C::FxPost => return None,
            C::Pane | C::Sub | C::Transom | C::Transom3 | C::RingTransom | C::Bead | C::Closer => Self::Bays,
            C::Kerb | C::KerbJoint | C::KerbReturn | C::Drum | C::Head => Self::KerbHead,
            C::Shoe
            | C::InnerPost
            | C::Cap
            | C::CornerShoe
            | C::CornerPost
            | C::CornerCap
            | C::RoofPostShoe
            | C::RoofPostCap => Self::Posts,
            C::Gusset | C::Pin => Self::Braces,
            C::Trimmer | C::Beam | C::Stub | C::Bracket | C::Rafter | C::Glow | C::Cove | C::CoveLip => Self::Ceiling,
            C::DoorPane
            | C::DoorSub
            | C::DoorKerbJoint
            | C::DoorKerb
            | C::DoorHead
            | C::DoorLeaf
            | C::DoorLeafLine
            | C::DoorThreshold
            | C::DoorBar
            | C::DoorPost
            | C::DoorCanopy
            | C::DoorBracket
            | C::DoorCanopyLine => Self::Doorways,
        })
    }
}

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
    /// The hall's switch (`game::hall::HALL`): with it on, the rows and lights the hall takes out are not built
    /// ([`table::JunctionTable::built_for`]) and the hall's sub-mullions are ([`bays`]).
    pub hall: Switch,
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

impl Ctx<'_> {
    /// The element of the key `key` on the warm prism's tower ([`element_of_key`]).
    pub fn element(&self, key: JunctionKey) -> Result<ElementId> {
        element_of_key(self.home.tower, key)
    }
}

/// The element of the key `key` on `tower`: a [`ELEMENT_KIND`] element at the group's `b` ([`group_b`]), the face's
/// edge and [`ELEMENT_T`]; an error for the study's own key ([`STUDY_KEY`]).
pub fn element_of_key(tower: TowerKey, key: JunctionKey) -> Result<ElementId> {
    let JunctionKey::Element { group, face } = key else {
        return Err(FacadeError::Junction(STUDY_KEY));
    };
    let edge = u32::try_from(face.edge()).map_err(|_| FacadeError::Junction(STUDY_KEY))?;
    Ok(ElementId::new(tower, ELEMENT_KIND, group_b(group), edge, ELEMENT_T))
}

/// Every junction element of `tower` placed by `place` with the hall `hall`, each standing on the slab
/// ([`slab_seat`]): the seats `towers.coplanar` reads (`checks::coplanar::coplanar_seated`).
pub fn seats(tower: TowerKey, place: &Placement, hall: Switch) -> Result<BTreeMap<ElementId, Vec<Seat>>> {
    let seat = slab_seat(place)?;
    table::table()?
        .built_for(hall)?
        .map(|p| Ok((element_of_key(tower, p.key)?, vec![seat])))
        .collect()
}

/// The parts of `package`'s classes: every row of [`table::JunctionTable::built_for`] the inputs' hall switch whose
/// class it makes, in the
/// table's order, each its table row's solid placed by [`frame::solid`], with its class's finish, layer and flags, in
/// its key's element, its source the warm prism's tag.
pub fn table_parts(ctx: &Ctx<'_>, package: Package) -> Result<Vec<JunctionPart>> {
    let t = table::table()?;
    let tag = ctx.glow.tag();
    let mut built = t.built_for(ctx.inputs.hall)?.peekable();
    let mut out = Vec::new();
    for (row, piece) in t.pieces.iter().enumerate() {
        if built.next_if(|b| std::ptr::eq(*b, piece)).is_none() || Package::of(piece.class) != Some(package) {
            continue;
        }
        let class = t.class(piece.class)?;
        let (Some(layer), Some(flags)) = (class.layer, class.flags) else {
            return Err(FacadeError::Junction(UNPLAYED_CLASS));
        };
        out.push(JunctionPart {
            element: ctx.element(piece.key)?,
            solid: frame::solid(ctx.inputs.place, piece),
            finish: class.finish.clone(),
            tag,
            layer,
            flags,
            name: None,
            class: piece.class,
            row,
        });
    }
    Ok(out)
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
    /// Its class.
    pub class: ClassId,
    /// Its row in the table ([`table::JunctionTable::pieces`]).
    pub row: usize,
}

/// The junction's glazing of the inputs' tower as game rows, by element: none with the switch off or on a tower with
/// no warm junction prism; with it on, every class's parts (the module doc) in the table's order, set back against
/// the fixed rows, and the ceiling's lights.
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
    parts.sort_by_key(|p| p.row);
    let lights = ceiling::lights(&ctx, &parts)?;
    let mut out = rows(parts, inputs, slab_seat(inputs.place)?)?;
    out.lights = lights;
    Ok(out)
}

/// The slab's top ([`FOOT`]) in plan space as the parts' declared seat (`game::layers::Seat`): the faces lying on it,
/// facing down into it, are on the slab, so they neither step nor count as a shared plane.
pub fn slab_seat(place: &Placement) -> Result<Seat> {
    let foot = table::table()?.k(FOOT)?;
    let normal = frame::vector(place, DOWN);
    Ok(Seat {
        normal,
        offset: normal.dot(frame::point(place, [0.0, foot, 0.0])),
    })
}

/// Down, J's frame.
const DOWN: [f64; 3] = [0.0, -1.0, 0.0];

/// The parts as game rows in their elements, placed against the inputs' fixed rows and one another by their layers,
/// standing on `seat` (`game::layers::place_seated`, as `game::detail_rows` places a detail package's), then checked
/// against the part limits (`PartRow::of`). No parts give no elements.
fn rows(parts: Vec<JunctionPart>, inputs: &JunctionInputs<'_>, seat: Seat) -> Result<GameOut> {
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
    layers::place_seated(&mut placed, &layers, inputs.fixed, inputs.coplanar, &[seat])?;
    for (stepped, part) in placed.iter().zip(&parts) {
        out.rows.entry(stepped.element).or_default().push(GameRow {
            part: PartRow::of(&stepped.solid, &stepped.finish, stepped.tag)?,
            flags: part.flags,
            name: part.name,
        });
    }
    Ok(out)
}
