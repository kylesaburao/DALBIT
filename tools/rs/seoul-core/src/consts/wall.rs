//! `studio/context/seoul_stadium_wall_dims.py`'s values (brief 56, w1's contract) under its names: the pier grid, the
//! outer pier, the louvres, the beams, the forks' branch and shoe sizes, and the faces over a plan frame (`pier_r`,
//! `base_r`, `louvre_r`, `ring_beam_r`, `ring_beam_z`, `joint_beam_r`, `joint_line_apothem`, `joint_line`), which take
//! the plan core's frames and return plan studs. Bearings archive degrees; member sizes plan studs. `COPLANAR_SET` is
//! Kit's ([`crate::consts::kit_refs::COPLANAR_SET_PATH`]), passed in.

use geom::Vec2;
use geom::pymath::radians;
use serde::{Deserialize, Serialize};

use crate::consts::roof_dims::RoofDims;
use crate::consts::seat::SHOE_MARGIN;
use crate::consts::source::{PyDatum, PyValue};
use crate::consts::stadium::{BAY_DEG, DRUM_TOP, FIN_R0, FIN_R1, GLAZING_R, GLAZING_T, RING_PHASE, outer_apothem};
use crate::frames::Frames;

/// The wall's values.
pub const WALL_DIMS_PY: &str = "studio/context/seoul_stadium_wall_dims.py";

/// Degrees in a turn (`seoul_stadium_wall_dims.py:48`).
pub const FULL_TURN: f64 = 360.0;
/// The halving of a bay, a pier, a pitch, the glazing's thickness and the roof's shoe margin.
const HALF: f64 = 2.0;
/// The pier grid's bays per pier (`PIER_PITCH_DEG = 2 * dims.BAY_DEG`, `seoul_stadium_wall_dims.py:52`).
const BAYS_PER_PIER: f64 = 2.0;
/// A pier on every even bay line (`PIER_PITCH_DEG`, `seoul_stadium_wall_dims.py:52`).
pub const PIER_PITCH_DEG: f64 = BAYS_PER_PIER * BAY_DEG;
/// The first pier's bearing (`PIER_PHASE_DEG = dims.RING_PHASE`, `seoul_stadium_wall_dims.py:53`).
pub const PIER_PHASE_DEG: f64 = RING_PHASE;
/// An outer pier's width across its bearing, plan studs (item 4; `PIER_W`, `seoul_stadium_wall_dims.py:57`).
pub const PIER_W: f64 = 4.0;
/// An outer pier's depth along its bearing, plan studs (item 4; `PIER_D`, `seoul_stadium_wall_dims.py:58`).
pub const PIER_D: f64 = 10.0;
/// The bronze shoe's margin past the pier's faces, plan studs (`PIER_SHOE_MARGIN = rdims.SHOE_MARGIN / 2`,
/// `seoul_stadium_wall_dims.py:61`).
pub const PIER_SHOE_MARGIN: f64 = SHOE_MARGIN / HALF;
/// A pier on the arch stands only where the arch beam's top is at least this far under the ring beam's underside
/// (item 43; `PIER_MIN_RISE = PIER_W`, `seoul_stadium_wall_dims.py:65`).
pub const PIER_MIN_RISE: f64 = PIER_W;
/// The louvres' band moves this far inward (item 35; `LOUVRE_SETBACK`, `seoul_stadium_wall_dims.py:68`).
pub const LOUVRE_SETBACK: f64 = 3.0;
/// A louvre blade's thickness (item 52; `LOUVRE_T`, `seoul_stadium_wall_dims.py:69`).
pub const LOUVRE_T: f64 = 1.2;
/// The ring beam's width: the roof's edge-beam section (item 6; `RING_BEAM_W = rdims.EDGE_W`, `:73`).
pub const RING_BEAM_W: f64 = RoofDims::EDGE_W;
/// The ring beam's height (`RING_BEAM_H = rdims.EDGE_H`, `:73`).
pub const RING_BEAM_H: f64 = RoofDims::EDGE_H;
/// The arch beam's width: the roof's mouth edge beams' size (item 9; `ARCH_BEAM_W = rdims.EDGE_W`, `:74`).
pub const ARCH_BEAM_W: f64 = RoofDims::EDGE_W;
/// The arch beam's height (`ARCH_BEAM_H = rdims.EDGE_H`, `:74`).
pub const ARCH_BEAM_H: f64 = RoofDims::EDGE_H;
/// The beam across each joint: the roof's tower-edge depth (item 34; `JOINT_BEAM_H = rdims.TOWER_EDGE_H`, `:77`).
pub const JOINT_BEAM_H: f64 = RoofDims::TOWER_EDGE_H;
/// A branch is the roof's rib at this times its size (item 45; `BRANCH_SCALE`, `seoul_stadium_wall_dims.py:80`).
pub const BRANCH_SCALE: f64 = 1.5;
/// A branch's section, (w across, h deep) (`BRANCH_SECTION`, `seoul_stadium_wall_dims.py:82`).
pub const BRANCH_SECTION: (f64, f64) = (RoofDims::RIB_W * BRANCH_SCALE, RoofDims::RIB_H * BRANCH_SCALE);
/// The top shoe's least half-length along the mouth edge beam, each way of its landing (items 14 and 41;
/// `SHOE_HALF_ALONG`, `seoul_stadium_wall_dims.py:86`).
pub const SHOE_HALF_ALONG: f64 = 9.0;
/// A top shoe's reach along the beam each way (`seoul_stadium_wall_dims.py:91`).
pub const SHOE_REACH_ALONG: f64 = 9.5;
/// The first and last shoe's reach on a beam (`seoul_stadium_wall_dims.py:92`).
pub const SHOE_END_REACH_ALONG: f64 = 14.0;
/// A fork's bearing plate's half-length along the ring beam's top: half the pier's width (items 14 and 68;
/// `BASE_HALF_ALONG = PIER_W / 2`, `seoul_stadium_wall_dims.py:96`).
pub const BASE_HALF_ALONG: f64 = PIER_W / HALF;

