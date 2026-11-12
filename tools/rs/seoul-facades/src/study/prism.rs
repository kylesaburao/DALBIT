//! Ports `Tower.prototype.prism` (html lines 284 to 305): a prism between two polygons, `pb` at `y0` and `pt` at `y1`,
//! its sides as quads and, without texture coordinates, its caps as fans (each fan triangle a quad with its last
//! corner doubled). On `glass` each side face draws four times, in order: its texture key (`glass0` to `glass2`, by
//! height with a jitter), its u offset, its room width and its v offset. Each call is recorded whole ([`Prim::Prism`],
//! with a glass prism's side faces), after its triangles.

use super::jsmath::{js_hypot, js_round};
use super::poly::{F, Poly};
use super::quad::{Uvs, quad_tris};
use super::rng::Lcg;
use super::rooms::N;
use super::rooms::faces::GlassTex;
use super::{GlassFaces, GlassSide, Prim, Tower};
use crate::Result;
use crate::names::Mat;

/// A lit-room cell's width, in studs (html line 284, `28`).
const ROOM_W: f64 = 28.0;
/// The glass keys a glass face picks from, low to high (html line 292, `'glass' + 0..2`).
pub const GLASS_KEYS: [Mat; 3] = [Mat::Glass0, Mat::Glass1, Mat::Glass2];
/// The height over which a face's texture key steps up by one (html line 292, `y1 / 1500`).
const GLASS_STEP: f64 = 1500.0;
/// The jitter's centre on a draw (html line 292, `rnd() - 0.5`).
const JITTER_MID: f64 = 0.5;
/// The jitter's span, in keys (html line 292, `* 1.3`).
const JITTER_SPAN: f64 = 1.3;
/// The least room width, a share of a cell (html line 293, `0.8 + ...`).
const ROOM_W_MIN: f64 = 0.8;
/// The room width's span above its least (html line 293, `rnd() * 0.5`).
const ROOM_W_SPAN: f64 = 0.5;

/// A side's texture coordinates along u, per stud (html line 284, `UVU`): one lit-room cell per [`ROOM_W`] studs.
pub(crate) fn uvu() -> f64 {
    1.0 / (ROOM_W * N as f64)
}

/// A side's texture coordinates along v, per stud (html line 284, `UVV`): one lit-room cell per floor.
pub(crate) fn uvv() -> f64 {
    1.0 / (F * N as f64)
}

/// `prism`'s options (`opt`): the sides' texture u offset, which also turns the caps off, and the caps.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PrismOpt {
    /// `opt.uv`: when given, the sides carry texture coordinates from this u offset and the caps are not drawn.
    pub uv: Option<f64>,
    /// `opt.caps !== false`: draw the caps (when `uv` is `None`).
    pub caps: bool,
}

impl Default for PrismOpt {
    /// The study's `opt = opt || {}`: no texture coordinates, caps drawn.
    fn default() -> Self {
        Self { uv: None, caps: true }
    }
}

/// One glass face's draws: its key, u offset, room width and v offset (html lines 292 and 293).
pub(crate) fn glass_face(rng: &mut Lcg, y1: f64) -> (Mat, f64, f64, f64) {
    let pick = js_round(y1 / GLASS_STEP + (rng.rnd() - JITTER_MID) * JITTER_SPAN);
    let last = (GLASS_KEYS.len() - 1) as f64;
    let key = GLASS_KEYS[pick.clamp(0.0, last) as usize];
    let uo = rng.rnd();
    let us = uvu() * (ROOM_W_MIN + rng.rnd() * ROOM_W_SPAN);
    let cells = N as f64;
    let vo = (rng.rnd() * cells).floor() / cells;
    (key, uo, us, vo)
}

impl Tower {
    /// `prism(mat, pb, pt, y0, y1, opt)`: the sides from `pb` at `y0` to `pt` at `y1` (edge by edge from point 0), then
    /// the caps, drawing from `rng` on `glass`.
    #[allow(clippy::too_many_arguments)]
    pub fn prism(
        &mut self,
        rng: &mut Lcg,
        mat: Mat,
        pb: &Poly,
        pt: &Poly,
        y0: f64,
        y1: f64,
        opt: PrismOpt,
    ) -> Result<()> {
        let tag = self.cursor.peek()?;
        self.tb(mat);
        let (pb, pt) = (&pb.pts, &pt.pts);
        let n = pb.len();
        let mut run = 0.0;
        let mut sides = Vec::new();
        for i in 0..n {
            let j = (i + 1) % n;
            let l = js_hypot(&[pb[j][0] - pb[i][0], pb[j][1] - pb[i][1]]);
            let (key, uo, us, vo) = if mat == Mat::Glass {
                let (key, uo, us, vo) = glass_face(rng, y1);
                sides.push(GlassSide {
                    tex: GlassTex::from_mat(key)?,
                    uo,
                    us,
                    vo,
                    run,
                });
                (key, Some(uo), us, vo)
            } else {
                (mat, opt.uv, uvu(), 0.0)
            };
            let uvs: Option<Uvs> = opt.uv.and(uo).map(|uo| {
                let (v0, v1) = (y0 * uvv() + vo, y1 * uvv() + vo);
                [
                    [uo + run * us, v0],
                    [uo + (run + l) * us, v0],
                    [uo + (run + l) * us, v1],
                    [uo + run * us, v1],
                ]
            });
            quad_tris(
                self,
                key,
                [pb[i][0], y0, pb[i][1]],
                [pb[j][0], y0, pb[j][1]],
                [pt[j][0], y1, pt[j][1]],
                [pt[i][0], y1, pt[i][1]],
                uvs,
            )?;
            run += l;
        }
        let caps = opt.uv.is_none() && opt.caps;
        if caps {
            for i in 1..n.saturating_sub(1) {
                let top = |k: usize| [pt[k][0], y1, pt[k][1]];
                let bottom = |k: usize| [pb[k][0], y0, pb[k][1]];
                quad_tris(self, mat, top(0), top(i), top(i + 1), top(i + 1), None)?;
                quad_tris(self, mat, bottom(0), bottom(i + 1), bottom(i), bottom(i), None)?;
            }
        }
        self.prims.push(Prim::Prism {
            mat,
            tag,
            pb: pb.clone(),
            pt: pt.clone(),
            y0,
            y1,
            caps,
            glass: (mat == Mat::Glass).then_some(GlassFaces { sides }),
        });
        Ok(())
    }
}
