//! Ports the towers' real sites and the stadium's envelope (html lines 134 to 270): `clipHP` (line 134), the site and
//! stadium data (`SITES`, line 150, and `STADIUM`, line 155, as [`SiteData`]), `roofIn` (202), `roofS` (209), `envTop`
//! (214), `envHits` (219), `siteEnv` (224) and `stadiumBay` (235, in `site/bay.rs`), where a tower's collar meets the
//! stadium.
//!
//! Plan coordinates are the Seoul plan's (x, y); heights are studs above the street. A tower's study frame maps to the
//! plan by `plan = c + (x cos t + z sin t, x sin t - z cos t)`, `t` its yaw. The study reads `SITES` and `STADIUM` as
//! globals; the port passes them as one [`SiteData`], whose fields keep the study's names so it reads from the data
//! cut from the spec: `data/site.json`, `{"sites": SITES, "stadium": STADIUM}`, embedded and read by
//! [`SiteData::load`]; a malformed file is [`FacadeError::Data`].

use std::collections::BTreeMap;

mod bay;

pub use bay::{StadiumBay, stadium_bay};

use super::jsmath::js_hypot;
use super::poly::{D2R, Poly, Pt};
use crate::names::StudyTower;
use crate::{FacadeError, Result};

/// `clipHP`'s margin on its side test (html lines 138 and 139, `<= 1e-9`).
const CLIP_EPS: f64 = 1e-9;
/// Two: the grid's sides about its root (html line 210, `2 * G.half - 1`) and a face's halves (line 238, `g.L / 2`).
pub(super) const GRID_SIDES: f64 = 2.0;
/// The table named when a tower has no site (`SITES`).
const SITES_TABLE: &str = "SITES";
/// The roof's height grid (`STADIUM.grid`).
const GRID_TABLE: &str = "STADIUM.grid";
/// The site data's file under `data/`.
const SITE_FILE: &str = "site.json";
/// The site data, embedded.
const SITE_JSON: &str = include_str!("../../data/site.json");

/// One tower's site (`SITES[key]`): its centre on the plan and its yaw in degrees.
#[derive(Clone, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct Site {
    /// The tower's axis on the plan.
    pub c: Pt,
    /// The turn from the study's frame to the plan, in degrees.
    pub yaw: f64,
}

/// The stadium's envelope and landing pieces (`STADIUM`), with the study's names.
#[derive(Clone, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Stadium {
    /// The drum's centre and the roof grid's root on the plan.
    pub root: Pt,
    /// The drum's outer line's radius: inside it the envelope rises from the street.
    pub outer_r: f64,
    /// The drum's top, where no roof is over it.
    pub drum_top: f64,
    /// The roof's top skin above its deck height.
    pub skin: f64,
    /// The roof's depth below its deck height.
    pub depth: f64,
    /// The roof grid's spacing.
    pub step: f64,
    /// The roof grid's cells each side of its root.
    pub half: f64,
    /// The roof's plan edge.
    pub outline: Vec<Pt>,
    /// The roof's deck height at each grid point, `grid[i][j]` at `root + (i - half, j - half) * step`.
    pub grid: Vec<Vec<f64>>,
    /// Each tower's joint block corners on the plan, by the tower's key.
    pub joints: BTreeMap<String, Vec<Pt>>,
    /// Each tower's rig portal columns, by the tower's key: plan x0, x1, y0, y1, top and the housing pilaster's top.
    pub columns: BTreeMap<String, Vec<[f64; 6]>>,
    /// Today's joint block's top: the deck the roof's seat stones stand on.
    pub joint_top: f64,
    /// A housed rig column's casing: how far the housing reaches off the column.
    pub housing: f64,
    /// The set-back a casing keeps off its column (`Kit.Detail.COPLANAR_SET`).
    pub coplanar_set: f64,
    /// Below's gallery lid's top, under the passage's floor.
    pub lid_top: f64,
    /// The joint span's head: the neck roof's underside.
    pub joint_head: f64,
    /// b5's glazed closure across each joint span: its outer face is the drum seam.
    pub closure: Closure,
    /// The joint span's clear width between its end posts.
    pub span_clear: f64,
    /// The doored openings: clear width, frame and transom.
    pub doors: DoorSpec,
    /// Each tower's three door centres on the plan (the Stadium's entrance records), by the tower's key.
    pub entrances: BTreeMap<String, Vec<Pt>>,
    /// The roof's seat stones each tower's seat bears, by the tower's key: plan centre x, y, size along and across the
    /// yaw, yaw in degrees, bottom, top.
    pub seats: BTreeMap<String, Vec<[f64; 7]>>,
    /// Today's other pieces in the bay's recess the seat clears, by the tower's key, as [`Stadium::seats`].
    pub keeps: BTreeMap<String, Vec<[f64; 7]>>,
    /// Below's shafts that cross the bay's glass into the passage, by the tower's key: plan x0, x1, y0, y1.
    pub shafts: BTreeMap<String, Vec<[f64; 4]>>,
}

