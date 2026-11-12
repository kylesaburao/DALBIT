//! An eave's ring as the trims read it: its segments from the study's ring records ([`rings`]), one face of a segment
//! ([`Seg::face`]: the top the rolls lie on, the underside the rafter ends hang from), the plates that face lowers to
//! ([`Lane::plates`]) and the lines a piece can seat on across them ([`seats`]).
//!
//! A face is read in its own frame, a [`Lane`]: `x` along the eave (the inner edge's plan direction), `y` out across
//! it, `z` up, from the inner edge's start. A flat run's face is one plane. A lifted sweep's face is twisted, and the
//! lowering (`lower::ring`'s plates) makes it of two triangles, each in its own plane: a piece crossing their shared
//! edge is two pieces, one seated on each, unless the straight line between its ends stays within [`PLATE_FIT`] of
//! both (the lowering's own bound for calling a face flat).

use geom::Vec3;

use super::names::Site;
use crate::lower::limits::{EPS, PLATE_FIT, SECTION_CORNERS};
use crate::lower::place::Placement;
use crate::names::Mat;
use crate::study::{PieceTag, Prim};

/// The profile's corners (`study::pieces::profiles`): the eave's inner bottom, outer bottom, outer top and inner top.
const INNER_BOTTOM: usize = 0;
const OUTER_BOTTOM: usize = 1;
const OUTER_TOP: usize = 2;
const INNER_TOP: usize = 3;
/// A face's corners.
const FACE_CORNERS: usize = 4;
/// A triangle's corners.
const TRI_CORNERS: usize = 3;

/// One ring segment: its piece and its section at its two sample rows, in plan space.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Seg {
    /// Its first piece's tag.
    pub tag: PieceTag,
    /// The section's corners at row `j`, then at row `j + 1`.
    pub rows: [[Vec3; SECTION_CORNERS]; 2],
}

/// The rings of `mat` that `site` drew, in draw order: each a maximal stretch of consecutive ring segments of that
/// material and site in `prims` (a `band` draws its giwa, line and rail rings in turn, so two rings of one material
/// are never adjacent), its segments in the study's order.
pub fn rings(prims: &[Prim], place: &Placement, mat: Mat, site: Site) -> Vec<Vec<Seg>> {
    let mut out: Vec<Vec<Seg>> = Vec::new();
    let mut open = false;
    for prim in prims {
        let seg = match prim {
            Prim::RingSegment {
                mat: m, tag, corners, ..
            } if *m == mat && site.drew(tag) => {
                let at = |row: usize| std::array::from_fn(|k| place.point(corners[row * SECTION_CORNERS + k]));
                Some(Seg {
                    tag: *tag,
                    rows: [at(0), at(1)],
                })
            }
            _ => None,
        };
        match (seg, open) {
            (Some(seg), true) => {
                if let Some(ring) = out.last_mut() {
                    ring.push(seg);
                }
            }
            (Some(seg), false) => out.push(vec![seg]),
            (None, _) => {}
        }
        open = seg.is_some();
    }
    out
}

/// A ring's lowest point's height.
pub fn base(ring: &[Seg]) -> f64 {
    ring.iter()
        .flat_map(|s| s.rows.iter().flatten())
        .map(|p| p.z)
        .fold(f64::INFINITY, f64::min)
}

/// Which face of an eave segment.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Side {
    /// The top, from the inner top edge out to the outer top edge.
    Top,
    /// The underside, from the inner bottom edge out to the outer bottom edge.
    Under,
}

/// One face of a segment.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Face {
    /// Its corners in the order the lowering reads them (`lower::ring`'s plates: corner `q` at row `j` and `j + 1`,
    /// then the next corner at row `j + 1` and `j`), which fixes the two triangles a twisted face is made of.
    pub quad: [Vec3; FACE_CORNERS],
    /// Its inner edge, at row `j` then `j + 1`.
    pub inner: [Vec3; 2],
    /// Its outer edge.
    pub outer: [Vec3; 2],
    /// Which face it is.
    pub side: Side,
}

