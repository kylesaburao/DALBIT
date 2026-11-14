//! The bays' table: [`DATA_FILE`], the accepted bays page's model (`docs/detail-notes/68/bays/bays.js`, by the git
//! blob id the file's `source` names) as `oracle/skycar_bays.js` writes it: the car's and the pad's dimensions, the page's
//! named constants (`K`) and each bay's option and counted parts, each as the page draws it. The build matches it part
//! for part.
//!
//! [`table`] parses the embedded file once into [`BaysTable`]. MOONLIGHT's bay is in J's frame (x east, z south, y
//! studs over the street less [`Frame::Moonlight`]'s datum), the Sky Garden's in SKY GATE's study frame (x along the
//! park's guard, z out toward GUST, y over the park's datum); `frame` says how each goes to the plan.
//!
//! The loader checks what it parses: every part is one of the page's kinds with the fields its kind needs, every
//! finish names one the build knows ([`Finish`]), every text's plate is an earlier part of its bay, and each bay's pads
//! are three.

use std::sync::OnceLock;

use serde::Deserialize;

use crate::{FacadeError, Result};

/// The data file, relative to the crate's folder.
pub const DATA_FILE: &str = "data/skycar_pieces.json";
/// Its text, embedded (`build.rs` hashes it into the code fingerprint).
const DATA: &str = include_str!("../../../data/skycar_pieces.json");
/// A bay's pads: two Home pads and one Arrival pad (brief 68 item 46).
pub const PADS: usize = 3;
/// The page's Home pads: the first two of a bay's pads (its last is the Arrival pad).
pub const HOME_PADS: usize = 2;

/// The page's groups the build reads by name (bays.js's `grp`).
pub mod group {
    /// The lobby's ceiling and its light lines.
    pub const CEILING: &str = "Ceiling and light";
    /// The bay stand.
    pub const STAND: &str = "Host stand";
    /// The bar.
    pub const BAR: &str = "Bar";
    /// MOONLIGHT's SKY CAR signs.
    pub const SIGNS: &str = "SKY CAR signs";
    /// The Sky Garden's waiting bench and signs.
    pub const BENCH: &str = "Bench and signs";
    /// A deck.
    pub const DECK: &str = "Deck";
    /// A deck's guard.
    pub const GUARD: &str = "Guard";
    /// The pads.
    pub const PADS: &str = "Pads";
    /// The Sky Garden's gate in the park's guard.
    pub const GATE: &str = "Gate in the guard";
}

/// The car's dimensions as the page draws it (the accepted Lens's).
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
#[serde(rename_all = "SCREAMING_SNAKE_CASE")]
pub struct Car {
    /// Its length.
    pub l: f64,
    /// Its width.
    pub w: f64,
    /// Its floor's height over the pad when it rests on its legs.
    pub rest: f64,
}

/// The pad's dimensions, sized from the car.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
#[serde(rename_all = "SCREAMING_SNAKE_CASE")]
pub struct Pad {
    /// The touchdown ring's outer diameter.
    pub ring_od: f64,
    /// Its width.
    pub ring_w: f64,
    /// The edge lights' circle's radius.
    pub light_r: f64,
    /// The edge lights.
    pub lights: usize,
    /// The car's half diagonal, its flight envelope's radius.
    pub route_r: f64,
}

/// The page's named constants (`K`).
#[derive(Clone, Debug, PartialEq, Deserialize)]
#[serde(rename_all = "SCREAMING_SNAKE_CASE")]
pub struct Constants {
    /// MOONLIGHT's deck and lobby floor, over J's datum.
    pub f: f64,
    /// J's south face line.
    pub face: f64,
    /// GUST's mullion lines on it.
    pub mx: Vec<f64>,
    /// The lobby's west and east lines.
    pub lx0: f64,
    /// See [`Constants::lx0`].
    pub lx1: f64,
    /// The lobby's front line.
    pub front: f64,
    /// The lobby slab's front edge, the deck's inner edge.
    pub slab_z: f64,
    /// The roof posts' x on their line.
    pub posts: Vec<f64>,
    /// The roof posts' line.
    pub post_z: f64,
    /// The bridge door's centre.
    pub door_x: f64,
    /// A sliding door's clear width.
    pub door_w: f64,
    /// The deck door's centre.
    pub exit_x: f64,
    /// The Sky Garden deck's rise over the park's datum.
    pub rise: f64,
    /// The gate's two posts' x on the park's guard.
    pub gate: [f64; 2],
}

