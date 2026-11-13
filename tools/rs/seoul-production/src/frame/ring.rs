//! A ring's rows (package PR3, `ring_pieces`, `ring_piece_parts` and `_rings`, `seoul_production_rig.py:289-302`,
//! `472-510`, `780-791`): `Segments` straight band pieces whose centre-line ends are the shared corners of a regular
//! polygon on the ring's mid radius at its mid height, each band stopping short of its corners so neighbours' inner
//! edges meet without overlapping; a collar sleeve at each piece's start corner; and, on a band at least
//! [`RING_CHORD_MIN_DEPTH`] deep, round chords along its lower inner and outer edges. Every part in the ring's own
//! archive material's finish under the ring's Meta, chunked under `Rings`, in the Python's float order. The band
//! pieces' Parts indices come back with the rows: `production.ring.<id>` reserves them.

use geom::Vec3;
use geom::pymath::radians;
use seoul_core::ElementId;
use seoul_core::consts::production::RING_PHASE;
use seoul_core::element::ElementRows;
use seoul_core::facts::RigRing;
use seoul_core::frames::FULL_TURN;
use seoul_core::rows::Shape;

use crate::error::ProductionError;
use crate::frame::beam::member_axes;
use crate::frame::column::QUARTER_TURN;
use crate::frame::{Parts, STEEL_LIGHT, STRUCTURAL, palette, steel_flags};
use crate::names::rows::model;

// `seoul_production_rig.py`'s ring detail, studs.
/// The joint collar's least length (`RING_COLLAR_L`, `:207`).
pub const RING_COLLAR_L: f64 = 1.2;
/// Its wall, proud of the band (`RING_COLLAR_T`, `:208`).
pub const RING_COLLAR_T: f64 = 0.4;
/// Its reach past the band's mitre gap at the joint (`RING_COLLAR_COVER`, `:209`).
pub const RING_COLLAR_COVER: f64 = 0.2;
/// Rings at least this deep carry round chords on their lower edges (`RING_CHORD_MIN_DEPTH`, `:210`).
pub const RING_CHORD_MIN_DEPTH: f64 = 3.0;
/// The chords' diameter (`RING_CHORD_D`, `:211`).
pub const RING_CHORD_D: f64 = 0.6;

/// The rings' archive materials (a ring row's `Material`: `MATERIAL_STRUCTURAL` and `MATERIAL_STEEL_LIGHT`,
/// `seoul_production_rig.py:115-116`), each with its Finish table entry (`seoul_production.FINISH`).
pub const MATERIALS: [(&str, &str); 2] = [("structural", STRUCTURAL), ("steel_light", STEEL_LIGHT)];

/// The finish of a ring's archive material; an error for a material the Finish table doesn't hold (`_rings`' raise).
pub fn material_finish(ring: &RigRing) -> Result<String, ProductionError> {
    MATERIALS
        .iter()
        .find(|(m, _)| *m == ring.material)
        .map(|(_, entry)| palette(entry))
        .ok_or_else(|| ProductionError::Name(format!("ring {}'s material {} has no finish", ring.id, ring.material)))
}

/// `math.pi / Segments`: half a piece's turn about the centre, radians.
fn half_turn(ring: &RigRing) -> f64 {
    std::f64::consts::PI / f64::from(ring.segments)
}

/// Piece `k`'s start corner's plan angle about the centre, degrees (`RING_PHASE + k * FULL_TURN / n`).
fn corner_angle(k: u32, n: u32) -> f64 {
    RING_PHASE + f64::from(k) * FULL_TURN / f64::from(n)
}

/// `_polygon`: the corners of a regular `Segments`-gon of radius `r` about the ring's centre at height `z`.
fn polygon(ring: &RigRing, r: f64, z: f64) -> Vec<Vec3> {
    let n = ring.segments;
    (0..n)
        .map(|k| {
            let t = radians(corner_angle(k, n));
            Vec3::new(ring.centre.x + r * t.cos(), ring.centre.y + r * t.sin(), z)
        })
        .collect()
}

