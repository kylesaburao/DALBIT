//! The Roof's heights (`seoul_roof.py:525-619`): the drum's top, the lowering of a design height (brief 43 answer 7),
//! S at the centre and the mouths' crown, a spine's section and spring height, the band the roof reads the towers
//! through, a seat's band and the heights an outline is sampled at through a band. Pure, each in the Python's float
//! order.

use geom::pymath::{py_remainder, radians};
use seoul_core::consts::RoofDims;
use seoul_core::consts::stadium::DRUM_TOP;
use seoul_core::facts::{MemberSection, RoofBand, RoofHeights, Truss};
use seoul_core::frames::Frames;
use seoul_roofshell::turn::TURN;

use crate::primaries::error::{PrimaryError, Result};

/// `drum_top(ctx)`: the drum's fin crown in studs (`ctx.z(DRUM_TOP)`).
#[must_use]
pub fn drum_top(f: &Frames) -> f64 {
    f.z(DRUM_TOP)
}

/// `lowered(top, design_s)`: S at a point of the edge from its design S, the edge's underside (S less EDGE_H) rising
/// over the drum's top by EDGE_RISE_SHARE of its design rise.
#[must_use]
pub fn lowered(top: f64, design_s: f64) -> f64 {
    top + RoofDims::EDGE_H + RoofDims::EDGE_RISE_SHARE * (design_s - RoofDims::EDGE_H - top)
}

/// `heights(ctx)`: (S at the stage's centre, S at each mouth's crown).
#[must_use]
pub fn heights(f: &Frames) -> (f64, f64) {
    let crown = lowered(drum_top(f), RoofDims::DESIGN_CROWN_Z);
    (RoofDims::DESIGN_CENTRE_Z - (RoofDims::DESIGN_CROWN_Z - crown), crown)
}

/// `spine_section(truss)`: the truss's chords clad in oak each side.
#[must_use]
pub fn spine_section(t: &Truss) -> MemberSection {
    MemberSection {
        w: t.w + 2.0 * RoofDims::SPINE_CLAD,
        h: t.h + 2.0 * RoofDims::SPINE_CLAD,
    }
}

/// `spring_z(ctx, truss, section)`: a spine spring's centre height, its design deck line (the truss's centre plus
/// half the spine's depth) lowered, less half the depth.
#[must_use]
pub fn spring_z(f: &Frames, t: &Truss, s: MemberSection) -> f64 {
    lowered(drum_top(f), t.z + s.h / 2.0) - s.h / 2.0
}

/// `_deepest(spine_sections)`: the deepest member under S.
#[must_use]
pub fn deepest(sections: &[MemberSection]) -> f64 {
    sections
        .iter()
        .map(|s| s.h)
        .chain([
            RoofDims::EDGE_H + RoofDims::EDGE_LIGHT_T,
            RoofDims::TOWER_EDGE_H,
            RoofDims::RIB_H,
        ])
        .fold(f64::NEG_INFINITY, f64::max)
}

/// `roof_band(ctx, trusses)` with the heights: the band from the lowest spring height less the deepest member to S's
/// top plus the skin; [`RoofHeights`]' spring line is that lowest spring's, its deck line that spring's plus half its
/// spine's depth. An error for no trusses.
pub fn band(f: &Frames, trusses: &[Truss]) -> Result<(RoofBand, RoofHeights)> {
    let sections: Vec<MemberSection> = trusses.iter().map(spine_section).collect();
    let mut low: Option<(f64, MemberSection)> = None;
    for (t, s) in trusses.iter().zip(&sections) {
        let z = spring_z(f, t, *s);
        if low.is_none_or(|(l, _)| z < l) {
            low = Some((z, *s));
        }
    }
    let (spring, section) = low.ok_or(PrimaryError::NoTruss)?;
    let (centre_z, crown_z) = heights(f);
    Ok((
        RoofBand {
            z0: spring - deepest(&sections),
            z1: centre_z + RoofDims::skin_up(),
        },
        RoofHeights {
            centre_z,
            crown_z,
            spring_z: spring,
            deck_z: spring + section.h / 2.0,
        },
    ))
}

/// A seat's band (`_build_inputs`): from its deck line less its spine's depth to the deck line plus the skin.
#[must_use]
pub fn seat_band(deck_z: f64, s: MemberSection) -> RoofBand {
    RoofBand {
        z0: deck_z - s.h,
        z1: deck_z + RoofDims::skin_up(),
    }
}

/// A seat's heights (`_build_inputs`): its tower's truss, the spine's section, the spring's height, the deck line and
/// the seat's band.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SeatFrame {
    /// The tower's truss.
    pub truss: Truss,
    /// The spine's section.
    pub section: MemberSection,
    /// The spring's centre height.
    pub spring_z: f64,
    /// The deck line: the spring's height plus half the spine's depth.
    pub deck_z: f64,
    /// The seat's band.
    pub band: RoofBand,
}

/// The seat's heights for the tower at archive bearing `bearing_deg`.
pub fn seat_frame(f: &Frames, trusses: &[Truss], bearing_deg: f64) -> Result<SeatFrame> {
    let truss = *truss_for(trusses, radians(f.yaw(bearing_deg)))?;
    let section = spine_section(&truss);
    let spring_z = spring_z(f, &truss, section);
    let deck_z = spring_z + section.h / 2.0;
    Ok(SeatFrame {
        truss,
        section,
        spring_z,
        deck_z,
        band: seat_band(deck_z, section),
    })
}

/// `_band_heights(tower, z0, z1)` of a kit tower (no facets, so no steps): TOWER_SAMPLES heights from z0 to z1.
#[must_use]
pub fn band_heights(z0: f64, z1: f64) -> Vec<f64> {
    let last = f64::from(RoofDims::TOWER_SAMPLES - 1);
    (0..RoofDims::TOWER_SAMPLES)
        .map(|j| z0 + (z1 - z0) * f64::from(j) / last)
        .collect()
}

/// `_truss_for(ctx, trusses, tower)`: the truss whose bearing lies nearest the tower's (plan radians), the first on a
/// tie. An error for no trusses.
pub fn truss_for(trusses: &[Truss], plan_bearing: f64) -> Result<&Truss> {
    let mut best: Option<(f64, &Truss)> = None;
    for t in trusses {
        let d = py_remainder(t.angle - plan_bearing, TURN).abs();
        if best.is_none_or(|(b, _)| d < b) {
            best = Some((d, t));
        }
    }
    best.map(|(_, t)| t).ok_or(PrimaryError::NoTruss)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn truss(angle: f64) -> Truss {
        Truss {
            angle,
            z: 100.0,
            w: 2.0,
            h: 10.0,
        }
    }

    #[test]
    fn lowered_halves_the_rise_over_the_drum() {
        // python3 -I -c 'print(repr(20.0 + 12.0 + 0.5 * (180.0 - 12.0 - 20.0)))'
        assert_eq!(lowered(20.0, 180.0), 106.0);
        assert_eq!(
            band_heights(0.0, 8.0),
            vec![0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]
        );
    }

    #[test]
    fn the_nearest_truss_wins_across_the_turn() {
        let ts = [truss(0.1), truss(3.0), truss(-3.1)];
        assert_eq!(truss_for(&ts, 3.1).unwrap().angle, -3.1);
        assert_eq!(truss_for(&ts, 0.0).unwrap().angle, 0.1);
        assert!(truss_for(&[], 0.0).is_err());
        assert_eq!(
            deepest(&[spine_section(&ts[0])]),
            RoofDims::EDGE_H + RoofDims::EDGE_LIGHT_T
        );
    }
}
