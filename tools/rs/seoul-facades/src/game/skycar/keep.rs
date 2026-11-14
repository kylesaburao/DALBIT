//! What the bays keep clear, reserved before any part is made (`docs/ops/rules.md` "Construction architecture" point 1):
//! GUST's roof posts and the X braces of its junction storey with their light lines, as the study draws them
//! (`study::gust::sites::junction`), each a [`KeepOut`] in the page's frame. A slab the page cuts round them ([`cut`])
//! is parted into the pieces either side of each keep-out it meets, so none enters one; every other part of the bay
//! is asserted clear of them ([`clear`]), the collars and closers at a cut meeting them by design.
//!
//! A paving joint runs on under what covers it on the page (a door's threshold over the lobby's floor): the build parts
//! it round each part of the bay that covers its top ([`covers`]), so it ends where the cover begins and no two
//! finishes share a hidden volume the layers would have to step through.
//!
//! The Sky Garden's bay keeps nothing of SKY GATE's out: its deck lies on the ledge (`game::park`'s gate is the one
//! change it makes there).

use super::frame::Bay;
use crate::lower::boxes::study_boxes;
use crate::lower::limits::EPS;
use crate::names::Builder;
use crate::study::Tower;
use crate::study::gust::JUNCTION_TURN_DEG;
use crate::study::gust::sites::junction as sites;
use crate::study::poly::rot2;
use crate::{FacadeError, Result};

/// The study's sites the bays keep clear of: the roof posts, the X bars and their light lines.
pub const SITES: [u32; 5] = [
    sites::POSTS,
    sites::X_BAR_A,
    sites::X_BAR_B,
    sites::X_LINE_A,
    sites::X_LINE_B,
];
/// Why [`clear`] fails: a bay's part enters a keep-out.
pub const KEEP_CLASH: &str = "a bay's part enters a roof post or a brace";
/// The page's up.
const UP: usize = 1;
/// A box's corners: each axis's half size either way.
const SIGNS: [f64; 2] = [-0.5, 0.5];

/// One keep-out: a study box's eight corners in the page's frame.
#[derive(Clone, Debug, PartialEq)]
pub struct KeepOut {
    /// Its corners.
    pub corners: [[f64; 3]; 8],
}

impl KeepOut {
    /// The axis-aligned box of the page with centre `c` and sizes `s`.
    #[must_use]
    pub fn of_box(c: [f64; 3], s: [f64; 3]) -> Self {
        let mut corners = [[0.0; 3]; 8];
        let mut n = 0;
        for sx in SIGNS {
            for sy in SIGNS {
                for sz in SIGNS {
                    corners[n] = [c[0] + sx * s[0], c[1] + sy * s[1], c[2] + sz * s[2]];
                    n += 1;
                }
            }
        }
        Self { corners }
    }

    /// Its footprint (x0, z0, x1, z1) where it passes through the heights `y0` to `y1`: the plan box of its solid cut
    /// to that band; `None` when it doesn't reach the band.
    #[must_use]
    pub fn footprint(&self, y0: f64, y1: f64) -> Option<[f64; 4]> {
        let mut pts: Vec<[f64; 3]> = self
            .corners
            .iter()
            .filter(|c| c[UP] >= y0 && c[UP] <= y1)
            .copied()
            .collect();
        for (i, a) in self.corners.iter().enumerate() {
            for b in &self.corners[i + 1..] {
                for y in [y0, y1] {
                    if (a[UP] - y) * (b[UP] - y) < 0.0 {
                        let t = (y - a[UP]) / (b[UP] - a[UP]);
                        pts.push([a[0] + (b[0] - a[0]) * t, y, a[2] + (b[2] - a[2]) * t]);
                    }
                }
            }
        }
        let first = pts.first()?;
        Some(pts.iter().fold([first[0], first[2], first[0], first[2]], |r, p| {
            [r[0].min(p[0]), r[1].min(p[2]), r[2].max(p[0]), r[3].max(p[2])]
        }))
    }
}

/// The keep-outs of `bay` in `t` (module doc): GUST's posts and braces for MOONLIGHT's, none for the Sky Garden's.
#[must_use]
pub fn keep_outs(t: &Tower, bay: Bay) -> Vec<KeepOut> {
    if bay != Bay::Moonlight {
        return Vec::new();
    }
    study_boxes(t)
        .into_iter()
        .filter(|b| b.tag.builder == Builder::Gust && SITES.contains(&b.tag.site))
        .map(|b| {
            let col = |c: usize| [b.m[c * 4], b.m[c * 4 + 1], b.m[c * 4 + 2]];
            let mid = [b.m[12], b.m[13], b.m[14]];
            let mut corners = [[0.0; 3]; 8];
            let mut n = 0;
            for sx in SIGNS {
                for sy in SIGNS {
                    for sz in SIGNS {
                        let p: [f64; 3] =
                            std::array::from_fn(|k| mid[k] + sx * col(0)[k] + sy * col(1)[k] + sz * col(2)[k]);
                        // The study's frame to J's (`junction::frame::study_point`, turned back) and the page's height.
                        let [x, z] = rot2([p[0], p[2]], -JUNCTION_TURN_DEG.to_radians());
                        corners[n] = [x, p[UP] - bay.datum(), z];
                        n += 1;
                    }
                }
            }
            KeepOut { corners }
        })
        .collect()
}