/// `ring_pieces`: the band pieces' centre-line ends `(a, b)`, each piece's `b` the next one's `a`.
#[must_use]
pub fn ring_pieces(ring: &RigRing) -> Vec<(Vec3, Vec3)> {
    let corners = polygon(
        ring,
        (ring.inner_r + ring.outer_r) / 2.0,
        (ring.z_min + ring.z_max) / 2.0,
    );
    let n = corners.len();
    (0..n).map(|k| (corners[k], corners[(k + 1) % n])).collect()
}

/// `_collar_length`: [`RING_COLLAR_L`], or longer to enclose the mitre gap and overlap at the joint.
fn collar_length(w: f64, ring: &RigRing) -> f64 {
    let gap = w / 2.0 * half_turn(ring).tan();
    RING_COLLAR_L.max(2.0 * (gap + RING_COLLAR_COVER))
}

/// `collar_reach`: how far the ring's joint collar reaches along a band piece from the piece's corner (its half length
/// and its outer wall's half width, turned by the half angle between the collar's axis and the piece).
#[must_use]
pub fn collar_reach(ring: &RigRing) -> f64 {
    let w = ring.outer_r - ring.inner_r;
    let half = half_turn(ring);
    collar_length(w, ring) / 2.0 * half.cos() + (w / 2.0 + RING_COLLAR_T) * half.sin()
}

/// `ring_piece_parts`: piece `k`'s band, then its collar at its start corner and its edge chords; returns the band's
/// Parts index. An error when the ring has too few pieces for its collar.
fn piece_parts(
    parts: &mut Parts,
    ring: &RigRing,
    piece: (Vec3, Vec3),
    k: usize,
    fin: &str,
) -> Result<u32, ProductionError> {
    let (w, d) = (ring.outer_r - ring.inner_r, ring.z_max - ring.z_min);
    let (a, b) = piece;
    let collar = collar_length(w, ring);
    let half = half_turn(ring);
    if collar / 2.0 * half.sin() >= RING_COLLAR_T {
        return Err(ProductionError::Name(format!(
            "ring {}'s {} pieces are too few for its collar",
            ring.id, ring.segments
        )));
    }
    let flags = steel_flags();
    let (_, _, _, along, _, _) = member_axes(a, b)?;
    let short = w / 2.0 * half.tan();
    let band = parts.member(a + along * short, b + along * -short, w, d, fin, &flags)?;
    let corner = u32::try_from(k).map_err(|e| ProductionError::Name(e.to_string()))?;
    let t = corner_angle(corner, ring.segments);
    let size = Vec3::new(collar, w + 2.0 * RING_COLLAR_T, d + 2.0 * RING_COLLAR_T);
    parts.part(Shape::Box, a, size, t + QUARTER_TURN, 0.0, fin, &flags)?;
    if d >= RING_CHORD_MIN_DEPTH {
        let apothem = half.cos();
        let mid = (ring.inner_r + ring.outer_r) / 2.0;
        for r in [mid - w / 2.0 / apothem, mid + w / 2.0 / apothem] {
            let poly = polygon(ring, r, ring.z_min);
            let (start, end) = (poly[k], poly[(k + 1) % poly.len()]);
            parts.shaped_member(Shape::Cyl, start, end, RING_CHORD_D, RING_CHORD_D, fin, &flags)?;
        }
    }
    Ok(band)
}

/// The ring's rows (`_rings` for one ring) and its band pieces' Parts indices, in order round the ring.
pub fn ring_parts(owner: ElementId, ring: &RigRing) -> Result<(ElementRows, Vec<u32>), ProductionError> {
    let fin = material_finish(ring)?;
    let mut parts = Parts::new(owner, &ring.id, model::RINGS)?;
    let mut bands = Vec::new();
    for (k, piece) in ring_pieces(ring).into_iter().enumerate() {
        bands.push(piece_parts(&mut parts, ring, piece, k, &fin)?);
    }
    Ok((parts.finish(), bands))
}
