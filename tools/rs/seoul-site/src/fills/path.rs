//! The shared path and pad builders (`seoul_landscape_base.path` and `pad`, `seoul_landscape_base.py:489`, `:534`):
//! [`path`] lays a paved path (Stone tiles on the house grid with a Paving band every second line, on a Concrete bed),
//! each piece cut round the site's blocks by [`clip_fit`]'s bisection so its cuts lie within the kerb round the block
//! (R1); [`pad`] lays a dark-stone junction pad. Both write through [`Out`], and [`path`] records the path's
//! [`PathLine`] in lay order: a fill's paths are exported in the order it lays them (the Python's call order, which the
//! path lamps read), never a table's order. [`Paving`] carries the district's and Kit's values the builders read.

use geom::Vec2;
use geom::pymath::{degrees, hypot};
use poly::Rect;
use poly::fit::clip_fit;

use crate::consts::base::layer::L_PAD;
use crate::consts::base::{D_FRAME, D_TILE_T};
use crate::consts::geom::MIN_PIECE;
use crate::error::SiteError;
use crate::facts::{District, PathLine, Surface};
use crate::fills::out::{Course, Out};
use crate::names::rows::finish::{F_BAND, F_BED, F_DARK, F_SLAB};
use crate::names::rows::{family, role};

/// The finishes [`path`] and [`pad`] lay.
pub const FINISHES: [&str; 4] = [F_BED, F_SLAB, F_BAND, F_DARK];

/// A path's class (`PathLine::class`, the Python's `cls`).
pub mod class {
    /// A primary route.
    pub const PRIMARY: &str = "primary";
    /// Another footpath.
    pub const PATH: &str = "path";
}

/// The paving's values: the district's joint, grid and bands and the plate's top, Kit's coplanar step, and the design's
/// tile thickness, kerb width and least piece.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Paving {
    /// A paving joint (`JOINT`).
    pub joint: f64,
    /// The house grid (`GRID`).
    pub grid: f64,
    /// A band's width (`BAND`).
    pub band: f64,
    /// Every this many grid lines a band (`BAND_EVERY`).
    pub band_every: u32,
    /// The plate's top (`ROAD_Z`).
    pub road_z: f64,
    /// Kit.Detail's `COPLANAR_SET` (`SET`).
    pub set: f64,
    /// A slab's thickness (`D["tile_t"]`).
    pub tile_t: f64,
    /// The kerb round a block (`D["frame"]`): `clip_fit`'s tolerance.
    pub frame: f64,
    /// The narrowest piece kept (`D["min_piece"]`).
    pub min_piece: f64,
}

impl Paving {
    /// The paving of the district `d` with Kit's coplanar step `set`.
    #[must_use]
    pub fn new(d: &District, set: f64) -> Self {
        Self {
            joint: d.joint,
            grid: d.grid,
            band: d.band,
            band_every: d.band_every,
            road_z: d.road_z,
            set,
            tile_t: D_TILE_T,
            frame: D_FRAME,
            min_piece: MIN_PIECE,
        }
    }

    /// The top of overlay layer `n`: `n` coplanar steps over the paving (`L(n)`).
    #[must_use]
    pub fn layer(&self, n: u32) -> f64 {
        f64::from(n) * self.set
    }
}

/// A path to lay: its name (the Meta placement), ends, width and class, its top (0 flush, else an overlay's), its
/// family, and the side its bed runs on a joint under (`bed_lip`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PathSpec<'a> {
    /// The name.
    pub name: &'a str,
    /// The start.
    pub a: Vec2,
    /// The end.
    pub b: Vec2,
    /// The width.
    pub width: f64,
    /// The class ([`class`]).
    pub class: &'static str,
    /// The top (0 flush).
    pub top: f64,
    /// The family (`Paths` unless set).
    pub family: &'static str,
    /// A direction: the bed widens by a joint to the path's side it points to.
    pub bed_lip: Option<Vec2>,
}

impl<'a> PathSpec<'a> {
    /// A flush path in the `Paths` family with no bed lip.
    #[must_use]
    pub fn new(name: &'a str, a: Vec2, b: Vec2, width: f64, class: &'static str) -> Self {
        Self {
            name,
            a,
            b,
            width,
            class,
            top: 0.0,
            family: family::PATHS,
            bed_lip: None,
        }
    }