/// b5's glazed closure across a joint span (`STADIUM.closure`).
#[derive(Clone, Copy, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct Closure {
    /// Its centre radius about the drum's centre.
    pub r: f64,
    /// Its thickness.
    pub t: f64,
}

/// The doored openings (`STADIUM.doors`).
#[derive(Clone, Copy, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct DoorSpec {
    /// The clear width.
    pub w: f64,
    /// The frame's width and depth.
    pub frame: f64,
    /// The transom's height.
    pub transom: f64,
}

/// The study's site data: `SITES` by tower key and `STADIUM`, with the game's fit of the junction seat to the place
/// (none as the spec is read: the port's parity runs draw the study as written).
#[derive(Clone, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct SiteData {
    /// `SITES`, by the tower's key.
    pub sites: BTreeMap<String, Site>,
    /// `STADIUM`.
    pub stadium: Stadium,
    /// The game's fit of the junction seat ([`SeatFit`]); not in the spec's data.
    #[serde(skip)]
    pub seat_fit: SeatFit,
}

/// The game's fit of the junction seat (`collarSeat`) to the place, recorded in the map report: each rig portal
/// column's real top, as Production's committed page builds it, in place of the study's `STADIUM.columns` top, by
/// the tower's key in that table's order. A column's keep-out stops at its real top, the seat is solid above it, and
/// its casing stops there. Empty: the study as drawn.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct SeatFit {
    /// Each tower's columns' real tops, by the tower's key.
    pub column_tops: BTreeMap<String, Vec<f64>>,
    /// Below's heads in each tower's hall (its stair's opening and its service shaft, plan outlines; b5's heads fact),
    /// by the tower's key: the seat keeps out of them a set clear, its floor's edge stops a set short of them, and the
    /// service shafts stand in for the study's `STADIUM.shafts`, cased to the seat's coping.
    pub heads: BTreeMap<String, Heads>,
    /// Each tower's joint opening in the drum (its two edges on the seam, plan, counter-clockwise about the drum's
    /// centre; the tower's joint record's `opening.edges`), by the tower's key, and the drum's outer line
    /// ([`SeatFit::drum`]): beyond the opening's end rays the drum's wall stands to that line, so each passage jamb
    /// stops a set short of the end ray inside it.
    pub openings: BTreeMap<String, [Pt; 2]>,
    /// The drum's outer line (plan, counter-clockwise; `seoul_towers::drum_line::outer_line`).
    pub drum: Vec<Pt>,
}

/// One tower's Below heads for the seat's fit (plan outlines).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Heads {
    /// The stair's opening.
    pub stair: Vec<Pt>,
    /// The service shaft.
    pub shaft: Vec<Pt>,
}

impl SiteData {
    /// The spec's `SITES` and `STADIUM` from the embedded `data/site.json`.
    pub fn load() -> Result<Self> {
        Self::parse(SITE_JSON)
    }

