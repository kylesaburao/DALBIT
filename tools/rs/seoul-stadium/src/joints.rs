//! The stadium's joints (`studio/context/seoul_stadium.py` `to_archive`, `archive_angle`, `wrap`, `nearest_gallery`,
//! `towers_by_gallery`, `joints_at`): each gallery of `seoul_stadium_dims.GALLERIES` with the tower whose joint
//! record's centre is nearest its bearing. The records are the towers' (`seoul_towers_joint.joint`); Stadium only
//! assigns the galleries.

use std::collections::BTreeMap;
use std::fmt;

use geom::Vec2;
use geom::pymath::{degrees, py_mod};
use seoul_core::consts::stadium::{GALLERIES, Gallery};
use seoul_core::facts::joint::{Joint, JointRecord};
use seoul_core::frames::Frames;

/// `FULL_TURN`.
/// Python: `seoul_stadium.py:146`.
pub const FULL_TURN: f64 = 360.0;
/// `HALF_TURN`.
/// Python: `seoul_stadium.py:146`.
pub const HALF_TURN: f64 = 180.0;

/// Why the galleries can't be assigned (`towers_by_gallery`'s `ValueError`s).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct JointsError(pub String);

impl fmt::Display for JointsError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for JointsError {}

/// `to_archive(ctx, p)`: a plan point in archive metres, `ctx.xy` inverted.
#[must_use]
pub fn to_archive(ctx: &Frames, p: Vec2) -> (f64, f64) {
    let (o, ex, ey) = (ctx.xy(0.0, 0.0), ctx.xy(1.0, 0.0), ctx.xy(0.0, 1.0));
    let (a, b) = (Vec2::new(ex.x - o.x, ex.y - o.y), Vec2::new(ey.x - o.x, ey.y - o.y));
    let det = a.x * b.y - a.y * b.x;
    let (dx, dy) = (p.x - o.x, p.y - o.y);
    ((dx * b.y - dy * b.x) / det, (a.x * dy - a.y * dx) / det)
}

/// `archive_angle(ctx, p)`: a plan point's archive angle about the stadium's centre, degrees in [0, 360).
#[must_use]
pub fn archive_angle(ctx: &Frames, p: Vec2) -> f64 {
    let (x, y) = to_archive(ctx, p);
    py_mod(degrees(y.atan2(x)), FULL_TURN)
}

/// `wrap(deg)`: an angle in (-180, 180] (floored `%`).
#[must_use]
pub fn wrap(deg: f64) -> f64 {
    let a = py_mod(deg + HALF_TURN, FULL_TURN) - HALF_TURN;
    if a == -HALF_TURN { HALF_TURN } else { a }
}

/// `nearest_gallery(ctx, p)`: the `GALLERIES` row nearest a plan point's archive angle (the first of equals).
#[must_use]
pub fn nearest_gallery(ctx: &Frames, p: Vec2) -> &'static Gallery {
    let a = archive_angle(ctx, p);
    let off = |g: &Gallery| wrap(a - g.deg).abs();
    let mut best = &GALLERIES[0];
    for g in &GALLERIES[1..] {
        if off(g) < off(best) {
            best = g;
        }
    }
    best
}

/// `towers_by_gallery(ctx, records)`: each gallery's key -> the tower (its English name) whose record's centre is
/// nearest its bearing; an error unless each gallery gets exactly one tower. `records` in `TOWER_NAMES` order.
pub fn towers_by_gallery(ctx: &Frames, records: &[JointRecord]) -> Result<BTreeMap<&'static str, String>, JointsError> {
    let mut out: BTreeMap<&'static str, String> = BTreeMap::new();
    for record in records {
        let key = nearest_gallery(ctx, record.centre).key;
        if let Some(other) = out.get(key) {
            return Err(JointsError(format!(
                "seoul_stadium: {other} and {} both stand nearest joint {key}",
                record.name
            )));
        }
        out.insert(key, record.name.clone());
    }
    let missing: Vec<&str> = GALLERIES
        .iter()
        .map(|g| g.key)
        .filter(|k| !out.contains_key(k))
        .collect();
    if !missing.is_empty() {
        return Err(JointsError(format!(
            "seoul_stadium: no tower stands at joint {}",
            missing.join(", ")
        )));
    }
    Ok(out)
}

