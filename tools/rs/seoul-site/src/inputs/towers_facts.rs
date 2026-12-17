//! The Towers' facts (b6's `tools/rs/seoul-facades/facts/towers.json`, [`SCHEMA`] 3), the Site's one reader of them
//! (Stage B, packages S7, S9 and S10). Per tower the Site reads its grade footprint (`footprint`, the hull of everything
//! the study stands at grade: bounds and setbacks), the convex pieces whose union is the exact cut (`gradeParts`), its
//! doors (stadium and street), its hall, its ground lift core, the column casings and the passage's jambs, all plan
//! studs, points counter-clockwise as b6 writes them.
//!
//! - **One parse.** [`parse`] checks the file's shape (camelCase, unknown fields denied at every level, [`SCHEMA`]
//!   refused otherwise, each tower once by its key); the run loads it once ([`from_repo`]) and feeds it to the graph as
//!   one source item ([`TowersFacts::source`], id [`source_id`]), which a node reads back with [`from_inputs`].
//! - The tower fields the Site has no use for (names, terraces, lift stops, show runs, ArchDomains) are named and
//!   skipped, so a field b6 adds is still refused.

use std::path::Path;

use cache::FingerprintBuilder;
use geom::Vec2;
use graph::{BuildError, BuildInputs, SourceId};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::sources::SourceItem;
use serde::de::IgnoredAny;
use serde::{Deserialize, Serialize};

use crate::error::SiteError;

pub use seoul_core::facts::tower_key::{FACTS_PATH, SCHEMA};
/// The namespace of the facts' source id.
pub const FACTS_SOURCE: &str = "facts";
/// The towers' facts' key in [`FACTS_SOURCE`] (`facts.towers`).
pub const TOWERS_KEY: &str = "towers";
/// The fingerprint's domain.
const DOMAIN: &str = "seoul-site.towers_facts";

/// A door's kind.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum DoorKind {
    /// A tower door behind a Stadium entrance (the passage into the hall).
    Stadium,
    /// The street entrance.
    Street,
}

/// One doorway into the hall.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Door {
    /// Its kind.
    pub kind: DoorKind,
    /// Its middle, on the glass line.
    pub centre: Vec2,
    /// Its clear width.
    pub clear: f64,
    /// Its frame's width on each side.
    pub frame: f64,
    /// Its head.
    pub head: f64,
    /// The glass line's inner face across the clear width, end to end.
    pub glass: [Vec2; 2],
}

/// The hall's floor.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Hall {
    /// Its outline (block 0's), counter-clockwise.
    pub outline: Vec<Vec2>,
    /// The floor's level.
    pub floor_z: f64,
    /// The ceiling's level.
    pub ceiling_z: f64,
}

/// An upright solid: a column's casing or a jamb.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Upright {
    /// Its plan outline.
    pub outline: Vec<Vec2>,
    /// Its foot and top.
    pub z: [f64; 2],
}

/// One tower's facts, as the Site reads them.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct TowerFacts {
    /// The tower.
    pub tower: TowerKey,
    /// The plan centre of its axis.
    pub centre: Vec2,
    /// The study frame's turn about Roblox Y, degrees.
    pub yaw_deg: f64,
    /// The grade footprint's outer bound (the hull of every piece at grade), counter-clockwise: bounds and setbacks.
    pub footprint: Vec<Vec2>,
    /// The pieces at grade, each convex and counter-clockwise; their union is the cut.
    pub grade_parts: Vec<Vec<Vec2>>,
    /// The doorways into the hall, in b6's order.
    pub doors: Vec<Door>,
    /// The hall.
    pub hall: Hall,
    /// The ground lift core's outline, counter-clockwise.
    pub core: Vec<Vec2>,
    /// The column casings standing in or bounding the hall and the passage.
    pub columns: Vec<Upright>,
    /// The passage's jambs.
    pub jambs: Vec<Upright>,
}

impl TowerFacts {
    /// The doors of `kind`, in b6's order.
    pub fn doors_of(&self, kind: DoorKind) -> impl Iterator<Item = &Door> {
        self.doors.iter().filter(move |d| d.kind == kind)
    }
}

