//! `seoul_roof_edge_slides.py`: the mouth edge beams' uplight housings slid clear of the stadium wall's top shoes, pure
//! 1-D placement along a beam. A position along a beam is studs from its first end face along its axis polyline.

use geom::{Vec2, Vec3};

use crate::error::{Result, ShellError};
use crate::plane::{ray_hit, unit3};

/// A stretch along the beam, (lo, hi).
pub type Span = (f64, f64);

/// The wall's shoes (`Shoes`): the radials' plan angles (degrees), every shoe's reach along the beam each way of its
/// centre and the first and last shoe's.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Shoes {
    /// The radials' plan angles about the root, degrees.
    pub angles: Vec<f64>,
    /// How far any shoe reaches each way of its centre.
    pub reach: f64,
    /// How far the first and last shoe on a beam reach.
    pub end_reach: f64,
}

/// `marks(axis)`: each axis point's position along the beam (the first at 0).
#[must_use]
pub fn marks(axis: &[Vec3]) -> Vec<f64> {
    let mut out = vec![0.0];
    for w in axis.windows(2) {
        let last = out.last().copied().unwrap_or(0.0);
        out.push(last + w[0].distance(w[1]));
    }
    out
}

/// `along(axis, at, i, p)`: point p's position along the beam, read square to axis segment i.
pub fn along(axis: &[Vec3], at: &[f64], i: usize, p: Vec3) -> Result<f64> {
    let (Some(a), Some(b), Some(m)) = (axis.get(i), axis.get(i + 1), at.get(i)) else {
        return Err(ShellError::Index {
            what: "axis segment",
            index: i,
        });
    };
    let u = unit3([b.x - a.x, b.y - a.y, b.z - a.z], "along")?;
    let d = [p.x - a.x, p.y - a.y, p.z - a.z];
    Ok(m + d[0] * u[0] + d[1] * u[1] + d[2] * u[2])
}

/// `crossings(root, axis, at, angles)`: where each radial first meets the axis in plan, as positions along the beam,
/// sorted; a radial meeting no segment is left out.
#[must_use]
pub fn crossings(root: Vec2, axis: &[Vec3], at: &[f64], angles: &[f64]) -> Vec<f64> {
    let mut out = Vec::new();
    for deg in angles {
        let a = deg.to_radians();
        let d = Vec2::new(a.cos(), a.sin());
        let mut best: Option<(f64, f64)> = None;
        for i in 0..axis.len().saturating_sub(1) {
            let (p, q) = (axis[i], axis[i + 1]);
            let (Some(m0), Some(m1)) = (at.get(i), at.get(i + 1)) else {
                continue;
            };
            match ray_hit(root, d, p.plan(), q.plan()) {
                Some((t, u)) if t > 0.0 && best.is_none_or(|b| t < b.0) => best = Some((t, m0 + u * (m1 - m0))),
                _ => {}
            }
        }
        if let Some((_, x)) = best {
            out.push(x);
        }
    }
    out.sort_by(f64::total_cmp);
    out
}

/// `shoe_spans(centres, shoes, reveal)`: each shoe's stretch, its reach plus reveal each way of its centre (the first
/// and last centre's end_reach), overlapping stretches merged, in order.
#[must_use]
pub fn shoe_spans(centres: &[f64], shoes: &Shoes, reveal: f64) -> Vec<Span> {
    let mut at = centres.to_vec();
    at.sort_by(f64::total_cmp);
    let mut out: Vec<Span> = Vec::new();
    for (k, c) in at.iter().enumerate() {
        let reach = (if k == 0 || k == at.len() - 1 {
            shoes.end_reach
        } else {
            shoes.reach
        }) + reveal;
        let (lo, hi) = (c - reach, c + reach);
        match out.last_mut() {
            Some(last) if lo <= last.1 => last.1 = last.1.max(hi),
            _ => out.push((lo, hi)),
        }
    }
    out
}

