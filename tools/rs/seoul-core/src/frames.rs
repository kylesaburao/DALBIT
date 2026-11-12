//! The archive-to-plan transform and `Ctx`'s helpers (`seoul_plan.py`'s "Frames" paragraph), pure functions over the
//! archive's objects.
//!
//! Archive: metres, x east, y north, z up, origin at the audience floor's centre at grade, angles in degrees
//! counter-clockwise from +x. Plan: studs, x east, y north, z in studs above the street (world height = Root.z + z,
//! Root.z = GROUND_Z). The archive's south faces the city (plan west): plan (x, y) = (ROOT x + y_m / M_PER_STUD,
//! ROOT y - x_m / M_PER_STUD), a pure rotation, so plan angle = archive angle - 90. Every helper keeps the Python's
//! operation order (a division by M_PER_STUD, never a product with its reciprocal), so its doubles are the Python's.

use std::path::Path;

use cache::Fingerprint;
use datum::{Datum, GROUND_Z, Item, M_PER_STUD};
use geom::{Vec2, Vec3};

use crate::archive::{Geometry, Object};
use crate::error::{Result, SeoulError};

/// The root (answer 39 item 1): the DJ platform's centre on the plan, on Dalbit-daero's centre line, the one placement
/// value of the plan core (`ROOT_XY`, `studio/context/seoul_plan.py:141`).
pub const ROOT_XY: (f64, f64) = (1700.0, -200.0);
/// Outline samples per full turn of a round footprint (`seoul_plan.RIM_SAMPLES`).
pub const RIM_SAMPLES: f64 = 72.0;
/// Degrees in a turn (`seoul_plan.FULL_TURN`).
pub const FULL_TURN: f64 = 360.0;
/// Half a turn (`seoul_plan.HALF_TURN`).
pub const HALF_TURN: f64 = 180.0;
/// Plan angle = archive angle + this (`seoul_plan.PLAN_FROM_ARCHIVE`).
pub const PLAN_FROM_ARCHIVE: f64 = -90.0;
/// The fewest samples of a rim (`max(2, ...)` in `Ctx._rim`).
const RIM_MIN: usize = 2;
/// A box's outline corners as half-size signs (`Ctx.outline`'s order).
const BOX_SIGNS: [(f64, f64); 4] = [(1.0, 1.0), (1.0, -1.0), (-1.0, -1.0), (-1.0, 1.0)];

/// The frame values: the root and the scale, each with the fingerprint of what decides it. `context_plan.py`'s
/// `GROUND_Z`, `M_PER_STUD` and `FALL_Z` come from their one owner, the `datum` crate, and each fingerprint is datum's
/// source fingerprint of that value ([`datum::DatumSource::fingerprint`]).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Frames {
    /// Root(x, y, z): the DJ platform's centre and the street's world height (GROUND_Z).
    pub root: Vec3,
    /// Metres a stud.
    pub m_per_stud: f64,
    /// context_plan's FALL_Z (world height).
    pub fall_z: f64,
    /// GROUND_Z's fingerprint (datum's `datum.GROUND_Z` source item).
    pub ground_z_fingerprint: Fingerprint,
    /// M_PER_STUD's fingerprint (datum's `datum.M_PER_STUD`).
    pub m_per_stud_fingerprint: Fingerprint,
    /// FALL_Z's fingerprint (datum's `datum.FALL_Z`, which follows the Plan entries it derives from).
    pub fall_z_fingerprint: Fingerprint,
}

/// A beam in plan studs: its ends (z above the street), its section's width and height (`ctx.beam`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PlanBeam {
    /// The start.
    pub start: Vec3,
    /// The end.
    pub end: Vec3,
    /// The section's width.
    pub width: f64,
    /// The section's height.
    pub height: f64,
}

/// A box in plan studs (`ctx.box`): its centre, its size (sx along its own x, sy its own y, sz up) and its plan yaw.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PlanBox {
    /// The centre.
    pub centre: Vec3,
    /// The size.
    pub size: Vec3,
    /// The plan yaw, degrees.
    pub yaw: f64,
}

