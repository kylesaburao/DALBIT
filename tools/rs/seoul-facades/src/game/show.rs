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
//!   boxes bottom up, each box cut by length (towerfix2's `chamfer_nodes`): a box longer than [`chamfer_sample`]
//!   (`CHAMFER_SAMPLE`, the band eave's curve segment, as an eave line has one sample a segment) is
//!   `ceil(length / CHAMFER_SAMPLE)` equal strips bottom up ([`crate::lower::boxes::parts`]).
//!
//! A run's parts are the lowered line pieces themselves, made by the lowering's own functions
//! ([`crate::lower::boxes::parts`] after [`crate::lower::boxes::merge`], and [`crate::lower::ring::segment`]), so they
//! are the parts `lower` writes for those tags: the show adds no part. Each strip (an eave segment, or one part of a
//! cut chamfer box) is one sample: every part the strip lowers to carries its sample (ShowSample) and its run's id
//! (ShowDomain). [`show_sampled`] cuts the chamfer boxes at the [`ShowKit`]'s sample, and `lower_sampled` cuts them the
//! same at [`ShowKit::chamfer_cut`]; [`show`] cuts none, as `lower` doesn't. The other `line` pieces stay steady: plain
//! rows in no run, a steady box one part.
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

use seoul_core::facts::stone::FaceKit;
use seoul_towerkit::values::{BAND_LIFT_RUN, EAVE_SEGS, KIT_TABLE};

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
/// The Kit values [`chamfer_sample`] reads, `Kit.SeoulTowerKit.BAND_LIFT_RUN` and `EAVE_SEGS`, whose fingerprints key
/// what the chamfer runs cut.
pub const CHAMFER_SAMPLE_PATHS: [[&str; 2]; 2] = [[KIT_TABLE, BAND_LIFT_RUN], [KIT_TABLE, EAVE_SEGS]];

/// `seoul_towerkit_show.py`'s `CHAMFER_SAMPLE`: a chamfer line's longest strip in studs, the band eave's curve segment
/// (`BAND_LIFT_RUN / EAVE_SEGS`).
pub fn chamfer_sample(kit: &FaceKit) -> f64 {
    kit.band_lift_run / f64::from(kit.eave_segs)
}

/// The show's Kit values: the roles switched on and the chamfer lines' sample length.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ShowKit<'a> {
    /// The roles Kit switches on (`SHOW_EAVE_ON`, `SHOW_CHAMFER_ON`).
    pub roles: &'a [ShowRole],
    /// [`chamfer_sample`], studs.
    pub chamfer_sample: f64,
}

impl ShowKit<'_> {
    /// The length the lowering cuts the chamfer lines at (`lower_sampled`'s `chamfer_sample`): the sample while the
    /// chamfer role plays, else none (a steady line is one part).
    pub fn chamfer_cut(&self) -> Option<f64> {
        self.roles.contains(&ShowRole::Chamfer).then_some(self.chamfer_sample)
    }
}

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
    /// Whether its strips close on themselves (a whole ring); a chamfer line and a ring an open run breaks don't.
    pub closed: bool,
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

/// The tower's show runs from its boxes (`t`) and primitive records (`prims`), placed by `place`, each chamfer box one
/// strip (as `lower` writes it). `roles` are the roles Kit switches on (`SHOW_EAVE_ON`, `SHOW_CHAMFER_ON`): a role
/// that is off makes no run, and its lines stay steady. Errors are the lowering's, and a ring of fewer than
/// [`RING_MIN`] strips.
pub fn show(t: &Tower, prims: &[Prim], place: &Placement, roles: &[ShowRole]) -> Result<ShowOut> {
    runs_of(t, prims, place, roles, None)
}

/// [`show`] with the chamfer boxes cut by length at `kit`'s sample (the module doc), as `lower_sampled` writes them at
/// [`ShowKit::chamfer_cut`].
pub fn show_sampled(t: &Tower, prims: &[Prim], place: &Placement, kit: &ShowKit<'_>) -> Result<ShowOut> {
    runs_of(t, prims, place, kit.roles, kit.chamfer_cut())
}

/// The runs of `roles`, the chamfer boxes cut at `chamfer_cut` when given.
fn runs_of(
    t: &Tower,
    prims: &[Prim],
    place: &Placement,
    roles: &[ShowRole],
    chamfer_cut: Option<f64>,
) -> Result<ShowOut> {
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
            ShowRole::Chamfer => runs::chamfer_lines(t, place, chamfer_cut)?,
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
