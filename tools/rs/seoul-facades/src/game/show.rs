//! L8: the study's light lines as the Hanmadang show's runs (the plan's section 6 item 8; brief 60 item 14: "thin
//! cool-white lines on the eave corners and the tower chamfers play with the show; the warm lines under the bands, the
//! lattice screens and the seals stay steady").
//!
//! [`show`] picks the study's `line` pieces that play ([`play`]) and makes each line one run, as today's tower kit does
//! (`studio/context/seoul_towerkit_show.py`, `seoul_show_runs.py`):
//!
//! - **eave lines** ([`ShowRole::Eave`], topology ring): the lip ring over an eave, one run per `ring` call. Its strips
//!   are the ring's segments, counter-clockwise in plan; a closed ring starts at the segment whose start lies nearest
//!   counter-clockwise of the study's +x, and a ring an open run breaks (the collar's stadium bay) starts after the
//!   break;
//! - **chamfer lines** ([`ShowRole::Chamfer`], topology path): the light lines up the chamfers, one run per line at one
//!   plan position (the boxes of one site there): a GUST line through its block's tiers, a NEEDLE line on one course,
//!   a SKY GATE line on one segment, or on two where a leg keeps the chamfer of the segment below; its strips the
//!   boxes bottom up.
//!
//! A run's parts are the lowered line pieces themselves, made by the lowering's own functions
//! ([`crate::lower::boxes::solid`] after [`crate::lower::boxes::merge`], and [`crate::lower::ring::segment`]), so they
//! are the parts `lower` writes for those tags: the show adds no part. Each strip (one study piece) is one sample:
//! every part the strip lowers to carries its sample (ShowSample) and its run's id (ShowDomain). The other `line`
//! pieces stay steady: plain rows in no run.
//!
//! Each run is its own element, `towers.<Tower>.show.<role>.<n>` ([`ShowRun::element`], `n` its run id's number), with
//! its own Model, as today's pages give each run one: the element map moves the played pieces from their facade
//! elements to their run's ([`crate::game::elements::ElementMap::assign_runs`]), so `lower` writes their parts there.
//!
//! Run ids are `house.<TowerKey>.<role>.NNN`, NNN from 001 per role, in today's order ([`order`]): eave runs, then
//! chamfer runs; within a role, closed rings bottom up (ties by their centroid's bearing), then open lines by their
//! first node's bearing counter-clockwise from the study's +x (ties bottom up). Each run has one [`ArchDomain`] and one
//! [`ShowRunRow`] in [`ShowTable`], in run order, in today's shapes (`SeoulPlanTowers.luau`'s `ArchDomains` and
//! `Show`); a row's `Model` is its run's element, which the page writer resolves to that element's Models row.

mod order;
pub mod play;
mod runs;

use crate::Result;
use crate::lower::Placement;
use crate::lower::solid::Solid;
pub use crate::names::ShowRole;
use crate::names::{ElementId, named_enum};
use crate::study::{PieceTag, Prim, Tower};

pub use play::{play_of_box, play_of_ring};

/// A run id's prefix: a house-added object's (`seoul_show_runs.py`'s `HOUSE`).
pub const HOUSE: &str = "house";
/// The separator between a run id's parts (`seoul_show_runs.py`'s `ID_SEP`).
pub const ID_SEP: &str = ".";
/// The digits of a run's number within its tower and role (`seoul_show_runs.py`'s `NUMBER`, `%03d`).
pub const NUMBER_DIGITS: usize = 3;
/// A run's first number (`seoul_show_runs.py`'s `NUMBER_MIN`).
pub const NUMBER_MIN: u32 = 1;
/// A domain's `origin`: u of sample 1 (`seoul_show_runs.py`'s `DOMAIN_ORIGIN`).
pub const DOMAIN_ORIGIN: u32 = 0;
/// A domain's `direction`: u rises with the sample number (`seoul_show_runs.py`'s `DOMAIN_DIRECTION`).
pub const DOMAIN_DIRECTION: u32 = 1;
/// Every tower run's radius share (`seoul_show_runs.py`'s `TOWER_RADIUS`).
pub const TOWER_RADIUS: f64 = 1.0;
/// The fewest strips a ring run takes (`seoul_towerkit_show.py`'s `RING_MIN`: a ring of three nodes).
pub const RING_MIN: usize = 3;

named_enum! {
    /// A run's domain topology (`seoul_show_runs.py`'s `TOPOLOGIES`).
    pub enum Topology {
        /// An open line, u from its first sample to its last.
        Path => "path",
        /// A closed loop.
        Ring => "ring",
    }
}

impl ShowRole {
    /// The role's run topology (`seoul_towers_kit.py`'s `KIT_TOPOLOGY`).
    pub const fn topology(self) -> Topology {
        match self {
            Self::Eave => Topology::Ring,
            Self::Chamfer => Topology::Path,
        }
    }
}