/// The pier count, the 60-pier rhythm (`PIER_COUNT = round(FULL_TURN / PIER_PITCH_DEG)`,
/// `seoul_stadium_wall_dims.py:54`; Python's round is ties-to-even).
#[must_use]
pub fn pier_count() -> usize {
    let count = (FULL_TURN / PIER_PITCH_DEG).round_ties_even();
    // A whole number of piers far inside usize's range.
    count as usize
}

/// The pier bearings, archive degrees in [0, 360) (`pier_bearings()`, `seoul_stadium_wall_dims.py:102`).
#[must_use]
pub fn pier_bearings() -> Vec<f64> {
    (0..pier_count())
        .map(|n| (PIER_PHASE_DEG + n as f64 * PIER_PITCH_DEG).rem_euclid(FULL_TURN))
        .collect()
}

/// `HALF_FACET = math.radians(dims.BAY_DEG / 2)`: half a facet of the drum's rings, radians.
#[must_use]
pub fn half_facet() -> f64 {
    radians(BAY_DEG / HALF)
}

/// `pier_r(ctx)`: the outer pier's inner and outer faces along its bearing.
#[must_use]
pub fn pier_r(ctx: &Frames) -> (f64, f64) {
    let outer = ctx.studs(outer_apothem()) / half_facet().cos();
    (outer - PIER_D, outer)
}

/// `base_r(ctx)`: the oak base's inner and outer faces, vertex radii: the glazing line's faces, which it fills.
#[must_use]
pub fn base_r(ctx: &Frames) -> (f64, f64) {
    (
        ctx.studs(GLAZING_R - GLAZING_T / HALF),
        ctx.studs(GLAZING_R + GLAZING_T / HALF),
    )
}

