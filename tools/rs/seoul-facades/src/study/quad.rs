//! Ports `quad` (html line 268): two triangles p0, p1, p2 and p0, p2, p3 with one normal, from p0, p1, p2 or, when
//! those three are collinear, from p0, p2, p3 (a zero-area quad keeps its triangles, with a zero normal), and the
//! texture coordinates when given. A direct call is recorded whole ([`Prim::Quad`]).

use super::jsmath::js_hypot;
use super::{Prim, Tagged, Tower, Tri};
use crate::Result;
use crate::names::Mat;

/// A point in the study's frame, `[x, y, z]`.
pub type P3 = [f64; 3];

/// A quad's texture coordinates, `[u, v]` at p0, p1, p2 and p3.
pub type Uvs = [[f64; 2]; 4];

/// The normal's length below which p0, p1 and p2 are taken as collinear (html line 272, `l < 1e-9`).
const COLLINEAR: f64 = 1e-9;

/// The corners of each triangle, as indices into p0 to p3 (html line 278, `v` and `ui`).
const TRIS: [[usize; 3]; 2] = [[0, 1, 2], [0, 2, 3]];

/// `a - b`.
fn sub(a: P3, b: P3) -> P3 {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

/// `a x b`, as the study writes it (`ay * bz - az * by`, ...).
fn cross(a: P3, b: P3) -> P3 {
    [
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    ]
}

/// `quad(tb(mat), p0, p1, p2, p3, uvs)` called directly: records the call ([`Prim::Quad`]), then draws its two
/// triangles ([`quad_tris`]).
pub fn quad(t: &mut Tower, mat: Mat, p0: P3, p1: P3, p2: P3, p3: P3, uvs: Option<Uvs>) -> Result<()> {
    let tag = t.cursor.peek()?;
    t.prims.push(Prim::Quad {
        mat,
        tag,
        p: [p0, p1, p2, p3],
    });
    quad_tris(t, mat, p0, p1, p2, p3, uvs)
}

/// The two triangles of `quad(tb(mat), p0, p1, p2, p3, uvs)` into `mat`'s key, each tagged by the tower's cursor, with
/// no record: `prism` and `ring` draw through it and record their own calls.
pub(crate) fn quad_tris(t: &mut Tower, mat: Mat, p0: P3, p1: P3, p2: P3, p3: P3, uvs: Option<Uvs>) -> Result<()> {
    let mut nv = cross(sub(p1, p0), sub(p2, p0));
    let mut l = js_hypot(&nv);
    if l < COLLINEAR {
        nv = cross(sub(p2, p0), sub(p3, p0));
        l = js_hypot(&nv);
        // `Math.hypot(...) || 1`: a zero (or NaN) length divides by 1.
        if l == 0.0 || l.is_nan() {
            l = 1.0;
        }
    }
    let n = [nv[0] / l, nv[1] / l, nv[2] / l];
    let p = [p0, p1, p2, p3];
    for corners in TRIS {
        let tag = t.cursor.tag()?;
        let uv = uvs.map(|uvs| {
            let [a, b, c] = corners.map(|k| uvs[k]);
            [a[0], a[1], b[0], b[1], c[0], c[1]]
        });
        t.tb(mat).push(Tagged {
            piece: Tri {
                p: corners.map(|k| p[k]),
                n,
                uv,
            },
            tag,
        });
    }
    Ok(())
}