    /// With its top at `top` (an overlay).
    #[must_use]
    pub fn top(self, top: f64) -> Self {
        Self { top, ..self }
    }

    /// In `family`.
    #[must_use]
    pub fn family(self, family: &'static str) -> Self {
        Self { family, ..self }
    }

    /// With its bed widened by a joint toward `dir`.
    #[must_use]
    pub fn bed_lip(self, dir: Vec2) -> Self {
        Self {
            bed_lip: Some(dir),
            ..self
        }
    }
}

/// Lays `r` cut round `blocks` (`path`'s `lay`): each piece from `z0` to the path's top (a top's course) or a tile
/// under it (the bed).
fn lay(o: &mut Out, pv: &Paving, blocks: &[&[Vec2]], r: &Rect, top: f64, c: Course<'_>) -> Result<(), SiteError> {
    let z1 = if c.surface.is_some() { top } else { top - pv.tile_t };
    for q in clip_fit(r, blocks, 0.0, pv.frame, pv.min_piece) {
        o.part(&q, &Course { z1, ..c })?;
    }
    Ok(())
}

/// A paved path (`path`): its rect, or `None` (nothing laid, no line recorded) when it's shorter than the least piece.
/// Each piece is cut round `blocks` (the site's blocks, in their order).
pub fn path(o: &mut Out, pv: &Paving, blocks: &[&[Vec2]], spec: &PathSpec<'_>) -> Result<Option<Rect>, SiteError> {
    let (a, b, width, top) = (spec.a, spec.b, spec.width, spec.top);
    let ln = hypot(b.x - a.x, b.y - a.y);
    if ln < pv.min_piece {
        return Ok(None);
    }
    let meta = o.house_meta(role::PATH, spec.name)?;
    let (ux, uy) = ((b.x - a.x) / ln, (b.y - a.y) / ln);
    let yaw = degrees(uy.atan2(ux));
    let tt = pv.tile_t;
    let surface = if top == 0.0 { Surface::Pave } else { Surface::Over };
    let rect = Rect::new(
        Vec2::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0),
        ln / 2.0,
        width / 2.0,
        yaw,
    );
    let mut bed = rect;
    if let Some(lip) = spec.bed_lip {
        let side = if lip.x * -uy + lip.y * ux > 0.0 { 1.0 } else { -1.0 };
        let shift = side * pv.joint / 2.0;
        bed = Rect::new(
            Vec2::new(rect.centre.x - uy * shift, rect.centre.y + ux * shift),
            ln / 2.0,
            (width + pv.joint) / 2.0,
            yaw,
        );
    }
    let bed_z0 = if top == 0.0 { pv.road_z } else { -tt };
    lay(
        o,
        pv,
        blocks,
        &bed,
        top,
        Course::new(bed_z0, 0.0, F_BED, spec.family, meta).base(),
    )?;
    let tile = |finish| Course::new(top - tt, 0.0, finish, spec.family, meta).surface(surface);
    let n_across = (width / pv.grid).ceil();
    let tw = (width - (n_across - 1.0) * pv.joint) / n_across;
    let every = pv.band_every;
    let (mut k, mut s0) = (0_u32, 0.0);
    while s0 < ln - pv.joint {
        let s1 = ln.min(f64::from(k + 1) * pv.grid);
        let is_band = (k + 1) % every == 0 && s1 < ln;
        let e0 = if k == 0 {
            s0
        } else {
            s0 + if k % every == 0 { pv.band / 2.0 } else { pv.joint / 2.0 }
        };
        let e1 = if s1 >= ln {
            s1
        } else {
            s1 - if is_band { pv.band / 2.0 } else { pv.joint / 2.0 }
        };
        if e1 - e0 >= pv.min_piece {
            let m = (e0 + e1) / 2.0;
            let mut j = 0.0;
            while j < n_across {
                let v = -width / 2.0 + tw / 2.0 + j * (tw + pv.joint);
                let r = Rect::new(
                    Vec2::new(a.x + ux * m - uy * v, a.y + uy * m + ux * v),
                    (e1 - e0) / 2.0,
                    tw / 2.0,
                    yaw,
                );
                lay(o, pv, blocks, &r, top, tile(F_SLAB))?;
                j += 1.0;
            }
        }
        if is_band {
            let r = Rect::new(Vec2::new(a.x + ux * s1, a.y + uy * s1), pv.band / 2.0, width / 2.0, yaw);
            lay(o, pv, blocks, &r, top, tile(F_BAND))?;
        }
        s0 = s1;
        k += 1;
    }
    o.push_path(PathLine {
        name: spec.name.to_owned(),
        width,
        class: spec.class.to_owned(),
        a,
        b,
        top,
    });
    Ok(Some(rect))
}