/// An axis-aligned box of the page, its centre and sizes, cut round every keep-out it meets (module doc): the pieces
/// either side of each footprint, along x first, then the strips before and after it along z; the box whole when it
/// meets none.
#[must_use]
pub fn cut(c: [f64; 3], s: [f64; 3], keep: &[KeepOut]) -> Vec<([f64; 3], [f64; 3])> {
    let (y0, y1) = (c[UP] - s[UP] / 2.0, c[UP] + s[UP] / 2.0);
    let mut rects = vec![[
        c[0] - s[0] / 2.0,
        c[2] - s[2] / 2.0,
        c[0] + s[0] / 2.0,
        c[2] + s[2] / 2.0,
    ]];
    for k in keep {
        let Some(h) = k.footprint(y0, y1) else {
            continue;
        };
        rects = rects.into_iter().flat_map(|r| without(r, h)).collect();
    }
    rects
        .into_iter()
        .map(|r| {
            (
                [(r[0] + r[2]) / 2.0, c[UP], (r[1] + r[3]) / 2.0],
                [r[2] - r[0], s[UP], r[3] - r[1]],
            )
        })
        .collect()
}

/// The rectangle `r` (x0, z0, x1, z1) less the hole `h`: itself when they don't overlap, else up to four pieces.
fn without(r: [f64; 4], h: [f64; 4]) -> Vec<[f64; 4]> {
    if h[0] >= r[2] - EPS || h[2] <= r[0] + EPS || h[1] >= r[3] - EPS || h[3] <= r[1] + EPS {
        return vec![r];
    }
    let (hx0, hx1, hz0, hz1) = (h[0].max(r[0]), h[2].min(r[2]), h[1].max(r[1]), h[3].min(r[3]));
    [
        [r[0], r[1], hx0, r[3]],
        [hx1, r[1], r[2], r[3]],
        [hx0, r[1], hx1, hz0],
        [hx0, hz1, hx1, r[3]],
    ]
    .into_iter()
    .filter(|p| p[2] - p[0] > EPS && p[3] - p[1] > EPS)
    .collect()
}

/// Asserts the part of the page with centre `c`, sizes `s` and axes the page's clear of every keep-out (module doc),
/// within `tol`: its plan box at its heights meets no footprint.
pub fn clear(c: [f64; 3], s: [f64; 3], keep: &[KeepOut], tol: f64) -> Result<()> {
    let (y0, y1) = (c[UP] - s[UP] / 2.0 + tol, c[UP] + s[UP] / 2.0 - tol);
    let r = [
        c[0] - s[0] / 2.0 + tol,
        c[2] - s[2] / 2.0 + tol,
        c[0] + s[0] / 2.0 - tol,
        c[2] + s[2] / 2.0 - tol,
    ];
    for k in keep {
        if let Some(h) = k.footprint(y0, y1)
            && h[0] < r[2]
            && h[2] > r[0]
            && h[1] < r[3]
            && h[3] > r[1]
        {
            return Err(FacadeError::SkyCar(KEEP_CLASH));
        }
    }
    Ok(())
}

/// The bay's boxes that cover the top of the box with centre `c` and sizes `s` (module doc): each axis-aligned box
/// part of another finish whose heights hold that top and whose plan box overlaps it, as keep-outs.
#[must_use]
pub fn covers(c: [f64; 3], s: [f64; 3], others: &[([f64; 3], [f64; 3])]) -> Vec<KeepOut> {
    let top = c[UP] + s[UP] / 2.0;
    let half = |k: usize, c: &[f64; 3], s: &[f64; 3]| (c[k] - s[k] / 2.0, c[k] + s[k] / 2.0);
    others
        .iter()
        .filter(|(oc, os)| {
            let (y0, y1) = half(UP, oc, os);
            let meets = |k: usize| {
                let ((a0, a1), (b0, b1)) = (half(k, &c, &s), half(k, oc, os));
                a1 > b0 + EPS && b1 > a0 + EPS
            };
            y0 < top - EPS && y1 > top + EPS && meets(0) && meets(2)
        })
        .map(|(oc, os)| KeepOut::of_box(*oc, *os))
        .collect()
}
