//! Ports `buildPark` (html lines 1167 to 1241, with `gX`, `gZ`, `gbox` and `gblob` from lines 1160 to 1166): the Sky
//! Garden's plan re-laid at 0.9 on SKY GATE's ledge, from the study's `PARK` data (line 1156, cut to `data/park.json`)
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

/// The park's scale on the ledge (html line 1160, `PS = 0.9`).
pub const PS: f64 = 0.9;
/// The ledge's top, where plan z = 0 sits (html line 1160, `PY = 1701`).
pub const PY: f64 = 1701.0;
/// The garden-plan coordinate the frame reflects about (html lines 1161 and 1162, `120 - y`).
const PLAN_CENTRE: f64 = 120.0;
/// Plan z of the ledge, where the ground pieces start (html lines 1178 to 1200 and 1218).
const GROUND: f64 = 0.0;
/// The halving divisor (html lines 1164, 1197 and 1223, `/ 2`).
const HALF: f64 = 2.0;
/// The two sides, mirrored (html lines 1170 and 1238: `[-1, 1]` and `[-108.2, 108.2]`).
const SIDES: [f64; 2] = [-1.0, 1.0];

/// The html line of each drawing call, the tag cursor's site for the pieces it draws.
pub mod site {
    /// The forecourts' paving (`pave`).
    pub const FORECOURT: u32 = 1171;
    /// The lift lobby's door frame (`dark`).
    pub const LOBBY_DOOR: u32 = 1172;
    /// The lift doors' hanji leaves.
    pub const DOOR_LEAVES: u32 = 1173;
    /// The oak canopy over the doors.
    pub const DOOR_CANOPY: u32 = 1174;
    /// The canopy's light line.
    pub const CANOPY_LINE: u32 = 1175;
    /// The forecourts' bollards and their lights.
    pub const FORECOURT_BOLLARDS: u32 = 1176;
    /// The lawns.
    pub const BEDS: u32 = 1178;
    /// The stacked stone terraces.
    pub const BODIES: u32 = 1179;
    /// The paths.
    pub const PAVING: u32 = 1180;
    /// The stairs.
    pub const STAIRS: u32 = 1181;
    /// The oak deck.
    pub const DECK: u32 = 1182;
    /// The lift lobby on the garden's core.
    pub const CORE: u32 = 1185;
    /// The lobby's light line.
    pub const CORE_LINE: u32 = 1186;
    /// The lobby's giwa eave.
    pub const CORE_EAVE: u32 = 1187;
    /// The lobby's glass front.
    pub const CORE_GLASS: u32 = 1188;
    /// The lobby's oak canopy.
    pub const CORE_CANOPY: u32 = 1189;
    /// The pool's dark bed.
    pub const POOL_BED: u32 = 1192;
    /// The water.
    pub const WATER: u32 = 1193;
    /// The rims along the pool's plan-x sides.
    pub const RIMS_ALONG_X: u32 = 1194;
    /// The rims along the pool's plan-y sides.
    pub const RIMS_ALONG_Y: u32 = 1195;
    /// The pool's landing.
    pub const LANDING: u32 = 1196;
    /// The stepping stones.
    pub const STONES: u32 = 1197;
    /// The jeongja's plinth.
    pub const PLINTH: u32 = 1200;
    /// The jeongja's floor.
    pub const FLOOR: u32 = 1201;
    /// The jeongja's posts.
    pub const POSTS: u32 = 1202;
    /// The jeongja's centre block.
    pub const CENTRE_BLOCK: u32 = 1203;
    /// The roof's oak ceiling inside the eave.
    pub const ROOF_CEILING: u32 = 1207;
    /// The roof's eave ring.
    pub const EAVE: u32 = 1208;
    /// The eave's light line.
    pub const EAVE_LINE: u32 = 1209;
    /// The tapered giwa pyramid.
    pub const ROOF: u32 = 1210;
    /// The finial.
    pub const FINIAL: u32 = 1211;
    /// The telescopes' posts.
    pub const SCOPE_POSTS: u32 = 1214;
    /// The telescopes' heads.
    pub const SCOPE_HEADS: u32 = 1215;
    /// The benches' seats and legs.
    pub const BENCHES: u32 = 1217;
    /// The bollards and their lights.
    pub const BOLLARDS: u32 = 1218;
    /// The uplights.
    pub const UPLIGHTS: u32 = 1219;
    /// The pines' trunks.
    pub const PINE_TRUNKS: u32 = 1223;
    /// The pines' needle pads.
    pub const PINE_PADS: u32 = 1224;
    /// The maples' trunks.
    pub const MAPLE_TRUNKS: u32 = 1227;
    /// The maples' leaves.
    pub const MAPLE_LEAVES: u32 = 1228;
    /// The bamboo culms.
    pub const CULMS: u32 = 1232;
    /// The culms' crowns.
    pub const CULM_CROWNS: u32 = 1233;
    /// The azaleas.
    pub const AZALEAS: u32 = 1235;
    /// The rocks.
    pub const ROCKS: u32 = 1236;
    /// The glass guards with their rails and kerbs.
    pub const GUARDS: u32 = 1239;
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

/// `gX(y)` (html line 1161): a plan y as the study's x.
fn g_x(y: f64) -> f64 {
    (PLAN_CENTRE - y) * PS
}

/// `gZ(x)` (html line 1162): a plan x as the study's z.
fn g_z(x: f64) -> f64 {
    (PLAN_CENTRE - x) * PS
}

/// A garden-plan direction {x, y} as the study's ground direction {x, z}, through [`g_x`] and [`g_z`] (the reflection
/// and scale they apply, without their offset).
pub fn plan_direction(d: [f64; 2]) -> [f64; 2] {
    [g_x(d[1]) - g_x(0.0), g_z(d[0]) - g_z(0.0)]
}

/// `T.boxW(mat, x, y, z, w, h, d)` at `site`.
#[allow(clippy::too_many_arguments)]
fn box_w(t: &mut Tower, site: u32, mat: Mat, x: f64, y: f64, z: f64, w: f64, h: f64, d: f64) -> Result<()> {
    t.cursor.set_site(site);
    t.box_w(mat, x, y, z, w, h, d)
}

/// `gbox(T, mat, x0, y0, x1, y1, z0, z1)` (html line 1163) at `site`: the plan box from (x0, y0, z0) to (x1, y1, z1).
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

/// `gblob(T, mat, x, y, z, rx, ry, rz)` (html line 1166) at `site`: a blob at plan (x, y, z) of plan radii rx, ry, rz.
#[allow(clippy::too_many_arguments)]
fn gblob(t: &mut Tower, site: u32, mat: Mat, x: f64, y: f64, z: f64, rx: f64, ry: f64, rz: f64) -> Result<()> {
    t.cursor.set_site(site);
    t.blob(mat, g_x(y), PY + z * PS, g_z(x), rz * PS, ry * PS, rx * PS)
}

/// A JavaScript number's truthiness (html lines 1180 and 1228, `p[5] ? ... : ...`): neither zero nor NaN.
fn truthy(v: f64) -> bool {
    v != 0.0 && !v.is_nan()
}