/// One part of a run: the lowered part `part` of the piece `tag` (its index among the parts the lowering makes of that
/// piece, in the lowering's order), with its ShowDomain and ShowSample.
#[derive(Clone, Debug, PartialEq)]
pub struct ShowPart {
    /// The study piece it lowers.
    pub tag: PieceTag,
    /// Its index among the piece's lowered parts.
    pub part: usize,
    /// ShowDomain: the run's id.
    pub domain: String,
    /// ShowSample: its strip's place in the run, from 1.
    pub sample: u32,
    /// The part in plan space, as the lowering makes it.
    pub solid: Solid,
}

/// One run: its id, element, role and topology, and its parts in sample order.
#[derive(Clone, Debug, PartialEq)]
pub struct ShowRun {
    /// `house.<TowerKey>.<role>.NNN`.
    pub id: String,
    /// Its element, `towers.<TowerKey>.show.<role>.<n>`, `n` the id's number.
    pub element: ElementId,
    /// The role.
    pub role: ShowRole,
    /// The role's topology.
    pub topology: Topology,
    /// Its strips: the samples are 1 to this.
    pub sample_count: u32,
    /// The parts, strip by strip.
    pub parts: Vec<ShowPart>,
}

/// One `ArchDomains` row (`seoul_show_runs.py`'s `DOMAIN_FIELDS`).
#[derive(Clone, Debug, PartialEq)]
pub struct ArchDomain {
    /// The run id.
    pub id: String,
    /// The tower's key.
    pub group: &'static str,
    /// The topology.
    pub topology: Topology,
    /// The run's samples.
    pub sample_count: u32,
    /// [`DOMAIN_ORIGIN`].
    pub origin: u32,
    /// [`DOMAIN_DIRECTION`].
    pub direction: u32,
    /// [`TOWER_RADIUS`].
    pub radius: f64,
}

/// One `Show.Runs` row: the run's model and its id. The model is the run element's Model (named by the run id, as
/// today's run models are); the page writer resolves it to that Model's `Models` index.
#[derive(Clone, Debug, PartialEq)]
pub struct ShowRunRow {
    /// The run's element, whose Model the row names.
    pub model: ElementId,
    /// The run id.
    pub run: String,
}

/// The `Show` table, `{ Venue, Runs }`.
#[derive(Clone, Debug, PartialEq)]
pub struct ShowTable {
    /// The venue (`seoul_core`'s `VENUE_ID`).
    pub venue: &'static str,
    /// One row per run, in run order.
    pub runs: Vec<ShowRunRow>,
}

/// One tower's show lines.
#[derive(Clone, Debug, PartialEq)]
pub struct ShowOut {
    /// The runs: eave runs, then chamfer runs, each role by its number.
    pub runs: Vec<ShowRun>,
    /// The `Show` table.
    pub show: ShowTable,
    /// The `ArchDomains` rows, in run order.
    pub arch_domains: Vec<ArchDomain>,
}

/// The tower's show runs from its boxes (`t`) and primitive records (`prims`), placed by `place`. `roles` are the roles
/// Kit switches on (`SHOW_EAVE_ON`, `SHOW_CHAMFER_ON`): a role that is off makes no run, and its lines stay steady.
/// Errors are the lowering's, and a ring of fewer than [`RING_MIN`] strips.
pub fn show(t: &Tower, prims: &[Prim], place: &Placement, roles: &[ShowRole]) -> Result<ShowOut> {
    let tower = place.tower.key();
    let mut out = ShowOut {
        runs: Vec::new(),
        show: ShowTable {
            venue: seoul_core::rows::names::VENUE_ID,
            runs: Vec::new(),
        },
        arch_domains: Vec::new(),
    };
    for role in ShowRole::ALL.iter().copied().filter(|r| roles.contains(r)) {
        let lines = match role {
            ShowRole::Eave => runs::eave_lines(prims, place)?,
            ShowRole::Chamfer => runs::chamfer_lines(t, place)?,
        };
        for (n, line) in order::numbered(lines, place).into_iter().enumerate() {
            let number = NUMBER_MIN.saturating_add(runs::count(n));
            let id = run_id(tower, role, number);
            let element = ElementId::show_run(place.tower, role, number);
            let run = line.into_run(role, id.clone(), element);
            out.arch_domains.push(ArchDomain {
                id: id.clone(),
                group: tower,
                topology: run.topology,
                sample_count: run.sample_count,
                origin: DOMAIN_ORIGIN,
                direction: DOMAIN_DIRECTION,
                radius: TOWER_RADIUS,
            });
            out.show.runs.push(ShowRunRow {
                model: element,
                run: id,
            });
            out.runs.push(run);
        }
    }
    Ok(out)
}

/// `house.<tower>.<role>.NNN`.
pub fn run_id(tower: &str, role: ShowRole, number: u32) -> String {
    let sep = ID_SEP;
    format!(
        "{HOUSE}{sep}{tower}{sep}{role}{sep}{number:0width$}",
        width = NUMBER_DIGITS
    )
}
