//! The drum-side interface band (G2; the plan's section 8 item 4, section 9's `interface-band` keep-out and
//! `towers.interface-parity`): where each tower meets the stadium drum, today's landing geometry stays, so the Python
//! Roof, Stadium and Production land on it without regenerating. Its rows are today's Python Towers rows of those
//! classes ([`Class`]), in two kinds:
//! - [`LAW`]: built from the tower's stone spec, its placed form, its joint record and Kit, with row parity to today's
//!   rows (`tests/interface_parity.rs`): [`pilaster`] (GUST's and SKY GATE's pilasters and caps) and [`neck`] (the
//!   passage's opening and the neck's glass end walls);
//! - [`COPIED`]: the landing pieces copied verbatim from today's page (brief 64 item 27, "Copy landing pieces"), from
//!   [`copied`]'s data file: the neck's roof, SKY GATE's shoes, bearer and bearer beam, the roof seats and the tie shoes'
//!   stone (the rows the Roof's and the forks' tie plates land on), NEEDLE's seat patch and its fin stub. No other row
//!   of today's towers goes into an element.
//!
//! [`interface`] gives the band's rows, one element per class (`towers.<Tower>.interface.<b>.0.0`, `b` the class's
//! place in [`Class::ALL`]), and its keep-out solids for `keep::Inputs::interface_band`: every row's volume and the
//! passage's opening from the street to the drum's top, so the study's collar and facade pieces stop at the band. The
//! joint block (27.67 to 67) is the Stadium's rows (`seoul_stadium_joint_block.build`, the Stadium page), not the
//! Towers': the band reserves its volume through the passage's opening and builds no rows for it.
//!
//! Each row stands for the study's `collar` call (the band replaces the collar's pieces in the drum sector), its tag the
//! tower's builder, [`Helper::Collar`] at the `collar` function's line, numbered across the tower.

pub mod copied;
pub mod error;
pub mod neck;
pub mod pilaster;
pub mod plumb;

use geom::Solid;
use kit::Kit;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, GLASS_T_PATH};
use seoul_core::consts::seat::SHOE_ROLE;
use seoul_core::consts::towers::{BEARER_BEAM_ROLE, COMPONENT_CAP, COMPONENT_PILASTER};
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::joint::JointRecord;
use seoul_core::facts::stone::TowerStoneSpec;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::frames::Frames;
use seoul_towers::spec::values::{SpecValues, TowerValues};

pub use error::{InterfaceError, Result};

use crate::game::{GameOut, GameRow, RowFlags};
use crate::lower::row::PartRow;
use crate::names::{Builder, ElementId, ElementKind, Helper, StudyFn, StudyTower, named_enum};
use crate::study::PieceTag;
use pilaster::Push;
use plumb::PlumbBox;

/// `seoul_towers_layout.ROLE["neck_glass"]` (`:154`): the neck's glass end walls' Meta component.
pub const NECK_GLASS: &str = "lobby_joint_glazing";
/// `seoul_towers_layout.ROLE["neck"]` (`:153`): the neck's roof's Meta component.
pub const NECK_ROOF: &str = "lobby_joint_roof";
/// `seoul_towers_roof_brace.BEARER_ROLE` (`:95`): SKY GATE's tip bearer's Meta component.
pub const BEARER_ROLE: &str = "roofseat_bearer";
/// `seoul_towerkit_values.FIN` (`:188`): the pilasters' and their caps' stone.
pub const FIN_FINISH: &str = "K:SeoulTowers.TowerFin";
/// `seoul_towers_layout.FIN_GLASS` (`:119`): the neck's glass.
pub const GLASS_FINISH: &str = "P:Glass";