    /// `text` read as the site data (`{"sites": SITES, "stadium": STADIUM}`).
    pub fn parse(text: &str) -> Result<Self> {
        serde_json::from_str(text).map_err(|e| FacadeError::Data {
            file: SITE_FILE,
            detail: e.to_string(),
        })
    }
}

/// `clipHP(poly, px, pz, nx, nz)`: the part of the convex `poly` where `(p - (px, pz)) . (nx, nz) <= 0`, without tags.
pub fn clip_hp(poly: &Poly, px: f64, pz: f64, nx: f64, nz: f64) -> Poly {
    let n = poly.pts.len();
    let mut out = Vec::with_capacity(n + 1);
    for i in 0..n {
        let (a, b) = (poly.pts[i], poly.pts[(i + 1) % n]);
        let da = (a[0] - px) * nx + (a[1] - pz) * nz;
        let db = (b[0] - px) * nx + (b[1] - pz) * nz;
        if da <= CLIP_EPS {
            out.push(a);
        }
        if (da <= CLIP_EPS) != (db <= CLIP_EPS) {
            let t = da / (da - db);
            out.push([a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])]);
        }
    }
    Poly {
        pts: out,
        tags: Vec::new(),
    }
}

impl Stadium {
    /// `roofIn(px, py)`: whether the plan point lies inside the roof's outline (even-odd).
    pub fn roof_in(&self, px: f64, py: f64) -> bool {
        let o = &self.outline;
        let mut c = false;
        let mut j = o.len().wrapping_sub(1);
        for i in 0..o.len() {
            if (o[i][1] > py) != (o[j][1] > py)
                && px < o[i][0] + (py - o[i][1]) * (o[j][0] - o[i][0]) / (o[j][1] - o[i][1])
            {
                c = !c;
            }
            j = i;
        }
        c
    }

    /// `roofS(px, py)`: the roof's deck height over the plan point, bilinear on the grid (clamped to its last cell).
    pub fn roof_s(&self, px: f64, py: f64) -> Result<f64> {
        let m = GRID_SIDES * self.half - 1.0;
        let fx = (px - self.root[0]) / self.step + self.half;
        let fy = (py - self.root[1]) / self.step + self.half;
        let i = m.min(0.0_f64.max(fx.floor()));
        let j = m.min(0.0_f64.max(fy.floor()));
        let (a, b) = (fx - i, fy - j);
        let (iu, ju) = (i as usize, j as usize);
        Ok(self.cell(iu, ju)? * (1.0 - a) * (1.0 - b)
            + self.cell(iu + 1, ju)? * a * (1.0 - b)
            + self.cell(iu, ju + 1)? * (1.0 - a) * b
            + self.cell(iu + 1, ju + 1)? * a * b)
    }

    /// The grid's height `grid[i][j]`.
    fn cell(&self, i: usize, j: usize) -> Result<f64> {
        self.grid
            .get(i)
            .and_then(|row| row.get(j))
            .copied()
            .ok_or_else(|| FacadeError::UnknownKey {
                table: GRID_TABLE,
                key: format!("{i},{j}"),
            })
    }

    /// Whether the plan point is inside the drum's outer line.
    fn in_drum(&self, px: f64, py: f64) -> bool {
        js_hypot(&[px - self.root[0], py - self.root[1]]) < self.outer_r
    }

    /// `envTop(px, py)`: the envelope's top over the plan point, or minus infinity where it has none.
    pub fn env_top(&self, px: f64, py: f64) -> Result<f64> {
        if self.roof_in(px, py) {
            return Ok(self.roof_s(px, py)? + self.skin);
        }
        Ok(if self.in_drum(px, py) {
            self.drum_top
        } else {
            f64::NEG_INFINITY
        })
    }

    /// `envHits(px, py, y0, y1)`: whether the envelope holds any height from `y0` to `y1` over the plan point.
    pub fn env_hits(&self, px: f64, py: f64, y0: f64, y1: f64) -> Result<bool> {
        let in_drum = self.in_drum(px, py);
        if self.roof_in(px, py) {
            let s = self.roof_s(px, py)?;
            return Ok(y0 < s + self.skin && (in_drum || y1 > s - self.depth));
        }
        Ok(in_drum && y0 < self.drum_top)
    }
}

