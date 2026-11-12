//! A block's faces and the housed-column pilaster the GUST and SKY GATE specs read, under their Python names:
//! `seoul_towerkit_form.Form.faces` (`:183`), `seoul_towerkit_fin.face_line` (`:69`), `_back_line` (`:165`) and
//! `pilaster_plan` (`:171`, its outline and top; the cut is the skin's and not in the stone spec), the towers'
//! `_segment_distance` and `_mean`, and a housed column's shaft envelope (`housed_columns` / `housed_column`:
//! `seoul_towers_roof_seat.box_rect` and `box_z` over the column's envelope). Plan studs; z above the street; every
//! float in the Python's operation order.

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::form::{Block, FaceKind, Outline};
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_towerkit::plan::{along, clamp01, edge_normal, unit};
use serde::{Deserialize, Serialize};

use crate::error::{Result, TowersError};

/// `RIG_ID`'s section (`"rigging.%s.%03d"`).
/// Python: `seoul_production_rigtable.py:40`.
pub const RIG_SECTION: &str = "rigging";
/// `Role.MEGACOLUMN`: a portal column's archive role.
/// Python: `seoul_production.py:73`.
pub const MEGACOLUMN: &str = "portal_column";

/// `RIG_ID % (Role.MEGACOLUMN, n)`: rig column `n`'s archive id.
#[must_use]
pub fn column_id(n: u32) -> String {
    format!("{RIG_SECTION}.{MEGACOLUMN}.{n:03}")
}

/// A block's face (`seoul_towerkit_form.Face`): its bottom edge `a0 -> b0`, its top edge `a1 -> b1`, its heights, its
/// outward unit normal (the two edges' normals summed) and its kind.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Face {
    /// The face's index round its block.
    pub index: usize,
    /// The bottom edge's start.
    pub a0: Vec2,
    /// The bottom edge's end.
    pub b0: Vec2,
    /// The top edge's start.
    pub a1: Vec2,
    /// The top edge's end.
    pub b1: Vec2,
    /// The block's foot.
    pub z0: f64,
    /// The block's top.
    pub z1: f64,
    /// The outward unit normal.
    pub normal: Vec2,
    /// Main or chamfer.
    pub kind: FaceKind,
}

/// `Form.faces(i)` of the block `b`: one face per edge, counter-clockwise.
pub fn faces(b: &Block) -> Result<Vec<Face>> {
    let n = b.bottom.points.len();
    if b.top.points.len() != n || b.bottom.kinds.len() != n {
        return Err(TowersError::value(
            "seoul_towerkit_form.faces: a block's top, bottom and kinds differ in length",
        ));
    }
    (0..n)
        .map(|i| {
            let (a0, b0) = (b.bottom.points[i], b.bottom.points[(i + 1) % n]);
            let (a1, b1) = (b.top.points[i], b.top.points[(i + 1) % n]);
            let (n0, n1) = (edge_normal(a0, b0)?, edge_normal(a1, b1)?);
            let normal = unit(Vec2::new(n0.x + n1.x, n0.y + n1.y), "seoul_towerkit_form.faces")?;
            Ok(Face {
                index: i,
                a0,
                b0,
                a1,
                b1,
                z0: b.z0,
                z1: b.z1,
                normal,
                kind: b.bottom.kinds[i],
            })
        })
        .collect()
}

/// `face_line(face, z)`: the face's plan edge at `z`, its bottom and top edges interpolated.
#[must_use]
pub fn face_line(face: &Face, z: f64) -> (Vec2, Vec2) {
    let t = (z - face.z0) / (face.z1 - face.z0);
    (along(face.a0, face.a1, t), along(face.b0, face.b1, t))
}

/// `(p - a) . v`, as the Python writes it.
fn across(p: Vec2, a: Vec2, v: Vec2) -> f64 {
    (p.x - a.x) * v.x + (p.y - a.y) * v.y
}

/// The towers' `_segment_distance(p, a, b)`: the distance from `p` to the segment `a`-`b`.
#[must_use]
pub fn segment_distance(p: Vec2, a: Vec2, b: Vec2) -> f64 {
    let ab = Vec2::new(b.x - a.x, b.y - a.y);
    let t = clamp01(across(p, a, ab) / (ab.x * ab.x + ab.y * ab.y));
    dist(p, Vec2::new(a.x + ab.x * t, a.y + ab.y * t))
}

/// The towers' outline centre (`_mean`, GUST's inline sums): each axis summed in order over the point count.
#[must_use]
pub fn mean(points: &[Vec2]) -> Vec2 {
    // An outline's point count is small, exact as f64.
    let n = points.len() as f64;
    let (x, y) = points.iter().fold((0.0, 0.0), |(x, y), p| (x + p.x, y + p.y));
    Vec2::new(x / n, y / n)
}

/// A housed rig column (`Column`): its id, its shaft envelope's plan corners and its top.
#[derive(Clone, Debug, PartialEq)]
pub struct Column {
    /// The column's archive id.
    pub id: String,
    /// `box_rect(envelope)`: the shaft envelope's plan corners, counter-clockwise.
    pub envelope: Outline,
    /// `box_z(envelope)[1]`: the shaft envelope's top.
    pub top: f64,
}

