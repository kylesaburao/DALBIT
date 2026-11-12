//! The show-run facts both show sections write (`seoul_show_runs.py`): [`ArchDomain`] (an `ArchDomains` row,
//! `DOMAIN_FIELDS`, `seoul_show_runs.py:83`) with [`stadium_domain`] (`seoul_show_runs.py:193`), and [`ShowRun`] (a
//! `Show.Runs` row, `{Model, Run}`, `seoul_show_runs.py:155-156`). Stadium's show runs (ST15) and Production's
//! client (PR6) use them.

use serde::{Deserialize, Serialize};

use crate::consts::show_runs::{DOMAIN_DIRECTION, DOMAIN_ORIGIN, STADIUM_GROUP, STADIUM_RADIUS, TOPOLOGY_PATH};
use crate::element::ElementId;

/// One `ArchDomains` row (b3's `RoomTypes.ArchDomain`), fields in `DOMAIN_FIELDS`' order.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ArchDomain {
    /// The run id.
    pub id: String,
    /// Its group: a rig run's sector (`sector.<n>`), a tower's key or [`STADIUM_GROUP`].
    pub group: String,
    /// Its topology ([`TOPOLOGY_PATH`] or `consts::show_runs::TOPOLOGY_RING`).
    pub topology: String,
    /// Its samples.
    pub sample_count: u32,
    /// u of sample 1 ([`DOMAIN_ORIGIN`]).
    pub origin: u32,
    /// u's direction with the sample number ([`DOMAIN_DIRECTION`]).
    pub direction: u32,
    /// Its radius, a share of the venue's widest run, in (0, 1].
    pub radius: f64,
}

/// A stadium run's domain row: its id, [`STADIUM_GROUP`], a [`TOPOLOGY_PATH`] of `sample_count` samples, radius
/// [`STADIUM_RADIUS`] (`stadium_domain`).
#[must_use]
pub fn stadium_domain(run_id: &str, sample_count: u32) -> ArchDomain {
    ArchDomain {
        id: run_id.to_owned(),
        group: STADIUM_GROUP.to_owned(),
        topology: TOPOLOGY_PATH.to_owned(),
        sample_count,
        origin: DOMAIN_ORIGIN,
        direction: DOMAIN_DIRECTION,
        radius: STADIUM_RADIUS,
    }
}

/// A run's model: the element that declares it and its name there. Models are element-local, so the page writer
/// resolves this to the model's `Models` index, which is what the page's `Model` carries.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct RunModel {
    /// The run's element.
    pub element: ElementId,
    /// The model's name in that element.
    pub name: String,
}

/// One `Show.Runs` row: the run's model and its id.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct ShowRun {
    /// The run's model.
    pub model: RunModel,
    /// The run id.
    pub run: String,
}
