//! L5: the lintel's ceiling painting as parts (the plan's section 6 item 9; `studio/Workspace.README.lua` section 27):
//! the study's tiles ([`CeilingGrid`]) on the study's plane under SKY GATE's lintel, placed by the tower's
//! [`Placement`].
//!
//! - **Tiles:** one part per rectangle of one colour ([`rects`]: greedy inside each [`rects::BLOCK`]-tile block, across
//!   the seams, which are strips of their own), [`STUDS_PER_TILE`] studs a tile. Its visible face lies on
//!   the study's plane ([`CeilingGrid::centre`]), and it is [`TILE_T`] thick up toward the lintel's glass. Its finish is
//!   `K:SeoulTowers.TowerCeiling<i + 1>` for palette colour `i` ([`FINISHES`]: each the day swatch on
//!   Kit.SkyArt.DayMaterial, so the painting is matte by day). Its part name is the colour's Kit.SkyArt role
//!   ([`ROLES`]), the name today's night glow (`studio/context/SkyCeilingGlow.client.luau`) recolours a tile by: from
//!   Kit.SkyArt.WakeAt the NightNeon roles turn Kit.SkyArt.NightMaterial (Neon) in their night colours and back at dawn.
//! - **Seams** (the study's `rgba(0,0,0,0.09)` lines, html line 1256): one strip per line of the study, its full length,
//!   [`SEAM_WIDTH`] of a tile wide over the tile's leading edge where the study draws it. Each is black at
//!   Kit.SkyArt.Seam's transparency complement ([`SEAM_FINISH`]), hung under the tiles, so it darkens whatever colour
//!   lies over it by the study's share, crossings twice as the study's canvas does. The strips along plan x are
//!   [`TILE_T`] deep and those along plan y twice that ([`SEAM_CROSS`]), so no two faces share a plane. They carry no
//!   role name, so the glow leaves them as built, unless the park's runtime hooks are on (`run::park_hooks`): then
//!   they are named [`SEAM_ROLE`] and tagged, as the glow recolours them.
//! - **Elements:** each block is one element `towers.<tower>.ceiling.<column>.<row>.0` (column along plan x, row along
//!   plan y, [`rects::BLOCKS`] of each); the seams are one element, `towers.<tower>.ceiling.0.0.1` ([`SEAM_LAYER`]).
//! - **Flags:** no collision and no shadow, on every tile and seam.
//!
//! What the rows can't carry the page hooks add (`page::hooks`): the CollectionService tag Kit.SkyArt.Tag on every
//! tile, and Kit.SkyArt's values as attributes on each block's Model, or, with the park's runtime hooks on, the one glow
//! Model holding every block, the seams and the spill carriers ([`glow`]), with the attributes and the Scripts row that
//! clones the glow and its queue (`studio/context/SkyCeilingPlan.luau` holds the painting's layout).

pub mod glow;
pub mod rects;

use geom::Vec3;
use seoul_core::finishes::FinishKey;

pub use rects::{CeilRect, rectangles};

use super::{GameOut, GameRow, RowFlags};
use crate::lower::Placement;
use crate::lower::limits::MIN_THICKNESS;
use crate::lower::row::PartRow;
use crate::lower::solid::cuboid;
use crate::names::{Builder, ElementId, ElementKind, Helper};
use crate::study::PieceTag;
#[cfg(doc)]
use crate::study::ceiling::STUDS_PER_TILE;
use crate::study::ceiling::{CeilingGrid, PALETTE_LEN, SEAM_EVERY, SEAM_WIDTH};
use crate::{FacadeError, Result};

