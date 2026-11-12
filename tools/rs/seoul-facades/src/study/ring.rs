//! Ports `Tower.prototype.ring` (html lines 306 to 339): a tube of a 4-point cross-section swept round a polygon's
//! edges, each edge's ends mitred with its neighbours. The section is a [`Profile`] of the corner lift `f`: a chamfer
//! edge lifts 1 at its ends and 1.35 at its middle; a main edge samples its ends and, when `liftLen` is positive, six
//! steps in from each end, lifted quadratically toward a chamfer neighbour; a return (`'r'`) keeps the lift its run
//! arrives with; an open run (`'x'`) is skipped, so the ring stops either side of it. Each segment (an edge's sample
//! row to the next) is recorded whole ([`Prim::RingSegment`]) before its quads.

use super::poly::{Edge, EdgeTag, Poly, edges};
use super::prim::SEGMENT_CORNERS;
use super::quad::{P3, quad_tris};
use super::{Prim, Tower};
use crate::Result;
use crate::names::Mat;

/// A cross-section's points.
pub const PROFILE_POINTS: usize = 4;

/// A cross-section of the corner lift `f` (0 to 1, 1.35 at a chamfer's middle): its points `[out, dy]` from the edge
/// at the ring's height (the study's `prof`, `eaveProf` and the rest).
pub type Profile = Box<dyn Fn(f64) -> [[f64; 2]; PROFILE_POINTS]>;

/// A chamfer edge's lift at its ends (html line 314).
const CHAMFER_END_LIFT: f64 = 1.0;
/// A chamfer edge's lift at its middle (html line 314, `1.35`).
const CHAMFER_MID_LIFT: f64 = 1.35;
/// The steps sampled in from each end of a main edge over `liftLen` (html line 321, `k <= 6`).
const LIFT_STEPS: u32 = 6;
/// The gap a sample keeps short of a main edge's middle (html line 321, `s < f.L / 2 - 1`).
const MID_GAP: f64 = 1.0;
/// The halving divisor (html lines 314 and 321, `f.L / 2`).
const HALF: f64 = 2.0;

/// `mit(n1, n2)`: the mitre offset at a corner between normals `n1` and `n2`, per unit out.
fn mit(n1: [f64; 2], n2: [f64; 2]) -> [f64; 2] {
    let k = 1.0 + n1[0] * n2[0] + n1[1] * n2[1];
    [(n1[0] + n2[0]) / k, (n1[1] + n2[1]) / k]
}

/// `g(t)`: the lift `t` lift-lengths from a chamfer corner.
fn g(t: f64) -> f64 {
    if t < 1.0 { (1.0 - t) * (1.0 - t) } else { 0.0 }
}

/// The samples along edge `f` of `fs` (`S`): each distance from its start with its lift.
fn samples(fs: &[Edge], f: &Edge, lift_len: f64) -> Vec<[f64; 2]> {
    let (prev, next) = (&fs[f.prev], &fs[f.next]);
    match f.tag {
        EdgeTag::Chamfer => vec![
            [0.0, CHAMFER_END_LIFT],
            [f.l / HALF, CHAMFER_MID_LIFT],
            [f.l, CHAMFER_END_LIFT],
        ],
        EdgeTag::Return => {
            // The run it returns from, and the edge beyond that run.
            let from_prev = prev.tag != EdgeTag::Open;
            let (nb, beyond) = if from_prev {
                (prev, &fs[prev.prev])
            } else {
                (next, &fs[next.next])
            };
            let lv = if lift_len > 0.0 && beyond.tag == EdgeTag::Chamfer {
                g(nb.l / lift_len)
            } else {
                0.0
            };
            vec![[0.0, lv], [f.l, lv]]
        }
        _ => main_samples(f, prev.tag == EdgeTag::Chamfer, next.tag == EdgeTag::Chamfer, lift_len),
    }
}

/// A main (or inner) edge's samples: its ends and, over `liftLen`, six steps in from each end, lifted toward a chamfer
/// neighbour (`sl` at its start, `el` at its end).
fn main_samples(f: &Edge, sl: bool, el: bool, lift_len: f64) -> Vec<[f64; 2]> {
    let mut ss = vec![0.0, f.l];
    if lift_len > 0.0 {
        for k in 1..=LIFT_STEPS {
            let s = lift_len * f64::from(k) / f64::from(LIFT_STEPS);
            if s < f.l / HALF - MID_GAP {
                ss.push(s);
                ss.push(f.l - s);
            }
        }
    }
    ss.sort_by(f64::total_cmp);
    ss.into_iter()
        .map(|s| {
            let lift = if lift_len > 0.0 {
                let at_start = if sl { g(s / lift_len) } else { 0.0 };
                let at_end = if el { g((f.l - s) / lift_len) } else { 0.0 };
                at_start.max(at_end)
            } else {
                0.0
            };
            [s, lift]
        })
        .collect()
}

impl Tower {
    /// `ring(mat, poly, y, prof, liftLen)`: `prof` swept round `poly` at height `y`, edge by edge from edge 0.
    pub fn ring(&mut self, mat: Mat, poly: &Poly, y: f64, prof: &Profile, lift_len: f64) -> Result<()> {
        let fs = edges(poly);
        self.tb(mat);
        for f in &fs {
            if f.tag == EdgeTag::Open {
                continue;
            }
            let m0 = mit(fs[f.prev].n, f.n);
            let m1 = mit(f.n, fs[f.next].n);
            let sampled = samples(&fs, f, lift_len);
            let rows: Vec<[P3; PROFILE_POINTS]> = sampled
                .iter()
                .map(|&[s, lift]| {
                    prof(lift).map(|[o, dy]| {
                        // The study's exact tests: the ends take the mitres.
                        if s == 0.0 {
                            [f.a[0] + m0[0] * o, y + dy, f.a[1] + m0[1] * o]
                        } else if s == f.l {
                            [f.b[0] + m1[0] * o, y + dy, f.b[1] + m1[1] * o]
                        } else {
                            [
                                f.a[0] + f.e[0] * s + f.n[0] * o,
                                y + dy,
                                f.a[1] + f.e[1] * s + f.n[1] * o,
                            ]
                        }
                    })
                })
                .collect();
            for (pair, lifts) in rows.windows(2).zip(sampled.windows(2)) {
                let (r0, r1) = (&pair[0], &pair[1]);
                let mut corners = [[0.0; 3]; SEGMENT_CORNERS];
                corners[..PROFILE_POINTS].copy_from_slice(r0);
                corners[PROFILE_POINTS..].copy_from_slice(r1);
                self.prims.push(Prim::RingSegment {
                    mat,
                    tag: self.cursor.peek()?,
                    corners,
                    lifted: lifts.iter().any(|[_, lift]| *lift != 0.0),
                });
                for q in 0..PROFILE_POINTS {
                    let q1 = (q + 1) % PROFILE_POINTS;
                    quad_tris(self, mat, r0[q], r1[q], r1[q1], r0[q1], None)?;
                }
            }
        }
        Ok(())
    }
}
