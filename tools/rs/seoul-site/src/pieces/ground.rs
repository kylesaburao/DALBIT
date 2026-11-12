//! The grounds the path lamps and groves test a candidate against (`seoul_landscape.py:1064`, `:1090`): the Site's
//! view (its bounds and the ground's run east, `SiteView::inside`), the fills' tops from the `paved` and `lawn`
//! keep-outs ([`Tops`], the Python's `Index` over `Out.surfaces`), and the owners' outlines with the site's blocks.
//! Never placed rows.

use geom::{Solid, Vec2};
use graph::{BuildError, BuildInputs, NodeId};
use keepout::{Entry, TileKeepOuts, merge_tiles};
use poly::Box2;
use poly::locate::dist_pt_poly;

use crate::consts::geom::BOX_SLACK;
use crate::error::SiteError;
use crate::names::ids;
use crate::names::keepout::{LAWN, PAVED};
use crate::names::kinds::Layer;
use crate::primaries::view::{Owner, SiteView};

/// Tops as plan polygons, each with its box (`Index`).
#[derive(Clone, Debug, Default)]
pub struct Tops {
    polys: Vec<(Box2, Vec<Vec2>)>,
}

impl Tops {
    /// The tops of `polys`.
    #[must_use]
    pub fn new(polys: Vec<Vec<Vec2>>) -> Self {
        Self {
            polys: polys
                .into_iter()
                .filter_map(|p| Box2::from_points(&p).map(|b| (b, p)))
                .collect(),
        }
    }

    /// How many tops.
    #[must_use]
    pub fn len(&self) -> usize {
        self.polys.len()
    }

    /// Whether there are none.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.polys.is_empty()
    }

    /// Whether a top lies within `tol` of `p` (`Index.covered`; a top's box, grown by `tol` and `BOX_SLACK`, skips the
    /// far ones).
    #[must_use]
    pub fn covered(&self, p: Vec2, tol: f64) -> bool {
        self.polys
            .iter()
            .any(|(b, q)| b.contains(p, tol + BOX_SLACK) && dist_pt_poly(p, q) <= tol)
    }
}

/// The `paved` and `lawn` tops among keep-out entries, each a prism's plan polygon.
#[must_use]
pub fn tops_of(entries: &[Entry]) -> (Tops, Tops) {
    let (mut paved, mut lawn) = (Vec::new(), Vec::new());
    for e in entries {
        let Solid::Prism(p) = e.keep_out.solid() else {
            continue;
        };
        match e.keep_out.class().as_str() {
            PAVED => paved.push(p.polygon().to_vec()),
            LAWN => lawn.push(p.polygon().to_vec()),
            _ => {}
        }
    }
    (Tops::new(paved), Tops::new(lawn))
}

/// The keep-out entries of the tile nodes among `extra` (a pieces node's inputs past the primaries).
pub fn tile_entries(i: &BuildInputs, extra: &[NodeId]) -> Result<Vec<Entry>, BuildError> {
    let mut tiles = Vec::new();
    for id in extra.iter().filter(|id| id.kind() == keepout::TILE_KIND) {
        let t: TileKeepOuts = i.get(&ids::link(Layer::Pieces, id)?)?;
        tiles.push(t);
    }
    Ok(merge_tiles(&tiles).map_err(SiteError::from)?)
}

/// The site's blocks then the owners' outlines (`s.blocks + owners`): what a piece keeps its reach off, by the
/// Python's plan rule (`dist_pt_poly` under the reach, `Out::put`) against the outlines the keep-outs carry.
#[must_use]
pub fn keep_of<'a>(v: &'a SiteView, owners: &'a [Owner]) -> Vec<&'a [Vec2]> {
    v.blocks
        .iter()
        .map(Vec::as_slice)
        .chain(owners.iter().map(|w| w.poly.as_slice()))
        .collect()
}

/// The grounds a piece is tested against.
#[derive(Clone, Debug)]
pub struct Ground<'a> {
    /// The Site's view.
    pub view: &'a SiteView,
    /// The walkable tops (the `paved` keep-outs).
    pub paved: &'a Tops,
    /// The lawn's tops (the `lawn` keep-outs).
    pub lawn: &'a Tops,
    /// The owners' outlines and the site's blocks (and, for the groves, the yard).
    pub owners: Vec<&'a [Vec2]>,
}

impl Ground<'_> {
    /// The grounds' east edge at its furthest (`max(r[2] for r in Site.areas())`).
    #[must_use]
    pub fn x1(&self) -> f64 {
        self.view.areas().iter().map(|r| r[2]).fold(f64::NEG_INFINITY, f64::max)
    }

    /// Whether `p` stands at least `reach` off every owner (`dist_pt_poly`).
    #[must_use]
    pub fn clear_of_owners(&self, p: Vec2, reach: f64) -> bool {
        !self.owners.iter().any(|q| dist_pt_poly(p, q) < reach)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_point_within_tol_of_a_turned_rect_is_covered() {
        let r = poly::Rect::new(Vec2::ZERO, 2.0, 1.0, 90.0);
        let t = Tops::new(vec![r.corners().to_vec()]);
        assert!(t.covered(Vec2::new(0.5, 1.5), 0.0));
        assert!(!t.covered(Vec2::new(2.0, 0.0), 0.5));
        assert!(t.covered(Vec2::new(2.0, 0.0), 1.0));
    }
}