/// The finish of each palette colour, `a` to `m` (Kit.SeoulTowers.Finish's TowerCeiling entries, brief 64 item 19).
pub const FINISHES: [&str; PALETTE_LEN] = [
    "K:SeoulTowers.TowerCeiling1",
    "K:SeoulTowers.TowerCeiling2",
    "K:SeoulTowers.TowerCeiling3",
    "K:SeoulTowers.TowerCeiling4",
    "K:SeoulTowers.TowerCeiling5",
    "K:SeoulTowers.TowerCeiling6",
    "K:SeoulTowers.TowerCeiling7",
    "K:SeoulTowers.TowerCeiling8",
    "K:SeoulTowers.TowerCeiling9",
    "K:SeoulTowers.TowerCeiling10",
    "K:SeoulTowers.TowerCeiling11",
    "K:SeoulTowers.TowerCeiling12",
    "K:SeoulTowers.TowerCeiling13",
];

/// Each palette colour's Kit.SkyArt role, the part name the night glow recolours it by: the study's palette is paper,
/// the six ink washes palest first (Kit.SkyArt.Ink6 is the study's 0.17 share, Ink1 its 0.92), indigo, ochre, moon,
/// halo, seal and pavilion (html lines 1246 and 1247; the TowerCeiling entries' comment in Kit.luau).
pub const ROLES: [&str; PALETTE_LEN] = [
    "Paper", "Ink6", "Ink5", "Ink4", "Ink3", "Ink2", "Ink1", "Indigo", "Ochre", "Moon", "Halo", "Seal", "Pavilion",
];

/// The seams' Kit.SkyArt role, their part name with the park's runtime hooks on (`page::hooks::Hook::SkyGlow`): the
/// night glow recolours them as the paper darkened by Kit.SkyArt.Seam.
pub const SEAM_ROLE: &str = "Seam";

/// The seams' finish: Kit.SeoulTowers.Finish.TowerCeilingSeam, black at the transparency that lets Kit.SkyArt.Seam
/// of it over the tiles (the study's `rgba(0,0,0,0.09)`).
pub const SEAM_FINISH: &str = "K:SeoulTowers.TowerCeilingSeam";

/// A tile's thickness up from the study's plane: the crate's thinnest part ([`MIN_THICKNESS`]; today's
/// Kit.Detail.SKY_TILE_T is thinner). The lintel's glass underside lies more than this above the plane.
pub const TILE_T: f64 = MIN_THICKNESS;
/// The seams along plan y hang this many times deeper than those along plan x, so their faces lie in two planes.
pub const SEAM_CROSS: f64 = 2.0;
/// The seams' element's tier: the tiles' blocks are tier 0.
pub const SEAM_LAYER: u32 = 1;

/// The html line of the tiles' `fillRect` (each tile's piece tag's site).
pub const TILE_SITE: u32 = 1253;
/// The html line of the seams' `fillRect`.
pub const SEAM_SITE: u32 = 1256;

/// The painting's rows: its tiles by block and its seams ([`GameOut`]; no lights).
pub fn ceiling(grid: &CeilingGrid, place: &Placement) -> Result<GameOut> {
    let finishes = FINISHES.map(finish);
    let seam = finish(SEAM_FINISH)?;
    let plane = Plane::new(grid, place);
    let flags = RowFlags::default();
    let mut out = GameOut::default();
    for (call, r) in rectangles(grid).iter().enumerate() {
        let (col, row) = r.block();
        let (q0, q1) = ([r.x0 as f64, r.y0 as f64], [r.x1 as f64, r.y1 as f64]);
        let part = plane.slab(
            q0,
            q1,
            [0.0, TILE_T],
            finishes[r.colour].clone()?,
            tag(TILE_SITE, call)?,
        );
        out.rows.entry(element(place, col, row, 0)?).or_default().push(GameRow {
            part,
            flags,
            name: Some(ROLES[r.colour]),
        });
    }
    let seams = element(place, 0, 0, SEAM_LAYER)?;
    let side = rects::side(grid);
    let n = side as f64;
    let mut call = 0;
    for i in (SEAM_EVERY..side).step_by(SEAM_EVERY) {
        let at = i as f64;
        // The study's line along plan y (canvas x = i) over tile column i's leading third, then its line along plan x
        // (canvas row i, plan y n - 1 - i) over that row's top third.
        let lines = [
            ([at, 0.0], [at + SEAM_WIDTH, n], SEAM_CROSS * TILE_T),
            ([0.0, n - at - SEAM_WIDTH], [n, n - at], TILE_T),
        ];
        for (q0, q1, depth) in lines {
            let part = plane.slab(q0, q1, [-depth, 0.0], seam.clone(), tag(SEAM_SITE, call)?);
            out.rows.entry(seams).or_default().push(GameRow {
                part,
                flags,
                name: None,
            });
            call += 1;
        }
    }
    Ok(out)
}

