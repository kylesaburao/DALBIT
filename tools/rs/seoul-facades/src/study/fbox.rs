//! Ports `fbox` (html lines 286 to 295): a box on a face, `basis · T(u, y, d) · [Rx(pitch)] · [Rz(lean)] · [Ry(yaw)] ·
//! S(w, h, t)`, the basis being the face's direction, up and outward normal at its start point. A zero angle skips
//! its factor, as the study's falsy test does (the study's callers omit trailing angles; the port passes 0).

use super::Tower;
use super::mat4::Mat4;
use super::poly::Edge;
use crate::Result;
use crate::names::Mat;

/// Whether the study multiplies an angle's rotation in (`if (pitch)`: zero and NaN are falsy).
fn truthy(angle: f64) -> bool {
    angle != 0.0 && !angle.is_nan()
}

/// `fbox(T, mat, f, u, y, d, w, h, t, yaw, lean, pitch)`: a box of `mat` centred `u` along edge `f`, `y` up and `d`
/// out from it, `w` along the edge, `h` up and `th` deep, turned `pitch` about the edge, `lean` in the face's plane
/// and `yaw` about the vertical (radians).
#[allow(clippy::too_many_arguments)]
pub fn fbox(
    t: &mut Tower,
    mat: Mat,
    f: &Edge,
    u: f64,
    y: f64,
    d: f64,
    w: f64,
    h: f64,
    th: f64,
    yaw: f64,
    lean: f64,
    pitch: f64,
) -> Result<()> {
    let mut m = Mat4::set([
        [f.e[0], 0.0, f.n[0], f.a[0]],
        [0.0, 1.0, 0.0, 0.0],
        [f.e[1], 0.0, f.n[1], f.a[1]],
        [0.0, 0.0, 0.0, 1.0],
    ]);
    m = m.multiply(&Mat4::make_translation(u, y, d));
    if truthy(pitch) {
        m = m.multiply(&Mat4::make_rotation_x(pitch));
    }
    if truthy(lean) {
        m = m.multiply(&Mat4::make_rotation_z(lean));
    }
    if truthy(yaw) {
        m = m.multiply(&Mat4::make_rotation_y(yaw));
    }
    m = m.multiply(&Mat4::make_scale(w, h, th));
    t.push(mat, &m)
}
