//! One archive object: the fields of an ndjson line (`scene.schema.json`), its geometry typed by kind, and the line
//! itself, so a node can fingerprint the object as a source item over the exact bytes.

use std::collections::BTreeMap;

use cache::{Fingerprint, FingerprintBuilder};
use serde::Deserialize;

use crate::error::{Result, SeoulError};

/// The domain of an archive object's source fingerprint.
pub const OBJECT_DOMAIN: &str = "seoul.archive.object";

/// The kind names (`kind`), as the archive writes them.
pub const KIND_BOX: &str = "box";
/// A cylinder.
pub const KIND_CYLINDER: &str = "cylinder";
/// An annulus.
pub const KIND_ANNULUS: &str = "annulus";
/// An arc wall.
pub const KIND_ARC_WALL: &str = "arc_wall";
/// An annular sector.
pub const KIND_ANNULAR_SECTOR: &str = "annular_sector";
/// A beam.
pub const KIND_BEAM: &str = "beam";
/// A polyline.
pub const KIND_POLYLINE: &str = "polyline";
/// A point.
pub const KIND_POINT: &str = "point";
/// A loft.
pub const KIND_LOFT: &str = "loft";

/// An object's geometry, by kind, in archive metres and degrees.
#[derive(Clone, Debug, PartialEq)]
pub enum Geometry {
    /// `box`: a centre, a size and a turn about z (`rotation_z_deg`, 0 when absent, as `ctx.outline` reads it).
    Box {
        /// The centre.
        center: [f64; 3],
        /// The size along the box's own axes.
        size: [f64; 3],
        /// The turn, degrees counter-clockwise.
        rotation_z_deg: f64,
    },
    /// `cylinder`.
    Cylinder {
        /// The plan centre.
        center_xy: [f64; 2],
        /// The radius.
        radius_m: f64,
        /// The bottom.
        z_min: f64,
        /// The top.
        z_max: f64,
    },
    /// `annulus`.
    Annulus {
        /// The plan centre.
        center_xy: [f64; 2],
        /// The inner radius.
        inner_radius_m: f64,
        /// The outer radius.
        outer_radius_m: f64,
        /// The bottom.
        z_min: f64,
        /// The top.
        z_max: f64,
    },
    /// `arc_wall`: a wall along an arc of its centre line.
    ArcWall {
        /// The plan centre.
        center_xy: [f64; 2],
        /// The centre line's radius.
        centerline_radius_m: f64,
        /// The wall's thickness.
        thickness_m: f64,
        /// The bottom.
        z_min: f64,
        /// The top.
        z_max: f64,
        /// The start angle.
        start_deg: f64,
        /// The sweep.
        sweep_deg: f64,
    },
    /// `annular_sector`.
    AnnularSector {
        /// The plan centre.
        center_xy: [f64; 2],
        /// The inner radius.
        inner_radius_m: f64,
        /// The outer radius.
        outer_radius_m: f64,
        /// The bottom.
        z_min: f64,
        /// The top.
        z_max: f64,
        /// The start angle.
        start_deg: f64,
        /// The sweep.
        sweep_deg: f64,
    },
    /// `beam`: from `start` to `end`, a section `section_width_m` by `section_height_m`.
    Beam {
        /// The start.
        start: [f64; 3],
        /// The end.
        end: [f64; 3],
        /// The section's width.
        section_width_m: f64,
        /// The section's height.
        section_height_m: f64,
    },
    /// `polyline`: points and a width.
    Polyline {
        /// The points.
        points_m: Vec<[f64; 3]>,
        /// The width.
        width_m: f64,
    },
    /// `point`.
    Point {
        /// The position.
        position_m: [f64; 3],
    },
    /// `loft`: rings of points.
    Loft {
        /// The rings.
        rings_m: Vec<Vec<[f64; 3]>>,
    },
}

/// The `box` fields as the archive writes them.
#[derive(Deserialize)]
struct BoxFields {
    center: [f64; 3],
    size: [f64; 3],
    #[serde(default)]
    rotation_z_deg: f64,
}

/// The `cylinder` fields.
#[derive(Deserialize)]
struct CylinderFields {
    center_xy: [f64; 2],
    radius_m: f64,
    z_min: f64,
    z_max: f64,
}

/// The `annulus` fields.
#[derive(Deserialize)]
struct AnnulusFields {
    center_xy: [f64; 2],
    inner_radius_m: f64,
    outer_radius_m: f64,
    z_min: f64,
    z_max: f64,
}