/// A bay's option as the page chose it.
#[derive(Clone, Debug, PartialEq, Deserialize)]
pub struct Opt {
    /// Its name.
    pub name: String,
    /// The deck's far edge, along z.
    pub z1: f64,
    /// The pads' centres (x, z), in the page's order: two Home pads, then the Arrival pad.
    pub pads: Vec<[f64; 2]>,
}

/// A part's finish, as the page names it: a tower finish (`Kit.SeoulTowers.Finish`) or a house swatch (`Kit.Palette`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Deserialize)]
pub enum Finish {
    /// Kit.SeoulTowers.Finish's.
    TowerSteel,
    /// Kit.SeoulTowers.Finish's.
    TowerAccentMetalGust,
    /// Kit.SeoulTowers.Finish's.
    TowerAccentMetalSkyGate,
    /// Kit.SeoulTowers.Finish's.
    TowerClearGlass,
    /// Kit.SeoulTowers.Finish's.
    TowerGuardGlass,
    /// Kit.SeoulTowers.Finish's.
    TowerConcrete,
    /// Kit.SeoulTowers.Finish's.
    TowerJoint,
    /// Kit.SeoulTowers.Finish's.
    TowerOak,
    /// Kit.SeoulTowers.Finish's.
    TowerSoffit,
    /// Kit.SeoulTowers.Finish's.
    TowerStone,
    /// Kit.SeoulTowers.Finish's.
    TowerPave,
    /// Kit.SeoulTowers.Finish's.
    TowerBronze,
    /// Kit.SeoulTowers.Finish's.
    TowerRail,
    /// Kit.SeoulTowers.Finish's.
    TowerLeaf,
    /// Kit.Palette's.
    Brass,
    /// Kit.Palette's.
    BlackStone,
    /// Kit.Palette's.
    Black,
    /// Kit.Palette's.
    Hood,
    /// Kit.Palette's.
    Glow,
    /// Kit.Palette's.
    Glass,
    /// Kit.Palette's.
    SojuGlass,
    /// Kit.Palette's.
    Ceramic,
    /// Kit.Palette's.
    Walnut,
    /// Kit.Palette's.
    OatmealLinen,
    /// Kit.Palette's.
    CognacLeather,
    /// Kit.Palette's.
    Stainless,
}

/// An upright or lying cylinder's axis, the page's frame (its value the axis's index: x 0, up 1, z 2).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Axis {
    /// Along x.
    X,
    /// Up.
    Y,
    /// Along z.
    Z,
}

/// The face a text shows on, the page's frame: toward -z, +z, -x, +x or up.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
pub enum Face {
    /// Toward -z.
    #[serde(rename = "n")]
    North,
    /// Toward +z.
    #[serde(rename = "s")]
    South,
    /// Toward -x.
    #[serde(rename = "w")]
    West,
    /// Toward +x.
    #[serde(rename = "e")]
    East,
}

