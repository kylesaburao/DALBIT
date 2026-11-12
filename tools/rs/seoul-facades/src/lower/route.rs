//! The route a ring segment takes when no exact solid fits it (a loft, a mitred trapezoid, a section too thin): the one
//! place the choice is made, per profile kind. The user picks the routes at the part-count review (brief 64); the
//! measurement `lower_cover`'s ignored `measure_every_ring_the_study_draws` gives each route's parts and miss.

use geom::Vec3;

use crate::lower::limits::EPS;
use crate::lower::solid::Plane;

/// How a segment no exact solid fits is lowered.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RingRoute {
    /// Plates on its four faces, 0.135 deep (about 13 parts a segment; within 0.05 of the study's faces).
    Plates,
    /// One solid: its mid section along the line through its rows' centres, spanning every corner (1 to 3 parts; it
    /// misses a profile that changes along the segment by the change).
    OneSolid,
}

/// What a segment's profile does between its two rows, seen square to the segment.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ProfileKind {
    /// It changes shape: the eaves, whose top and bottom lift by different amounts.
    Eave,
    /// It only moves: the lips, rails, closures and oak bands.
    Rigid,
}

/// The route of each profile kind: the eaves on plates (a solid misses them by several studs), the rigid profiles on
/// one solid (it misses them by under 0.1).
pub const fn route(kind: ProfileKind) -> RingRoute {
    match kind {
        ProfileKind::Eave => RingRoute::Plates,
        ProfileKind::Rigid => RingRoute::OneSolid,
    }
}

/// The mean of points.
fn centroid(points: &[Vec3]) -> Vec3 {
    points.iter().fold(Vec3::ZERO, |acc, p| acc + *p) * (1.0 / points.len() as f64)
}

/// The kind of a segment's profile from its two rows: each row seen along the segment (the normal, of the two rows'
/// planes, nearest the line through their centres, so a mitred row is seen square to the edge), its shape about its
/// centre compared; within [`EPS`] it only moved. A row with no plane is an eave (the plates take any segment).
pub fn profile_kind(r0: &[Vec3], r1: &[Vec3]) -> ProfileKind {
    let (Some(p0), Some(p1)) = (Plane::through(r0), Plane::through(r1)) else {
        return ProfileKind::Eave;
    };
    let run = centroid(r1) - centroid(r0);
    let along = if p0.normal.dot(run).abs() >= p1.normal.dot(run).abs() {
        p0.normal
    } else {
        p1.normal
    };
    let seen = |row: &[Vec3]| {
        let c = centroid(row);
        row.iter()
            .map(|p| {
                let d = *p - c;
                d - along * d.dot(along)
            })
            .collect::<Vec<Vec3>>()
    };
    let (s0, s1) = (seen(r0), seen(r1));
    if s0.iter().zip(&s1).all(|(a, b)| (*a - *b).length() <= EPS) {
        ProfileKind::Rigid
    } else {
        ProfileKind::Eave
    }
}
