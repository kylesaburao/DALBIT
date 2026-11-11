//! The rig's clearance boxes ([`RigEnvelope`], `seoul_production.rig_envelopes`' rows) and the member face helpers
//! every reader shares: [`RigEnvelope::plan_rect`] and [`RigEnvelope::zrange`]
//! (`studio/context/seoul_towers_facade_recess.py:187-197`), [`RigEnvelope::member_sides`],
//! [`RigEnvelope::member_face`] and [`facet_normals`] (`studio/context/seoul_towers_roof_seat.py:232-363`). Plan studs,
//! z above the street, yaws in plan degrees; every number a raw f64 as the Python keeps it (a footing's and column's
//! centre and size are rounded to a thousandth before geometry, a beam's box isn't).

use geom::{GeomError, Vec2, Vec3};
use serde::{Deserialize, Serialize};

use super::tower_key::TowerKey;
use crate::error::{Result, SeoulError};

/// An envelope's role (`seoul_production_rig.ENVELOPE_*`). The radial truss's (`radial_truss`) is left out: while the
/// roof exposes its spine curves no truss is built or boxed (`seoul_production_rigtable.envelopes`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum RigRole {
    /// A portal footing, as built (`ENVELOPE_FOOTING`).
    Footing,
    /// A portal column's shaft, to its cap plate (`ENVELOPE_COLUMN`).
    Column,
    /// A portal column's foot (`ENVELOPE_COLUMN_FOOT`).
    ColumnFoot,
    /// A collecting beam with its flanges (`ENVELOPE_BEAM`).
    CollectingBeam,
}

impl RigRole {
    /// The role's name as the Python writes it.
    #[must_use]
    pub const fn name(self) -> &'static str {
        match self {
            Self::Footing => "footing",
            Self::Column => "column",
            Self::ColumnFoot => "column_foot",
            Self::CollectingBeam => "collecting_beam",
        }
    }
}

/// One clearance box `{Id, Role, C, S, Yaw, Exposed}`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RigEnvelope {
    /// The member's archive id (a column's shaft and foot share it).
    pub id: String,
    /// The role.
    pub role: RigRole,
    /// The centre (f64: rounded for a footing and a column's x and y, raw otherwise).
    pub c: Vec3,
    /// The size along the box's own axes, x along `yaw` (f64, as `c`).
    pub s: Vec3,
    /// The plan yaw, degrees (f64: rounded for a footing and column, raw for a beam).
    pub yaw: f64,
    /// The tower whose glass steps behind the member (`Exposed`), on the exposed members' envelopes only.
    pub exposed: Option<TowerKey>,
}

/// One plan face of a rig member (`member_sides`' dicts: `{id, a, b, z0, z1, out}`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct MemberFace {
    /// The member's id.
    pub id: String,
    /// The face's first plan end (CCW about the member).
    pub a: Vec2,
    /// Its second.
    pub b: Vec2,
    /// The member's bottom.
    pub z0: f64,
    /// Its top.
    pub z1: f64,
    /// The face's outward unit plan normal.
    pub out: Vec2,
}

/// A rectangle's corners as half-size signs, in `plan_rect`'s order (CCW).
const RECT_SIGNS: [(f64, f64); 4] = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)];

impl RigEnvelope {
    /// The plan rectangle, grown by `grow` each side, CCW from its (-x, -y) corner in its own axes (`plan_rect`).
    #[must_use]
    pub fn plan_rect(&self, grow: f64) -> [Vec2; 4] {
        let yaw = self.yaw.to_radians();
        let (u, v) = ((yaw.cos(), yaw.sin()), (-yaw.sin(), yaw.cos()));
        let (hx, hy) = (self.s.x / 2.0 + grow, self.s.y / 2.0 + grow);
        RECT_SIGNS.map(|(a, b)| {
            Vec2::new(
                self.c.x + u.0 * a * hx + v.0 * b * hy,
                self.c.y + u.1 * a * hx + v.1 * b * hy,
            )
        })
    }

    /// The bottom and top (`zrange`).
    #[must_use]
    pub fn zrange(&self) -> (f64, f64) {
        (self.c.z - self.s.z / 2.0, self.c.z + self.s.z / 2.0)
    }

