//! A court's layout on its door's axis ([`layout`]): the door's frame ([`Axis`]: `s` across the door along its glass,
//! `t` out from it), the plinth's face where the axis leaves the tower's own grade parts, the lateral span the owners
//! leave it, and its parts either side of the walk. Every bound comes from a convex outline's extent in a band
//! ([`poly::band::band_overlap_xrange`]), so the court is clear of the owners, the blocks and the walk by construction.

use geom::Vec2;
use poly::band::band_overlap_xrange;
use poly::eps::{BAND_EPS, MITRE_LIMIT};
use poly::offset::offset_convex;

use crate::consts::court::{COURT_D, COURT_W};
use crate::error::SiteError;
use crate::inputs::towers_facts::Door;

/// A door's frame: its middle, the unit along its glass (`s`) and the unit out of the tower (`t`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Axis {
    /// The door's middle, on the glass line.
    pub c: Vec2,
    /// Along the glass, from its first end to its second.
    pub e: Vec2,
    /// Out of the tower: across the glass, away from the tower's centre.
    pub n: Vec2,
}

impl Axis {
    /// The frame of `door` on the tower standing about `centre`.
    pub fn of(door: &Door, centre: Vec2) -> Result<Self, SiteError> {
        let [a, b] = door.glass;
        let e = (b - a)
            .normalise()
            .map_err(|_| SiteError::Name(format!("a door at {:?} has no glass line", door.centre)))?;
        let n = Vec2::new(e.y, -e.x);
        let n = if n.dot(door.centre - centre) < 0.0 { -n } else { n };
        Ok(Self { c: door.centre, e, n })
    }

    /// `p` as `(s, t)`.
    #[must_use]
    pub fn local(&self, p: Vec2) -> Vec2 {
        let d = p - self.c;
        Vec2::new(d.dot(self.e), d.dot(self.n))
    }

    /// The point at `(s, t)`.
    #[must_use]
    pub fn world(&self, s: f64, t: f64) -> Vec2 {
        self.c + self.e * s + self.n * t
    }

    /// A polygon as `(s, t)` points.
    #[must_use]
    pub fn local_poly(&self, poly: &[Vec2]) -> Vec<Vec2> {
        poly.iter().map(|&p| self.local(p)).collect()
    }
}

/// The `t` extent of a local convex polygon within the lateral band `s0..s1`, when it overlaps it with some width.
#[must_use]
pub fn t_within(local: &[Vec2], s0: f64, s1: f64) -> Option<(f64, f64)> {
    let swapped: Vec<Vec2> = local.iter().map(|p| Vec2::new(p.y, p.x)).collect();
    band_overlap_xrange(&swapped, s0, s1)
}

/// The `s` extent of a local convex polygon within the band `t0..t1` out from the door, when it overlaps it with some
/// depth.
#[must_use]
pub fn s_within(local: &[Vec2], t0: f64, t1: f64) -> Option<(f64, f64)> {
    band_overlap_xrange(local, t0, t1)
}

/// One part of a court: its `t` range, and which end meets the walk.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct CourtPart {
    /// From.
    pub t0: f64,
    /// To.
    pub t1: f64,
    /// Whether its walk end is `t1` (the part between the plinth and the walk) rather than `t0` (the part past it).
    pub walk_at_t1: bool,
}

impl CourtPart {
    /// Its length along the axis.
    #[must_use]
    pub fn len(&self) -> f64 {
        self.t1 - self.t0
    }

    /// Whether it has no length.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.len() <= 0.0
    }
}

/// A court's layout.
#[derive(Clone, Debug, PartialEq)]
pub struct Court {
    /// The door's frame.
    pub axis: Axis,
    /// The lateral span `(s0, s1)` the owners leave it, at most [`COURT_W`] about the axis.
    pub span: (f64, f64),
    /// The door's aisle's half width: its clear width's half and its frame.
    pub aisle: f64,
    /// A joint past where the axis leaves the tower's own grade parts (the plinth's face): where the court starts.
    pub face: f64,
    /// The walk's `t` extent across the span, its strips grown by a joint.
    pub walk: (f64, f64),
    /// The part between the plinth and the walk (where the walk stands off the plinth), then the part past the walk.
    pub parts: Vec<CourtPart>,
}