/// `slide(centre, half_w, stretches, blocked)`: the position nearest centre whose extent lies inside one stretch and
/// overlaps no blocked interval (touching allowed), or None.
#[must_use]
pub fn slide(centre: f64, half_w: f64, stretches: &[Span], blocked: &[Span]) -> Option<f64> {
    let mut best: Option<f64> = None;
    for (lo, hi) in stretches {
        let mut free: Vec<Span> = if hi - lo >= 2.0 * half_w {
            vec![(lo + half_w, hi - half_w)]
        } else {
            Vec::new()
        };
        for (b0, b1) in blocked {
            let mut nxt = Vec::new();
            for (a, b) in free {
                if b <= b0 - half_w || a >= b1 + half_w {
                    nxt.push((a, b));
                    continue;
                }
                if a <= b0 - half_w {
                    nxt.push((a, b0 - half_w));
                }
                if b >= b1 + half_w {
                    nxt.push((b1 + half_w, b));
                }
            }
            free = nxt;
        }
        for (a, b) in free {
            let x = centre.max(a).min(b);
            if best.is_none_or(|v| (x - centre).abs() < (v - centre).abs()) {
                best = Some(x);
            }
        }
    }
    best
}

/// A stretch by its key (`spans[j]`).
fn span_of(spans: &[(usize, Span)], key: usize) -> Result<Span> {
    spans
        .iter()
        .find(|(k, _)| *k == key)
        .map(|(_, s)| *s)
        .ok_or(ShellError::Index {
            what: "span key",
            index: key,
        })
}

/// `_on(x, spans, half_w)`: the key of a stretch holding a housing centred at x whole.
fn on(x: f64, spans: &[(usize, Span)], half_w: f64) -> Result<usize> {
    spans
        .iter()
        .find(|(_, (lo, hi))| lo + half_w <= x && x <= hi - half_w)
        .map(|(k, _)| *k)
        .ok_or(ShellError::NoStretch { x })
}

/// `place(picks, spans, gaps, half_w, reveal)`: each pick (a key of `spans`, in the caller's order) placed clear of
/// the gaps and the picks before it: (its stretch's key, its shift from that stretch's middle), or None.
pub fn place(
    picks: &[usize],
    spans: &[(usize, Span)],
    gaps: &[Span],
    half_w: f64,
    reveal: f64,
) -> Result<Vec<Option<(usize, f64)>>> {
    let mut blocked = gaps.to_vec();
    let stretches: Vec<Span> = spans.iter().map(|(_, s)| *s).collect();
    let mut out = Vec::new();
    for j in picks {
        let own = span_of(spans, *j)?;
        let mid = (own.0 + own.1) / 2.0;
        let Some(x) = slide(mid, half_w, &stretches, &blocked) else {
            out.push(None);
            continue;
        };
        let key = if own.0 + half_w <= x && x <= own.1 - half_w {
            *j
        } else {
            on(x, spans, half_w)?
        };
        let s = span_of(spans, key)?;
        out.push(Some((key, x - (s.0 + s.1) / 2.0)));
        blocked.push((x - half_w - reveal, x + half_w + reveal));
    }
    Ok(out)
}

/// `windows(lo, hi, gaps)`: the stretches of lo..hi outside the merged, ordered gaps.
#[must_use]
pub fn windows(lo: f64, hi: f64, gaps: &[Span]) -> Vec<Span> {
    let mut out = Vec::new();
    let mut at = lo;
    for (g0, g1) in gaps {
        if g0.min(hi) > at {
            out.push((at, g0.min(hi)));
        }
        at = at.max(*g1);
    }
    if hi > at {
        out.push((at, hi));
    }
    out
}

/// `centred(wins, spans, gaps, half_w)`: one housing per window, the place nearest its middle on one stretch and clear
/// of the gaps, inside the window; None when there is none.
pub fn centred(
    wins: &[Span],
    spans: &[(usize, Span)],
    gaps: &[Span],
    half_w: f64,
) -> Result<Vec<Option<(usize, f64)>>> {
    let stretches: Vec<Span> = spans.iter().map(|(_, s)| *s).collect();
    let mut out = Vec::new();
    for (a, b) in wins {
        match slide((a + b) / 2.0, half_w, &stretches, gaps) {
            Some(x) if a + half_w <= x && x <= b - half_w => {
                let key = on(x, spans, half_w)?;
                let s = span_of(spans, key)?;
                out.push(Some((key, x - (s.0 + s.1) / 2.0)));
            }
            _ => out.push(None),
        }
    }
    Ok(out)
}
