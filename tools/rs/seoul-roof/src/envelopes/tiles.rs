//! The shell's envelope tiles (decision A10): the shell in square plan tiles of `SHELL_TILE` (yaw 0) over the outline's
//! bounds, each boxed round its samples inside the outline (`TILE_SAMPLES` a side, from the ribs' underside to the
//! skin's top, `_tile`'s samples), then the box's plan rect cut clear of every keep-out footprint (the `slot` and
//! `shoe` keep-outs' plan hulls) in one pass by `poly::fit::cut_round`: a rect no longer than a footprint's box is
//! narrow is cut back along one axis (`clip`, the most area kept), a longer one carved round the footprint's box
//! (`carve`), pieces narrower than `SHELL_TILE_MIN` left out. Every kept rect lies outside every footprint by
//! construction; there is no quartering.

use geom::Vec3;
use poly::Rect;
use poly::fit::cut_round;
use seoul_core::consts::RoofDims;
use seoul_core::facts::shell::ShellData;
use seoul_roofshell::ShellEval;
use seoul_roofshell::consts::EPS;

use crate::envelopes::members::{UprightBox, box_around};
use crate::error::RoofError;

/// Samples a side across a shell tile (`TILE_SAMPLES`, `studio/context/seoul_roof_envelopes.py:49`).
pub const TILE_SAMPLES: u32 = 6;

/// One tile's samples on the shell, each at the ribs' underside and the skin's top (`_tile`'s `pts`).
fn samples(shell: &ShellData, x0: f64, y0: f64, size: f64) -> Result<Vec<Vec3>, RoofError> {
    let mut pts = Vec::new();
    let n = f64::from(TILE_SAMPLES);
    for i in 0..=TILE_SAMPLES {
        for j in 0..=TILE_SAMPLES {
            let p = geom::Vec2::new(x0 + size * f64::from(i) / n, y0 + size * f64::from(j) / n);
            if shell.inside(p)? {
                let z = shell.height(p)?;
                pts.push(Vec3::new(p.x, p.y, z - RoofDims::RIB_H));
                pts.push(Vec3::new(p.x, p.y, z + RoofDims::skin_up()));
            }
        }
    }
    Ok(pts)
}

/// The shell's tiles (module doc), clear of the plan `footprints`, in the grid's order (x, then y).
pub fn shell_tiles(shell: &ShellData, footprints: &[Vec<geom::Vec2>]) -> Result<Vec<UprightBox>, RoofError> {
    let outline = shell.outline(RoofDims::EDGE_SAMPLES as usize)?;
    let span = |f: fn(&geom::Vec2) -> f64| {
        outline
            .iter()
            .map(f)
            .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), v| (lo.min(v), hi.max(v)))
    };
    let ((x0, x1), (y0, y1)) = (span(|p| p.x), span(|p| p.y));
    let tile = RoofDims::SHELL_TILE;
    let (nx, ny) = (((x1 - x0) / tile).ceil(), ((y1 - y0) / tile).ceil());
    let keep: Vec<&[geom::Vec2]> = footprints.iter().map(Vec::as_slice).collect();
    let mut out = Vec::new();
    let mut i = 0.0;
    while i < nx {
        let mut j = 0.0;
        while j < ny {
            let pts = samples(shell, x0 + i * tile, y0 + j * tile, tile)?;
            j += 1.0;
            if pts.is_empty() {
                continue;
            }
            let whole = box_around(&pts, 0.0, Vec3::ZERO);
            if whole.s.x < EPS || whole.s.y < EPS {
                continue; // a sliver no sample spans: its neighbours' boxes and the members' hold it
            }
            let rect = Rect::new(
                geom::Vec2::new(whole.c.x, whole.c.y),
                whole.s.x / 2.0,
                whole.s.y / 2.0,
                0.0,
            );
            for r in cut_round(&[rect], &keep, 0.0, RoofDims::SHELL_TILE_MIN) {
                out.push(UprightBox {
                    c: Vec3::new(r.centre.x, r.centre.y, whole.c.z),
                    s: Vec3::new(2.0 * r.hu, 2.0 * r.hv, whole.s.z),
                    yaw: r.yaw,
                });
            }
        }
        i += 1.0;
    }
    Ok(out)
}