/// `joints_at(ctx)`: per `GALLERIES` row, in its order, the tower standing there and its joint record.
pub fn joints_all(ctx: &Frames, records: &[JointRecord]) -> Result<Vec<Joint>, JointsError> {
    let at = towers_by_gallery(ctx, records)?;
    GALLERIES
        .iter()
        .map(|g| {
            let name = at
                .get(g.key)
                .ok_or_else(|| JointsError(format!("seoul_stadium: no tower stands at joint {}", g.key)))?;
            let record = records
                .iter()
                .find(|r| &r.name == name)
                .ok_or_else(|| JointsError(format!("seoul_stadium: no record named {name}")))?;
            Ok(Joint {
                gallery: g.key.to_owned(),
                deg: g.deg,
                tower_name: name.clone(),
                record: record.clone(),
            })
        })
        .collect()
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;
    use seoul_core::facts::joint::{JointRing, JointTerrace, Opening};
    use seoul_core::facts::tower_key::TowerKey;

    /// The repo's frame values (ROOT_XY, M_PER_STUD).
    pub(crate) fn frame() -> Frames {
        Frames {
            // the plan helpers read no height
            root: Vec2::new(1700.0, -200.0).at_z(0.0),
            m_per_stud: 0.3,
            fall_z: 0.0,
        }
    }

    /// A record standing at archive bearing `deg`, 300 studs out.
    pub(crate) fn at(key: TowerKey, name: &str, deg: f64) -> JointRecord {
        let ctx = frame();
        let r = 300.0 * ctx.m_per_stud;
        let c = ctx.xy(r * deg.to_radians().cos(), r * deg.to_radians().sin());
        JointRecord {
            key,
            name: name.to_owned(),
            centre: c,
            face: vec![],
            opening: Opening {
                half_deg: 0.0,
                edges: [c, c],
                width: 0.0,
            },
            seam: vec![],
            crescent: vec![],
            gaps: [0.0; 2],
            ring: JointRing {
                outline: vec![],
                top_z: 0.0,
            },
            terrace: JointTerrace { z: 0.0 },
            arch: None,
        }
    }

    #[test]
    fn wrap_and_the_archive_angle() {
        assert_eq!(wrap(-180.0), 180.0);
        assert_eq!(wrap(190.0), -170.0);
        let ctx = frame();
        assert_eq!(archive_angle(&ctx, ctx.xy(0.0, 0.0)), 0.0);
        // archive -x: atan2(+0, -1) is 180
        assert_eq!(archive_angle(&ctx, ctx.xy(-3.0, 0.0)), 180.0);
        let a = archive_angle(&ctx, ctx.xy(0.0, -3.0));
        assert!((269.0..=271.0).contains(&a), "{a}");
    }

    #[test]
    fn galleries_in_their_order() {
        let ctx = frame();
        let records = [
            at(TowerKey::Needle, "NEEDLE", 92.0),
            at(TowerKey::Gust, "GUST", 205.0),
            at(TowerKey::SkyGate, "SKY GATE", 335.0),
        ];
        let joints = joints_all(&ctx, &records).unwrap();
        let got: Vec<(&str, &str)> = joints
            .iter()
            .map(|j| (j.gallery.as_str(), j.tower_name.as_str()))
            .collect();
        assert_eq!(
            got,
            [("GalleryA", "NEEDLE"), ("GalleryB", "SKY GATE"), ("GalleryC", "GUST")]
        );
        assert_eq!(joints[1].deg, 330.0);
        assert_eq!(joints[1].record.key, TowerKey::SkyGate);
    }

    #[test]
    fn two_at_one_gallery_is_an_error() {
        let ctx = frame();
        let records = [
            at(TowerKey::Needle, "NEEDLE", 92.0),
            at(TowerKey::Gust, "GUST", 88.0),
            at(TowerKey::SkyGate, "SKY GATE", 335.0),
        ];
        let err = joints_all(&ctx, &records).unwrap_err();
        assert!(
            err.0.contains("NEEDLE and GUST both stand nearest joint GalleryA"),
            "{err}"
        );
        let err = towers_by_gallery(&ctx, &records[..1]).unwrap_err();
        assert!(err.0.contains("no tower stands at joint GalleryB, GalleryC"), "{err}");
    }
}
