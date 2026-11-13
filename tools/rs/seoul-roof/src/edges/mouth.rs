//! A mouth's edge beam (`seoul_roof_edges._mouth` and its helpers): the oak lengths between the stations on
//! `Shell.mouth`, the station joints, the light line under them (`line`), the Soffit lights and the uplights clear of
//! the wall's top shoes (`seoul_roofshell::slides`).

use geom::pymath::hypot;
use geom::{Vec2, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::facts::mouth::{MouthPlan, StationJoint};
use seoul_core::facts::shell::ShellData;
use seoul_roofshell::slides::{self, Shoes, Span};
use seoul_roofshell::{ShellEval, Side};

use crate::edges::consts::{CENTRE_STEPS, CORE_INSET, END_PLATE_T, EdgeKit, JOINT_REVEAL, LIGHT_PITCH};
use crate::edges::ends::end_details;
use crate::edges::error::{EdgesError, Result};
use crate::edges::frames::{BeamEnd, Role, Wedge, end, end_face, seat_key};
use crate::edges::line::strips;
use crate::edges::uplights::{uplights, wall_shoes};
use crate::edges::vecs::{angle, flat, left, unit, unit2};
use crate::names::rows::{model, tower_model};

/// A mouth's plan (`Mouth`), or the arrival mouth's part of its run.
#[derive(Clone, Debug, PartialEq)]
pub struct Mouth {
    /// Its index (the seat it starts at).
    pub k: usize,
    /// Its model's name.
    pub name: String,
    /// Its two ends, seat k's first.
    pub ends: [BeamEnd; 2],
    /// The oak lengths' axis ends, from seat k's end.
    pub lengths: Vec<[Vec3; 2]>,
    /// The stations between lengths j and j + 1.
    pub joints: Vec<StationJoint>,
    /// The light line under each length (the arrival mouth's run on under its springer).
    pub strips: Vec<[Vec3; 2]>,
    /// The glow wedges and pads closing the line's corner bends.
    pub fills: Vec<Wedge>,
    /// Each length's middle along the beam from seat k's end face.
    pub at: Vec<f64>,
    /// The lengths whose strip carries a line light.
    pub lit: Vec<usize>,
    /// The housings' axis ends.
    pub uplights: Vec<[Vec3; 2]>,
    /// Along the beam's axis, end face to end face.
    pub length: f64,
    /// The wall's top shoes' centres along the beam from seat k's end face.
    pub shoes: Vec<f64>,
    /// The clear windows between the shoes' reaches, a housing in each (none without shoes).
    pub windows: Vec<Span>,
    /// The beam's axis: seat k's end face, the length's axis points, the far end face.
    pub beam: Vec<Vec3>,
}

impl Mouth {
    /// The plan Stadium's forks read: the axis between the end faces, each station's place along the beam, the ends,
    /// lengths and joints, and the ends as the forks read them ([`end_details`]).
    pub fn plan(&self) -> Result<MouthPlan> {
        let marks = slides::marks(&self.beam);
        let stations = (0..self.joints.len())
            .map(|j| marks.get(j + 2).copied().ok_or(EdgesError::Index("a station", j)))
            .collect::<Result<Vec<_>>>()?;
        Ok(MouthPlan {
            k: u32::try_from(self.k).map_err(|_| EdgesError::Index("a mouth", self.k))?,
            axis: [self.ends[0].face, self.ends[1].face],
            stations,
            ends: [self.ends[0].frame(), self.ends[1].frame()],
            lengths: self.lengths.clone(),
            joints: self.joints.clone(),
            end_details: Some(end_details(self)?),
        })
    }
}

/// The farthest any of a length's parts stands from its axis (the oak's corner, or the strip's under it).
fn outer_r() -> f64 {
    let (w, h) = (RoofDims::EDGE_W, RoofDims::EDGE_H);
    hypot(w / 2.0, h / 2.0).max(hypot(RoofDims::EDGE_LIGHT_W / 2.0, h / 2.0 + RoofDims::EDGE_LIGHT_T))
}

/// The core's corner's distance from the axis.
fn core_r() -> f64 {
    hypot(RoofDims::EDGE_W / 2.0 - CORE_INSET, RoofDims::EDGE_H / 2.0 - CORE_INSET)
}

/// `pullback(phi)`: how far a length stops short of a station where the axis bends by phi: past the bisector plane at
/// every corner, and half the reveal more.
#[must_use]
pub fn pullback(phi: f64) -> f64 {
    outer_r() * (phi / 2.0).tan() + JOINT_REVEAL / 2.0
}

/// `_mitre(normals, j)`: the mitred offset direction between chords j - 1 and j.
#[must_use]
pub fn mitre(normals: &[Vec2], j: usize) -> Vec2 {
    let (a, b) = (normals[j - 1], normals[j]);
    let k = 1.0 + a.x * b.x + a.y * b.y;
    Vec2::new((a.x + b.x) / k, (a.y + b.y) / k)
}

/// `_heights`: the stations' centre heights, S less half the depth over the cosine of the mean pitch of the two
/// lengths (`CENTRE_STEPS` passes, design rule A9: kept).
#[must_use]
pub fn heights(pts: &[Vec3], plan_pts: &[Vec2], ends: (Vec3, Vec3), h: f64) -> Vec<f64> {
    let n = pts.len() - 1;
    let mut z: Vec<f64> = pts.iter().map(|p| p.z - h / 2.0).collect();
    for _ in 0..CENTRE_STEPS {
        let mut axis = vec![ends.0];
        axis.extend((1..n).map(|j| flat(plan_pts[j], z[j])));
        axis.push(ends.1);
        let pitch: Vec<f64> = axis
            .windows(2)
            .map(|w| (w[1].z - w[0].z).atan2(hypot(w[1].x - w[0].x, w[1].y - w[0].y)))
            .collect();
        for j in 1..n {
            z[j] = pts[j].z - h / 2.0 / ((pitch[j - 1] + pitch[j]) / 2.0).cos();
        }
    }
    z
}

/// `_nearest`: the allowed lengths nearest (q + 1/2) total / n along the beam, n = total / pitch rounded (at least
/// one), sorted.
#[must_use]
pub fn nearest(centres: &[f64], total: f64, pitch: f64, allowed: std::ops::Range<usize>) -> Vec<usize> {
    let n = (total / pitch).round_ties_even().max(1.0) as usize;
    let mut out: Vec<usize> = Vec::with_capacity(n);
    for q in 0..n {
        let target = (q as f64 + 0.5) * total / n as f64;
        let mut best: Option<(usize, f64)> = None;
        for j in allowed.clone().filter(|j| !out.contains(j)) {
            let d = (centres[j] - target).abs();
            if best.is_none_or(|(_, b)| d < b) {
                best = Some((j, d));
            }
        }
        if let Some((j, _)) = best {
            out.push(j);
        }
    }
    out.sort_unstable();
    out
}

/// `_joints`: each inner station's pullback and joint (its core along the bend's bisector).
pub fn joints(axis: &[Vec3]) -> Result<(Vec<f64>, Vec<StationJoint>)> {
    let mut pulls = vec![0.0; axis.len()];
    let mut out = Vec::new();
    for j in 1..axis.len().saturating_sub(1) {
        let da = unit(axis[j] - axis[j - 1], "a length")?;
        let db = unit(axis[j + 1] - axis[j], "a length")?;
        let phi = angle(da, db);
        let p = pullback(phi);
        pulls[j] = p;
        let bis = unit(da + db, "a station's bisector")?;
        let half = (p - core_r() * (phi / 2.0).sin()) / (phi / 2.0).cos();
        out.push(StationJoint {
            at: axis[j],
            pull: p,
            core: [axis[j] - bis * half, axis[j] + bis * half],
        });
    }
    Ok((pulls, out))
}

/// The oak lengths between the axis points, each drawn back its stations' pulls.
pub fn lengths(axis: &[Vec3], pulls: &[f64]) -> Result<Vec<[Vec3; 2]>> {
    let mut out = Vec::with_capacity(axis.len().saturating_sub(1));
    for j in 0..axis.len().saturating_sub(1) {
        let u = unit(axis[j + 1] - axis[j], "a length")?;
        out.push([axis[j] + u * pulls[j], axis[j + 1] - u * pulls[j + 1]]);
    }
    Ok(out)
}

/// `_offset`: mouth k's stations on S, the edge line's points offset EDGE_W / 2 inward (mitred; the ends left on the
/// line) and each chord's inward normal.
fn offset(s: &ShellData, k: usize) -> Result<(Vec<Vec3>, Vec<Vec2>, Vec<Vec2>)> {
    let pts = s.mouth(k, RoofDims::EDGE_SAMPLES as usize)?;
    let p2: Vec<Vec2> = pts.iter().map(|p| p.plan()).collect();
    let normals = p2
        .windows(2)
        .map(|w| Ok(left(unit2(w[1] - w[0], "a mouth's chord")?)))
        .collect::<Result<Vec<_>>>()?;
    let mut off = p2.clone();
    for j in 1..p2.len().saturating_sub(1) {
        let mt = mitre(&normals, j);
        off[j] = Vec2::new(
            p2[j].x + mt.x * RoofDims::EDGE_W / 2.0,
            p2[j].y + mt.y * RoofDims::EDGE_W / 2.0,
        );
    }
    Ok((pts, off, normals))
}

/// `_mouth`: mouth k, from seat k's tower to the next, its housings clear of `shoes`.
pub fn mouth(s: &ShellData, k: usize, shoes: &Shoes, kit: &EdgeKit) -> Result<Mouth> {
    let n_seats = s.seats.len();
    let (a_key, b_key) = (seat_key(s, k)?, seat_key(s, (k + 1) % n_seats)?);
    let (pts, off, normals) = offset(s, k)?;
    let n = pts.len() - 1;
    if n < 3 {
        return Err(EdgesError::ZeroLength("a mouth of fewer than three chords"));
    }
    let da = s.mouth_dir(k, Side::Left)?;
    let db = s.mouth_dir((k + 1) % n_seats, Side::Right)?;
    let faces = (
        end_face(pts[0], da, normals[0]).face,
        end_face(pts[n], db, normals[n - 1]).face,
    );
    let z = heights(&pts, &off, faces, RoofDims::EDGE_H);
    let (first, s1) = end(a_key, Role::EdgeL, pts[0], da, normals[0], flat(off[1], z[1]))?;
    let (last, s2) = end(
        b_key,
        Role::EdgeR,
        pts[n],
        db,
        normals[n - 1],
        flat(off[n - 1], z[n - 1]),
    )?;
    let mut axis = vec![first.start, s1];
    axis.extend((2..n - 1).map(|j| flat(off[j], z[j])));
    axis.extend([s2, last.start]);
    let (pulls, joints) = joints(&axis)?;
    let lengths = lengths(&axis, &pulls)?;
    let (strip_list, fills) = strips(&axis, &lengths, kit)?;
    let run = slides::marks(&axis);
    let total = run[run.len() - 1] + 2.0 * END_PLATE_T;
    let at: Vec<f64> = (0..lengths.len())
        .map(|j| END_PLATE_T + (run[j] + run[j + 1]) / 2.0)
        .collect();
    let lit = nearest(&at, total, LIGHT_PITCH, 0..lengths.len());
    let mut beam = vec![first.face];
    beam.extend(axis.iter().copied());
    beam.push(last.face);
    let name = tower_model(model::MOUTH, &[a_key, b_key]);
    let picks = nearest(&at, total, RoofDims::UPLIGHT_PITCH, 1..lengths.len() - 1);
    let wall = wall_shoes(s, &beam, shoes, kit);
    let (uplights, windows) = uplights(&name, (&beam, &lengths), &picks, &wall.1, kit.line_reveal())?;
    Ok(Mouth {
        k,
        name,
        ends: [first, last],
        lengths,
        joints,
        strips: strip_list,
        fills: fills.into_iter().map(|(_, w)| w).collect(),
        at,
        lit,
        uplights,
        length: total,
        shoes: wall.0,
        windows,
        beam,
    })
}
