//! A beam's end at a spring (`seoul_roof_edges._end` and `EndFrame`), and `roof.end_frames.main`'s facts
//! (`end_frames`): per tower in the shell's order, its left end (the mouth leaving it) and its right end (the mouth
//! arriving, or the return's plate where one lands on it).
//!
//! Rule A8 (design section 6): the springing length's direction is in closed form, where the Python runs `SOLVE_STEPS`
//! fixed-point steps. The length rises in the end's vertical plane from the end plate's top inner edge T to the next
//! station S, its axis half the beam's depth under T: in that plane the axis is the tangent from S to the circle of
//! radius h / 2 about T, on the side that leaves T above it. With `w = S - T = D (cos psi, sin psi)` (along the end's
//! direction, up), the tangent's pitch is `psi + asin(h / 2 / D)`.

use geom::{Vec2, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::facts::mouth::{EndFrame, EndSide, Plane};
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::tower_key::TowerKey;
use seoul_roofshell::{ShellEval, Side};

use crate::edges::arrival;
use crate::edges::consts::{END_PLATE_T, ROLE_EDGE_L, ROLE_EDGE_R, ROLE_MEET};
use crate::edges::error::{EdgesError, Result};
use crate::edges::vecs::{UP, flat, left, plan0, unit2, up_of};

/// A right-triangle prism: the right angle at `r`, its legs to `u` (local +Y) and `f` (local -Z), `thick` across
/// (`Wedge`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Wedge {
    /// The right-angle corner.
    pub r: Vec3,
    /// The +Y leg's end.
    pub u: Vec3,
    /// The -Z leg's end.
    pub f: Vec3,
    /// Its thickness across.
    pub thick: f64,
}

/// An end's role (`ROLE_EDGE_L`, `ROLE_EDGE_R`, `ROLE_MEET`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Role {
    /// The tower's left end, where its mouth leaves.
    EdgeL,
    /// The tower's right end, where a mouth or a return arrives.
    EdgeR,
    /// A mouth's far end where it runs on into its return: a springer, no plate.
    Meet,
}

impl Role {
    /// The Python's role name.
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::EdgeL => ROLE_EDGE_L,
            Self::EdgeR => ROLE_EDGE_R,
            Self::Meet => ROLE_MEET,
        }
    }

    /// The end-frame side a role closes (a meeting end is its tower's right end).
    #[must_use]
    pub fn side(self) -> EndSide {
        match self {
            Self::EdgeL => EndSide::Left,
            Self::EdgeR | Self::Meet => EndSide::Right,
        }
    }
}

/// A skew-cut end's plan polygons (`EndFrame.cut`): the plate's (outer side along the cut to the inner side, then
/// back along the plate's inner face) and the oak fill's between the plate and the length's square end, which the
/// rows leave out when it is under `COPLANAR_SET` deep.
#[derive(Clone, Debug, PartialEq)]
pub struct Cut {
    /// The plate's polygon.
    pub plate: Vec<Vec2>,
    /// The fill's polygon.
    pub fill: Vec<Vec2>,
    /// The fill's depth along the beam.
    pub step: f64,
}

impl Cut {
    /// The fill's polygon when it is at least `coplanar_set` deep, else none.
    #[must_use]
    pub fn fill_kept(&self, coplanar_set: f64) -> &[Vec2] {
        if self.step < coplanar_set { &[] } else { &self.fill }
    }
}

/// A beam's end at a spring (`EndFrame`): the end face's centre and plan direction into the beam, the inward across,
/// the end plate's axis ends, the springer's wedges, where the first oak length starts and a skew cut's polygons.
#[derive(Clone, Debug, PartialEq)]
pub struct BeamEnd {
    /// The tower.
    pub tower: TowerKey,
    /// Its role.
    pub role: Role,
    /// The end face's centre.
    pub face: Vec3,
    /// The plan direction into the beam (a skew cut's normal).
    pub dir: Vec2,
    /// The inward across (toward the stage).
    pub inward: Vec2,
    /// The end plate's axis ends.
    pub plate: [Vec3; 2],
    /// The springer's two wedges (none on a level end).
    pub wedges: Vec<Wedge>,
    /// Where the first oak length starts.
    pub start: Vec3,
    /// A skew cut's polygons.
    pub cut: Option<Cut>,
}

impl BeamEnd {
    /// The end-frame fact: the face, its direction and its plane (normal the direction, level).
    #[must_use]
    pub fn frame(&self) -> EndFrame {
        EndFrame {
            tower: self.tower,
            side: self.role.side(),
            point: self.face,
            dir: self.dir,
            plane: Plane {
                point: self.face,
                normal: flat(self.dir, 0.0),
            },
        }
    }
}

/// An end's face before its length is solved: the face's centre, the inward across and the plate's top inner edge.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct EndFace {
    /// The end face's centre.
    pub face: Vec3,
    /// The inward across.
    pub inward: Vec2,
    /// The plate's top inner edge, T.
    pub top: Vec3,
}

/// The face of an end at edge point `p` (on S) leaving along `d0`, `inward` on `reference`'s side.
#[must_use]
pub fn end_face(p: Vec3, d0: Vec2, reference: Vec2) -> EndFace {
    let (w, h) = (RoofDims::EDGE_W, RoofDims::EDGE_H);
    let lf = left(d0);
    let inward = if lf.x * reference.x + lf.y * reference.y > 0.0 {
        lf
    } else {
        Vec2::new(d0.y, -d0.x)
    };
    let face = Vec3::new(p.x + inward.x * w / 2.0, p.y + inward.y * w / 2.0, p.z - h / 2.0);
    let inner = face + flat(d0, 0.0) * END_PLATE_T;
    EndFace {
        face,
        inward,
        top: inner + UP * (h / 2.0),
    }
}

