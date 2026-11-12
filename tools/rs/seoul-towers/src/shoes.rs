//! `seoul.towers.shoes.all` (design section 8, package P11): the roof's shoes, each with the spring it seats
//! (`seoul_towers_roof_seat.shoe_pairs`). Per roof spring, in the springs' order, its shoe box ([`shoe_box`]: `SHOE_DEPTH`
//! back from the spring's point, its section plus `SHOE_MARGIN` each side) when that box's back sits on a face of one of
//! the tower's exposed rig members ([`seat_of`], answer 142). A spring seated on no member has no shoe: all three towers
//! are kit towers, whose stone takes the spring with no shoe box (`STONE_SHOE_DEPTH`), so the Python's recess path (a
//! shoe set into the facade) never runs and isn't ported. Ids count the shoes made, `house.skyscrapers.roofseat_shoe.<n>`
//! (`seoul_towers_rows.HouseIds`).
//!
//! The node reads three source items: the Roof's springs (the Roof's `roof.facts.main`, an earlier layer's output,
//! which the binary adds under that id and which the caller's [`SpringsReader`] decodes, since this crate doesn't know
//! the Roof's types), the rig envelopes (`seoul.production.rig_envelopes.all`, from the interface layer) and
//! [`SHOE_DEPTH_SOURCE`] (`SeatDerived::shoe_depth`, added by [`add_shoe_depth`]).

use cache::{Fingerprint, FingerprintBuilder};
use geom::pymath::{degrees, dist, hypot, radians};
use geom::{Vec2, Vec3};
use graph::{BuildError, BuildInputs, Graph, InputId, Node, NodeId, SourceId, encode};
use seoul_core::consts::seat::{Derived, SHOE_MARGIN, SHOE_ROLE};
use seoul_core::facts::rig::{MemberFace, RigEnvelope, RigRole};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{EnvelopeRole, RoofEnvelope, RoofSpring, ShoePair};

use crate::error::{Result, TowersError};
use crate::housed::RIG_ENVELOPES_ID;
use crate::nodes::CODE_HASH;

/// The node's id (`seoul.towers.shoes.all`).
pub const SHOES_ID: &str = "seoul.towers.shoes.all";
/// The node's build function.
pub const SHOES_KIND: &str = "shoes";
/// `SHOE_DEPTH`'s source (`seoul_towers_roof_seat.SHOE_DEPTH`, derived from the datum and Kit).
pub const SHOE_DEPTH_SOURCE: &str = "seoul.towers.SHOE_DEPTH";
/// The domain of the node's parameters.
const PARAMS_DOMAIN: &str = "seoul.towers.shoes";

/// A shoe's row against its box, studs (`FIT_TOL`, `studio/context/seoul_towers_roof_seat_checks.py:56`).
pub const FIT_TOL: f64 = 1e-3;
/// A shoe seated on a member faces square to it within this, as 1 less the cosine (`SQUARE_TOL`,
/// `studio/context/seoul_towers_roof_seat_checks.py:57`).
pub const SQUARE_TOL: f64 = 1e-6;
/// How many `FIT_TOL`s off a member face's plane a shoe's back may sit (`seat_of`'s `FIT_TOL * 10`,
/// `studio/context/seoul_towers_roof_seat_checks.py:213`).
pub const SEAT_FIT_TIMES: f64 = 10.0;
/// A vector shorter than this has no direction; a spring's dir further than this from unit length is refused
/// (`UNIT_EPS`, `studio/context/seoul_towers_rows.py:38`).
pub const UNIT_EPS: f64 = 1e-3;
/// A house-added object's sourceId prefix (`HOUSE_PREFIX`, `studio/context/seoul_towers_rows.py:35`).
pub const HOUSE_PREFIX: &str = "house";
/// The towers' archive group (`GROUP`, `studio/context/seoul_towers_rows.py:34`).
pub const GROUP: &str = "skyscrapers";

/// Reads the Roof's springs from the node's springs source (the binary's decoder of the Roof's facts).
pub type SpringsReader = fn(&BuildInputs, &SourceId) -> std::result::Result<Vec<RoofSpring>, BuildError>;