/// A part's shape, as the page draws it.
#[derive(Clone, Debug, PartialEq)]
pub enum Shape {
    /// A box, its centre and sizes along the frame's axes.
    Box {
        /// The centre.
        c: [f64; 3],
        /// The sizes.
        s: [f64; 3],
    },
    /// A turned box: its centre, its sizes along its own axes and its turn (three.js's Euler, XYZ order, radians).
    Turned {
        /// The centre.
        c: [f64; 3],
        /// The sizes.
        s: [f64; 3],
        /// The turn.
        rot: [f64; 3],
    },
    /// A cylinder: its centre, diameter, length and axis.
    Cyl {
        /// The centre.
        c: [f64; 3],
        /// The diameter.
        d: f64,
        /// The length.
        len: f64,
        /// The axis.
        axis: Axis,
    },
    /// A member whose top is level at `y_top` and whose depth runs from `d0` at `a0` to `d1` at `a1` along `axis`
    /// (x or z), `b0` to `b1` across: a Block over a WedgePart.
    Taper {
        /// The run's axis.
        axis: Axis,
        /// The run's ends.
        a: [f64; 2],
        /// Its sides across.
        b: [f64; 2],
        /// Its top.
        y_top: f64,
        /// Its depths at `a`'s ends.
        d: [f64; 2],
    },
    /// A flat ring lying on a deck: its centre (its plane's height) and its outer and inner radii.
    Ring {
        /// The centre.
        c: [f64; 3],
        /// The outer radius.
        ro: f64,
        /// The inner radius.
        ri: f64,
    },
    /// Text on its plate (a SurfaceGui): the words, its width and height, the face it shows on and its plate, an
    /// earlier part of the bay.
    Text {
        /// The words.
        words: String,
        /// Its width and height on the face.
        size: [f64; 2],
        /// The face.
        face: Face,
        /// The plate's index in the bay's parts.
        plate: usize,
    },
}

/// One counted part of a bay.
#[derive(Clone, Debug, PartialEq)]
pub struct Part {
    /// Its shape.
    pub shape: Shape,
    /// Its finish.
    pub finish: Finish,
    /// The page's group it is drawn in.
    pub group: String,
    /// The page's count of Roblox parts it makes.
    pub count: u32,
    /// A part the page cuts round what passes through it (a roof post, a brace).
    pub cut: bool,
    /// A collar or closer at such a cut.
    pub collar: bool,
    /// A light carrier (the page's `lamp`).
    pub lamp: bool,
    /// A pad's edge light (the page's `padLight`).
    pub pad_light: bool,
}

/// One bay.
#[derive(Clone, Debug, PartialEq)]
pub struct Bay {
    /// Its option.
    pub opt: Opt,
    /// Its counted parts, in the page's order.
    pub parts: Vec<Part>,
}

/// The table.
#[derive(Clone, Debug, PartialEq)]
pub struct BaysTable {
    /// Where it was cut from.
    pub source: String,
    /// The car.
    pub car: Car,
    /// The pad.
    pub pad: Pad,
    /// The page's constants.
    pub k: Constants,
    /// MOONLIGHT's bay.
    pub moonlight: Bay,
    /// The Sky Garden's.
    pub sky_garden: Bay,
}

/// A part as the file holds it: the page's fields, each kind using its own.
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct RawPart {
    t: String,
    fin: Finish,
    g: String,
    n: u32,
    #[serde(default)]
    cut: bool,
    #[serde(default)]
    collar: bool,
    #[serde(default)]
    lamp: bool,
    #[serde(default, rename = "padLight")]
    pad_light: bool,
    c: Option<[f64; 3]>,
    s: Option<[f64; 3]>,
    rot: Option<[f64; 3]>,
    d: Option<f64>,
    len: Option<f64>,
    axis: Option<Axis>,
    a0: Option<f64>,
    a1: Option<f64>,
    b0: Option<f64>,
    b1: Option<f64>,
    #[serde(rename = "yTop")]
    y_top: Option<f64>,
    d0: Option<f64>,
    d1: Option<f64>,
    ro: Option<f64>,
    ri: Option<f64>,
    str: Option<String>,
    w: Option<f64>,
    h: Option<f64>,
    face: Option<Face>,
    plate: Option<usize>,
}