/// `siteEnv(key)`: a tower's site, mapping its study frame to the plan and back, with the envelope in its frame.
#[derive(Clone, Copy, Debug)]
pub struct SiteEnv<'a> {
    /// The tower's axis on the plan.
    pub c: Pt,
    /// The yaw's cosine.
    pub cos: f64,
    /// The yaw's sine.
    pub sin: f64,
    /// The stadium.
    pub stadium: &'a Stadium,
}

impl<'a> SiteEnv<'a> {
    /// `siteEnv(key)` over `data`.
    pub fn new(data: &'a SiteData, key: StudyTower) -> Result<Self> {
        let site = data.sites.get(key.as_str()).ok_or_else(|| FacadeError::UnknownKey {
            table: SITES_TABLE,
            key: key.as_str().to_owned(),
        })?;
        let t = site.yaw * D2R;
        Ok(Self {
            c: site.c,
            cos: t.cos(),
            sin: t.sin(),
            stadium: &data.stadium,
        })
    }

    /// `plan(x, z)`: the study point on the plan.
    pub fn plan(&self, x: f64, z: f64) -> Pt {
        let (c, sn) = (self.cos, self.sin);
        [self.c[0] + x * c + z * sn, self.c[1] + x * sn - z * c]
    }

    /// `local(p)`: the plan point in the study frame.
    pub fn local(&self, p: Pt) -> Pt {
        let (c, sn) = (self.cos, self.sin);
        let (dx, dy) = (p[0] - self.c[0], p[1] - self.c[1]);
        [dx * c + dy * sn, dx * sn - dy * c]
    }

    /// `top(x, z)`: the envelope's top over the study point.
    pub fn top(&self, x: f64, z: f64) -> Result<f64> {
        let p = self.plan(x, z);
        self.stadium.env_top(p[0], p[1])
    }

    /// `hits(x, z, y0, y1)`: whether the envelope holds any height from `y0` to `y1` over the study point.
    pub fn hits(&self, x: f64, z: f64, y0: f64, y1: f64) -> Result<bool> {
        let p = self.plan(x, z);
        self.stadium.env_hits(p[0], p[1], y0, y1)
    }
}

/// `roofIn(px, py)` ([`Stadium::roof_in`] on `data`'s stadium).
pub fn roof_in(data: &SiteData, px: f64, py: f64) -> bool {
    data.stadium.roof_in(px, py)
}

/// `roofS(px, py)` ([`Stadium::roof_s`] on `data`'s stadium).
pub fn roof_s(data: &SiteData, px: f64, py: f64) -> Result<f64> {
    data.stadium.roof_s(px, py)
}

/// `envTop(px, py)` ([`Stadium::env_top`] on `data`'s stadium).
pub fn env_top(data: &SiteData, px: f64, py: f64) -> Result<f64> {
    data.stadium.env_top(px, py)
}

/// `envHits(px, py, y0, y1)` ([`Stadium::env_hits`] on `data`'s stadium).
pub fn env_hits(data: &SiteData, px: f64, py: f64, y0: f64, y1: f64) -> Result<bool> {
    data.stadium.env_hits(px, py, y0, y1)
}

/// `siteEnv(key)` ([`SiteEnv::new`]).
pub fn site_env(data: &SiteData, key: StudyTower) -> Result<SiteEnv<'_>> {
    SiteEnv::new(data, key)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_embedded_data_holds_every_towers_site() {
        let data = SiteData::load();
        assert!(data.is_ok(), "{data:?}");
        if let Ok(data) = data {
            for key in [StudyTower::Gust, StudyTower::Needle, StudyTower::Gate] {
                assert!(data.sites.contains_key(key.as_str()), "{}", key.as_str());
            }
        }
    }

    #[test]
    fn a_malformed_file_is_a_data_error() {
        assert!(matches!(
            SiteData::parse("{}"),
            Err(FacadeError::Data { file: SITE_FILE, .. })
        ));
    }
}
