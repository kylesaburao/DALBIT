//! `seoul_roof_geom.py`'s plane helpers the Shell uses: `ray_hit`, `unit2`, `_unit`, `stage_side`, `arrival_face` and
//! `landing`.

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::MemberFace;
use seoul_core::facts::shell::ArrivalFace;

use crate::consts::{EPS, LANDING_TOL};
use crate::error::{Result, ShellError};

/// `ray_hit(o, d, a, b)`: (t, u) where the ray `o + t d` meets the segment `a + u (b - a)`, u in [0, 1] within EPS;
/// None when parallel or off the segment.
#[must_use]
pub fn ray_hit(o: Vec2, d: Vec2, a: Vec2, b: Vec2) -> Option<(f64, f64)> {
    let e = b - a;
    let den = d.cross(e);
    if den.abs() < EPS {
        return None;
    }
    let w = a - o;
    let (t, u) = (w.cross(e) / den, w.cross(d) / den);
    if (-EPS..=1.0 + EPS).contains(&u) {
        Some((t, u))
    } else {
        None
    }
}

/// `unit2(v)`: v over its length (`math.hypot`).
pub fn unit2(v: Vec2, what: &'static str) -> Result<Vec2> {
    let n = v.x.hypot(v.y);
    let u = Vec2::new(v.x / n, v.y / n);
    if n > 0.0 && u.x.is_finite() && u.y.is_finite() {
        Ok(u)
    } else {
        Err(ShellError::ZeroLength { what })
    }
}

/// `_unit(v)` for three parts: v over the square root of its parts' squares, summed in order.
pub fn unit3(v: [f64; 3], what: &'static str) -> Result<[f64; 3]> {
    let n = (v[0] * v[0] + v[1] * v[1] + v[2] * v[2]).sqrt();
    let u = [v[0] / n, v[1] / n, v[2] / n];
    if n > 0.0 && u.iter().all(|c| c.is_finite()) {
        Ok(u)
    } else {
        Err(ShellError::ZeroLength { what })
    }
}

/// `stage_side(p, d, root)`: the unit plan normal to the unit `d` on root's side of the line through `p` along `d`.
#[must_use]
pub fn stage_side(p: Vec2, d: Vec2, root: Vec2) -> Vec2 {
    let side = Vec2::new(-d.y, d.x);
    if side.x * (root.x - p.x) + side.y * (root.y - p.y) >= 0.0 {
        side
    } else {
        Vec2::new(d.y, -d.x)
    }
}

/// The nearer of a member face's two ends to `p` (`min((a, b), key=dist)`: `a` on a tie).
fn near_end(m: &MemberFace, p: Vec2) -> (Vec2, Vec2) {
    if dist(m.a, p) <= dist(m.b, p) {
        (m.a, m.b)
    } else {
        (m.b, m.a)
    }
}

/// `arrival_face(m, p)`: member m's side face on its front face's corner toward p, the normal along the front face
/// from its other corner to this one.
pub fn arrival_face(m: &MemberFace, p: Vec2) -> Result<ArrivalFace> {
    let (near, far) = near_end(m, p);
    Ok(ArrivalFace {
        corner: near,
        normal: unit2(near - far, "arrival_face")?,
    })
}

/// Where a return from `p` lands on a tower edge chain (`landing`): (the chain index ending the chord it lands on, J0
/// that chord's middle, the member's index).
pub fn landing(chain: &[Vec2], members: &[MemberFace], p: Vec2, gap: f64) -> Result<(usize, Vec2, usize)> {
    let corners: Vec<Vec2> = members.iter().map(|m| near_end(m, p).0).collect();
    for (i, c) in chain.iter().enumerate().skip(1) {
        for (n, k) in corners.iter().enumerate() {
            if (dist(*c, *k) - gap).abs() <= LANDING_TOL {
                let (a, b) = (chain[i - 1], chain[i]);
                return Ok((i, Vec2::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0), n));
            }
        }
    }
    Err(ShellError::NoLanding { gap })
}