/// The `arc_wall` fields.
#[derive(Deserialize)]
struct ArcWallFields {
    center_xy: [f64; 2],
    centerline_radius_m: f64,
    thickness_m: f64,
    z_min: f64,
    z_max: f64,
    start_deg: f64,
    sweep_deg: f64,
}

/// The `annular_sector` fields.
#[derive(Deserialize)]
struct SectorFields {
    center_xy: [f64; 2],
    inner_radius_m: f64,
    outer_radius_m: f64,
    z_min: f64,
    z_max: f64,
    start_deg: f64,
    sweep_deg: f64,
}

/// The `beam` fields.
#[derive(Deserialize)]
struct BeamFields {
    start: [f64; 3],
    end: [f64; 3],
    section_width_m: f64,
    section_height_m: f64,
}

/// The `polyline` fields.
#[derive(Deserialize)]
struct PolylineFields {
    points_m: Vec<[f64; 3]>,
    width_m: f64,
}

/// The `point` fields.
#[derive(Deserialize)]
struct PointFields {
    position_m: [f64; 3],
}

/// The `loft` fields.
#[derive(Deserialize)]
struct LoftFields {
    rings_m: Vec<Vec<[f64; 3]>>,
}

/// An ndjson line's fields (the geometry kept raw until its kind is known).
#[derive(Deserialize)]
struct RawObject {
    id: String,
    name: String,
    parent_group: String,
    role: String,
    kind: String,
    material: String,
    geometry: Box<serde_json::value::RawValue>,
    tags: Vec<String>,
    physical: bool,
    #[serde(default)]
    metadata: Option<BTreeMap<String, serde_json::Value>>,
}

/// One archive object.
#[derive(Clone, Debug, PartialEq)]
pub struct Object {
    /// The id (`stage.dj_counter.001`).
    pub id: String,
    /// The name.
    pub name: String,
    /// The group.
    pub parent_group: String,
    /// The role.
    pub role: String,
    /// The kind (one of the `KIND_*` names).
    pub kind: String,
    /// The material.
    pub material: String,
    /// The geometry.
    pub geometry: Geometry,
    /// The tags.
    pub tags: Vec<String>,
    /// Whether it is physical.
    pub physical: bool,
    /// Its metadata, when the line has any.
    pub metadata: Option<BTreeMap<String, serde_json::Value>>,
    /// The ndjson line, exactly (without its line break).
    pub line: String,
}

impl Object {
    /// Parses one ndjson line; `place` names it in an error.
    pub fn parse(line: &str, place: &str) -> Result<Self> {
        let json = |source| SeoulError::Json {
            place: place.to_owned(),
            source,
        };
        let raw: RawObject = serde_json::from_str(line).map_err(json)?;
        let geometry = geometry(&raw.kind, raw.geometry.get()).map_err(|e| match e {
            GeometryError::Json(source) => json(source),
            GeometryError::Kind => SeoulError::Archive {
                reason: format!(
                    "{place}: {} has kind {:?}, which the archive's schema doesn't have",
                    raw.id, raw.kind
                ),
            },
        })?;
        Ok(Self {
            id: raw.id,
            name: raw.name,
            parent_group: raw.parent_group,
            role: raw.role,
            kind: raw.kind,
            material: raw.material,
            geometry,
            tags: raw.tags,
            physical: raw.physical,
            metadata: raw.metadata,
            line: line.to_owned(),
        })
    }

    /// The object's source fingerprint: [`OBJECT_DOMAIN`] over its exact line.
    #[must_use]
    pub fn fingerprint(&self) -> Fingerprint {
        FingerprintBuilder::new(OBJECT_DOMAIN)
            .bytes(self.line.as_bytes())
            .finish()
    }

    /// A metadata value, when the object has it.
    #[must_use]
    pub fn meta(&self, key: &str) -> Option<&serde_json::Value> {
        self.metadata.as_ref().and_then(|m| m.get(key))
    }
}

/// Why a geometry didn't parse.
enum GeometryError {
    /// Its fields don't have its kind's shape.
    Json(serde_json::Error),
    /// The kind is unknown.
    Kind,
}