/// What a court is laid against, each outline convex: the tower's own grade parts, every other outline it keeps a
/// joint off (the owners and the site's blocks), and the tower's walk's strips.
#[derive(Clone, Copy, Debug)]
pub struct Against<'a> {
    /// The tower's own convex parts.
    pub own: &'a [Vec<Vec2>],
    /// The owners' outlines and the blocks.
    pub others: &'a [&'a [Vec2]],
    /// The walk's strips.
    pub walk: &'a [Vec<Vec2>],
}

/// Each outline grown by `joint` (mitred, so it holds the outline's every point within `joint`), as `(s, t)` points.
fn grown<'a>(axis: &Axis, polys: impl Iterator<Item = &'a [Vec2]>, joint: f64) -> Result<Vec<Vec<Vec2>>, SiteError> {
    polys
        .map(|p| Ok(axis.local_poly(&offset_convex(p, joint, MITRE_LIMIT)?)))
        .collect()
}

/// Where the axis, across the door's clear width, leaves the tower's own parts (`own`, local): the end of their run
/// from the door.
fn face(door: &Door, own: &[Vec<Vec2>]) -> Option<f64> {
    let h = door.clear / 2.0;
    let mut runs: Vec<(f64, f64)> = own.iter().filter_map(|p| t_within(p, -h, h)).collect();
    runs.sort_by(|a, b| a.0.total_cmp(&b.0));
    let mut end: Option<f64> = None;
    for (t0, t1) in runs {
        let at = end.unwrap_or(0.0);
        if t0 <= at + BAND_EPS && t1 > at {
            end = Some(t1);
        }
    }
    end
}

/// The walk's (local) `t` extent across `span`.
fn walk_across(walk: &[Vec<Vec2>], span: (f64, f64)) -> Option<(f64, f64)> {
    walk.iter()
        .filter_map(|p| t_within(p, span.0, span.1))
        .reduce(|a, b| (a.0.min(b.0), a.1.max(b.1)))
}