/// `base_proud(ctx)`: how far an outer pier stands proud of the oak base on its bearing.
#[must_use]
pub fn base_proud(ctx: &Frames) -> f64 {
    pier_r(ctx).1 - base_r(ctx).1
}

/// `louvre_r(ctx)`: the louvres' band along each louvre's ray.
#[must_use]
pub fn louvre_r(ctx: &Frames) -> (f64, f64) {
    (ctx.studs(FIN_R0) - LOUVRE_SETBACK, ctx.studs(FIN_R1) - LOUVRE_SETBACK)
}

/// `ring_beam_r(ctx)`: the ring beam's inner and outer faces, apothems.
#[must_use]
pub fn ring_beam_r(ctx: &Frames) -> (f64, f64) {
    let outer = ctx.studs(FIN_R1);
    (outer - RING_BEAM_W, outer)
}

/// `ring_beam_centre_r(ctx)`: the ring beam's centre line, an apothem: the forks' feet stand on it at its top.
#[must_use]
pub fn ring_beam_centre_r(ctx: &Frames) -> f64 {
    let (a0, a1) = ring_beam_r(ctx);
    (a0 + a1) / HALF
}

/// `ring_beam_z(ctx)`: the ring beam's underside and top, above the street.
#[must_use]
pub fn ring_beam_z(ctx: &Frames) -> (f64, f64) {
    let top = ctx.z(DRUM_TOP);
    (top - RING_BEAM_H, top)
}

/// `joint_beam_r(ctx)`: the joint beam's inner and outer faces, vertex radii.
#[must_use]
pub fn joint_beam_r(ctx: &Frames) -> (f64, f64) {
    (pier_r(ctx).0, ctx.studs(FIN_R0))
}

/// The drum's joint line (brief 60): the `PIER_COUNT`-gon with a facet centred on each pier bearing that a tower's
/// collar is placed against (`seoul_towerkit_form.meeting_line`'s line).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct JointLine {
    /// The polygon, CCW from the vertex half a pitch past the first pier bearing.
    pub points: Vec<Vec2>,
}

/// `joint_line_apothem(ctx)`: a pier's outer face, its shoe's margin and `COPLANAR_SET` (Kit.Detail).
#[must_use]
pub fn joint_line_apothem(ctx: &Frames, coplanar_set: f64) -> f64 {
    pier_r(ctx).1 + PIER_SHOE_MARGIN + coplanar_set
}

/// `joint_line(ctx)`: the line, CCW from the vertex half a pitch past the first pier bearing.
#[must_use]
pub fn joint_line(ctx: &Frames, coplanar_set: f64) -> JointLine {
    let pitch = PIER_PITCH_DEG;
    let half = radians(pitch / HALF);
    let vertex_m = joint_line_apothem(ctx, coplanar_set) / ctx.studs(1.0) / half.cos();
    let points = (0..pier_count())
        .map(|k| {
            // k counts the piers, a few dozen: the cast is exact
            #[allow(clippy::cast_precision_loss)]
            let k = k as f64;
            let a = radians(PIER_PHASE_DEG + pitch / HALF + k * pitch);
            ctx.xy(vertex_m * a.cos(), vertex_m * a.sin())
        })
        .collect();
    JointLine { points }
}

const fn at(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: WALL_DIMS_PY,
        line,
        item: None,
        value,
    }
}

