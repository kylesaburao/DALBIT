//! The plans the binary enumerates for each layer's `register_*` ([`super`]): the keys of a layer's nodes and the
//! keep-out tiles and reads it found in the outputs of the layers before.

use graph::{NodeId, SourceId};
use seoul_core::facts::tower_key::TowerKey;

/// Layer 1: the page peers and the source items the plan reads.
#[derive(Clone, Debug, Default)]
pub struct InterfacePlan {
    /// The page peers the openings read (Below's and the Towers').
    pub pages: Vec<SourceId>,
    /// The Kit fields and archive objects the plan reads.
    pub consts: Vec<SourceId>,
}

/// Layer 2: the towers, mouths and the wall's keys.
#[derive(Clone, Debug, Default)]
pub struct PrimaryPlan {
    /// The towers, in the shell's seat order.
    pub towers: Vec<TowerKey>,
    /// The forked mouths' keys.
    pub mouths: Vec<String>,
    /// The drum facets (the ring beam's).
    pub facets: Vec<u32>,
    /// The built outer piers.
    pub piers: Vec<u32>,
    /// The joint beams.
    pub joint_beams: Vec<u32>,
    /// The facets the arch beam crosses.
    pub arch_facets: Vec<u32>,
    /// The fork saddles.
    pub saddles: Vec<u32>,
    /// The well heads.
    pub well_heads: Vec<u32>,
    /// The riser trims.
    pub riser_trims: Vec<u32>,
    /// The Kit fields and archive objects the layer reads.
    pub consts: Vec<SourceId>,
}

/// A forked mouth in layer 3: its towers and its members' reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MouthSpec {
    /// The mouth's key.
    pub mouth: String,
    /// Its two towers.
    pub towers: [TowerKey; 2],
    /// The feet and shoes its branches join.
    pub ends: Vec<NodeId>,
    /// The keep-out tiles its branches clear.
    pub branch_tiles: Vec<NodeId>,
    /// The keep-out tiles its tie clears.
    pub tie_tiles: Vec<NodeId>,
}

/// A numbered fork part of a mouth, with the keep-out tiles it clears.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MouthPart {
    /// The part's number.
    pub n: u32,
    /// Its mouth's key.
    pub mouth: String,
    /// The keep-out tiles it clears.
    pub tiles: Vec<NodeId>,
}

/// Layer 3: the fork members.
#[derive(Clone, Debug, Default)]
pub struct TablesPlan {
    /// The forked mouths.
    pub mouths: Vec<MouthSpec>,
    /// The feet.
    pub feet: Vec<MouthPart>,
    /// The top shoes.
    pub shoes: Vec<MouthPart>,
    /// The crossings' nodes (their tiles unread).
    pub nodes: Vec<MouthPart>,
    /// The Kit fields the layer reads.
    pub consts: Vec<SourceId>,
}

/// A keyed fill node with the keep-out tiles it clears.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Keyed<K> {
    /// The key.
    pub key: K,
    /// The keep-out tiles it clears.
    pub tiles: Vec<NodeId>,
}

/// A fork glass cell.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GlassSpec {
    /// Its mouth's key.
    pub mouth: String,
    /// The cell.
    pub cell: u32,
    /// The keep-out tiles it clears.
    pub tiles: Vec<NodeId>,
}

/// Layer 4: the fills, keyed from the earlier layers' outputs.
#[derive(Clone, Debug, Default)]
pub struct FillPlan {
    /// The drum bays.
    pub drum_bays: Vec<Keyed<u32>>,
    /// The end screens.
    pub end_screens: Vec<Keyed<u32>>,
    /// The kept columns.
    pub columns: Vec<Keyed<String>>,
    /// The base facets.
    pub wall_bases: Vec<Keyed<u32>>,
    /// The base cores.
    pub wall_base_cores: Vec<Keyed<u32>>,
    /// The audience slab's sectors.
    pub floor_audience: Vec<Keyed<u32>>,
    /// The floor ring's facets.
    pub floor_rings: Vec<Keyed<u32>>,
    /// The runner's tiles.
    pub floor_runner: Vec<NodeId>,
    /// The inlays.
    pub inlays: Vec<Keyed<String>>,
    /// The entrances.
    pub entrances: Vec<Keyed<String>>,
    /// The lobby ceiling's tiles.
    pub lobby: Vec<NodeId>,
    /// The DJ sets.
    pub dj_sets: Vec<u32>,
    /// The louvre facets.
    pub louvres: Vec<Keyed<u32>>,
    /// The band facets.
    pub bands: Vec<Keyed<u32>>,
    /// The pane facets.
    pub panes: Vec<Keyed<u32>>,
    /// The standing inner piers' tiles.
    pub innerwall_piers: Vec<NodeId>,
    /// The inner wall's sectors.
    pub innerwalls: Vec<Keyed<u32>>,
    /// The inner piers.
    pub inner_piers: Vec<u32>,
    /// The fork glass cells.
    pub glass: Vec<GlassSpec>,
    /// The Kit fields and archive objects the layer reads.
    pub consts: Vec<SourceId>,
}

/// A wall line run and the nodes whose strips it gathers.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct WallLineSpec {
    /// The role.
    pub role: String,
    /// The run's number.
    pub n: u32,
    /// The strips' nodes.
    pub strips: Vec<NodeId>,
}

/// Layer 5: the show runs.
#[derive(Clone, Debug, Default)]
pub struct ShowPlan {
    /// The wall line runs.
    pub wall_lines: Vec<WallLineSpec>,
    /// The fork line nodes.
    pub fork_lines: Vec<NodeId>,
    /// The source items the runs read.
    pub consts: Vec<SourceId>,
}

/// One element's check.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ElementCheck {
    /// The check (its id after `stadium.`).
    pub check: String,
    /// The element.
    pub element: NodeId,
    /// What else it reads.
    pub reads: Vec<NodeId>,
}

/// A whole-section check.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MainCheck {
    /// The check.
    pub check: String,
    /// What it reads.
    pub reads: Vec<NodeId>,
}

/// Layer 6: the checks.
#[derive(Clone, Debug, Default)]
pub struct CheckPlan {
    /// The per-element checks.
    pub element_checks: Vec<ElementCheck>,
    /// The whole-section checks.
    pub main_checks: Vec<MainCheck>,
}
