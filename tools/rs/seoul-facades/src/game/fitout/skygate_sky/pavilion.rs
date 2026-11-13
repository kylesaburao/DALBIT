//! The jeongja as the tea attendant meets it, in the park's own frame: the furniture its scripted legs keep clear of
//! (the railing, the posts, the tea table and the four cushions), reserved first from the study's pieces
//! (`game::park::jeongja::Frame`) and the garden detail's own sizes (`game::garden_fit::pavilion`: the rails' section,
//! the entry, the cushions and their gap), laid as that package lays them; then the route's three points on it.
//!
//! The points follow floor 181's route (`studio/context/skygarden_plan.py` `jeongja_route`), in the pavilion's own
//! terms: `e` the way out through the railing's entry (toward the stepping stones), `n` the old garden's north, `e`
//! turned a quarter clockwise (the old garden's entry faced west). The plinth's point is half way between the plinth's
//! and the floor's edges on the entry's side; the entry's is at the entry-side cushion's outer face, in the lane
//! between that cushion's north face and the entry's north end, sidestepping north; the stand is the middle of the
//! clear square between the entry-side and north cushions and the railing's inner faces, facing the table's centre.

use super::layout::local;
use super::site::{Rect, Site, rect, top};
use crate::game::garden_fit::pavilion::{CUSHION, CUSHION_GAP, ENTRY, RAIL_W};
use crate::study::park::{PS, site};

/// A plan point and a facing (dx, dy).
pub type Facing = [f64; 2];

/// The jeongja's footprints and levels, park-local.
#[derive(Clone, Debug, PartialEq)]
pub struct Pavilion {
    /// The centre (x, y).
    pub centre: [f64; 2],
    /// The way out through the entry (a unit plan direction along an axis).
    pub e: Facing,
    /// The old garden's north: `e` turned a quarter clockwise.
    pub n: Facing,
    /// The plinth.
    pub plinth: Rect,
    /// The plinth's top.
    pub plinth_top: f64,
    /// The floor.
    pub floor: Rect,
    /// The floor's top.
    pub floor_top: f64,
    /// The rails' footprints (the railing's runs; its balusters stand in them).
    pub rails: Vec<Rect>,
    /// The posts' footprints.
    pub posts: Vec<Rect>,
    /// The tea table's (the centre block's).
    pub table: Rect,
    /// The four cushions', along +x, -x, +y, -y of the table.
    pub cushions: Vec<Rect>,
    /// The railing's inner faces' reach from the centre.
    pub rail_inner: f64,
    /// A cushion's reach from the centre: its near face, its far face and its half width across.
    pub cushion: [f64; 3],
}

