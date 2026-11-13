//! The facts other sections' Python readers take from the Towers (the plan's section 10, G4):
//! `tools/rs/seoul-facades/facts/towers.json`, outside every Rojo tree, so it never becomes a ModuleScript. Per tower,
//! in `TOWERS` order: its key and names, its placement, its grade footprint (its outer bound and the pieces whose union
//! Site cuts to), its doorways into the hall (the junction seat's tower doors and the street entrance), its hall (floor
//! outline, floor and ceiling), its ground lift core (GUST's: the core shell round the house elevator hall), the column
//! casings and the passage's jambs, its terraces, its lift stops (the floors with a `Lifts` row; GUST has none) with
//! their LiftLobby paths, its show runs and their ArchDomains.
//!
//! The file is the run's: [`facts`] makes it from [`RunOut`] and [`to_json`] writes it (pretty, a newline at the end,
//! keys in the structs' order, so a cold and a warm run write the same bytes). [`SCHEMA`] numbers its shape.

use serde::{Deserialize, Serialize};

use crate::game::elements::{Floor, Slot, lift_path};
use crate::game::seal::glyphs::hangul;
use crate::names::ElementKind;
use crate::run::RunOut;
use crate::run::error::{Result, RunError};
use crate::run::openings::{DoorFact, SolidFact};

/// The file in the repo.
pub const FACTS_PATH: &str = "tools/rs/seoul-facades/facts/towers.json";
/// The shape's number: a reader refuses another.
pub const SCHEMA: u32 = 3;

/// The whole file.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct TowersFacts {
    /// [`SCHEMA`].
    pub schema: u32,
    /// Each tower, in `TOWERS` order.
    pub towers: Vec<TowerFacts>,
}

/// One tower's facts.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct TowerFacts {
    /// The key (`Needle`, `Gust`, `SkyGate`).
    pub key: String,
    /// The English name.
    pub name_en: String,
    /// The Korean name.
    pub name_ko: String,
    /// The plan centre of the tower's axis.
    pub centre: [f64; 2],
    /// The study frame's turn about Roblox Y, degrees.
    pub yaw_deg: f64,
    /// The grade footprint's outer bound: the hull of every piece the study stands at grade (the plinth on the collar's
    /// outline, block 0's offset 25, NEEDLE's fins and their strips), plan points counter-clockwise (`run::footprint`).
    pub footprint: Vec<[f64; 2]>,
    /// The outline Site cuts to, as the pieces the study stands at grade: each its plan outline, convex, plan points
    /// counter-clockwise (`run::grade_parts`); the outline is their union.
    pub grade_parts: Vec<Vec<[f64; 2]>>,
    /// The doorways into the hall (`run::openings::DoorFact`): each tower door behind a Stadium entrance (`stadium`)
    /// and the street entrance (`street`), with its middle on the glass line, clear width, frame, head and the glass
    /// line's inner face across it, plan studs.
    pub doors: Vec<DoorFact>,
    /// The hall: its floor's outline (block 0's, counter-clockwise), floor and ceiling.
    pub hall: HallOutline,
    /// The ground lift core's outline, after its turn, counter-clockwise: the core bank's street lobby and its shell, or
    /// on GUST the core shell round the house elevator hall (`game::ground::house_hall`).
    pub core: Vec<[f64; 2]>,
    /// The column casings standing in or bounding the hall and the passage, each its outline and foot and top.
    pub columns: Vec<SolidFact>,
    /// The passage's jambs, each its outline and foot and top.
    pub jambs: Vec<SolidFact>,
    /// The terraces.
    pub terraces: Vec<TerraceFact>,
    /// The lift stops: each floor with a `Lifts` row, in floor order.
    pub lift_stops: Vec<LiftStopFact>,
    /// The show runs' ids, in run order.
    pub show_runs: Vec<String>,
    /// The runs' ArchDomains, in run order.
    pub arch_domains: Vec<ArchDomainFact>,
}

/// The hall's floor: its outline, floor and ceiling.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct HallOutline {
    /// The outline, plan points counter-clockwise.
    pub outline: Vec<[f64; 2]>,
    /// The floor's level.
    pub floor_z: f64,
    /// The ceiling's level.
    pub ceiling_z: f64,
}