named_enum! {
    /// A class of the band's rows: a class of one Python Meta component is named by it; the landing classes that have
    /// none are named for what lands on them (the extractor's selection, `tests/interface_copied.rs`).
    pub enum Class {
        /// A housed column's pilaster (`seoul_towerkit_fin.COMPONENT_PILASTER`).
        Pilaster => COMPONENT_PILASTER,
        /// The cap on a pilaster (`seoul_towerkit_cap.COMPONENT_CAP`).
        PilasterCap => COMPONENT_CAP,
        /// The neck's glass end walls.
        NeckGlass => NECK_GLASS,
        /// The neck's roof over the passage.
        NeckRoof => NECK_ROOF,
        /// SKY GATE's roof seat shoes (`seoul_towers_roof_seat.SHOE_ROLE`).
        Shoe => SHOE_ROLE,
        /// SKY GATE's tip bearer's plates, caps, brace and wedges.
        Bearer => BEARER_ROLE,
        /// SKY GATE's tip bearer's beam (`seoul_towers_roof_brace.BEARER_BEAM_ROLE`).
        BearerBeam => BEARER_BEAM_ROLE,
        /// NEEDLE's drum-side fin stub: the whole fin a tie plate lands on.
        FinStub => "fin_stub",
        /// NEEDLE's seat patch: the stone its roof spine's end plate lands on (b3's post-trim build).
        SeatPatch => "seat_patch",
        /// The stone a fork tie's end plate lands on.
        TieShoe => "tie_shoe",
        /// The stone a roof piece lands on (its tower edge, spine end plates, fin curbs and edge end plates).
        RoofSeat => "roof_seat",
    }
}

/// The classes built from the laws (`tests/interface_parity.rs`).
pub const LAW: [Class; 3] = [Class::Pilaster, Class::PilasterCap, Class::NeckGlass];
/// The classes copied verbatim from today's page ([`copied`]).
pub const COPIED: [Class; 8] = [
    Class::NeckRoof,
    Class::Shoe,
    Class::Bearer,
    Class::BearerBeam,
    Class::FinStub,
    Class::SeatPatch,
    Class::TieShoe,
    Class::RoofSeat,
];

impl Class {
    /// Its element in `tower`: `towers.<Tower>.interface.<b>.0.0`, `b` its place in [`Class::ALL`].
    #[must_use]
    pub fn element(self, tower: TowerKey) -> ElementId {
        // A fieldless enum's discriminant is its place in the table.
        ElementId::new(tower, ElementKind::Interface, self as u32, 0, 0)
    }
}

/// The Kit values the band reads (`Kit.Detail`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct InterfaceKit {
    /// `GLASS_T`: the neck's glass (`seoul_towers_values.KIT_GLASS_T`).
    pub glass_t: f64,
    /// `COPLANAR_SET` (`seoul_towers_values.SET`).
    pub set: f64,
}

impl InterfaceKit {
    /// Reads them from `kit`.
    pub fn from_kit(kit: &Kit) -> Result<Self> {
        Ok(Self {
            glass_t: kit.number(&GLASS_T_PATH)?,
            set: kit.number(&COPLANAR_SET_PATH)?,
        })
    }
}

/// What the band is built from, all of one tower.
#[derive(Clone, Copy, Debug)]
pub struct Inputs<'a> {
    /// The frames (`seoul_core::frames`).
    pub frames: &'a Frames,
    /// Its placed form (`seoul.towers.form.<Tower>`).
    pub form: &'a PlacedForm,
    /// Its joint record (`seoul.towers.joint.<Tower>`).
    pub joint: &'a JointRecord,
    /// Its stone spec (`seoul.towers.stone_spec.<Tower>`).
    pub spec: &'a TowerStoneSpec,
    /// Its spec's values (the pilasters' Kit values).
    pub values: &'a SpecValues,
    /// Kit's values.
    pub kit: InterfaceKit,
}

/// The band of one tower: its rows by element and its keep-out solids.
#[derive(Clone, Debug, Default)]
pub struct InterfaceOut {
    /// The rows, one element per class built.
    pub rows: GameOut,
    /// The keep-out solids (`keep::Inputs::interface_band`).
    pub band: Vec<Solid>,
}