/// The pavilion's furniture, reserved from `site`'s jeongja and the stones that arrive at it; `None` with no jeongja.
pub fn pavilion(site: &Site) -> Option<Pavilion> {
    let f = site.jeongja()?;
    let [cx, cz] = f.centre;
    let reach = |k: usize| {
        f.posts
            .iter()
            .map(|p| (p.centre()[k] - [cx, 0.0, cz][k]).abs())
            .fold(0.0, f64::max)
    };
    // Square to the study's x and z, as `garden_fit::pavilion` lays them.
    let (rx, rz) = (reach(0), reach(2));
    let post = f.posts.first()?;
    let hp = (post.hi[0] - post.lo[0]).min(post.hi[2] - post.lo[2]) / 2.0;
    let last = site.at(site::STONES).last()?.centre();
    let toward = [last[0] - cx, last[2] - cz];
    let entry_axis = usize::from(toward[0].abs() <= toward[1].abs());
    let entry_side = toward[entry_axis].signum();
    let rw = RAIL_W * PS;
    let mut rails = Vec::new();
    for k in 0..2 {
        let (r, span) = if k == 0 { (rx, rz) } else { (rz, rx) };
        let end = span - hp;
        for side in [-1.0, 1.0] {
            let runs: Vec<[f64; 2]> = if k == entry_axis && side == entry_side {
                vec![[-end, -ENTRY / 2.0], [ENTRY / 2.0, end]]
            } else {
                vec![[-end, end]]
            };
            for [a, b] in runs {
                let line = side * r;
                // Study x, z footprint: across the rail's axis k, along the other.
                let xz = if k == 0 {
                    [cx + line - rw / 2.0, cz + a, cx + line + rw / 2.0, cz + b]
                } else {
                    [cx + a, cz + line - rw / 2.0, cx + b, cz + line + rw / 2.0]
                };
                rails.push(super::layout::local_rect(xz));
            }
        }
    }
    let table = rect(&f.block);
    let side_len = CUSHION[0] * PS;
    let half = (f.block.hi[0] - f.block.lo[0]).max(f.block.hi[2] - f.block.lo[2]) / 2.0;
    let off = half + CUSHION_GAP * PS + side_len / 2.0;
    let [lx, ly, _] = local([cx, 0.0, cz]);
    let cushions = [[1.0, 0.0], [-1.0, 0.0], [0.0, 1.0], [0.0, -1.0]]
        .iter()
        .map(|d: &[f64; 2]| {
            let (x, y) = (lx + d[0] * off, ly + d[1] * off);
            let h = side_len / 2.0;
            [x - h, y - h, x + h, y + h]
        })
        .collect();
    let e = if entry_axis == 0 {
        [entry_side, 0.0]
    } else {
        [0.0, -entry_side]
    };
    let plinth = site.first(site::PLINTH)?;
    Some(Pavilion {
        centre: [lx, ly],
        e,
        n: [e[1], -e[0]],
        plinth: rect(plinth),
        plinth_top: top(plinth),
        floor: rect(&f.floor),
        floor_top: top(&f.floor),
        rails,
        posts: f.posts.iter().map(rect).collect(),
        table,
        cushions,
        rail_inner: rx.min(rz) - rw / 2.0,
        cushion: [off - side_len / 2.0, off + side_len / 2.0, side_len / 2.0],
    })
}

impl Pavilion {
    /// The plan point `u` along `e` and `v` along `n` from the centre.
    pub fn at(&self, u: f64, v: f64) -> [f64; 2] {
        [
            self.centre[0] + u * self.e[0] + v * self.n[0],
            self.centre[1] + u * self.e[1] + v * self.n[1],
        ]
    }

    /// How far `r` reaches from the centre along `e`.
    fn reach(&self, r: &Rect) -> f64 {
        let corners = [[r[0], r[1]], [r[2], r[1]], [r[0], r[3]], [r[2], r[3]]];
        corners
            .iter()
            .map(|c| (c[0] - self.centre[0]) * self.e[0] + (c[1] - self.centre[1]) * self.e[1])
            .fold(f64::NEG_INFINITY, f64::max)
    }

    /// The plinth's point: half way between the plinth's and the floor's edges on the entry's side, on the centre line.
    pub fn plinth_point(&self) -> [f64; 2] {
        self.at((self.reach(&self.plinth) + self.reach(&self.floor)) / 2.0, 0.0)
    }

    /// The entry's point and its facing (north: a sidestep through the lane).
    pub fn entry_point(&self) -> ([f64; 2], Facing) {
        let [_, far, across] = self.cushion;
        (self.at(far, (across + ENTRY / 2.0) / 2.0), self.n)
    }

    /// The stand and its facing (the table's centre).
    pub fn stand(&self) -> ([f64; 2], Facing) {
        let across = self.cushion[2];
        let m = (across + self.rail_inner) / 2.0;
        let p = self.at(m, m);
        let (dx, dy) = (self.centre[0] - p[0], self.centre[1] - p[1]);
        let d = dx.hypot(dy);
        (p, [dx / d, dy / d])
    }

    /// Every piece the scripted legs inside the pavilion keep clear of, named.
    pub fn furniture(&self) -> Vec<(&'static str, Rect)> {
        let rails = self.rails.iter().map(|r| ("railing", *r));
        let posts = self.posts.iter().map(|r| ("post", *r));
        let cushions = self.cushions.iter().map(|r| ("cushion", *r));
        rails
            .chain(posts)
            .chain(std::iter::once(("tea table", self.table)))
            .chain(cushions)
            .collect()
    }
}