/// `_end`: a mouth's end at edge point `p` (on S), leaving along `d0`, toward station `nxt`; returns the end and the
/// station moved into the end's vertical plane (the springing length stays in it). The length's direction is the
/// closed-form tangent (module doc); an error where it has none or falls from its spring.
pub fn end(tower: TowerKey, role: Role, p: Vec3, d0: Vec2, reference: Vec2, nxt: Vec3) -> Result<(BeamEnd, Vec3)> {
    let (w, h) = (RoofDims::EDGE_W, RoofDims::EDGE_H);
    let f = end_face(p, d0, reference);
    let d3 = flat(d0, 0.0);
    let s = (plan0(nxt) - plan0(f.face)).dot(d3);
    let station = Vec3::new(f.face.x + d0.x * s, f.face.y + d0.y * s, nxt.z);
    let u = tangent(f.top, station, d0, h / 2.0).ok_or(EdgesError::NoTangent(tower, role.name()))?;
    if u.z <= 0.0 {
        return Err(EdgesError::Falls {
            tower,
            role: role.name(),
            pitch: u.z.asin().to_degrees(),
        });
    }
    let up = up_of(u)?;
    let start = f.top - up * (h / 2.0);
    let (a, b) = (f.top - UP * h, f.top - up * h);
    let m = (a + b) * 0.5;
    let wedges = vec![
        Wedge {
            r: m,
            u: f.top,
            f: a,
            thick: w,
        },
        Wedge {
            r: m,
            u: f.top,
            f: b,
            thick: w,
        },
    ];
    let inner = f.face + d3 * END_PLATE_T;
    let frame = BeamEnd {
        tower,
        role,
        face: f.face,
        dir: d0,
        inward: f.inward,
        plate: [f.face, inner],
        wedges,
        start,
        cut: None,
    };
    Ok((frame, station))
}

/// The unit direction, in the vertical plane along `d0`, of the line through `station` whose distance from `top` is
/// `r` with `top` above it and the line running from the plate toward the station; `None` with no tangent (the
/// station within `r` of `top`) or none running toward the station.
#[must_use]
pub fn tangent(top: Vec3, station: Vec3, d0: Vec2, r: f64) -> Option<Vec3> {
    let along = (station.x - top.x) * d0.x + (station.y - top.y) * d0.y;
    let rise = station.z - top.z;
    let reach = along.hypot(rise);
    if reach <= r {
        return None;
    }
    let pitch = rise.atan2(along) + (r / reach).asin();
    let (c, s) = (pitch.cos(), pitch.sin());
    (c > 0.0).then(|| Vec3::new(d0.x * c, d0.y * c, s))
}

/// Mouth `k`'s left end at seat k as `end_frames` reads it: its tower, direction and face (the length isn't solved).
fn left_face(s: &ShellData, k: usize) -> Result<(TowerKey, Vec2, EndFace)> {
    let pts = s.mouth(k, RoofDims::EDGE_SAMPLES as usize)?;
    let (Some(&p0), Some(&p1)) = (pts.first(), pts.get(1)) else {
        return Err(EdgesError::ZeroLength("a mouth's first chord"));
    };
    let normal = left(unit2(p1.plan() - p0.plan(), "a mouth's first chord")?);
    let d0 = s.mouth_dir(k, Side::Left)?;
    let tower = seat_key(s, k)?;
    Ok((tower, d0, end_face(p0, d0, normal)))
}

/// Seat `i`'s tower.
pub fn seat_key(s: &ShellData, i: usize) -> Result<TowerKey> {
    s.seats
        .get(i)
        .map(|seat| seat.key)
        .ok_or(EdgesError::Index("a seat", i))
}

/// `end_frames(shell, dims)`: per tower in the shell's order, its left end, then its right end (a return's plate
/// where one lands on the tower).
pub fn end_frames(s: &ShellData) -> Result<Vec<[EndFrame; 2]>> {
    let n = s.seats.len();
    let mut out = Vec::with_capacity(n);
    for i in 0..n {
        let (tower, d0, f) = left_face(s, i)?;
        let left_end = EndFrame {
            tower,
            side: EndSide::Left,
            point: f.face,
            dir: d0,
            plane: Plane {
                point: f.face,
                normal: flat(d0, 0.0),
            },
        };
        out.push([left_end, right_frame(s, i)?]);
    }
    Ok(out)
}

/// Tower i's right end as a frame: the return's plate where one lands on it, else the arriving mouth's end.
pub fn right_frame(s: &ShellData, i: usize) -> Result<EndFrame> {
    let n = s.seats.len();
    let k = (i + n - 1) % n;
    let tower = seat_key(s, i)?;
    if s.return_edge(k).is_some() {
        let deck = s.seats.get(i).ok_or(EdgesError::Index("a seat", i))?.deck_z;
        return Ok(arrival::root(s, k, tower, deck)?.frame());
    }
    let pts = s.mouth(k, RoofDims::EDGE_SAMPLES as usize)?;
    let [.., before, last] = pts.as_slice() else {
        return Err(EdgesError::ZeroLength("a mouth's last chord"));
    };
    let normal = left(unit2(last.plan() - before.plan(), "a mouth's last chord")?);
    let db = s.mouth_dir(i, Side::Right)?;
    let f = end_face(*last, db, normal);
    Ok(EndFrame {
        tower,
        side: EndSide::Right,
        point: f.face,
        dir: db,
        plane: Plane {
            point: f.face,
            normal: flat(db, 0.0),
        },
    })
}