/// Every law-built row collides (none is decor in the Python: no `d` flag); locking is not a flag (`RowFlags`).
const SOLID: RowFlags = RowFlags {
    collide: true,
    seat: false,
    shadow: true,
};

/// `t`'s interface band (module doc).
pub fn interface(t: TowerKey, inputs: &Inputs<'_>) -> Result<InterfaceOut> {
    let tower = t.key();
    if inputs.spec.key != t || inputs.joint.key != t {
        return Err(InterfaceError::input(
            tower,
            "the inputs",
            "another tower's spec or joint",
        ));
    }
    let pilaster_kit = match &inputs.values.tower {
        TowerValues::Gust(v) => Some((&v.pilaster, Push::Pushed)),
        TowerValues::SkyGate(k) => Some((k, Push::Plan)),
        TowerValues::Needle(_) => None,
    };
    let mut out = Rows::new(t);
    let stone = FinishKey::parse(FIN_FINISH)?;
    for p in pilaster::pilasters(inputs.spec, pilaster_kit)? {
        out.push(Class::Pilaster, &p.body, &stone)?;
        out.push(Class::PilasterCap, &p.cap, &stone)?;
    }
    let neck = neck::neck(tower, inputs.frames, inputs.form, inputs.joint, &inputs.kit)?;
    let glass = FinishKey::parse(GLASS_FINISH)?;
    for w in &neck.walls {
        out.push(Class::NeckGlass, w, &glass)?;
    }
    out.band.push(neck.passage.solid()?);
    for row in copied::copied()?.rows.iter().filter(|r| r.tower == tower) {
        let class = Class::from_key(&row.class)
            .filter(|c| COPIED.contains(c))
            .ok_or_else(|| InterfaceError::input(tower, "a copied row's class", row.class.clone()))?;
        let tag = out.tag();
        out.add(class, row.row(tag)?, row.row_flags(), row.solid()?);
    }
    Ok(InterfaceOut {
        rows: out.rows,
        band: out.band,
    })
}

/// The band as it is built.
struct Rows {
    /// The tower.
    tower: TowerKey,
    /// The rows by element.
    rows: GameOut,
    /// The keep-out solids.
    band: Vec<Solid>,
    /// The next row's call, numbered across the tower so each row's tag (its name in the checks) is its own.
    call: u32,
}

impl Rows {
    fn new(tower: TowerKey) -> Self {
        Self {
            tower,
            rows: GameOut::default(),
            band: Vec::new(),
            call: 0,
        }
    }

    /// The next row's tag.
    fn tag(&mut self) -> PieceTag {
        let tag = PieceTag {
            builder: builder_of(self.tower),
            helper: Helper::Collar,
            site: StudyFn::Collar.line(),
            call: self.call,
        };
        self.call += 1;
        tag
    }

    /// Adds `part` with `flags` to `class`'s element, and `solid` to the band.
    fn add(&mut self, class: Class, part: PartRow, flags: RowFlags, solid: Solid) {
        let rows = self.rows.rows.entry(class.element(self.tower)).or_default();
        rows.push(GameRow {
            part,
            flags,
            name: None,
        });
        self.band.push(solid);
    }

    /// Adds `b`'s row in `finish` to `class`'s element, and its volume to the band.
    fn push(&mut self, class: Class, b: &PlumbBox, finish: &FinishKey) -> Result<()> {
        let tag = self.tag();
        let solid = b.solid()?;
        self.add(class, b.row(finish, tag), SOLID, solid);
        Ok(())
    }
}

/// The study builder that draws `tower`.
fn builder_of(tower: TowerKey) -> Builder {
    match StudyTower::of_tower_key(tower) {
        StudyTower::Gust => Builder::Gust,
        StudyTower::Needle => Builder::Needle,
        StudyTower::Gate => Builder::Gate,
    }
}
