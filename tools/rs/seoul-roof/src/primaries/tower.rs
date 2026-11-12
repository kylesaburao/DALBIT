//! `roof.tower.<T>`'s rule (`seoul_roof.towers` over a kit tower, `seoul_roof.py:257-292`): the tower as the Roof reads
//! it, from its stadium joint (its English name, bearing and opening) and its exposed rig members standing in the
//! roof's band (`seoul_towers_roof_seat.kit_members`): the envelopes of the tower's columns and collecting beams
//! marked exposed at it (`seoul_towers_facade_recess.exposed`'s marked rule), less those its stone houses (the
//! member's plan centre inside the stone at the middle of its heights in the band, `seoul_roof_kit_faces.housed`),
//! each as its face toward the stage (`member_face`). The stone is a closure, so a caller gives the evaluator's
//! (`seoul_towerkit::stone_at`) or a test its own.

use geom::Vec2;
use poly::locate::point_in_polygon;
use seoul_core::facts::joint::Joint;
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{RoofBand, RoofTower};

use crate::primaries::error::{PrimaryError, Result};

/// Whether an envelope's role is one `exposed` reads (`ROLE_COLUMN`, `ROLE_BEAM`).
fn exposable(e: &RigEnvelope) -> bool {
    matches!(e.role, RigRole::Column | RigRole::CollectingBeam)
}

/// The tower's exposed members in the band, not housed in its stone (`kit_members`), in the envelopes' order. An
/// error when no column or beam envelope is marked exposed at any tower (the touching rule isn't ported).
pub fn members(
    key: TowerKey,
    envelopes: &[RigEnvelope],
    band: RoofBand,
    root: Vec2,
    stone: &impl Fn(f64) -> Result<Vec<Vec2>>,
) -> Result<Vec<seoul_core::facts::MemberFace>> {
    let exposable: Vec<&RigEnvelope> = envelopes.iter().filter(|e| exposable(e)).collect();
    if !exposable.iter().any(|e| e.exposed.is_some()) {
        return Err(PrimaryError::Unmarked);
    }
    let mut out = Vec::new();
    for e in exposable.into_iter().filter(|e| e.exposed == Some(key)) {
        let (z0, z1) = e.zrange();
        let (lo, hi) = (z0.max(band.z0), z1.min(band.z1));
        if lo < hi && !point_in_polygon(&stone((lo + hi) / 2.0)?, e.c.plan()) {
            out.push(e.member_face(root)?);
        }
    }
    Ok(out)
}

/// The tower `key` as the Roof reads it.
pub fn roof_tower(
    key: TowerKey,
    joints: &[Joint],
    envelopes: &[RigEnvelope],
    band: RoofBand,
    root: Vec2,
    stone: &impl Fn(f64) -> Result<Vec<Vec2>>,
) -> Result<RoofTower> {
    let joint = joints
        .iter()
        .find(|j| j.record.key == key)
        .ok_or(PrimaryError::NoJoint(key))?;
    Ok(RoofTower {
        key,
        name: joint.tower_name.clone(),
        bearing: joint.deg,
        half_deg: joint.record.opening.half_deg,
        members: members(key, envelopes, band, root, stone)?,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use geom::Vec3;

    fn env(id: &str, x: f64, exposed: Option<TowerKey>) -> RigEnvelope {
        RigEnvelope {
            id: id.into(),
            role: RigRole::Column,
            c: Vec3::new(x, 0.0, 50.0),
            s: Vec3::new(2.0, 2.0, 100.0),
            yaw: 0.0,
            exposed,
        }
    }

    #[test]
    fn housed_and_other_towers_members_are_left_out() {
        let square = |z: f64| -> Result<Vec<Vec2>> {
            assert!(z > 0.0);
            Ok(vec![
                Vec2::new(-5.0, -5.0),
                Vec2::new(5.0, -5.0),
                Vec2::new(5.0, 5.0),
                Vec2::new(-5.0, 5.0),
            ])
        };
        let envs = [
            env("in", 0.0, Some(TowerKey::Gust)),
            env("out", 20.0, Some(TowerKey::Gust)),
            env("other", 40.0, Some(TowerKey::Needle)),
        ];
        let band = RoofBand { z0: 10.0, z1: 20.0 };
        let got = members(TowerKey::Gust, &envs, band, Vec2::new(100.0, 0.0), &square).unwrap();
        assert_eq!(got.len(), 1);
        assert_eq!(got[0].id, "out");
        assert_eq!(got[0].out, Vec2::new(1.0, 0.0));
        let unmarked = [env("in", 0.0, None)];
        assert!(members(TowerKey::Gust, &unmarked, band, Vec2::ZERO, &square).is_err());
    }
}