/// Every tower's facts, in the file's (`TOWERS`) order.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct TowersFacts {
    /// Each tower.
    pub towers: Vec<TowerFacts>,
}

impl TowersFacts {
    /// Tower `t`'s facts.
    pub fn tower(&self, t: TowerKey) -> Result<&TowerFacts, SiteError> {
        self.towers
            .iter()
            .find(|f| f.tower == t)
            .ok_or_else(|| shape(format!("no tower {}", t.key())))
    }

    /// The facts as the run's source item ([`source_id`]), fingerprinted by their encoded bytes.
    pub fn source(&self) -> Result<SourceItem, SiteError> {
        let value = graph::encode(self).map_err(seoul_core::SeoulError::from)?;
        let fp = FingerprintBuilder::new(DOMAIN).bytes(value.as_bytes()).finish();
        Ok((source_id()?, fp, value))
    }
}

/// `facts.towers`, the source id the run feeds the facts under.
pub fn source_id() -> Result<SourceId, SiteError> {
    SourceId::new(format!("{FACTS_SOURCE}.{TOWERS_KEY}")).map_err(|e| SiteError::Name(e.to_string()))
}

/// The facts from a build's inputs (the node declared [`source_id`]).
pub fn from_inputs(inputs: &BuildInputs) -> Result<TowersFacts, BuildError> {
    inputs.source(&source_id()?)
}

/// The facts from the repo at `root` ([`FACTS_PATH`]).
pub fn from_repo(root: &Path) -> Result<TowersFacts, SiteError> {
    let path = root.join(FACTS_PATH);
    let text = std::fs::read_to_string(&path).map_err(|e| shape(format!("{}: {e}", path.display())))?;
    parse(&text)
}

/// The facts from the file's text (module doc).
pub fn parse(text: &str) -> Result<TowersFacts, SiteError> {
    let file: File = serde_json::from_str(text).map_err(|e| shape(e.to_string()))?;
    if file.schema != SCHEMA {
        return Err(shape(format!("schema {} (this reader's is {SCHEMA})", file.schema)));
    }
    let mut towers = Vec::with_capacity(file.towers.len());
    for t in file.towers {
        let tower = TowerKey::from_key(&t.key).ok_or_else(|| shape(format!("unknown tower {}", t.key)))?;
        if towers.iter().any(|f: &TowerFacts| f.tower == tower) {
            return Err(shape(format!("tower {} twice", t.key)));
        }
        towers.push(t.into_facts(tower));
    }
    if let Some(t) = TowerKey::ALL
        .into_iter()
        .find(|t| !towers.iter().any(|f| f.tower == *t))
    {
        return Err(shape(format!("no tower {}", t.key())));
    }
    Ok(TowersFacts { towers })
}

/// The file's refusal as the crate's error.
fn shape(reason: String) -> SiteError {
    SiteError::Page {
        page: FACTS_PATH.to_owned(),
        reason,
    }
}

/// A plan point as the file writes it.
type Pt = [f64; 2];

/// `[x, y]` as a point.
fn pt([x, y]: Pt) -> Vec2 {
    Vec2::new(x, y)
}

/// A point list as points.
fn pts(v: Vec<Pt>) -> Vec<Vec2> {
    v.into_iter().map(pt).collect()
}

/// The file's shape (`seoul_facades::facts::TowersFacts`).
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct File {
    schema: u32,
    towers: Vec<FileTower>,
}

/// A point as a door writes it.
#[derive(Clone, Copy, Deserialize)]
#[serde(deny_unknown_fields)]
struct Xy {
    x: f64,
    y: f64,
}

impl Xy {
    fn vec2(self) -> Vec2 {
        Vec2::new(self.x, self.y)
    }
}

/// A segment as a door writes it.
#[derive(Clone, Copy, Deserialize)]
#[serde(deny_unknown_fields)]
struct FileSegment {
    a: Xy,
    b: Xy,
}