/// The court before `door` (module doc), kept `joint` off every outline of `on` (each grown by it); parts shorter than
/// `min_piece` aren't kept. An error when the door stands on no part of its own tower, when the court meets no walk, or
/// when an outline stands in the door's aisle short of the walk or leaves the court narrower than the aisle.
pub fn layout(door: &Door, centre: Vec2, on: &Against<'_>, joint: f64, min_piece: f64) -> Result<Court, SiteError> {
    let axis = Axis::of(door, centre)?;
    let at = || {
        format!(
            "the court before the door at ({:.1}, {:.1})",
            door.centre.x, door.centre.y
        )
    };
    let own = grown(&axis, on.own.iter().map(Vec::as_slice), joint)?;
    let others = grown(&axis, on.others.iter().copied(), joint)?;
    let strips = grown(&axis, on.walk.iter().map(Vec::as_slice), joint)?;
    let face = face(door, &own).ok_or_else(|| SiteError::Name(format!("{}: no plinth under it", at())))?;
    let aisle = door.clear / 2.0 + door.frame;
    let wide = (-COURT_W / 2.0, COURT_W / 2.0);
    let (_, reach) = walk_across(&strips, wide).ok_or_else(|| SiteError::Name(format!("{}: meets no walk", at())))?;
    let t_far = reach + COURT_D;
    let (mut s0, mut s1, mut cut) = (wide.0, wide.1, t_far);
    for local in &others {
        let Some((a, b)) = s_within(local, face, t_far) else {
            continue;
        };
        if a < aisle && b > -aisle {
            let Some((t0, t1)) = t_within(local, -aisle, aisle) else {
                continue;
            };
            if t1 <= face + BAND_EPS {
                // Behind the court: the plinth itself, met only at its face.
                continue;
            }
            if t0 <= reach {
                return Err(SiteError::Name(format!(
                    "{}: an outline stands in its aisle at t {t0:.1}",
                    at()
                )));
            }
            cut = cut.min(t0);
        } else if a >= aisle {
            s1 = s1.min(a);
        } else {
            s0 = s0.max(b);
        }
    }
    if s0 > -aisle || s1 < aisle {
        return Err(SiteError::Name(format!(
            "{}: its span {s0:.1}..{s1:.1} is narrower than the aisle",
            at()
        )));
    }
    let walk = walk_across(&strips, (s0, s1))
        .ok_or_else(|| SiteError::Name(format!("{}: meets no walk across its span", at())))?;
    let inner = CourtPart {
        t0: face,
        t1: walk.0,
        walk_at_t1: true,
    };
    let outer = CourtPart {
        t0: walk.1,
        t1: (walk.1 + COURT_D).min(cut),
        walk_at_t1: false,
    };
    let parts = [inner, outer].into_iter().filter(|p| p.len() >= min_piece).collect();
    Ok(Court {
        axis,
        span: (s0, s1),
        aisle,
        face,
        walk,
        parts,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::inputs::towers_facts::DoorKind;

    const EPS: f64 = 1e-9;
    const JOINT: f64 = 0.1;

    fn rect(x0: f64, y0: f64, x1: f64, y1: f64) -> Vec<Vec2> {
        vec![
            Vec2::new(x0, y0),
            Vec2::new(x1, y0),
            Vec2::new(x1, y1),
            Vec2::new(x0, y1),
        ]
    }

    /// A door on the east face (x 0) of a tower about (-100, 0), 14 clear, its plinth 25 deep.
    fn door() -> Door {
        Door {
            kind: DoorKind::Street,
            centre: Vec2::new(0.0, 0.0),
            clear: 14.0,
            frame: 0.0,
            head: 12.0,
            glass: [Vec2::new(0.0, -7.0), Vec2::new(0.0, 7.0)],
        }
    }

    #[test]
    fn a_court_stands_past_the_walk_square_on_the_door() {
        let own = vec![rect(-200.0, -100.0, 25.0, 100.0)];
        let walk = vec![rect(25.0 + JOINT, -100.0, 37.0 + JOINT, 100.0)];
        let on = Against {
            own: &own,
            others: &[],
            walk: &walk,
        };
        let c = layout(&door(), Vec2::new(-100.0, 0.0), &on, JOINT, 1.0).unwrap();
        assert_eq!(c.axis.n, Vec2::new(1.0, 0.0));
        assert!((c.face - (25.0 + JOINT)).abs() < EPS);
        assert_eq!(c.span, (-COURT_W / 2.0, COURT_W / 2.0));
        assert_eq!(c.parts.len(), 1, "no room between the plinth and the walk");
        let p = c.parts[0];
        assert!(!p.walk_at_t1 && (p.t0 - (37.0 + 2.0 * JOINT)).abs() < EPS && (p.len() - COURT_D).abs() < EPS);
    }

    #[test]
    fn a_wall_beside_narrows_it_and_a_walk_further_out_leaves_a_part_inside() {
        let own = vec![rect(-200.0, -100.0, 25.0, 100.0), rect(20.0, -30.0, 120.0, -14.9)];
        let walk = vec![rect(100.0, -100.0, 112.0, 100.0)];
        let wall = rect(20.0, -30.0, 120.0, -14.9);
        let others: Vec<&[Vec2]> = vec![&wall];
        let on = Against {
            own: &own,
            others: &others,
            walk: &walk,
        };
        let c = layout(&door(), Vec2::new(-100.0, 0.0), &on, JOINT, 1.0).unwrap();
        assert!((c.span.0 - (-14.9 + JOINT)).abs() < EPS && c.span.1 == COURT_W / 2.0);
        assert_eq!(c.parts.len(), 2);
        assert!(c.parts[0].walk_at_t1 && (c.parts[0].t1 - (100.0 - JOINT)).abs() < EPS);
        assert!((c.parts[1].t0 - (112.0 + JOINT)).abs() < EPS);
    }

    #[test]
    fn an_outline_in_the_aisle_past_the_walk_ends_it_and_one_short_of_it_is_refused() {
        let own = vec![rect(-200.0, -100.0, 25.0, 100.0)];
        let walk = vec![rect(25.0 + JOINT, -100.0, 37.0 + JOINT, 100.0)];
        let post = rect(50.0, -1.0, 52.0, 1.0);
        let others: Vec<&[Vec2]> = vec![&post];
        let on = Against {
            own: &own,
            others: &others,
            walk: &walk,
        };
        let c = layout(&door(), Vec2::new(-100.0, 0.0), &on, JOINT, 1.0).unwrap();
        assert!((c.parts[0].t1 - (50.0 - JOINT)).abs() < EPS);
        let post = rect(30.0, -1.0, 32.0, 1.0);
        let others: Vec<&[Vec2]> = vec![&post];
        let on = Against { others: &others, ..on };
        assert!(layout(&door(), Vec2::new(-100.0, 0.0), &on, JOINT, 1.0).is_err());
    }
}
