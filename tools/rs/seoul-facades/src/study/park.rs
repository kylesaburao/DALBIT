//! Ports `buildPark` (html lines 937 to 1011, with `gX`, `gZ`, `gbox` and `gblob` from lines 930 to 936): the Sky
//! Garden's plan re-laid at 0.9 on SKY GATE's ledge, from the study's `PARK` data (line 926, cut to `data/park.json`)
//! (wave 1, package F7).
//!
//! The garden plan's x and y are reflected onto the study's z and x about plan (120, 120) and scaled by [`PS`]; plan z
//! rises from the ledge's top [`PY`]. The park draws in the study's order: the forecourts and lift doors, the plan's
//! beds, terraces, paving, stairs and deck (`ground`), the lift lobby and the pool, the jeongja (`jeongja`), the
//! deck's furniture, the planting and the guards (`planting`). It draws no random numbers; it takes the generator
//! only to pass to [`Tower::prism`].
//!
//! Each drawing call sets the tag cursor's site to its html line (the [`site`] table) first; [`build_park`] sets the
//! builder to the park and gives the cursor's builder and site back as it found them.

mod data;
mod ground;
mod jeongja;
mod planting;

use super::Tower;
use super::rng::Lcg;
use crate::Result;
use crate::names::{Builder, Mat};
use data::Park;

/// The park's scale on the ledge (html line 930, `PS = 0.9`).
pub const PS: f64 = 0.9;
/// The ledge's top, where plan z = 0 sits (html line 930, `PY = 1701`).
pub const PY: f64 = 1701.0;
/// The garden-plan coordinate the frame reflects about (html lines 931 and 932, `120 - y`).
const PLAN_CENTRE: f64 = 120.0;
/// Plan z of the ledge, where the ground pieces start (html lines 948 to 970 and 988).
const GROUND: f64 = 0.0;
/// The halving divisor (html lines 934, 967 and 993, `/ 2`).
const HALF: f64 = 2.0;
/// The two sides, mirrored (html lines 940 and 1008: `[-1, 1]` and `[-108.2, 108.2]`).
const SIDES: [f64; 2] = [-1.0, 1.0];

/// The html line of each drawing call, the tag cursor's site for the pieces it draws.
pub mod site {
    /// The forecourts' paving (`pave`).
    pub const FORECOURT: u32 = 941;
    /// The lift lobby's door frame (`dark`).
    pub const LOBBY_DOOR: u32 = 942;
    /// The lift doors' hanji leaves.
    pub const DOOR_LEAVES: u32 = 943;
    /// The oak canopy over the doors.
    pub const DOOR_CANOPY: u32 = 944;
    /// The canopy's light line.
    pub const CANOPY_LINE: u32 = 945;
    /// The forecourts' bollards and their lights.
    pub const FORECOURT_BOLLARDS: u32 = 946;
    /// The lawns.
    pub const BEDS: u32 = 948;
    /// The stacked stone terraces.
    pub const BODIES: u32 = 949;
    /// The paths.
    pub const PAVING: u32 = 950;
    /// The stairs.
    pub const STAIRS: u32 = 951;
    /// The oak deck.
    pub const DECK: u32 = 952;
    /// The lift lobby on the garden's core.
    pub const CORE: u32 = 955;
    /// The lobby's light line.
    pub const CORE_LINE: u32 = 956;
    /// The lobby's giwa eave.
    pub const CORE_EAVE: u32 = 957;
    /// The lobby's glass front.
    pub const CORE_GLASS: u32 = 958;
    /// The lobby's oak canopy.
    pub const CORE_CANOPY: u32 = 959;
    /// The pool's dark bed.
    pub const POOL_BED: u32 = 962;
    /// The water.
    pub const WATER: u32 = 963;
    /// The rims along the pool's plan-x sides.
    pub const RIMS_ALONG_X: u32 = 964;
    /// The rims along the pool's plan-y sides.
    pub const RIMS_ALONG_Y: u32 = 965;
    /// The pool's landing.
    pub const LANDING: u32 = 966;
    /// The stepping stones.
    pub const STONES: u32 = 967;
    /// The jeongja's plinth.
    pub const PLINTH: u32 = 970;
    /// The jeongja's floor.
    pub const FLOOR: u32 = 971;
    /// The jeongja's posts.
    pub const POSTS: u32 = 972;
    /// The jeongja's centre block.
    pub const CENTRE_BLOCK: u32 = 973;
    /// The roof's oak ceiling inside the eave.
    pub const ROOF_CEILING: u32 = 977;
    /// The roof's eave ring.
    pub const EAVE: u32 = 978;
    /// The eave's light line.
    pub const EAVE_LINE: u32 = 979;
    /// The tapered giwa pyramid.
    pub const ROOF: u32 = 980;
    /// The finial.
    pub const FINIAL: u32 = 981;
    /// The telescopes' posts.
    pub const SCOPE_POSTS: u32 = 984;
    /// The telescopes' heads.
    pub const SCOPE_HEADS: u32 = 985;
    /// The benches' seats and legs.
    pub const BENCHES: u32 = 987;
    /// The bollards and their lights.
    pub const BOLLARDS: u32 = 988;
    /// The uplights.
    pub const UPLIGHTS: u32 = 989;
    /// The pines' trunks.
    pub const PINE_TRUNKS: u32 = 993;
    /// The pines' needle pads.
    pub const PINE_PADS: u32 = 994;
    /// The maples' trunks.
    pub const MAPLE_TRUNKS: u32 = 997;
    /// The maples' leaves.
    pub const MAPLE_LEAVES: u32 = 998;
    /// The bamboo culms.
    pub const CULMS: u32 = 1002;
    /// The culms' crowns.
    pub const CULM_CROWNS: u32 = 1003;
    /// The azaleas.
    pub const AZALEAS: u32 = 1005;
    /// The rocks.
    pub const ROCKS: u32 = 1006;
    /// The glass guards with their rails and kerbs.
    pub const GUARDS: u32 = 1009;
}