/// A plan box `(x0, y0, x1, y1)`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PlanBounds {
    /// West.
    pub x0: f64,
    /// South.
    pub y0: f64,
    /// East.
    pub x1: f64,
    /// North.
    pub y1: f64,
}

impl Frames {
    /// The frames from the datum under `repo` (Kit and Plan, for `FALL_Z`) and [`ROOT_XY`]; a caller that already
    /// holds a [`Datum`] uses [`Frames::from_datum`].
    pub fn load(repo: &Path) -> Result<Self> {
        Self::from_datum(&Datum::load(repo)?)
    }

    /// The frames from a loaded datum and [`ROOT_XY`].
    pub fn from_datum(datum: &Datum) -> Result<Self> {
        Ok(Self {
            root: Vec3::new(ROOT_XY.0, ROOT_XY.1, GROUND_Z),
            m_per_stud: M_PER_STUD,
            fall_z: datum.derived().fall_z,
            ground_z_fingerprint: datum.source(Item::GroundZ)?.fingerprint,
            m_per_stud_fingerprint: datum.source(Item::MPerStud)?.fingerprint,
            fall_z_fingerprint: datum.source(Item::FallZ)?.fingerprint,
        })
    }

    /// A length in metres as studs (`ctx.studs`).
    #[must_use]
    pub fn studs(&self, m: f64) -> f64 {
        m / self.m_per_stud
    }

    /// An archive height as studs above the street (`ctx.z`).
    #[must_use]
    pub fn z(&self, m: f64) -> f64 {
        m / self.m_per_stud
    }

    /// Archive metres as a plan point (`ctx.xy`).
    #[must_use]
    pub fn xy(&self, x_m: f64, y_m: f64) -> Vec2 {
        Vec2::new(self.root.x + y_m / self.m_per_stud, self.root.y - x_m / self.m_per_stud)
    }

    /// An archive angle as a plan yaw in (-180, 180] (`ctx.yaw`).
    #[must_use]
    pub fn yaw(&self, deg: f64) -> f64 {
        yaw(deg)
    }

    /// Plan points sampling an arc of radius `r` about archive `centre` (`Ctx._rim`).
    fn rim(&self, centre: [f64; 2], r: f64, start: f64, sweep: f64) -> Vec<Vec2> {
        let samples = (RIM_SAMPLES * sweep.abs() / FULL_TURN).ceil();
        // A sweep is a few turns at most, so the count is small and non-negative.
        #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
        let n = (samples as usize + 1).max(RIM_MIN);
        #[allow(clippy::cast_precision_loss)]
        let last = (n - 1) as f64;
        (0..n)
            .map(|i| {
                #[allow(clippy::cast_precision_loss)]
                let a = (start + sweep * i as f64 / last).to_radians();
                self.xy(centre[0] + r * a.cos(), centre[1] + r * a.sin())
            })
            .collect()
    }