/// A dark-stone junction pad over where paths meet, an overlay `along` by `across` at `yaw` degrees (`pad`): its
/// part's index.
pub fn pad(o: &mut Out, pv: &Paving, at: Vec2, size: (f64, f64), yaw: f64, name: &str) -> Result<u32, SiteError> {
    let meta = o.house_meta(role::PATH_PAD, name)?;
    let r = Rect::new(at, size.0 / 2.0, size.1 / 2.0, yaw);
    let c = Course::new(-pv.tile_t, pv.layer(L_PAD), F_DARK, family::PATHS, meta).surface(Surface::Over);
    o.part(&r, &c)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::facts::FillFacts;
    use crate::names::kinds::FOOTPATH;
    use seoul_core::ElementId;

    fn paving() -> Paving {
        Paving {
            joint: 0.1,
            grid: 8.0,
            band: 1.0,
            band_every: 2,
            road_z: -3.0,
            set: 0.05,
            tile_t: D_TILE_T,
            frame: D_FRAME,
            min_piece: MIN_PIECE,
        }
    }

    fn out() -> Out {
        Out::new(ElementId::of(crate::names::ids::SECTION, FOOTPATH, "south").unwrap())
    }

    #[test]
    fn a_path_lays_a_bed_tiles_and_bands_and_records_its_line() {
        let mut o = out();
        let pv = paving();
        let spec = PathSpec::new("south", Vec2::new(0.0, 0.0), Vec2::new(20.0, 0.0), 12.0, class::PRIMARY);
        let r = path(&mut o, &pv, &[], &spec).unwrap().unwrap();
        assert_eq!((r.hu, r.hv), (10.0, 6.0));
        let e = o
            .finish(
                FillFacts::default(),
                &crate::fills::out::swatches(),
                &crate::fills::out::district(),
            )
            .unwrap();
        // the bed, then 3 grid steps of 2 tiles across, a band after the second
        let parts = &e.rows.parts;
        assert_eq!(parts.len(), 1 + 3 * 2 + 1);
        assert_eq!(parts[0].size_f64(), [20.0, 12.0, 2.7]);
        assert_eq!(e.facts.paths.len(), 1);
        assert_eq!(e.facts.paths[0].class, class::PRIMARY);
        assert_eq!(e.facts.bases.len(), 1);
        assert_eq!(e.facts.tops.len(), 7);
        assert!(e.facts.tops.iter().all(|t| t.surface == Surface::Pave));
    }

    #[test]
    fn a_short_path_lays_nothing_and_an_overlay_and_a_pad_stand_over_the_paving() {
        let mut o = out();
        let pv = paving();
        let short = PathSpec::new("x", Vec2::new(0.0, 0.0), Vec2::new(0.5, 0.0), 8.0, class::PATH);
        assert!(path(&mut o, &pv, &[], &short).unwrap().is_none());
        let over = PathSpec::new("c", Vec2::new(0.0, 0.0), Vec2::new(0.0, 6.0), 8.0, class::PRIMARY)
            .top(pv.layer(3))
            .family(family::WALKS)
            .bed_lip(Vec2::new(1.0, 0.0));
        path(&mut o, &pv, &[], &over).unwrap();
        pad(&mut o, &pv, Vec2::new(0.0, 0.0), (16.0, 16.0), 0.0, "link").unwrap();
        let e = o
            .finish(
                FillFacts::default(),
                &crate::fills::out::swatches(),
                &crate::fills::out::district(),
            )
            .unwrap();
        let bed = &e.rows.parts[0];
        // the bed widens by a joint toward +x (the path runs north, so +x is its right)
        assert!((bed.centre_f64()[0] - 0.05).abs() < 1e-9);
        assert!(e.facts.tops.iter().all(|t| t.surface == Surface::Over));
        assert_eq!(e.rows.models.len(), 2);
        assert_eq!(e.facts.paths.len(), 1);
    }
}