/// One terrace: its deck height and outline.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct TerraceFact {
    /// The deck's height.
    pub z: f64,
    /// The deck's outline: plan points, counter-clockwise.
    pub outline: Vec<[f64; 2]>,
}

/// One lift stop.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct LiftStopFact {
    /// The floor key (`Lobby`, `SkyFloor`).
    pub floor: String,
    /// Its LiftLobby's path.
    pub path: String,
}

/// One ArchDomains row (`seoul_show_runs.py`'s `DOMAIN_FIELDS`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct ArchDomainFact {
    /// The run id.
    pub id: String,
    /// The tower's key.
    pub group: String,
    /// The topology.
    pub topology: String,
    /// The run's samples.
    pub sample_count: u32,
    /// The domain's origin.
    pub origin: u32,
    /// The domain's direction.
    pub direction: u32,
    /// The domain's radius.
    pub radius: f64,
}

/// The facts of a run.
pub fn facts(run: &RunOut) -> Result<TowersFacts> {
    let towers = run
        .towers
        .iter()
        .map(|t| -> Result<TowerFacts> {
            let key = t.tower;
            let lift_stops = t
                .index
                .elements
                .iter()
                .filter(|e| e.id.kind() == Some(ElementKind::Lobby))
                .filter_map(|e| Floor::of_slot(&Slot::of_id(&e.id)))
                .filter(|floor| t.index.lifts.iter().any(|l| l.floor == floor.as_str()))
                .map(|floor| LiftStopFact {
                    floor: floor.as_str().to_owned(),
                    path: lift_path(key, floor),
                })
                .collect();
            Ok(TowerFacts {
                key: key.key().to_owned(),
                name_en: seoul_towers::towers::row(key).name.to_owned(),
                name_ko: hangul(key).to_owned(),
                centre: [snap(t.placement.centre[0])?, snap(t.placement.centre[1])?],
                yaw_deg: snap(t.placement.yaw_deg)?,
                footprint: t.footprint.clone(),
                grade_parts: t.grade_parts.clone(),
                doors: t.index.doors.clone(),
                hall: HallOutline {
                    outline: t.index.hall.outline.clone(),
                    floor_z: t.index.hall.floor_z,
                    ceiling_z: t.index.hall.ceiling_z,
                },
                core: t.index.hall.core.clone(),
                columns: t.index.hall.columns.clone(),
                jambs: t.index.hall.jambs.clone(),
                // TODO(G3): the terraces' decks.
                terraces: Vec::new(),
                lift_stops,
                show_runs: t.index.runs.iter().map(|r| r.id.clone()).collect(),
                arch_domains: t
                    .index
                    .runs
                    .iter()
                    .map(|r| ArchDomainFact {
                        id: r.id.clone(),
                        group: r.group.clone(),
                        topology: r.topology.clone(),
                        sample_count: r.sample_count,
                        origin: r.origin,
                        direction: r.direction,
                        radius: r.radius,
                    })
                    .collect(),
            })
        })
        .collect::<Result<Vec<_>>>()?;
    Ok(TowersFacts { schema: SCHEMA, towers })
}

/// `v` on the output lattice, as the pages write it.
fn snap(v: f64) -> Result<f64> {
    geom::lattice::snap(v).map_err(|e| RunError::Value(format!("{v} is off the lattice: {e}")))
}

/// The file's text.
pub fn to_json(facts: &TowersFacts) -> Result<String> {
    let mut text = serde_json::to_string_pretty(facts)?;
    text.push('\n');
    Ok(text)
}

/// The facts read back from the file's text; another [`SCHEMA`] is an error.
pub fn from_json(text: &str) -> Result<TowersFacts> {
    let facts: TowersFacts = serde_json::from_str(text)?;
    if facts.schema != SCHEMA {
        return Err(RunError::Value(format!(
            "facts schema {} (this reader's is {SCHEMA})",
            facts.schema
        )));
    }
    Ok(facts)
}