/// The datum rows of this module's constants with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    at("FULL_TURN", 48, PyValue::Float(FULL_TURN)),
    at("PIER_PITCH_DEG", 52, PyValue::Expr("2 * dims.BAY_DEG")),
    at("PIER_PHASE_DEG", 53, PyValue::Expr("dims.RING_PHASE")),
    at("PIER_COUNT", 54, PyValue::Expr("round(FULL_TURN / PIER_PITCH_DEG)")),
    at("PIER_W", 57, PyValue::Float(PIER_W)),
    at("PIER_D", 58, PyValue::Float(PIER_D)),
    at("PIER_SHOE_MARGIN", 61, PyValue::Expr("rdims.SHOE_MARGIN / 2")),
    at("PIER_MIN_RISE", 65, PyValue::Expr("PIER_W")),
    at("LOUVRE_SETBACK", 68, PyValue::Float(LOUVRE_SETBACK)),
    at("LOUVRE_T", 69, PyValue::Float(LOUVRE_T)),
    at("RING_BEAM_W", 73, PyValue::Expr("rdims.EDGE_W")),
    at("RING_BEAM_H", 73, PyValue::Expr("rdims.EDGE_H")),
    at("ARCH_BEAM_W", 74, PyValue::Expr("rdims.EDGE_W")),
    at("ARCH_BEAM_H", 74, PyValue::Expr("rdims.EDGE_H")),
    at("JOINT_BEAM_H", 77, PyValue::Expr("rdims.TOWER_EDGE_H")),
    at("BRANCH_SCALE", 80, PyValue::Float(BRANCH_SCALE)),
    at(
        "BRANCH_SECTION",
        82,
        PyValue::Expr("(rdims.RIB_W * BRANCH_SCALE, rdims.RIB_H * BRANCH_SCALE)"),
    ),
    at("SHOE_HALF_ALONG", 86, PyValue::Float(SHOE_HALF_ALONG)),
    at("SHOE_REACH_ALONG", 91, PyValue::Float(SHOE_REACH_ALONG)),
    at("SHOE_END_REACH_ALONG", 92, PyValue::Float(SHOE_END_REACH_ALONG)),
    at("BASE_HALF_ALONG", 96, PyValue::Expr("PIER_W / 2")),
    at("pier_bearings", 102, PyValue::Function),
    at("pier_r", 107, PyValue::Function),
    at("base_r", 113, PyValue::Function),
    at("base_proud", 118, PyValue::Function),
    at("louvre_r", 123, PyValue::Function),
    at("ring_beam_r", 128, PyValue::Function),
    at("ring_beam_centre_r", 134, PyValue::Function),
    at("ring_beam_z", 140, PyValue::Function),
    at("joint_beam_r", 146, PyValue::Function),
    at("joint_line_apothem", 151, PyValue::Function),
    at("joint_line", 156, PyValue::Function),
];

#[cfg(test)]
mod tests {
    use super::*;
    use geom::pymath::{ISCLOSE_REL_TOL, hypot, isclose};

    #[test]
    fn the_pier_grid() {
        assert_eq!(PIER_PITCH_DEG, 6.0);
        assert_eq!(pier_count(), 60);
        assert_eq!(PIER_SHOE_MARGIN, 0.5);
    }

    #[test]
    fn a_facet_on_each_pier_bearing() {
        let ctx = Frames {
            // the plan helpers read no height
            root: Vec2::new(0.0, 0.0).at_z(0.0),
            m_per_stud: 0.5,
            fall_z: 0.0,
        };
        let line = joint_line(&ctx, 0.02);
        assert_eq!(line.points.len(), pier_count());
        // the first facet's middle lies on archive 0 (plan -y) at the apothem
        let (a, b) = (line.points[line.points.len() - 1], line.points[0]);
        let mid = Vec2::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0);
        let apothem = joint_line_apothem(&ctx, 0.02);
        assert!(isclose(hypot(mid.x, mid.y), apothem, 0.0));
        assert!(mid.y < 0.0 && mid.x.abs() < apothem * ISCLOSE_REL_TOL);
        assert_eq!(
            ring_beam_centre_r(&ctx),
            (ring_beam_r(&ctx).0 + ring_beam_r(&ctx).1) / 2.0
        );
        assert!(base_proud(&ctx) > 0.0 && louvre_r(&ctx).0 < louvre_r(&ctx).1);
    }
}
