//! The tea court's tea kiosk (fit-out plan sections 4 and 5: "a tea kiosk (the restaurant's drinks cart, as a tea
//! counter)", at x 140 to 153, z -52 to -41 on LegB's forecourt), the park tea attendant's post (brief 67). It is the
//! house drinks cart (`studio/build/Build/Service.luau` `Service.cart`) at the house's sizes, unturned: the cart's plan
//! rect is moved so its middle is the plan's footprint's ([`layout`]), its floor onto the forecourt's paving. So the
//! guests and the two stools are on the -x side, toward the forecourt spine and the garden, facing +x; the work strip
//! and the attendant are on the +x side, toward the leg's glass; the counter runs along y.
//!
//! - [`layout`]: the cart's layout moved into the park ([`Layout`]); [`post`] and [`pickup`]: the attendant's post and
//!   pickup, the cart bartender's (`Plan.CART_BAR_POST` and `CART_BAR_PICKUP`) moved the same way.
//! - [`kiosk`]: its rows and lights (`cart`: the counter, fridges and canopy frame; `ware`: the urns, pot, light and
//!   props; `stool`: the two stools), placed through the tower's placement.
//! - Finishes ([`Finishes::plan`]): fit-out plan section 6's (`TowerSteel` for the body and frame,
//!   `TowerAccentMetalSkyGate` for the brass, `TowerConcrete` for the top, `TowerCanopy` for the canopy,
//!   `P:CharcoalWool` for the cushions); the plan names none for glass, glow, stainless ware or ceramic jars, so those
//!   are the house cart's own palette entries.
//! - Lights: a `CaseGlow` in each fridge, the canopy's `CartCanopy`.

pub mod cart;
pub mod lay;
pub mod stool;
pub mod values;
pub mod ware;

use seoul_core::finishes::FinishKey;

use super::layout::{KIOSK_XZ, local_rect};
use super::site::Rect;
use crate::Result;
use crate::game::ceiling::finish;
use crate::game::{GameLight, GameRow};
use crate::lower::Placement;
use crate::study::PieceTag;
use lay::{Lay, Offset};
use values::KioskValues;

/// The fridges' lights' `Kit.Light` kind.
pub const LIGHT_CASE: &str = "CaseGlow";
/// The canopy light's `Kit.Light` kind.
pub const LIGHT_CANOPY: &str = "CartCanopy";

/// A face of a plan rect.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Side {
    /// -x.
    W,
    /// +x.
    E,
    /// -y.
    S,
    /// +y.
    N,
}

impl Side {
    /// The face across the rect.
    pub fn opposite(self) -> Self {
        match self {
            Self::W => Self::E,
            Self::E => Self::W,
            Self::S => Self::N,
            Self::N => Self::S,
        }
    }

    /// The two faces beside it.
    pub fn beside(self) -> [Self; 2] {
        match self {
            Self::W | Self::E => [Self::S, Self::N],
            Self::S | Self::N => [Self::W, Self::E],
        }
    }
}

/// The kiosk's finishes, one per role.
#[derive(Clone, Debug, PartialEq)]
pub struct Finishes {
    /// The body, fridge cases, frame and lids (the cart's `CartBody`).
    pub body: FinishKey,
    /// The brass: the edge, foot rail, shoes, collars, urns (`CartTrim`).
    pub trim: FinishKey,
    /// The counter's top (`CartTop`).
    pub top: FinishKey,
    /// The canopy and valances (`CartCanopy`).
    pub canopy: FinishKey,
    /// The stools' cushions (`CartSeat`).
    pub seat: FinishKey,
    /// The fridges' fronts and the glasses.
    pub glass: FinishKey,
    /// The fridges' glow strips.
    pub glow: FinishKey,
    /// The shelves, the pot, its ladle and the tray.
    pub shelf: FinishKey,
    /// The drip trays.
    pub grate: FinishKey,
    /// The jars.
    pub ware: FinishKey,
    /// The tea in the pot.
    pub tea: FinishKey,
    /// The light's hidden carrier.
    pub hidden: FinishKey,
}

impl Finishes {
    /// Fit-out plan section 6's finishes, and the house cart's for the roles it names none for.
    pub fn plan() -> Result<Self> {
        let key = finish;
        Ok(Self {
            body: key("K:SeoulTowers.TowerSteel")?,
            trim: key("K:SeoulTowers.TowerAccentMetalSkyGate")?,
            top: key("K:SeoulTowers.TowerConcrete")?,
            canopy: key("K:SeoulTowers.TowerCanopy")?,
            seat: key("P:CharcoalWool")?,
            glass: key("P:Glass")?,
            glow: key("P:Glow")?,
            shelf: key("P:Stainless")?,
            grate: key("P:Grate")?,
            ware: key("P:Ceramic")?,
            tea: key("P:Ceramic")?,
            hidden: key("P:Invisible")?,
        })
    }
}