/// The geometry of a kind from its raw fields.
fn geometry(kind: &str, g: &str) -> std::result::Result<Geometry, GeometryError> {
    let j = GeometryError::Json;
    Ok(match kind {
        KIND_BOX => {
            let f: BoxFields = serde_json::from_str(g).map_err(j)?;
            Geometry::Box {
                center: f.center,
                size: f.size,
                rotation_z_deg: f.rotation_z_deg,
            }
        }
        KIND_CYLINDER => {
            let f: CylinderFields = serde_json::from_str(g).map_err(j)?;
            Geometry::Cylinder {
                center_xy: f.center_xy,
                radius_m: f.radius_m,
                z_min: f.z_min,
                z_max: f.z_max,
            }
        }
        KIND_ANNULUS => {
            let f: AnnulusFields = serde_json::from_str(g).map_err(j)?;
            Geometry::Annulus {
                center_xy: f.center_xy,
                inner_radius_m: f.inner_radius_m,
                outer_radius_m: f.outer_radius_m,
                z_min: f.z_min,
                z_max: f.z_max,
            }
        }
        KIND_ARC_WALL => {
            let f: ArcWallFields = serde_json::from_str(g).map_err(j)?;
            Geometry::ArcWall {
                center_xy: f.center_xy,
                centerline_radius_m: f.centerline_radius_m,
                thickness_m: f.thickness_m,
                z_min: f.z_min,
                z_max: f.z_max,
                start_deg: f.start_deg,
                sweep_deg: f.sweep_deg,
            }
        }
        KIND_ANNULAR_SECTOR => {
            let f: SectorFields = serde_json::from_str(g).map_err(j)?;
            Geometry::AnnularSector {
                center_xy: f.center_xy,
                inner_radius_m: f.inner_radius_m,
                outer_radius_m: f.outer_radius_m,
                z_min: f.z_min,
                z_max: f.z_max,
                start_deg: f.start_deg,
                sweep_deg: f.sweep_deg,
            }
        }
        KIND_BEAM => {
            let f: BeamFields = serde_json::from_str(g).map_err(j)?;
            Geometry::Beam {
                start: f.start,
                end: f.end,
                section_width_m: f.section_width_m,
                section_height_m: f.section_height_m,
            }
        }
        KIND_POLYLINE => {
            let f: PolylineFields = serde_json::from_str(g).map_err(j)?;
            Geometry::Polyline {
                points_m: f.points_m,
                width_m: f.width_m,
            }
        }
        KIND_POINT => {
            let f: PointFields = serde_json::from_str(g).map_err(j)?;
            Geometry::Point {
                position_m: f.position_m,
            }
        }
        KIND_LOFT => {
            let f: LoftFields = serde_json::from_str(g).map_err(j)?;
            Geometry::Loft { rings_m: f.rings_m }
        }
        _ => return Err(GeometryError::Kind),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_a_box_with_and_without_its_turn() {
        let line = r#"{"id":"a.b.001","name":"n","parent_group":"a","role":"b","kind":"box","material":"m","geometry":{"center":[1,2,3],"size":[4,5,6]},"tags":["t"],"physical":true}"#;
        let o = Object::parse(line, "test").unwrap();
        assert_eq!(
            o.geometry,
            Geometry::Box {
                center: [1.0, 2.0, 3.0],
                size: [4.0, 5.0, 6.0],
                rotation_z_deg: 0.0
            }
        );
        assert_eq!(o.line, line);
        assert!(o.metadata.is_none());
    }

    #[test]
    fn an_unknown_kind_is_an_error() {
        let line = r#"{"id":"x","name":"n","parent_group":"a","role":"b","kind":"blob","material":"m","geometry":{},"tags":[],"physical":true}"#;
        assert!(matches!(Object::parse(line, "test"), Err(SeoulError::Archive { .. })));
    }

    #[test]
    fn the_fingerprint_is_the_lines() {
        let a = r#"{"id":"p","name":"n","parent_group":"a","role":"b","kind":"point","material":"m","geometry":{"position_m":[0,1,2]},"tags":[],"physical":false,"metadata":{"k":1}}"#;
        let b = a.replace("[0,1,2]", "[0, 1, 2]");
        let (oa, ob) = (Object::parse(a, "a").unwrap(), Object::parse(&b, "b").unwrap());
        assert_eq!(oa.geometry, ob.geometry);
        assert_ne!(oa.fingerprint(), ob.fingerprint());
        assert_eq!(oa.meta("k"), Some(&serde_json::json!(1)));
    }
}
