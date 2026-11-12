//! The edges' vector helpers (`seoul_roof_edges.py`'s `_unit`, `_flat`, `_left`, `_up_of`, `_angle`, `angles`), in
//! the Python's arithmetic order, so the plan's values equal the Python's.

use geom::pymath::{degrees, hypot};
use geom::{Vec2, Vec3};

use crate::edges::error::{EdgesError, Result};

/// Plan up.
pub const UP: Vec3 = Vec3::new(0.0, 0.0, 1.0);

/// `_unit(a)`: a over the square root of its parts' squares; an error for no length.
pub fn unit(a: Vec3, what: &'static str) -> Result<Vec3> {
    let n = (a.x * a.x + a.y * a.y + a.z * a.z).sqrt();
    let u = Vec3::new(a.x / n, a.y / n, a.z / n);
    if n > 0.0 && u.is_finite() {
        Ok(u)
    } else {
        Err(EdgesError::ZeroLength(what))
    }
}

/// `geom.unit2(v)`: v over its `math.hypot` length; an error for no length.
pub fn unit2(v: Vec2, what: &'static str) -> Result<Vec2> {
    Ok(seoul_roofshell::plane::unit2(v, what)?)
}

/// `_dot` for three parts, summed in order.
#[must_use]
pub fn dot(a: Vec3, b: Vec3) -> f64 {
    a.x * b.x + a.y * b.y + a.z * b.z
}

/// `_flat(a, z)`: the plan point at height z.
#[must_use]
pub fn flat(a: Vec2, z: f64) -> Vec3 {
    Vec3::new(a.x, a.y, z)
}

/// `_flat(a)` of a 3-D point: its plan part at height 0.
#[must_use]
pub fn plan0(a: Vec3) -> Vec3 {
    Vec3::new(a.x, a.y, 0.0)
}

/// `_left(d)`: d turned a quarter counter-clockwise.
#[must_use]
pub fn left(d: Vec2) -> Vec2 {
    Vec2::new(-d.y, d.x)
}

/// `_up_of(u)`: the member's local up (roll 0), square to u in u's vertical plane; an error for a plumb u.
pub fn up_of(u: Vec3) -> Result<Vec3> {
    let rho = hypot(u.x, u.y);
    if rho <= 0.0 {
        return Err(EdgesError::ZeroLength("a member's plan run"));
    }
    Ok(Vec3::new(-u.z * u.x / rho, -u.z * u.y / rho, rho))
}

/// `_angle(a, b)`: the angle between two unit vectors.
#[must_use]
pub fn angle(a: Vec3, b: Vec3) -> f64 {
    dot(a, b).clamp(-1.0, 1.0).acos()
}

/// `math.dist` for two points.
#[must_use]
pub fn dist(a: Vec3, b: Vec3) -> f64 {
    let d = a - b;
    (d.x * d.x + d.y * d.y + d.z * d.z).sqrt()
}

/// `angles(x, y)`: (yaw, pitch, roll) in degrees of the rows' transform whose local X and Y axes are the unit vectors
/// x and y (square to each other).
#[must_use]
pub fn angles(x: Vec3, y: Vec3) -> [f64; 3] {
    let (xw, yw) = ([x.x, x.z, -x.y], [y.x, y.z, -y.y]);
    let pitch = xw[1].clamp(-1.0, 1.0).asin();
    let yaw = (-xw[2]).atan2(xw[0]);
    let (c, s) = (yaw.cos(), yaw.sin());
    let v = [c * yw[0] - s * yw[2], yw[1], s * yw[0] + c * yw[2]];
    let (c, s) = (pitch.cos(), pitch.sin());
    let v = [c * v[0] + s * v[1], -s * v[0] + c * v[1], v[2]];
    [degrees(yaw), degrees(pitch), degrees(v[2].atan2(v[1]))]
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_axes_of_a_level_member_along_y_turn_a_quarter() {
        let [yaw, pitch, roll] = angles(Vec3::new(0.0, 1.0, 0.0), Vec3::new(0.0, 0.0, 1.0));
        assert!((yaw - 90.0).abs() < 1e-12 && pitch.abs() < 1e-12 && roll.abs() < 1e-12);
    }

    #[test]
    fn up_of_a_rising_run_leans_back() {
        let u = unit(Vec3::new(1.0, 0.0, 1.0), "u").unwrap_or(UP);
        let up = up_of(u).unwrap_or(UP);
        assert!(dot(u, up).abs() < 1e-15 && up.z > 0.0 && up.x < 0.0);
    }
}