/// `buildPark(T)`: the park's pieces into SKY GATE's sink.
pub fn build_park(t: &mut Tower, rng: &mut Lcg) -> Result<()> {
    let g = Park::load()?;
    let (builder, site) = (t.cursor.builder, t.cursor.site);
    t.cursor.set_builder(Builder::Park);
    let drawn = draw(t, rng, &g);
    t.cursor.builder = builder;
    t.cursor.site = site;
    drawn
}

/// The park's drawing calls, in the study's order.
fn draw(t: &mut Tower, rng: &mut Lcg, g: &Park) -> Result<()> {
    ground::forecourts(t)?;
    ground::plan(t, g)?;
    ground::lobby(t, g)?;
    ground::pool(t, g)?;
    jeongja::jeongja(t, rng, g)?;
    planting::furniture(t, g)?;
    planting::planting(t, g)?;
    planting::guards(t)
}

/// `gX(y)` (html line 931): a plan y as the study's x.
fn g_x(y: f64) -> f64 {
    (PLAN_CENTRE - y) * PS
}

/// `gZ(x)` (html line 932): a plan x as the study's z.
fn g_z(x: f64) -> f64 {
    (PLAN_CENTRE - x) * PS
}

/// `T.boxW(mat, x, y, z, w, h, d)` at `site`.
#[allow(clippy::too_many_arguments)]
fn box_w(t: &mut Tower, site: u32, mat: Mat, x: f64, y: f64, z: f64, w: f64, h: f64, d: f64) -> Result<()> {
    t.cursor.set_site(site);
    t.box_w(mat, x, y, z, w, h, d)
}

/// `gbox(T, mat, x0, y0, x1, y1, z0, z1)` (html line 933) at `site`: the plan box from (x0, y0, z0) to (x1, y1, z1).
#[allow(clippy::too_many_arguments)]
fn gbox(t: &mut Tower, site: u32, mat: Mat, x0: f64, y0: f64, x1: f64, y1: f64, z0: f64, z1: f64) -> Result<()> {
    box_w(
        t,
        site,
        mat,
        g_x((y0 + y1) / HALF),
        PY + (z0 + z1) / HALF * PS,
        g_z((x0 + x1) / HALF),
        (y1 - y0).abs() * PS,
        (z1 - z0) * PS,
        (x1 - x0).abs() * PS,
    )
}

/// `gblob(T, mat, x, y, z, rx, ry, rz)` (html line 936) at `site`: a blob at plan (x, y, z) of plan radii rx, ry, rz.
#[allow(clippy::too_many_arguments)]
fn gblob(t: &mut Tower, site: u32, mat: Mat, x: f64, y: f64, z: f64, rx: f64, ry: f64, rz: f64) -> Result<()> {
    t.cursor.set_site(site);
    t.blob(mat, g_x(y), PY + z * PS, g_z(x), rz * PS, ry * PS, rx * PS)
}

/// A JavaScript number's truthiness (html lines 950 and 998, `p[5] ? ... : ...`): neither zero nor NaN.
fn truthy(v: f64) -> bool {
    v != 0.0 && !v.is_nan()
}
