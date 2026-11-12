//! A lobe's runs (`seoul_roof_deck_cover.bays`): one per bay of its first rib family (each bay, the one between the
//! spine's line and rib 1 too, laid along its two sides' bisector) and, past the family's last rib, strips `RIB_PITCH`
//! wide laid along that rib. Each bay holds the cover inside its sides, `RIB_W` to spare past them.

use geom::Vec2;
use seoul_core::consts::RoofDims;
use seoul_roofshell::ShellData;
use seoul_roofshell::plane::unit2;
use serde::{Deserialize, Serialize};

use crate::deck::consts::{PASS_FAN, PASS_STRIP};
use crate::deck::cover::{CoverPoint, Face2, clip};
use crate::error::RoofError;
use crate::lattice::lines::LobeLines;

/// The fewest corners a bay's cover has to hold a board.
pub const POLY_MIN: usize = 3;

/// One run's bay (`Bay`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Bay {
    /// The lobe.
    pub lobe: u32,
    /// The pass ([`PASS_FAN`] or [`PASS_STRIP`]).
    pub pass: u32,
    /// Its index in its pass.
    pub index: u32,
    /// A point on the run's axis (its x is 0 there).
    pub mid: Vec2,
    /// The run's plan direction.
    pub axis: Vec2,
    /// Each side's line (a rib's, the spine's or a strip's), its normal into the bay.
    pub sides: [Face2; 2],
    /// The tangent of the widest angle between the axis and a side.
    pub taper: f64,
    /// The cover inside the bay (with a margin past its sides).
    pub poly: Vec<CoverPoint>,
}

/// The plumb line through `origin` along `d`, its normal toward `toward` (`_side`).
fn side(origin: Vec2, d: Vec2, toward: Vec2) -> Face2 {
    let m = d.perp();
    Face2 {
        m: if m.dot(toward) < 0.0 { m * -1.0 } else { m },
        q: origin,
    }
}

/// The cover cut to the bay's sides moved `margin` out (`_bay_poly`).
fn bay_poly(cover: &[CoverPoint], sides: &[Face2; 2], margin: f64) -> Vec<CoverPoint> {
    sides.iter().fold(cover.to_vec(), |poly, f| {
        let out = Face2 {
            m: f.m,
            q: f.q - f.m * margin,
        };
        clip(&poly, &out, None)
    })
}

/// Lobe `lobe`'s runs in order: its first family's bays from the spine's, then the strips past the last rib (`bays`).
pub fn bays(lines: &LobeLines, shell: &ShellData, lobe: u32, cover: &[CoverPoint]) -> Result<Vec<Bay>, RoofError> {
    let firsts = &lines.families[0];
    if firsts.is_empty() {
        return Err(RoofError::Fact(
            "deck bays: a lobe with no first family rib to lay its runs by",
        ));
    }
    let f = lines.foci[0];
    let mut dirs = vec![unit2(shell.root - f, "deck bays (spine)")?];
    for ln in firsts {
        dirs.push(unit2(ln.b - ln.a, "deck bays (rib)")?);
    }
    let margin = RoofDims::RIB_W;
    let mut out = Vec::new();
    for (j, w) in (0_u32..).zip(dirs.windows(2)) {
        let (d0, d1) = (w[0], w[1]);
        let axis = unit2(d0 + d1, "deck bays (axis)")?;
        let sides = [side(f, d0, d1), side(f, d1, d0)];
        out.push(Bay {
            lobe,
            pass: PASS_FAN,
            index: j,
            mid: f,
            axis,
            sides,
            taper: axis.cross(d0).abs().max(axis.cross(d1).abs()),
            poly: bay_poly(cover, &sides, margin),
        });
    }
    let n = dirs.len();
    let (last, before) = (dirs[n - 1], dirs[n - 2]);
    let beyond = side(f, last, before * -1.0).m;
    let reach = cover.iter().map(|c| beyond.dot(c.p - f)).fold(0.0, f64::max);
    let pitch = RoofDims::RIB_PITCH;
    let mut i = 0_u32;
    while f64::from(i) * pitch < reach {
        let at = |k: f64| f + beyond * (k * pitch);
        let sides = [
            Face2 {
                m: beyond,
                q: at(f64::from(i)),
            },
            Face2 {
                m: beyond * -1.0,
                q: at(f64::from(i + 1)),
            },
        ];
        let poly = bay_poly(cover, &sides, margin);
        if poly.len() >= POLY_MIN {
            out.push(Bay {
                lobe,
                pass: PASS_STRIP,
                index: i,
                mid: at(f64::from(i) + 0.5),
                axis: last,
                sides,
                taper: 0.0,
                poly,
            });
        }
        i += 1;
    }
    Ok(out)
}