    /// Plan points sampling the object's footprint (`ctx.outline`): a box's turned corners; a cylinder's, annulus's,
    /// arc wall's or sector's rims over its sweep; a beam's, polyline's or point's points; every ring point of a loft.
    #[must_use]
    pub fn outline(&self, obj: &Object) -> Vec<Vec2> {
        match &obj.geometry {
            Geometry::Box {
                center,
                size,
                rotation_z_deg,
            } => {
                let r = rotation_z_deg.to_radians();
                let (c, s) = (r.cos(), r.sin());
                let (cx, cy, sx, sy) = (center[0], center[1], size[0], size[1]);
                BOX_SIGNS
                    .iter()
                    .map(|&(a, b)| {
                        self.xy(
                            cx + a * sx / 2.0 * c - b * sy / 2.0 * s,
                            cy + a * sx / 2.0 * s + b * sy / 2.0 * c,
                        )
                    })
                    .collect()
            }
            Geometry::Cylinder {
                center_xy, radius_m, ..
            } => self.rim(*center_xy, *radius_m, 0.0, FULL_TURN),
            Geometry::Annulus {
                center_xy,
                outer_radius_m,
                ..
            } => self.rim(*center_xy, *outer_radius_m, 0.0, FULL_TURN),
            Geometry::ArcWall {
                center_xy,
                centerline_radius_m,
                thickness_m,
                start_deg,
                sweep_deg,
                ..
            } => {
                let t = thickness_m / 2.0;
                let mut out = self.rim(*center_xy, centerline_radius_m + t, *start_deg, *sweep_deg);
                out.extend(self.rim(*center_xy, centerline_radius_m - t, *start_deg, *sweep_deg));
                out
            }
            Geometry::AnnularSector {
                center_xy,
                inner_radius_m,
                outer_radius_m,
                start_deg,
                sweep_deg,
                ..
            } => {
                let mut out = self.rim(*center_xy, *outer_radius_m, *start_deg, *sweep_deg);
                out.extend(self.rim(*center_xy, *inner_radius_m, *start_deg, *sweep_deg));
                out
            }
            Geometry::Beam { start, end, .. } => vec![self.xy(start[0], start[1]), self.xy(end[0], end[1])],
            Geometry::Polyline { points_m, .. } => points_m.iter().map(|p| self.xy(p[0], p[1])).collect(),
            Geometry::Point { position_m } => vec![self.xy(position_m[0], position_m[1])],
            Geometry::Loft { rings_m } => rings_m.iter().flatten().map(|p| self.xy(p[0], p[1])).collect(),
        }
    }

    /// The plan box of the object's outline (`ctx.bounds`).
    #[must_use]
    pub fn bounds(&self, obj: &Object) -> PlanBounds {
        span(&self.outline(obj))
    }

    /// A beam's plan ends and section (`ctx.beam`); an error for another kind.
    pub fn beam(&self, obj: &Object) -> Result<PlanBeam> {
        let Geometry::Beam {
            start,
            end,
            section_width_m,
            section_height_m,
        } = &obj.geometry
        else {
            return Err(wrong_kind(obj, "ctx.beam"));
        };
        let end_at = |p: &[f64; 3]| {
            let q = self.xy(p[0], p[1]);
            Vec3::new(q.x, q.y, self.z(p[2]))
        };
        Ok(PlanBeam {
            start: end_at(start),
            end: end_at(end),
            width: self.studs(*section_width_m),
            height: self.studs(*section_height_m),
        })
    }

    /// A box's plan centre, size and yaw (`ctx.box`); an error for another kind.
    pub fn plan_box(&self, obj: &Object) -> Result<PlanBox> {
        let Geometry::Box {
            center,
            size,
            rotation_z_deg,
        } = &obj.geometry
        else {
            return Err(wrong_kind(obj, "ctx.box"));
        };
        let q = self.xy(center[0], center[1]);
        Ok(PlanBox {
            centre: Vec3::new(q.x, q.y, self.z(center[2])),
            size: Vec3::new(self.studs(size[0]), self.studs(size[1]), self.studs(size[2])),
            yaw: self.yaw(*rotation_z_deg),
        })
    }
}

/// An archive angle as a plan yaw in (-180, 180] (`Ctx.yaw`: `math.fmod`, then one turn either way, then `+ 0.0` so
/// -0 is 0).
#[must_use]
pub fn yaw(deg: f64) -> f64 {
    let mut a = (deg + PLAN_FROM_ARCHIVE) % FULL_TURN;
    if a <= -HALF_TURN {
        a += FULL_TURN;
    } else if a > HALF_TURN {
        a -= FULL_TURN;
    }
    a + 0.0
}

/// The plan box over points (`seoul_plan.span`); all zero for none.
#[must_use]
pub fn span(points: &[Vec2]) -> PlanBounds {
    let mut b = PlanBounds {
        x0: f64::INFINITY,
        y0: f64::INFINITY,
        x1: f64::NEG_INFINITY,
        y1: f64::NEG_INFINITY,
    };
    for p in points {
        b.x0 = b.x0.min(p.x);
        b.y0 = b.y0.min(p.y);
        b.x1 = b.x1.max(p.x);
        b.y1 = b.y1.max(p.y);
    }
    if points.is_empty() {
        return PlanBounds {
            x0: 0.0,
            y0: 0.0,
            x1: 0.0,
            y1: 0.0,
        };
    }
    b
}

