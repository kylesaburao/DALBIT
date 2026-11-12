//! The shell's envelope tiles (decision A10, b5's ruling): the shell's domain (its outline less the `slot` and `shoe`
//! keep-outs' plan footprints) in convex pieces, each extruded as a prism, so the tiles cover the domain exactly and
//! none reaches into a footprint.
//!
//! - The regions ([`regions`]): the outline's convex pieces (`convex_pieces`, fans from the root) cut by the
//!   `SHELL_TILE` squares over the outline's bounds (yaw 0, Python's tile grid), so a tile's heights stay local. They
//!   partition the outline.
//! - Each region less every footprint, in one pass (`poly::difference::subtract_all`: disjoint convex pieces whose
//!   union is the region less the footprints, a piece of at most `AREA_EPS` being rounding and left out).
//! - Each piece's prism spans its samples' heights by the Python box's rule (`_tile`): from S less `RIB_H` to S plus
//!   the skin's rise, over the piece's corners and its square's `TILE_SAMPLES` grid points inside it.

use geom::Vec2;
use geom::solid::Prism;
use poly::convex::{clip_convex, inside_convex};
use poly::difference::subtract_all;
use poly::eps::{AREA_EPS, MIN_POLYGON_SIDES};
use poly::polygon::area;
use seoul_core::consts::RoofDims;
use seoul_core::facts::shell::ShellData;
use seoul_roofshell::ShellEval;

use crate::error::RoofError;
use crate::facts::convex_pieces;

/// Samples a side across a shell tile (`TILE_SAMPLES`, `studio/context/seoul_roof_envelopes.py:49`).
pub const TILE_SAMPLES: u32 = 6;

/// A region: one outline piece's part in one grid square.
#[derive(Clone, Debug, PartialEq)]
pub struct Region {
    /// The square's least corner.
    pub corner: Vec2,
    /// The part, convex and counter-clockwise.
    pub polygon: Vec<Vec2>,
}

/// The square's `TILE_SAMPLES` grid points (`_tile`'s).
fn grid(corner: Vec2) -> impl Iterator<Item = Vec2> {
    let (size, n) = (RoofDims::SHELL_TILE, f64::from(TILE_SAMPLES));
    (0..=TILE_SAMPLES).flat_map(move |i| {
        (0..=TILE_SAMPLES)
            .map(move |j| Vec2::new(corner.x + size * f64::from(i) / n, corner.y + size * f64::from(j) / n))
    })
}

/// The least and greatest of the values.
fn span(values: impl Iterator<Item = f64>) -> (f64, f64) {
    values.fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), v| (lo.min(v), hi.max(v)))
}

/// The regions (module doc), square by square (x, then y), each square's in the outline pieces' order.
pub fn regions(shell: &ShellData) -> Result<Vec<Region>, RoofError> {
    let outline = shell.outline(RoofDims::EDGE_SAMPLES as usize)?;
    let pieces = convex_pieces(shell.root, &outline);
    let boxes: Vec<((f64, f64), (f64, f64))> = pieces
        .iter()
        .map(|p| (span(p.iter().map(|q| q.x)), span(p.iter().map(|q| q.y))))
        .collect();
    let ((x0, x1), (y0, y1)) = (span(outline.iter().map(|p| p.x)), span(outline.iter().map(|p| p.y)));
    let tile = RoofDims::SHELL_TILE;
    let (nx, ny) = (((x1 - x0) / tile).ceil(), ((y1 - y0) / tile).ceil());
    let mut out = Vec::new();
    let mut i = 0.0;
    while i < nx {
        let mut j = 0.0;
        while j < ny {
            let corner = Vec2::new(x0 + i * tile, y0 + j * tile);
            let far = Vec2::new(corner.x + tile, corner.y + tile);
            let square = [corner, Vec2::new(far.x, corner.y), far, Vec2::new(corner.x, far.y)];
            for (p, ((px0, px1), (py0, py1))) in pieces.iter().zip(&boxes) {
                if *px1 < corner.x || *px0 > far.x || *py1 < corner.y || *py0 > far.y {
                    continue;
                }
                let polygon = clip_convex(p, &square);
                if polygon.len() >= MIN_POLYGON_SIDES && area(&polygon) > AREA_EPS {
                    out.push(Region { corner, polygon });
                }
            }
            j += 1.0;
        }
        i += 1.0;
    }
    Ok(out)
}

/// A piece's prism over its samples' heights (module doc).
fn prism(shell: &ShellData, corner: Vec2, piece: &[Vec2]) -> Result<Prism, RoofError> {
    let samples = piece
        .iter()
        .copied()
        .chain(grid(corner).filter(|p| inside_convex(piece, *p, 0.0)));
    let mut heights = Vec::new();
    for p in samples {
        heights.push(shell.height(p)?);
    }
    let (low, high) = span(heights.into_iter());
    Ok(Prism::new(piece, low - RoofDims::RIB_H, high + RoofDims::skin_up())?)
}

/// The shell's tiles (module doc), clear of the plan `footprints`, region by region.
pub fn shell_tiles(shell: &ShellData, footprints: &[Vec<Vec2>]) -> Result<Vec<Prism>, RoofError> {
    let cutters: Vec<&[Vec2]> = footprints.iter().map(Vec::as_slice).collect();
    let mut out = Vec::new();
    for r in regions(shell)? {
        for piece in subtract_all(&r.polygon, &cutters) {
            out.push(prism(shell, r.corner, &piece)?);
        }
    }
    Ok(out)
}