/// The column `id`'s one shaft envelope (role `ENVELOPE_COLUMN`) among `rig`; `tower` names the module in the error
/// when it has none or more than one.
pub fn housed_column(rig: &[RigEnvelope], id: &str, tower: &str) -> Result<Column> {
    let mine: Vec<&RigEnvelope> = rig.iter().filter(|e| e.role == RigRole::Column && e.id == id).collect();
    let [shaft] = mine.as_slice() else {
        return Err(TowersError::value(format!(
            "{tower}: {id} has {} shaft envelopes, not one",
            mine.len()
        )));
    };
    Ok(Column {
        id: id.to_owned(),
        envelope: shaft.plan_rect(0.0).to_vec(),
        top: shaft.zrange().1,
    })
}

/// `pilaster_face`: the face of `faces` whose bottom edge lies nearest the column's centre (the first on a tie); an
/// error naming `tower` when it is a chamfer face.
pub fn pilaster_face<'a>(faces: &'a [Face], column: &Column, tower: &str) -> Result<&'a Face> {
    let c = mean(&column.envelope);
    let mut best: Option<(f64, &Face)> = None;
    for f in faces {
        let d = segment_distance(c, f.a0, f.b0);
        if best.is_none_or(|(b, _)| d < b) {
            best = Some((d, f));
        }
    }
    let (_, face) = best.ok_or_else(|| TowersError::value(format!("{tower}: block 0 has no faces")))?;
    if face.kind != FaceKind::Main {
        return Err(TowersError::value(format!(
            "{tower}: {} stands nearest block 0's chamfer face {}, not a main face",
            column.id, face.index
        )));
    }
    Ok(face)
}

/// `in_front(face, envelope)`: the envelope's corners, those behind the face's line at its foot moved square onto it.
/// `clear` is the tower's own step out past the line (GUST's `seoul_towerkit_face.EPS`; SKY GATE takes none).
pub fn in_front(face: &Face, envelope: &[Vec2], clear: Option<f64>) -> Result<Outline> {
    let (a, b) = face_line(face, face.z0);
    let n = edge_normal(a, b)?;
    Ok(envelope
        .iter()
        .map(|&p| {
            let d = across(p, a, n);
            let d = clear.map_or(d, |c| d - c);
            if d < 0.0 {
                Vec2::new(p.x - n.x * d, p.y - n.y * d)
            } else {
                p
            }
        })
        .collect())
}

/// `pilaster_plan`'s outline and top (`PilasterOut.outline`, `.top`).
#[derive(Clone, Debug, PartialEq)]
pub struct PilasterPlan {
    /// The plan, counter-clockwise: its two front corners, then its two back corners on the face's line.
    pub outline: Outline,
    /// Its cap's top, `z1 + CAP_T`.
    pub top: f64,
}

/// The Kit values a pilaster reads: `PILASTER_COVER`, `CAP_T` and `seoul_towers_values.SET`.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct PilasterKit {
    /// `Kit.SeoulTowerKit.PILASTER_COVER`.
    pub cover: f64,
    /// `Kit.SeoulTowerKit.CAP_T`.
    pub cap_t: f64,
    /// `SET = 2 * SEAM_W / 10`.
    pub set: f64,
}

/// `_back_line(face, z0, z1)`: the face's line at `z0` or `z1`, whichever lies further in along its normal (`z0`'s
/// on a tie).
fn back_line(face: &Face, z0: f64, z1: f64) -> (Vec2, Vec2) {
    let (l0, l1) = (face_line(face, z0), face_line(face, z1));
    let depth = |l: &(Vec2, Vec2)| l.0.x * face.normal.x + l.0.y * face.normal.y;
    if depth(&l1) < depth(&l0) { l1 } else { l0 }
}

/// `pilaster_plan(face, envelope, z0, z1)` (module doc): the envelope's extent along and out of the face, `cover`
/// more on every side but the face side, run back to [`back_line`].
pub fn pilaster_plan(face: &Face, envelope: &[Vec2], z0: f64, z1: f64, kit: &PilasterKit) -> Result<PilasterPlan> {
    if !(face.z0 <= z0 && z0 < z1 && z1 <= face.z1) {
        return Err(TowersError::value(format!(
            "seoul_towerkit_fin.pilaster: {z0:?}..{z1:?} isn't inside the face's {:?}..{:?}",
            face.z0, face.z1
        )));
    }
    if kit.cover < kit.set {
        return Err(TowersError::value(format!(
            "seoul_towerkit_fin.pilaster: PILASTER_COVER {:?} is under SET {:?}",
            kit.cover, kit.set
        )));
    }
    let (a, b) = back_line(face, z0, z1);
    let length = dist(a, b);
    let u = Vec2::new((b.x - a.x) / length, (b.y - a.y) / length);
    let n = edge_normal(a, b)?;
    let alongs: Vec<f64> = envelope.iter().map(|&p| across(p, a, u)).collect();
    let outs: Vec<f64> = envelope.iter().map(|&p| across(p, a, n)).collect();
    let least = |v: &[f64]| v.iter().copied().fold(f64::INFINITY, f64::min);
    let most = |v: &[f64]| v.iter().copied().fold(f64::NEG_INFINITY, f64::max);
    if least(&outs) < 0.0 {
        return Err(TowersError::value(format!(
            "seoul_towerkit_fin.pilaster: the envelope reaches {:.3} behind the face",
            -least(&outs)
        )));
    }
    let (s0, s1, d) = (
        least(&alongs) - kit.cover,
        most(&alongs) + kit.cover,
        most(&outs) + kit.cover,
    );
    let at = |s: f64, t: f64| Vec2::new(a.x + u.x * s + n.x * t, a.y + u.y * s + n.y * t);
    Ok(PilasterPlan {
        outline: vec![at(s0, d), at(s1, d), at(s1, 0.0), at(s0, 0.0)],
        top: z1 + kit.cap_t,
    })
}