impl Seg {
    /// Its face on `side`.
    pub fn face(&self, side: Side) -> Face {
        let [r0, r1] = &self.rows;
        // The lowering's face `q` runs from corner `q` to corner `q + 1`.
        let (q, next, inner, outer) = match side {
            Side::Top => (OUTER_TOP, INNER_TOP, INNER_TOP, OUTER_TOP),
            Side::Under => (INNER_BOTTOM, OUTER_BOTTOM, INNER_BOTTOM, OUTER_BOTTOM),
        };
        Face {
            quad: [r0[q], r1[q], r1[next], r0[next]],
            inner: [r0[inner], r1[inner]],
            outer: [r0[outer], r1[outer]],
            side,
        }
    }
}

/// A face's frame: `x` along its inner edge in plan, `y` out toward its outer edge, `z` up, from the inner edge's
/// start.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Lane {
    /// The inner edge's start.
    pub origin: Vec3,
    /// Along the eave, level.
    pub along: Vec3,
    /// Out across it, level.
    pub out: Vec3,
    /// The inner edge's length in plan.
    pub len: f64,
}

impl Lane {
    /// The frame of `face`; `None` when its inner edge has no length in plan.
    pub fn of(face: &Face) -> Option<Self> {
        let [a0, a1] = face.inner;
        let run = (a1 - a0).plan();
        let along = run.normalise().ok()?.at_z(0.0);
        let side = Vec3::Z.cross(along);
        let out = if (face.outer[0] - a0).dot(side) < 0.0 {
            -side
        } else {
            side
        };
        Some(Self {
            origin: a0,
            along,
            out,
            len: run.length(),
        })
    }

    /// A plan point in the frame.
    pub fn local(&self, p: Vec3) -> Vec3 {
        let d = p - self.origin;
        Vec3::new(d.dot(self.along), d.dot(self.out), d.z)
    }

    /// A frame direction in plan space.
    pub fn dir(&self, l: Vec3) -> Vec3 {
        self.along * l.x + self.out * l.y + Vec3::Z * l.z
    }

    /// A frame point in plan space.
    pub fn world(&self, l: Vec3) -> Vec3 {
        self.origin + self.dir(l)
    }

    /// The plates `face` lowers to, in the frame: one when the face lies within [`PLATE_FIT`] of its plane, else the
    /// lowering's two triangles. A plate standing upright (no seat) is left out.
    pub fn plates(&self, face: &Face) -> Vec<Plate> {
        let q = face.quad.map(|p| self.local(p));
        let flat = Plate::through(&q, face.side).filter(|whole| {
            q.iter()
                .all(|p| ((*p - whole.points[0]).dot(whole.normal)).abs() <= PLATE_FIT)
        });
        match flat {
            Some(whole) => vec![whole],
            None => [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
                .iter()
                .filter_map(|tri| Plate::through(tri, face.side))
                .collect(),
        }
    }
}

/// One plate of a face, in its lane's frame: a flat convex outline and its outward normal.
#[derive(Clone, Debug, PartialEq)]
pub struct Plate {
    /// The outline's corners.
    pub points: Vec<Vec3>,
    /// The unit normal out of the eave: up from a top, down from an underside.
    pub normal: Vec3,
}

impl Plate {
    /// The plate through `points` (its plane their first three's), facing out of `side`; `None` when they bound no
    /// area or the plane stands upright.
    fn through(points: &[Vec3], side: Side) -> Option<Self> {
        let [a, b, c] = [points.first()?, points.get(1)?, points.get(TRI_CORNERS - 1)?];
        let n = (*b - *a).cross(*c - *a).normalise().ok()?;
        if n.z.abs() <= EPS {
            return None;
        }
        let up = if n.z < 0.0 { -n } else { n };
        Some(Self {
            points: points.to_vec(),
            normal: match side {
                Side::Top => up,
                Side::Under => -up,
            },
        })
    }

    /// The stretch of the line `x` (across the eave) inside the plate's outline, as `[y0, y1]`; `None` when the line
    /// misses it.
    pub fn span(&self, x: f64) -> Option<[f64; 2]> {
        let n = self.points.len();
        let mut lo = f64::INFINITY;
        let mut hi = f64::NEG_INFINITY;
        for i in 0..n {
            let (p, q) = (self.points[i], self.points[(i + 1) % n]);
            let (near, far) = (p.x.min(q.x), p.x.max(q.x));
            if x < near - EPS || x > far + EPS {
                continue;
            }
            let ys = if far - near <= EPS {
                [p.y, q.y]
            } else {
                let y = p.y + (q.y - p.y) * (x - p.x) / (q.x - p.x);
                [y, y]
            };
            lo = lo.min(ys[0].min(ys[1]));
            hi = hi.max(ys[0].max(ys[1]));
        }
        (hi - lo > EPS).then_some([lo, hi])
    }