/// The study's plane in plan space: plan tile coordinates to the tower's plan frame.
struct Plane<'a> {
    grid: &'a CeilingGrid,
    place: &'a Placement,
    /// Studs per tile along the plane (the plane's side over its tiles: [`STUDS_PER_TILE`]).
    tile: f64,
    /// Half the grid's side, in tiles: plan (half, half) lies under the plane's centre.
    half: f64,
}

impl<'a> Plane<'a> {
    fn new(grid: &'a CeilingGrid, place: &'a Placement) -> Self {
        let n = rects::side(grid) as f64;
        Self {
            grid,
            place,
            tile: grid.size / n,
            half: n / 2.0,
        }
    }

    /// The study point of plan tile coordinates `q`, raised `up` studs off the plane (study y is up).
    fn study(&self, q: [f64; 2], up: f64) -> [f64; 3] {
        let g = self.grid;
        let (du, dv) = ((q[0] - self.half) * self.tile, (q[1] - self.half) * self.tile);
        let mut p: [f64; 3] = std::array::from_fn(|k| g.centre[k] + g.u_dir[k] * du + g.v_dir[k] * dv);
        p[1] += up;
        p
    }

    /// The part over plan tiles `q0` to `q1`, from `span[0]` to `span[1]` studs off the plane (up toward the lintel).
    fn slab(&self, q0: [f64; 2], q1: [f64; 2], span: [f64; 2], finish: FinishKey, tag: PieceTag) -> PartRow {
        let mid = [(q0[0] + q1[0]) / 2.0, (q0[1] + q1[1]) / 2.0];
        let centre = self.place.point(self.study(mid, (span[0] + span[1]) / 2.0));
        let u = self.place.vector(self.grid.u_dir);
        let v = self.place.vector(self.grid.v_dir);
        // The part's axes: u along the plane's u, v along its v or against it, so that u x v is up.
        let v = if u.cross(v).dot(Vec3::Z) < 0.0 { -v } else { v };
        let size = [
            (q1[0] - q0[0]) * self.tile,
            (q1[1] - q0[1]) * self.tile,
            span[1] - span[0],
        ];
        let solid = cuboid(centre, u, v, size);
        PartRow {
            shape: solid.shape,
            centre: solid.centre,
            size: Vec3::new(size[0], size[1], size[2]),
            angles: solid.angles(),
            finish,
            tag,
        }
    }
}

/// The painting's element for block (`col`, `row`) and tier `t`.
fn element(place: &Placement, col: usize, row: usize, t: u32) -> Result<ElementId> {
    Ok(ElementId::new(
        place.tower,
        ElementKind::Ceiling,
        index(col)?,
        index(row)?,
        t,
    ))
}

/// A part's source: the painting's `fillRect` at html line `site`, its `call`th part there.
fn tag(site: u32, call: usize) -> Result<PieceTag> {
    Ok(PieceTag {
        builder: Builder::Ceiling,
        helper: Helper::Inline,
        site,
        call: index(call)?,
    })
}

/// A count as an id's index.
fn index(i: usize) -> Result<u32> {
    u32::try_from(i).map_err(|_| FacadeError::ElementId(i.to_string()))
}

/// A finish key parsed, or the key that doesn't parse.
pub(crate) fn finish(key: &str) -> Result<FinishKey> {
    FinishKey::parse(key).map_err(|_| FacadeError::UnknownKey {
        table: "Finish",
        key: key.to_owned(),
    })
}