    /// The member's four plan faces, CCW (`member_sides`).
    pub fn member_sides(&self) -> Result<Vec<MemberFace>> {
        let rect = self.plan_rect(0.0);
        let (z0, z1) = self.zrange();
        Ok(facet_normals(&rect)?
            .into_iter()
            .enumerate()
            .map(|(k, out)| MemberFace {
                id: self.id.clone(),
                a: rect[k],
                b: rect[(k + 1) % rect.len()],
                z0,
                z1,
                out,
            })
            .collect())
    }

    /// The face toward `root` (the stadium's centre): of [`Self::member_sides`] the one whose outward normal faces it
    /// most, the first on a tie (`member_face`). An error when `root` is a face's midpoint.
    pub fn member_face(&self, root: Vec2) -> Result<MemberFace> {
        let mut best: Option<(f64, MemberFace)> = None;
        for f in self.member_sides()? {
            let to_root = Vec2::new(root.x - (f.a.x + f.b.x) / 2.0, root.y - (f.a.y + f.b.y) / 2.0);
            let d = to_root.x.hypot(to_root.y);
            if d == 0.0 {
                return Err(SeoulError::Geom(GeomError::ZeroLength {
                    what: "member_face: the root on a face",
                }));
            }
            let facing = (f.out.x * to_root.x + f.out.y * to_root.y) / d;
            if best.as_ref().is_none_or(|(b, _)| facing > *b) {
                best = Some((facing, f));
            }
        }
        best.map(|(_, f)| f).ok_or(SeoulError::Geom(GeomError::ZeroLength {
            what: "member_face: no faces",
        }))
    }
}

/// Each facet's outward unit plan normal, facet k from vertex k to k + 1 of a CCW polygon (`facet_normals`); an error
/// for a facet of no length.
pub fn facet_normals(poly: &[Vec2]) -> Result<Vec<Vec2>> {
    let n = poly.len();
    (0..n)
        .map(|k| {
            let (a, b) = (poly[k], poly[(k + 1) % n]);
            let ln = (b.x - a.x).hypot(b.y - a.y);
            if ln == 0.0 {
                return Err(SeoulError::Geom(GeomError::ZeroLength { what: "facet_normals" }));
            }
            Ok(Vec2::new((b.y - a.y) / ln, -(b.x - a.x) / ln))
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn env(yaw: f64) -> RigEnvelope {
        RigEnvelope {
            id: "rigging.portal_column.003".into(),
            role: RigRole::Column,
            c: Vec3::new(10.0, 20.0, 50.0),
            s: Vec3::new(4.0, 2.0, 100.0),
            yaw,
            exposed: Some(TowerKey::SkyGate),
        }
    }

    #[test]
    fn the_rect_runs_ccw_from_its_minus_corner() {
        let r = env(0.0).plan_rect(1.0);
        assert_eq!(r[0], Vec2::new(10.0 - 3.0, 20.0 - 2.0));
        assert_eq!(r[2], Vec2::new(10.0 + 3.0, 20.0 + 2.0));
        assert_eq!(env(0.0).zrange(), (0.0, 100.0));
        let turned = env(90.0).plan_rect(0.0);
        assert!((turned[1].x - 11.0).abs() < 1e-12 && (turned[1].y - 22.0).abs() < 1e-12);
    }

    #[test]
    fn sides_face_out_and_the_face_toward_the_root_wins() {
        let sides = env(0.0).member_sides().unwrap();
        assert_eq!(sides.len(), 4);
        assert_eq!(sides[0].out, Vec2::new(0.0, -1.0));
        assert_eq!(sides[1].out, Vec2::new(1.0, 0.0));
        assert_eq!((sides[0].z0, sides[0].z1), (0.0, 100.0));
        let face = env(0.0).member_face(Vec2::new(100.0, 20.0)).unwrap();
        assert_eq!(face.out, Vec2::new(1.0, 0.0));
        assert_eq!(face.a, Vec2::new(12.0, 19.0));
    }

    #[test]
    fn a_tie_keeps_the_first_and_degenerate_input_is_an_error() {
        // A square with the root on its diagonal through the (+x, -y) corner: the -y and +x faces face it alike, and
        // the first of them (-y) is kept.
        let mut square = env(0.0);
        square.s = Vec3::new(2.0, 2.0, 1.0);
        let face = square.member_face(Vec2::new(110.0, -80.0)).unwrap();
        assert_eq!(face.out, Vec2::new(0.0, -1.0));
        assert!(square.member_face(Vec2::new(10.0, 19.0)).is_err());
        assert!(facet_normals(&[Vec2::ZERO, Vec2::ZERO]).is_err());
    }
}
