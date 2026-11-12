//! The runs' numbering order within a role (`seoul_towerkit_show.py`'s `show`): closed rings first, by their lowest
//! point bottom up, ties by their centroid's bearing; then open lines by their first node's bearing, ties bottom up by
//! that node's height. A bearing is counter-clockwise in plan about the tower's axis from the study's +x (where the
//! placement puts it), in [0, 360) degrees, compared to [`ANGLE_PLACES`] places so float noise can't reorder.

use std::cmp::Ordering;

use geom::Vec3;

use super::runs::Line;
use crate::lower::Placement;

/// Bearings are compared to this many decimal places of a degree (`seoul_towerkit_show.py`'s `ANGLE_PLACES`).
const ANGLE_PLACES: i32 = 6;
/// A full turn, degrees (`seoul_towerkit_show.py`'s `FULL_TURN`).
const FULL_TURN: f64 = 360.0;
/// The study's +x, whose plan bearing the others are measured from.
const STUDY_X: [f64; 3] = [1.0, 0.0, 0.0];

/// `p`'s bearing about the tower's axis, counter-clockwise from the study's +x, in [0, 360), to [`ANGLE_PLACES`].
pub(super) fn bearing(p: Vec3, place: &Placement) -> f64 {
    let [cx, cy] = place.centre;
    let x = place.vector(STUDY_X);
    let start = x.y.atan2(x.x).to_degrees();
    let d = (p.y - cy).atan2(p.x - cx).to_degrees() - start;
    let scale = 10f64.powi(ANGLE_PLACES);
    ((d.rem_euclid(FULL_TURN) * scale).round() / scale).rem_euclid(FULL_TURN)
}

/// A closed ring's key: its lowest point's height, then its centroid's bearing.
fn ring_key(line: &Line, place: &Placement) -> (f64, f64) {
    let low = line
        .strips
        .iter()
        .flat_map(|s| [s.start.z, s.end.z])
        .fold(f64::INFINITY, f64::min);
    let n = line.strips.len().max(1) as f64;
    let sum = line.strips.iter().fold(Vec3::ZERO, |acc, s| acc + s.start);
    (low, bearing(sum * (1.0 / n), place))
}

/// An open line's key: its first node's bearing, then its height.
fn path_key(line: &Line, place: &Placement) -> (f64, f64) {
    line.strips
        .first()
        .map_or((0.0, 0.0), |s| (bearing(s.start, place), s.start.z))
}

/// Two keys in order, each part by `total_cmp`.
fn by(a: (f64, f64), b: (f64, f64)) -> Ordering {
    a.0.total_cmp(&b.0).then(a.1.total_cmp(&b.1))
}

/// A role's lines in numbering order (the module doc). The sort is stable, so lines with equal keys keep the order
/// they come in.
pub(super) fn numbered(lines: Vec<Line>, place: &Placement) -> Vec<Line> {
    let (mut rings, mut paths): (Vec<Line>, Vec<Line>) = lines.into_iter().partition(|l| l.closed);
    rings.sort_by(|a, b| by(ring_key(a, place), ring_key(b, place)));
    paths.sort_by(|a, b| by(path_key(a, place), path_key(b, place)));
    rings.extend(paths);
    rings
}