/// The `n`th shoe's Id (`HouseIds.next(SHOE_ROLE)`, `HOUSE_DIGITS` 3).
#[must_use]
pub fn shoe_id(n: usize) -> String {
    format!("{HOUSE_PREFIX}.{GROUP}.{SHOE_ROLE}.{n:03}")
}

/// `shoe_box(spring, 0)`: the box `shoe_depth` deep behind the spring's point along its dir, its section plus
/// `SHOE_MARGIN` each side, turned to the dir. An error when the dir isn't a unit vector within [`UNIT_EPS`].
pub fn shoe_box(spring: &RoofSpring, shoe_depth: f64, id: String) -> Result<RoofEnvelope> {
    let (p, d) = (spring.point, spring.dir);
    if (hypot(d.x, d.y) - 1.0).abs() > UNIT_EPS {
        return Err(TowersError::value(format!(
            "seoul_towers_roof_seat: {}'s {:?} spring's dir {d:?} isn't a unit vector",
            spring.tower.key(),
            spring.role
        )));
    }
    Ok(RoofEnvelope {
        id,
        role: EnvelopeRole::Shoe,
        c: Vec3::new(p.x - d.x * shoe_depth / 2.0, p.y - d.y * shoe_depth / 2.0, p.z),
        s: Vec3::new(
            shoe_depth,
            spring.section.w + 2.0 * SHOE_MARGIN,
            spring.section.h + 2.0 * SHOE_MARGIN,
        ),
        yaw: degrees(d.y.atan2(d.x)),
    })
}

/// The box's back face's plan centre and its unit plan direction (`_back`).
fn back(shoe: &RoofEnvelope) -> (Vec2, Vec2) {
    let yaw = radians(shoe.yaw);
    let d = Vec2::new(yaw.cos(), yaw.sin());
    (
        Vec2::new(shoe.c.x - d.x * shoe.s.x / 2.0, shoe.c.y - d.y * shoe.s.x / 2.0),
        d,
    )
}

/// `seat_of(shoe, faces)`: the first member face the shoe's back sits on (square to it within [`SQUARE_TOL`], within
/// [`SEAT_FIT_TIMES`] x [`FIT_TOL`] of its plane, its back's centre between the face's ends), or `None`.
#[must_use]
pub fn seat_of<'a>(shoe: &RoofEnvelope, faces: &'a [MemberFace]) -> Option<&'a MemberFace> {
    let (b, d) = back(shoe);
    faces.iter().find(|f| {
        let ln = dist(f.a, f.b);
        let t = ((b.x - f.a.x) * (f.b.x - f.a.x) + (b.y - f.a.y) * (f.b.y - f.a.y)) / (ln * ln);
        let on = ((b.x - f.a.x) * f.out.x + (b.y - f.a.y) * f.out.y).abs() <= FIT_TOL * SEAT_FIT_TIMES;
        on && (0.0..=1.0).contains(&t) && d.x * f.out.x + d.y * f.out.y >= 1.0 - SQUARE_TOL
    })
}

/// The plan faces of the rig members standing exposed at `tower` (`seoul_towers_facade_recess.exposed`: the column
/// and collecting beam envelopes marked `Exposed` for it, in order; `member_sides` of each). An error when no envelope
/// is marked (the Python would then find them by geometry, which isn't ported: Production marks them).
pub fn exposed_faces(envelopes: &[RigEnvelope], tower: TowerKey) -> Result<Vec<MemberFace>> {
    let members: Vec<&RigEnvelope> = envelopes
        .iter()
        .filter(|e| matches!(e.role, RigRole::Column | RigRole::CollectingBeam))
        .collect();
    if !members.iter().any(|e| e.exposed.is_some()) {
        return Err(TowersError::value(
            "seoul_towers_facade_recess.exposed: no rig envelope carries Exposed",
        ));
    }
    let mut faces = Vec::new();
    for e in members.into_iter().filter(|e| e.exposed == Some(tower)) {
        faces.extend(e.member_sides()?);
    }
    Ok(faces)
}