/// A door as the file writes it (`seoul_facades::run::openings::DoorFact`).
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct FileDoor {
    kind: DoorKind,
    centre: Xy,
    clear: f64,
    frame: f64,
    head: f64,
    glass: FileSegment,
}

/// The hall as the file writes it.
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct FileHall {
    outline: Vec<Pt>,
    floor_z: f64,
    ceiling_z: f64,
}

/// A column or jamb as the file writes it (`seoul_facades::run::openings::SolidFact`).
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct FileUpright {
    outline: Vec<Pt>,
    z: [f64; 2],
}

/// A tower as the file writes it; the fields the Site skips are [`IgnoredAny`].
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct FileTower {
    key: String,
    #[serde(rename = "nameEn")]
    _name_en: IgnoredAny,
    #[serde(rename = "nameKo")]
    _name_ko: IgnoredAny,
    centre: Pt,
    yaw_deg: f64,
    footprint: Vec<Pt>,
    grade_parts: Vec<Vec<Pt>>,
    doors: Vec<FileDoor>,
    hall: FileHall,
    core: Vec<Pt>,
    columns: Vec<FileUpright>,
    jambs: Vec<FileUpright>,
    #[serde(rename = "terraces")]
    _terraces: IgnoredAny,
    #[serde(rename = "liftStops")]
    _lift_stops: IgnoredAny,
    #[serde(rename = "showRuns")]
    _show_runs: IgnoredAny,
    #[serde(rename = "archDomains")]
    _arch_domains: IgnoredAny,
}

impl FileTower {
    fn into_facts(self, tower: TowerKey) -> TowerFacts {
        let upright = |u: FileUpright| Upright {
            outline: pts(u.outline),
            z: u.z,
        };
        TowerFacts {
            tower,
            centre: pt(self.centre),
            yaw_deg: self.yaw_deg,
            footprint: pts(self.footprint),
            grade_parts: self.grade_parts.into_iter().map(pts).collect(),
            doors: self
                .doors
                .into_iter()
                .map(|d| Door {
                    kind: d.kind,
                    centre: d.centre.vec2(),
                    clear: d.clear,
                    frame: d.frame,
                    head: d.head,
                    glass: [d.glass.a.vec2(), d.glass.b.vec2()],
                })
                .collect(),
            hall: Hall {
                outline: pts(self.hall.outline),
                floor_z: self.hall.floor_z,
                ceiling_z: self.hall.ceiling_z,
            },
            core: pts(self.core),
            columns: self.columns.into_iter().map(upright).collect(),
            jambs: self.jambs.into_iter().map(upright).collect(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn repo() -> std::path::PathBuf {
        Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
    }

    #[test]
    fn the_repo_facts_read_with_every_tower_its_parts_and_street_door() {
        let f = from_repo(&repo()).unwrap();
        for t in TowerKey::ALL {
            let tf = f.tower(t).unwrap();
            assert!(tf.footprint.len() >= 3, "{}", t.key());
            assert!(!tf.grade_parts.is_empty(), "{}", t.key());
            assert_eq!(tf.doors_of(DoorKind::Street).count(), 1, "{}", t.key());
        }
        let (id, _, _) = f.source().unwrap();
        assert_eq!(id, source_id().unwrap());
    }

    #[test]
    fn a_changed_grade_footprint_invalidates_the_site_source() {
        let mut facts = from_repo(&repo()).unwrap();
        let (_, initial, _) = facts.source().unwrap();
        facts.towers[0].footprint[0].x += 1.0;
        assert_ne!(facts.source().unwrap().1, initial);
    }

    #[test]
    fn another_schema_or_an_unknown_field_is_refused() {
        let text = std::fs::read_to_string(repo().join(FACTS_PATH)).unwrap();
        let other = text.replacen(&format!("\"schema\": {SCHEMA}"), "\"schema\": 2", 1);
        assert!(parse(&other).is_err());
        let added = text.replacen("\"yawDeg\"", "\"extra\": 1,\n      \"yawDeg\"", 1);
        assert!(parse(&added).is_err());
        let missing = text.replacen("\"terraces\"", "\"terraceZ\"", 1);
        assert!(parse(&missing).is_err());
    }
}