    /// The plate's point over `(x, y)`.
    pub fn at(&self, x: f64, y: f64) -> Vec3 {
        let p = self.points[0];
        let z = p.z - (self.normal.x * (x - p.x) + self.normal.y * (y - p.y)) / self.normal.z;
        Vec3::new(x, y, z)
    }
}

/// A line a piece seats on: from `a` out to `b` on the face, with the unit normal out of the eave there, in plan
/// space.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Seat {
    /// Its inner end.
    pub a: Vec3,
    /// Its outer end.
    pub b: Vec3,
    /// Out of the eave.
    pub normal: Vec3,
}

impl Seat {
    /// Its length.
    pub fn len(&self) -> f64 {
        (self.b - self.a).length()
    }

    /// The seat a piece standing `reach` square off it takes so that its tilted ends stay within this seat's ends in
    /// plan: each end drawn in by the piece's lean (`reach` times the seat's rise over its run); `None` when the seat
    /// stands upright or nothing is left.
    pub fn within(&self, reach: f64) -> Option<Self> {
        let along = self.b - self.a;
        let run = along.plan().length();
        if run <= EPS {
            return None;
        }
        let share = reach * (along.z.abs() / run) / along.length();
        (share < 0.5).then(|| Self {
            a: self.a.lerp(self.b, share),
            b: self.b.lerp(self.a, share),
            normal: self.normal,
        })
    }
}

/// The seats across `plates` on the line `x` between `want[0]` and `want[1]` out, inner first: one per plate the line
/// crosses, or one over both where the straight line stays within [`PLATE_FIT`] of them (module doc).
pub fn seats(lane: &Lane, plates: &[Plate], x: f64, want: [f64; 2]) -> Vec<Seat> {
    let mut on: Vec<(f64, f64, &Plate)> = plates
        .iter()
        .filter_map(|plate| {
            let [lo, hi] = plate.span(x)?;
            let (y0, y1) = (lo.max(want[0]), hi.min(want[1]));
            (y1 - y0 > EPS).then_some((y0, y1, plate))
        })
        .collect();
    on.sort_by(|a, b| a.0.total_cmp(&b.0));
    let seat = |y0: f64, y1: f64, plate: &Plate| Seat {
        a: lane.world(plate.at(x, y0)),
        b: lane.world(plate.at(x, y1)),
        normal: lane.dir(plate.normal),
    };
    let each: Vec<Seat> = on.iter().map(|(y0, y1, plate)| seat(*y0, *y1, plate)).collect();
    if let [first, second] = each.as_slice()
        && let Ok(run) = (second.b - first.a).normalise()
        && let Ok(normal) = (first.normal + second.normal).normalise()
    {
        // How far the fold between the two plates stands off the straight line over both.
        let fold = first.b - first.a;
        let off = (fold - run * fold.dot(run)).length();
        if off <= PLATE_FIT {
            return vec![Seat {
                a: first.a,
                b: second.b,
                normal,
            }];
        }
    }
    each
}

/// The stations along a run of `len` at about `pitch`: `round(len / pitch)` of them (at least one), evenly spaced,
/// half a spacing in from each end.
pub fn stations(len: f64, pitch: f64) -> Vec<f64> {
    let n = (len / pitch).round().max(1.0);
    // `n` is a whole count of at least one.
    (0..n as u32).map(|i| len * (f64::from(i) + 0.5) / n).collect()
}

/// Each segment's edge of its ring's outline, numbered from 0 in the ring's order: a new edge starts where the
/// segments' direction turns.
pub fn edges(ring: &[Seg], side: Side) -> Vec<u32> {
    let mut out = Vec::with_capacity(ring.len());
    let mut edge = 0;
    let mut last: Option<Vec3> = None;
    for seg in ring {
        let along = Lane::of(&seg.face(side)).map(|lane| lane.along);
        if let (Some(a), Some(b)) = (last, along)
            && a.dot(b) < 1.0 - EPS
        {
            edge += 1;
        }
        last = along.or(last);
        out.push(edge);
    }
    out
}