/// `shoe_pairs(ctx)` (module doc): the shoes of the springs seated on an exposed member, in the springs' order.
pub fn shoes(springs: &[RoofSpring], envelopes: &[RigEnvelope], shoe_depth: f64) -> Result<Vec<ShoePair>> {
    let mut out: Vec<ShoePair> = Vec::new();
    for spring in springs {
        let faces = exposed_faces(envelopes, spring.tower)?;
        let shoe = shoe_box(spring, shoe_depth, shoe_id(out.len() + 1))?;
        if seat_of(&shoe, &faces).is_some() {
            out.push(ShoePair {
                envelope: shoe,
                spring: spring.clone(),
            });
        }
    }
    Ok(out)
}

/// Adds [`SHOE_DEPTH_SOURCE`] with its value and fingerprint.
pub fn add_shoe_depth(graph: &mut Graph, shoe_depth: &Derived) -> Result<()> {
    graph.add_source(
        SourceId::new(SHOE_DEPTH_SOURCE)?,
        shoe_depth.fingerprint,
        encode(&shoe_depth.value)?,
    )?;
    Ok(())
}

/// `seoul.towers.shoes.all` (module doc): inputs the springs' source, the rig envelopes, then [`SHOE_DEPTH_SOURCE`].
pub fn shoes_node(springs: SourceId, read: SpringsReader) -> Result<Node> {
    let rig = SourceId::new(RIG_ENVELOPES_ID)?;
    let depth = SourceId::new(SHOE_DEPTH_SOURCE)?;
    let inputs = [&springs, &rig, &depth].map(|s| InputId::Source(s.clone())).to_vec();
    let code = Fingerprint::from_hex(CODE_HASH).map_err(|e| TowersError::Graph(e.to_string()))?;
    let params = FingerprintBuilder::new(PARAMS_DOMAIN).str(SHOES_KIND).finish();
    Ok(Node::new(
        NodeId::new(SHOES_ID)?,
        SHOES_KIND,
        code,
        params,
        inputs,
        move |ins: &BuildInputs| {
            let list = read(ins, &springs)?;
            let envelopes: Vec<RigEnvelope> = ins.source(&rig)?;
            let shoe_depth: f64 = ins.source(&depth)?;
            Ok(encode(&shoes(&list, &envelopes, shoe_depth)?)?)
        },
    ))
}

#[cfg(test)]
mod tests {
    use super::*;
    use seoul_core::facts::{MemberSection, SpringRole};

    fn spring(dir: Vec2) -> RoofSpring {
        RoofSpring {
            tower: TowerKey::SkyGate,
            role: SpringRole::EdgeR,
            point: Vec3::new(10.0, 0.0, 50.0),
            dir,
            section: MemberSection { w: 4.0, h: 12.0 },
        }
    }

    fn member(exposed: Option<TowerKey>) -> RigEnvelope {
        // A 2 x 2 column whose +x face lies on x = 10 - 3.3, where a shoe 3.3 deep behind the spring's point ends.
        RigEnvelope {
            id: "rigging.portal_column.003".into(),
            role: RigRole::Column,
            c: Vec3::new(5.7, 0.0, 50.0),
            s: Vec3::new(2.0, 2.0, 100.0),
            yaw: 0.0,
            exposed,
        }
    }

    #[test]
    fn a_spring_whose_shoe_backs_onto_a_member_face_is_seated() {
        let got = shoes(&[spring(Vec2::new(1.0, 0.0))], &[member(Some(TowerKey::SkyGate))], 3.3).unwrap();
        assert_eq!(got.len(), 1);
        assert_eq!(got[0].envelope.id, "house.skyscrapers.roofseat_shoe.001");
        assert_eq!(got[0].envelope.s, Vec3::new(3.3, 6.0, 14.0));
        let turned = shoes(&[spring(Vec2::new(0.0, 1.0))], &[member(Some(TowerKey::SkyGate))], 3.3).unwrap();
        assert!(turned.is_empty(), "a shoe not square to the face sits in the stone");
    }

    #[test]
    fn unmarked_rigs_and_bent_dirs_are_errors() {
        assert!(shoes(&[spring(Vec2::new(1.0, 0.0))], &[member(None)], 3.3).is_err());
        assert!(shoes(&[spring(Vec2::new(2.0, 0.0))], &[member(Some(TowerKey::SkyGate))], 3.3).is_err());
    }
}