#[derive(Deserialize)]
struct RawBay {
    opt: Opt,
    parts: Vec<RawPart>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct RawTable {
    source: String,
    #[serde(rename = "CAR")]
    car: Car,
    #[serde(rename = "PAD")]
    pad: Pad,
    #[serde(rename = "K")]
    k: Constants,
    moonlight: RawBay,
    sky_garden: RawBay,
}

/// The data error for `detail`.
fn data(detail: String) -> FacadeError {
    FacadeError::Data {
        file: DATA_FILE,
        detail,
    }
}

impl RawPart {
    /// The part, or why its fields don't make one of the page's kinds.
    fn part(self, at: usize) -> Result<Part> {
        let missing = |field: &str| data(format!("part {at} ({}): no {field}", self.t));
        let c = || self.c.ok_or_else(|| missing("c"));
        let shape = match self.t.as_str() {
            "box" => Shape::Box {
                c: c()?,
                s: self.s.ok_or_else(|| missing("s"))?,
            },
            "rbox" => Shape::Turned {
                c: c()?,
                s: self.s.ok_or_else(|| missing("s"))?,
                rot: self.rot.ok_or_else(|| missing("rot"))?,
            },
            "cyl" => Shape::Cyl {
                c: c()?,
                d: self.d.ok_or_else(|| missing("d"))?,
                len: self.len.ok_or_else(|| missing("len"))?,
                axis: self.axis.ok_or_else(|| missing("axis"))?,
            },
            "taper" => Shape::Taper {
                axis: self.axis.ok_or_else(|| missing("axis"))?,
                a: [self.a0, self.a1].map(|v| v.unwrap_or(f64::NAN)),
                b: [self.b0, self.b1].map(|v| v.unwrap_or(f64::NAN)),
                y_top: self.y_top.ok_or_else(|| missing("yTop"))?,
                d: [self.d0, self.d1].map(|v| v.unwrap_or(f64::NAN)),
            },
            "ring" => Shape::Ring {
                c: c()?,
                ro: self.ro.ok_or_else(|| missing("ro"))?,
                ri: self.ri.ok_or_else(|| missing("ri"))?,
            },
            "text" => Shape::Text {
                words: self.str.clone().ok_or_else(|| missing("str"))?,
                size: [self.w.ok_or_else(|| missing("w"))?, self.h.ok_or_else(|| missing("h"))?],
                face: self.face.ok_or_else(|| missing("face"))?,
                plate: self
                    .plate
                    .filter(|p| *p < at)
                    .ok_or_else(|| missing("an earlier plate"))?,
            },
            other => return Err(data(format!("part {at}: no kind {other:?}"))),
        };
        if let Shape::Taper { a, b, d, .. } = &shape
            && a.iter().chain(b).chain(d).any(|v| v.is_nan())
        {
            return Err(missing("a0, a1, b0, b1, d0 or d1"));
        }
        Ok(Part {
            shape,
            finish: self.fin,
            group: self.g,
            count: self.n,
            cut: self.cut,
            collar: self.collar,
            lamp: self.lamp,
            pad_light: self.pad_light,
        })
    }
}

impl RawBay {
    fn bay(self, name: &str) -> Result<Bay> {
        if self.opt.pads.len() != PADS {
            return Err(data(format!("{name}: {} pads, not {PADS}", self.opt.pads.len())));
        }
        let parts = self
            .parts
            .into_iter()
            .enumerate()
            .map(|(at, p)| p.part(at))
            .collect::<Result<Vec<_>>>()?;
        Ok(Bay { opt: self.opt, parts })
    }
}

/// The table, parsed once.
pub fn table() -> Result<&'static BaysTable> {
    static TABLE: OnceLock<std::result::Result<BaysTable, String>> = OnceLock::new();
    TABLE
        .get_or_init(|| parse(DATA).map_err(|e| e.to_string()))
        .as_ref()
        .map_err(|e| data(e.clone()))
}

/// `text` as the table (module doc).
pub fn parse(text: &str) -> Result<BaysTable> {
    let raw: RawTable = serde_json::from_str(text).map_err(|e| data(e.to_string()))?;
    Ok(BaysTable {
        source: raw.source,
        car: raw.car,
        pad: raw.pad,
        k: raw.k,
        moonlight: raw.moonlight.bay("moonlight")?,
        sky_garden: raw.sky_garden.bay("skyGarden")?,
    })
}
