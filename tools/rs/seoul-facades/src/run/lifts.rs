//! The towers' lift stops as the `Lifts` table writes them (`studio/lifts/LiftTowerRows.luau`'s header): each stop's
//! row ([`LiftFact`]) from its floor key, bank wall, role (when it isn't the floor key), storey, `LiftLobby` path and
//! the house lobby's fields
//! ([`LiftStop`]), its call panel and directory raised by `Kit.Lifts.CallPanel.z` and `Kit.Lifts.Directory.z` over the
//! floor. The fields are the lobby's local ones; a turned lobby's row adds its `turn` and `pivot` (world = pivot +
//! rotate(turn)(local - pivot)), an unturned one's has neither. The stops are the ground level's (G3: NEEDLE's and SKY GATE's street lobbies, NEEDLE's
//! sky stop, SKY GATE's legs; GUST has none, its way up the house's lifts) and the park's `SkyFloor` (L5). A tower's facts keep them, so a tower read from the cache writes its rows too.

use cache::{Fingerprint, FingerprintBuilder};
use kit::Kit;
use serde::{Deserialize, Serialize};

use crate::game::park::LiftStop;
use crate::run::error::{Result, RunError};

/// `Kit.Lifts.CallPanel.z`: the call panel's centre over the floor.
pub const CALL_PANEL_Z: [&str; 3] = ["Lifts", "CallPanel", "z"];
/// `Kit.Lifts.Directory.z`: the directory plate's centre over the floor.
pub const DIRECTORY_Z: [&str; 3] = ["Lifts", "Directory", "z"];
/// The fingerprint domain of the rows' Kit values.
const DOMAIN: &str = "seoul-facades.run.lifts";

/// The Kit heights a row's points take over its floor.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LiftHeights {
    /// `Kit.Lifts.CallPanel.z`.
    pub call_panel: f64,
    /// `Kit.Lifts.Directory.z`.
    pub directory: f64,
}

impl LiftHeights {
    /// Reads them from Kit, with the fingerprint of their text.
    pub fn read(kit: &Kit) -> Result<(Self, Fingerprint)> {
        let print = FingerprintBuilder::new(DOMAIN)
            .fingerprint(&kit.fingerprint(&CALL_PANEL_Z)?)
            .fingerprint(&kit.fingerprint(&DIRECTORY_Z)?)
            .finish();
        Ok((
            Self {
                call_panel: kit.number(&CALL_PANEL_Z)?,
                directory: kit.number(&DIRECTORY_Z)?,
            },
            print,
        ))
    }
}

/// One stop's `Lifts` row (`SeoulPlan.Towers.Lifts[tower][floor]`), in the lobby's local frame, `z` above the street.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct LiftFact {
    /// The floor key.
    pub floor: String,
    /// The bank's wall (`None`: the tower's own bank).
    pub wall: Option<String>,
    /// The stop's role, a `Kit.Lifts.TowerFloors` key (`None`: its floor key).
    pub role: Option<String>,
    /// The stop's figure, for a stop whose role has no label.
    pub storey: Option<u32>,
    /// The `LiftLobby` model's dotted path.
    pub path: String,
    /// The floor's level.
    pub z: f64,
    /// The lift wall's hall face, local x.
    pub face_x: f64,
    /// +1 or -1 along local x, into the hall.
    pub inward: f64,
    /// The first door's middle along the wall, local y.
    pub door1_y: f64,
    /// The doors' pitch.
    pub pitch: f64,
    /// The bank's cars.
    pub doors: u32,
    /// The shaft's depth.
    pub depth: f64,
    /// The directory bay's clear width.
    pub bay_width: f64,
    /// The cladding's depth off the return walls.
    pub panel_d: f64,
    /// The call panel's centre.
    pub call_panel: [f64; 3],
    /// The directory plate's centre.
    pub directory: [f64; 3],
    /// The staff teleport's landing.
    pub teleport: [f64; 3],
    /// The lobby's turn, degrees counter-clockwise from above, when it is turned.
    pub turn: Option<f64>,
    /// The plan point (x, y) it turns about, when it is turned.
    pub pivot: Option<[f64; 2]>,
}

/// What names a stop besides its lobby's fields.
#[derive(Clone, Copy, Debug)]
pub struct StopNames<'a> {
    /// The floor key.
    pub floor: &'a str,
    /// The bank's wall.
    pub wall: Option<&'a str>,
    /// The role, when it isn't the floor key.
    pub role: Option<&'a str>,
    /// The storey.
    pub storey: Option<u32>,
    /// The `LiftLobby` path.
    pub path: &'a str,
}

impl LiftFact {
    /// The row of the stop `names` with the lobby fields `stop`, its points raised by `heights`. A lift wall not
    /// across local x (which LiftTowerRows refuses) is an error.
    pub fn of(names: StopNames<'_>, stop: &LiftStop, heights: &LiftHeights) -> Result<Self> {
        if !stop.on_plan_x_wall() {
            return Err(RunError::Value(format!(
                "{}: its lift wall is not across local x",
                names.path
            )));
        }
        let raised = |p: geom::Vec3, by: f64| [p.x, p.y, stop.z + by];
        let turned = stop.turn.is_turned();
        let pivot = stop.turn.pivot;
        Ok(Self {
            floor: names.floor.to_owned(),
            wall: names.wall.map(str::to_owned),
            role: names.role.map(str::to_owned),
            storey: names.storey,
            path: names.path.to_owned(),
            z: stop.z,
            face_x: stop.face.x,
            inward: stop.inward.x.signum(),
            door1_y: stop.door1.y,
            pitch: stop.pitch,
            doors: u32::try_from(stop.doors).map_err(|_| RunError::Value(format!("{}: doors", names.path)))?,
            depth: stop.depth,
            bay_width: stop.bay_width,
            panel_d: stop.panel_d,
            call_panel: raised(stop.call_panel, heights.call_panel),
            directory: raised(stop.directory, heights.directory),
            teleport: raised(stop.teleport, 0.0),
            turn: turned.then_some(stop.turn.deg),
            pivot: turned.then_some([pivot.x, pivot.y]),
        })
    }
}

/// Checks that every bank's rows (one `wall`, `None` the tower's own bank) carry one turn and pivot, or none:
/// `LiftTowerRows` lays one bank on one wall, so a bank in mixed frames would be refused at server start.
pub fn check_banks(lifts: &[LiftFact]) -> Result<()> {
    for (i, a) in lifts.iter().enumerate() {
        if let Some(b) = lifts[..i].iter().find(|b| b.wall == a.wall)
            && (a.turn != b.turn || a.pivot != b.pivot)
        {
            return Err(RunError::Value(format!(
                "{} and {}: one bank in two frames (turn {:?} and {:?}, pivot {:?} and {:?})",
                b.path, a.path, b.turn, a.turn, b.pivot, a.pivot
            )));
        }
    }
    Ok(())
}
