//! The Roof's deck line and lowest underside, shell-free (`seoul_roof_dims.py:131-175`, the user, "Lower the rig
//! columns", brief 60): pure arithmetic on the drum's top and the trusses' (centre z, depth) bands, so Production's
//! portal reads them without the Roof's shell, and the Roof's heights read the same functions. Each is a
//! [`RoofDims`] function under its Python name, in the Python's float order; [`DATUMS`] holds their lines for the
//! drift test. [`RoofDims::nearest_truss`] is the truss a plan bearing meets (`seoul_roof._truss_for`).

use geom::pymath::py_remainder;

use crate::consts::RoofDims;
use crate::consts::roof_dims::ROOF_DIMS_PY;
use crate::consts::source::{PyDatum, PyValue};
use crate::facts::Truss;

/// A full turn in plan radians, the period of a truss's bearing.
const TURN: f64 = std::f64::consts::TAU;

impl RoofDims {
    /// `lowered(top, design_s)`: S at a point of the edge from its design S, the edge's underside (S less EDGE_H)
    /// rising over the drum's top by EDGE_RISE_SHARE of its design rise.
    #[must_use]
    pub fn lowered(top: f64, design_s: f64) -> f64 {
        top + Self::EDGE_H + Self::EDGE_RISE_SHARE * (design_s - Self::EDGE_H - top)
    }

    /// `spine_depth(truss_h)`: a spine's depth, the truss's clad in oak each side.
    #[must_use]
    pub fn spine_depth(truss_h: f64) -> f64 {
        truss_h + 2.0 * Self::SPINE_CLAD
    }

    /// `deepest(spine_depths)`: the deepest member under S, the spines, a mouth's edge beam with its light line, the
    /// tower edge or a rib.
    #[must_use]
    pub fn deepest(spine_depths: impl IntoIterator<Item = f64>) -> f64 {
        spine_depths
            .into_iter()
            .chain([Self::EDGE_H + Self::EDGE_LIGHT_T, Self::TOWER_EDGE_H, Self::RIB_H])
            .fold(f64::NEG_INFINITY, f64::max)
    }

    /// `deck_z(top, truss_z, truss_h)`: a spine seat's deck line, the truss's centre plus half the spine's depth,
    /// lowered over the drum's top.
    #[must_use]
    pub fn deck_z(top: f64, truss_z: f64, truss_h: f64) -> f64 {
        Self::lowered(top, truss_z + Self::spine_depth(truss_h) / 2.0)
    }

    /// `lowest_underside(top, bands)`: the lowest seat's deck line over the trusses' `(z, h)` bands less the deepest
    /// member; `None` for no bands.
    #[must_use]
    pub fn lowest_underside(top: f64, bands: &[(f64, f64)]) -> Option<f64> {
        let low = bands.iter().map(|&(z, h)| Self::deck_z(top, z, h)).reduce(f64::min)?;
        Some(low - Self::deepest(bands.iter().map(|&(_, h)| Self::spine_depth(h))))
    }

    /// `rig_top(top, bands)`: the highest a rig member under the roof reaches, the lowest underside less
    /// FIXTURE_CLEAR; `None` for no bands.
    #[must_use]
    pub fn rig_top(top: f64, bands: &[(f64, f64)]) -> Option<f64> {
        Some(Self::lowest_underside(top, bands)? - Self::FIXTURE_CLEAR)
    }

    /// `_truss_for`: the truss whose bearing lies nearest `plan_bearing` (plan radians, about the root), the first
    /// on a tie; `None` for no trusses.
    #[must_use]
    pub fn nearest_truss(trusses: &[Truss], plan_bearing: f64) -> Option<&Truss> {
        let mut best: Option<(f64, &Truss)> = None;
        for t in trusses {
            let d = py_remainder(t.angle - plan_bearing, TURN).abs();
            if best.is_none_or(|(b, _)| d < b) {
                best = Some((d, t));
            }
        }
        best.map(|(_, t)| t)
    }
}

/// A function datum of [`ROOF_DIMS_PY`].
const fn function(name: &'static str, line: usize) -> PyDatum {
    PyDatum {
        name,
        file: ROOF_DIMS_PY,
        line,
        item: None,
        value: PyValue::Function,
    }
}

/// The functions above with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    function("lowered", 138),
    function("spine_depth", 151),
    function("deepest", 156),
    function("deck_z", 161),
    function("lowest_underside", 167),
    function("rig_top", 173),
];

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
    fn the_lowest_underside_is_the_lowest_deck_line_less_the_deepest_member() {
        // python3 -I -c 'print(repr(20.0 + 12.0 + 0.5 * (180.0 - 12.0 - 20.0)))'
        assert_eq!(RoofDims::lowered(20.0, 180.0), 106.0);
        let bands = [(100.0, 10.0), (90.0, 30.0)];
        let low = RoofDims::deck_z(20.0, 100.0, 10.0).min(RoofDims::deck_z(20.0, 90.0, 30.0));
        let under = low - RoofDims::spine_depth(30.0);
        assert_eq!(RoofDims::lowest_underside(20.0, &bands), Some(under));
        assert_eq!(RoofDims::rig_top(20.0, &bands), Some(under - RoofDims::FIXTURE_CLEAR));
        assert_eq!(RoofDims::rig_top(20.0, &[]), None);
        assert_eq!(RoofDims::deepest([1.0]), RoofDims::EDGE_H + RoofDims::EDGE_LIGHT_T);
    }

    #[test]
    fn the_nearest_truss_wins_across_the_turn() {
        let ts = [truss(0.1), truss(3.0), truss(-3.1)];
        assert_eq!(RoofDims::nearest_truss(&ts, 3.1).map(|t| t.angle), Some(-3.1));
        assert_eq!(RoofDims::nearest_truss(&ts, 0.0).map(|t| t.angle), Some(0.1));
        assert!(RoofDims::nearest_truss(&[], 0.0).is_none());
    }
}
