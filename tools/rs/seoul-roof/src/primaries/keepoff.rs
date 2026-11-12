//! `roof.keepoff.<T>`'s rule: a tower's exposed members as keep-outs.
//! - `beam-gap` (BEAM_GAP, `seoul_roof_dims.py:101`): each member standing in the seat's band, its face toward the
//!   stage swept back past the band's outlines (`member_keep_off`, `seoul_roof.py:431`) and offset by the gap, over
//!   the member's heights in the band. The tower edge keeps out of it, and the return lands on its arc.
//! - `fixture` (FIXTURE_CLEAR, `seoul_roof_dims.py:109`): every one of the tower's exposed members (all of
//!   `RoofTower::members`, not only the seat's band's: SKY GATE's collecting beam stands over the seat's band and cuts
//!   its spine), every point within the clearance of its face in plan, over its heights grown by the clearance
//!   (`_near_member`'s rule, `seoul_roof.py:782`, over the tower's members: both the plan distance and the height gap
//!   under it). A spine's curve ends where it last leaves one.
//!
//! Both are built already offset (each arc as circumscribed chords, [`super::offset`]) as convex prisms, and grown by
//! nothing more (design section 4): the clearance each carries is its constant's name with 0.

use geom::solid::Prism;
use geom::{Solid, Vec2};
use graph::NodeId;
use keepout::{Clearance, KeepOut};
use seoul_core::consts::RoofDims;
use seoul_core::facts::{MemberFace, RoofBand};
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::names::keepout::{self as classes, BEAM_GAP, FIXTURE};

use crate::primaries::offset::{Offset, capsule};

/// The keep-offs' facts: the members standing in the seat's band (`band_members`) and each one's keep-off polygon.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KeepOffs {
    /// The members in the seat's band, in the tower's order.
    pub members: Vec<MemberFace>,
    /// Each one's face swept back past the band's outlines, counter-clockwise.
    pub polygons: Vec<Vec<Vec2>>,
}

/// `band_members(tower, z0, z1)`: the members standing in the band.
#[must_use]
pub fn band_members(members: &[MemberFace], band: RoofBand) -> Vec<MemberFace> {
    members
        .iter()
        .filter(|m| m.z0 < band.z1 && m.z1 > band.z0)
        .cloned()
        .collect()
}

/// `member_keep_off`'s polygon: the face swept back against its outward normal past the outlines' farthest vertex,
/// counter-clockwise.
#[must_use]
pub fn keep_off(m: &MemberFace, outlines: &[Vec<Vec2>]) -> Vec<Vec2> {
    let reach = outlines
        .iter()
        .flatten()
        .map(|v| (m.a.x - v.x) * m.out.x + (m.a.y - v.y) * m.out.y)
        .fold(f64::NEG_INFINITY, f64::max);
    let back = reach.max(0.0);
    let a2 = Vec2::new(m.a.x - m.out.x * back, m.a.y - m.out.y * back);
    let b2 = Vec2::new(m.b.x - m.out.x * back, m.b.y - m.out.y * back);
    let mut poly = vec![m.a, m.b, b2, a2];
    if poly::polygon::signed_area(&poly) < 0.0 {
        poly.reverse();
    }
    poly
}

/// The keep-offs of the members in the seat's band.
#[must_use]
pub fn keep_offs(members: &[MemberFace], seat_band: RoofBand, outlines: &[Vec<Vec2>]) -> KeepOffs {
    let members = band_members(members, seat_band);
    let polygons = members.iter().map(|m| keep_off(m, outlines)).collect();
    KeepOffs { members, polygons }
}

/// Convex plan pieces as `class` keep-outs owned by `owner` from `z0` to `z1`, grown by nothing more.
pub fn prisms(
    owner: &NodeId,
    class: &str,
    pieces: &[Vec<Vec2>],
    z0: f64,
    z1: f64,
) -> std::result::Result<Vec<KeepOut>, RoofError> {
    let row = classes::row(class).ok_or_else(|| RoofError::Name(format!("no keep-out class {class:?}")))?;
    let clearance = Clearance::new(row.clearance, 0.0)?;
    pieces
        .iter()
        .map(|p| {
            let solid = Solid::Prism(Prism::new(p, z0, z1).map_err(crate::primaries::error::PrimaryError::from)?);
            Ok(KeepOut::inflated(
                owner.clone(),
                classes::class(class)?,
                &solid,
                clearance.clone(),
            )?)
        })
        .collect()
}

/// The `fixture` keep-outs: each member's capsule of FIXTURE_CLEAR over its heights grown by it.
pub fn fixture_keep_outs(owner: &NodeId, members: &[MemberFace]) -> std::result::Result<Vec<KeepOut>, RoofError> {
    let c = RoofDims::FIXTURE_CLEAR;
    let mut out = Vec::new();
    for m in members {
        let piece = capsule(m.a, m.b, c)?;
        out.extend(prisms(owner, FIXTURE, &[piece], m.z0 - c, m.z1 + c)?);
    }
    Ok(out)
}

/// The `beam-gap` and `fixture` keep-outs: the seat's band members' keep-offs, then every member's fixture clearance
/// ([`fixture_keep_outs`]).
pub fn keep_outs(
    owner: &NodeId,
    members: &[MemberFace],
    offs: &KeepOffs,
    seat_band: RoofBand,
) -> std::result::Result<Vec<KeepOut>, RoofError> {
    let mut out = Vec::new();
    for (m, poly) in offs.members.iter().zip(&offs.polygons) {
        let pieces = Offset::new(poly, RoofDims::BEAM_GAP)?.pieces()?;
        out.extend(prisms(
            owner,
            BEAM_GAP,
            &pieces,
            m.z0.max(seat_band.z0),
            m.z1.min(seat_band.z1),
        )?);
    }
    out.extend(fixture_keep_outs(owner, members)?);
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn face() -> MemberFace {
        MemberFace {
            id: "rigging.portal_column.003".into(),
            a: Vec2::new(0.0, 0.0),
            b: Vec2::new(2.0, 0.0),
            z0: 0.0,
            z1: 100.0,
            out: Vec2::new(0.0, -1.0),
        }
    }

    #[test]
    fn a_face_sweeps_back_past_the_farthest_vertex() {
        let outline = vec![Vec2::new(-5.0, 3.0), Vec2::new(5.0, 3.0), Vec2::new(5.0, 9.0)];
        let p = keep_off(&face(), &[outline]);
        assert!(poly::polygon::signed_area(&p) > 0.0);
        assert!(p.iter().any(|v| (v.y - 9.0).abs() < 1e-12));
        let none = band_members(&[face()], RoofBand { z0: 100.0, z1: 110.0 });
        assert!(none.is_empty());
    }
}