/// The cart's layout in its house plan terms (`Service.cartLayout`, `Runs.cartFrame`), and the offset into the park.
#[derive(Clone, Debug, PartialEq)]
pub struct Layout {
    /// The house plan point moved into the park.
    pub offset: Offset,
    /// The floor's house z (`Plan.Z_MAIN`).
    pub floor: f64,
    /// The counter's top.
    pub z_top: f64,
    /// The top's underside.
    pub z_under: f64,
    /// The counter's body between the fridges.
    pub body: Rect,
    /// The two fridges: each rect and the face its back is on.
    pub fridges: [(Rect, Side); 2],
    /// The ware's plan x and each one's y.
    pub ware_x: f64,
    /// See [`Layout::ware_x`].
    pub ware: Vec<f64>,
    /// The stools' centres.
    pub stools: Vec<[f64; 2]>,
    /// The canopy frame's rect.
    pub frame: Rect,
    /// The gables' plan y.
    pub gables: [f64; 2],
    /// The eaves' height and the ridge's, and the ridge's plan x.
    pub z_eave: f64,
    /// See [`Layout::z_eave`].
    pub z_ridge: f64,
    /// See [`Layout::z_eave`].
    pub x_ridge: f64,
}

/// The centres of as many seats as fit along `a0` to `a1` at `pitch`, centred on the run (`pitchRow`).
fn pitch_row(a0: f64, a1: f64, pitch: f64) -> Vec<f64> {
    let n = ((a1 - a0) / pitch).floor().max(0.0);
    let first = (a0 + a1) / 2.0 - (n - 1.0) * pitch / 2.0;
    (0..cart::count(n)).map(|i| first + f64::from(i) * pitch).collect()
}

/// The kiosk's park-local footprint (fit-out plan section 4).
/// Its frame: park-local (x0, y0, x1, y1), study x and -study z ([`local_rect`]), the park plan's POST and PICKUP's.
pub fn footprint() -> Rect {
    local_rect(KIOSK_XZ)
}

/// The cart's layout moved so its rect's middle is the kiosk's footprint's, its floor at the park-local height
/// `park_floor` (the forecourt's paving).
pub fn layout(v: &KioskValues, park_floor: f64) -> Layout {
    let (c, p) = (&v.cart, &v.plan);
    let (rect, cc) = (v.rect, v.counter);
    let fp = footprint();
    let offset = Offset {
        xy: [
            (fp[0] + fp[2] - rect[0] - rect[2]) / 2.0,
            (fp[1] + fp[3] - rect[1] - rect[3]) / 2.0,
        ],
        house_floor: p.z_main,
        park_floor,
    };
    let floor = p.z_main;
    let z_top = floor + p.counter_z;
    let o = c.top_over;
    let (x0, x1, y0, y1) = (cc[0] + c.overhang, cc[2] - o, cc[1] + o, cc[3] - o);
    let fd = c.fridge_d;
    let ware_x = cc[2] - (cc[2] - cc[0]) / 4.0;
    let frame = [
        rect[0] + c.frame_in,
        rect[1] + c.frame_in,
        rect[2] - c.frame_in,
        rect[3] - c.frame_in,
    ];
    let z_eave = floor + p.avatar_h + c.headroom;
    let h = c.post / 2.0;
    Layout {
        offset,
        floor,
        z_top,
        z_under: z_top - c.top_t,
        body: [x0, y0 + fd, x1, y1 - fd],
        fridges: [([x0, y0, x1, y0 + fd], Side::N), ([x0, y1 - fd, x1, y1], Side::S)],
        ware_x,
        ware: ware::spread(y0 + fd, y1 - fd, cart::count(c.ware)),
        stools: pitch_row(v.stools_y[0], v.stools_y[1], p.stool_pitch)
            .into_iter()
            .map(|y| [p.stool_x, y])
            .collect(),
        frame,
        gables: [frame[1] + h, frame[3] - h],
        z_eave,
        z_ridge: z_eave + c.rise,
        x_ridge: (frame[0] + frame[2]) / 2.0,
    }
}

/// The attendant's post, park-local, and the plan direction it faces: the cart bartender's yaw turning a part's look
/// (plan +y) as `Kit.yaw` does, so the cart's 90 faces -x, the counter.
pub fn post(l: &Layout, v: &KioskValues) -> ([f64; 3], [f64; 2]) {
    let [x, y, yaw] = v.post;
    let (s, c) = yaw.to_radians().sin_cos();
    (l.offset.local([x, y, l.floor]), [-s, c])
}

/// The attendant's pickup, park-local.
pub fn pickup(l: &Layout, v: &KioskValues) -> [f64; 3] {
    l.offset.local([v.pickup[0], v.pickup[1], l.floor])
}

/// The kiosk's rows and lights: the stall, its fittings and props and its stools, placed by `place`, the rows' tags
/// counting up from `source`.
pub fn kiosk(
    place: &Placement,
    l: &Layout,
    v: &KioskValues,
    f: &Finishes,
    source: PieceTag,
) -> Result<(Vec<GameRow>, Vec<GameLight>)> {
    let mut lay = Lay::new(place, l.offset, source);
    cart::counter(&mut lay, l, v, f)?;
    for (r, back) in l.fridges {
        let inside = cart::fridge(&mut lay, l, r, back, v, f)?;
        ware::jars(&mut lay, &inside, v, f)?;
    }
    cart::frame(&mut lay, l, v, f)?;
    ware::counter_ware(&mut lay, l, v, f)?;
    ware::canopy_light(&mut lay, l, v, f)?;
    ware::glasses(&mut lay, l, v, f)?;
    for at in &l.stools {
        stool::stool(&mut lay, l, *at, v, f)?;
    }
    Ok((lay.rows, lay.lights))
}