/// The error for a helper given another kind.
fn wrong_kind(obj: &Object, what: &str) -> SeoulError {
    SeoulError::Archive {
        reason: format!("{what} given {}, a {}", obj.id, obj.kind),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use cache::FingerprintBuilder;

    /// Frames from datum's constants, with a stand-in FALL_Z and fingerprints (no Kit is loaded).
    fn frames() -> Frames {
        let fp = FingerprintBuilder::new("seoul-core.frames.test").finish();
        Frames {
            root: Vec3::new(ROOT_XY.0, ROOT_XY.1, GROUND_Z),
            m_per_stud: M_PER_STUD,
            fall_z: GROUND_Z,
            ground_z_fingerprint: fp,
            m_per_stud_fingerprint: fp,
            fall_z_fingerprint: fp,
        }
    }

    fn obj(kind: &str, geometry: &str) -> Object {
        let line = format!(
            r#"{{"id":"t","name":"n","parent_group":"g","role":"r","kind":"{kind}","material":"m","geometry":{geometry},"tags":[],"physical":true}}"#
        );
        Object::parse(&line, "test").unwrap()
    }

    #[test]
    fn the_transform_is_a_quarter_turn_about_the_root() {
        let f = frames();
        let p = f.xy(3.0, 6.0);
        assert_eq!((p.x, p.y), (1700.0 + 6.0 / M_PER_STUD, -200.0 - 3.0 / M_PER_STUD));
        assert_eq!(f.yaw(90.0), 0.0);
        assert_eq!(f.yaw(0.0), -90.0);
        assert_eq!(f.yaw(-90.0), 180.0);
        assert_eq!(f.yaw(270.0), 180.0);
        assert!(f.yaw(90.0).is_sign_positive());
    }

    #[test]
    fn a_rim_samples_its_sweep() {
        let f = frames();
        let full = f.outline(&obj(
            "cylinder",
            r#"{"center_xy":[0,0],"radius_m":3,"z_min":0,"z_max":1}"#,
        ));
        assert_eq!(full.len(), 73);
        let arc = obj(
            "arc_wall",
            r#"{"center_xy":[0,0],"centerline_radius_m":10,"thickness_m":2,"z_min":0,"z_max":1,"start_deg":0,"sweep_deg":5}"#,
        );
        assert_eq!(f.outline(&arc).len(), 2 * 2);
    }

    #[test]
    fn a_box_and_a_beam_reach_plan_studs() {
        let f = frames();
        let b = f
            .plan_box(&obj("box", r#"{"center":[0,0,3],"size":[3,6,9],"rotation_z_deg":90}"#))
            .unwrap();
        assert_eq!(b.size, Vec3::new(3.0 / M_PER_STUD, 6.0 / M_PER_STUD, 9.0 / M_PER_STUD));
        assert_eq!(b.yaw, 0.0);
        assert_eq!(b.centre, Vec3::new(1700.0, -200.0, 3.0 / M_PER_STUD));
        let beam = f
            .beam(&obj(
                "beam",
                r#"{"start":[0,0,0],"end":[3,0,3],"section_width_m":0.3,"section_height_m":0.6}"#,
            ))
            .unwrap();
        assert_eq!(beam.end, Vec3::new(1700.0, -200.0 - 3.0 / M_PER_STUD, 3.0 / M_PER_STUD));
        assert_eq!((beam.width, beam.height), (0.3 / M_PER_STUD, 0.6 / M_PER_STUD));
        let bounds = f.bounds(&obj("box", r#"{"center":[0,0,0],"size":[3,6,1]}"#));
        assert_eq!(
            (bounds.x0, bounds.x1),
            (1700.0 - 3.0 / M_PER_STUD, 1700.0 + 3.0 / M_PER_STUD)
        );
        assert!(f.beam(&obj("point", r#"{"position_m":[0,0,0]}"#)).is_err());
    }
}
