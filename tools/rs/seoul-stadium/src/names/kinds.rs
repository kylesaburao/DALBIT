//! The Stadium's node kinds (`docs/detail-notes/62/rust-production-stadium.md` section 5), one table: each kind's id
//! segment, the layer its nodes run in and its key pattern. Node ids are `seoul.stadium.<kind>.<key>`;
//! [`crate::names::ids`] builds them.

/// The layers, in run order (design section 5's Layer column; one graph per layer, the same names in every section
/// crate). A node's input from an earlier layer enters its graph as a source item of the same id text.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Layer {
    /// Layer 1: the interfaces and the plan.
    Interface,
    /// Layer 2: the primaries, their keep-outs and the exported facts.
    Primary,
    /// Layer 3: the show tables and the fork members' plan.
    Tables,
    /// Layer 4: the fills.
    Fill,
    /// Layer 5: the show runs.
    Show,
    /// Layer 6: the checks.
    Check,
}

/// `stadium.joints.all` (the existing node, `crate::nodes`).
pub const JOINTS: &str = "joints";
/// `stadium.spans.main`.
pub const SPANS: &str = "spans";
/// `stadium.screens.main`.
pub const SCREENS: &str = "screens";
/// `stadium.wall_grid.main`.
pub const WALL_GRID: &str = "wall_grid";
/// `stadium.drum_plan.main`.
pub const DRUM_PLAN: &str = "drum_plan";
/// `stadium.openings.main`.
pub const OPENINGS: &str = "openings";
/// `stadium.omitted.main`.
pub const OMITTED: &str = "omitted";
/// `stadium.entrance_specs.main`.
pub const ENTRANCE_SPECS: &str = "entrance_specs";
/// `stadium.drum_wall.main`.
pub const DRUM_WALL: &str = "drum_wall";
/// `stadium.fork_beam.<AB>`.
pub const FORK_BEAM: &str = "fork_beam";
/// `stadium.fork_bearings.all`.
pub const FORK_BEARINGS: &str = "fork_bearings";
/// `stadium.joint.<T>`.
pub const JOINT: &str = "joint";
/// `stadium.joint_band.<T>`.
pub const JOINT_BAND: &str = "joint_band";
/// `stadium.wall_ring.k<k:03>`.
pub const WALL_RING: &str = "wall_ring";
/// `stadium.wall_pier.<n:03>`.
pub const WALL_PIER: &str = "wall_pier";
/// `stadium.wall_joint_beam.<n>`.
pub const WALL_JOINT_BEAM: &str = "wall_joint_beam";
/// `stadium.wall_arch.k<k:03>`.
pub const WALL_ARCH: &str = "wall_arch";
/// `stadium.wall_fork_saddle.<n:03>`.
pub const WALL_FORK_SADDLE: &str = "wall_fork_saddle";
/// `stadium.well_head.<n>`.
pub const WELL_HEAD: &str = "well_head";
/// `stadium.riser_trim.<n>`.
pub const RISER_TRIM: &str = "riser_trim";
/// `stadium.dj_sets.main`.
pub const DJ_SETS: &str = "dj_sets";
/// `stadium.stage.main`.
pub const STAGE: &str = "stage";
/// `stadium.interfaces.main`.
pub const INTERFACES: &str = "interfaces";
/// `stadium.fork_lattice.<AB>`.
pub const FORK_LATTICE: &str = "fork_lattice";
/// `stadium.fork_foot.<n:03>`.
pub const FORK_FOOT: &str = "fork_foot";
/// `stadium.fork_shoe.<k:03>`.
pub const FORK_SHOE: &str = "fork_shoe";
/// `stadium.fork_tie_land.<AB>`.
pub const FORK_TIE_LAND: &str = "fork_tie_land";
/// `stadium.fork_face_cuts.all`.
pub const FORK_FACE_CUTS: &str = "fork_face_cuts";
/// `stadium.fork_branches.<AB>`.
pub const FORK_BRANCHES: &str = "fork_branches";
/// `stadium.fork_node.<k:03>`.
pub const FORK_NODE: &str = "fork_node";
/// `stadium.fork_tie.<AB>`.
pub const FORK_TIE: &str = "fork_tie";
/// `stadium.fork_lines.<AB>.<Ccw|Cw>`.
pub const FORK_LINES: &str = "fork_lines";
/// `stadium.drum_bay.k<k:03>`.
pub const DRUM_BAY: &str = "drum_bay";
/// `stadium.end_screen.<n>`.
pub const END_SCREEN: &str = "end_screen";
/// `stadium.column.<id>`.
pub const COLUMN: &str = "column";
/// `stadium.wall_base.k<k:03>`.
pub const WALL_BASE: &str = "wall_base";
/// `stadium.wall_base_core.<j>`.
pub const WALL_BASE_CORE: &str = "wall_base_core";
/// `stadium.floor_audience.s<k>`.
pub const FLOOR_AUDIENCE: &str = "floor_audience";
/// `stadium.floor_ring.k<k:03>`.
pub const FLOOR_RING: &str = "floor_ring";
/// `stadium.floor_runner.main`.
pub const FLOOR_RUNNER: &str = "floor_runner";
/// `stadium.floor_inlay.<bands|joints|lines|slot>`.
pub const FLOOR_INLAY: &str = "floor_inlay";
/// `stadium.entrance.<Key>`.
pub const ENTRANCE: &str = "entrance";
/// `stadium.lobby_ceiling.main`.
pub const LOBBY_CEILING: &str = "lobby_ceiling";
/// `stadium.dj_set.<n>`.
pub const DJ_SET: &str = "dj_set";
/// `stadium.wall_louvre.k<k:03>`.
pub const WALL_LOUVRE: &str = "wall_louvre";
/// `stadium.wall_band.k<k:03>`.
pub const WALL_BAND: &str = "wall_band";
/// `stadium.wall_pane.k<k:03>`.
pub const WALL_PANE: &str = "wall_pane";
/// `stadium.innerwall_piers.main`.
pub const INNERWALL_PIERS: &str = "innerwall_piers";
/// `stadium.innerwall.s<n>`.
pub const INNERWALL: &str = "innerwall";
/// `stadium.inner_pier.<n:03>`.
pub const INNER_PIER: &str = "inner_pier";
/// `stadium.fork_glass.<AB>.<cell>`.
pub const FORK_GLASS: &str = "fork_glass";
/// `stadium.wall_line.<role>.<n>`.
pub const WALL_LINE: &str = "wall_line";
/// `stadium.fork_runs.main`.
pub const FORK_RUNS: &str = "fork_runs";
/// `stadium.check.<id>.<element>` and `stadium.check.<id>.main`.
pub const CHECK: &str = "check";

/// One kind: its id segment, layer and key pattern (as design section 5 writes it).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Kind {
    /// The id segment.
    pub name: &'static str,
    /// The layer its nodes run in.
    pub layer: Layer,
    /// The key pattern.
    pub key: &'static str,
}

const fn kind(name: &'static str, layer: Layer, key: &'static str) -> Kind {
    Kind { name, layer, key }
}

/// Every Stadium kind, in section 5's order.
pub const KINDS: [Kind; 54] = [
    kind(JOINTS, Layer::Interface, "all"),
    kind(SPANS, Layer::Interface, "main"),
    kind(SCREENS, Layer::Interface, "main"),
    kind(WALL_GRID, Layer::Interface, "main"),
    kind(DRUM_PLAN, Layer::Interface, "main"),
    kind(OPENINGS, Layer::Interface, "main"),
    kind(OMITTED, Layer::Interface, "main"),
    kind(ENTRANCE_SPECS, Layer::Interface, "main"),
    kind(DRUM_WALL, Layer::Primary, "main"),
    kind(FORK_BEAM, Layer::Primary, "<AB>"),
    kind(FORK_BEARINGS, Layer::Primary, "all"),
    kind(JOINT, Layer::Primary, "<T>"),
    kind(JOINT_BAND, Layer::Primary, "<T>"),
    kind(WALL_RING, Layer::Primary, "k<k:03>"),
    kind(WALL_PIER, Layer::Primary, "<n:03>"),
    kind(WALL_JOINT_BEAM, Layer::Primary, "<n>"),
    kind(WALL_ARCH, Layer::Primary, "k<k:03>"),
    kind(WALL_FORK_SADDLE, Layer::Primary, "<n:03>"),
    kind(WELL_HEAD, Layer::Primary, "<n>"),
    kind(RISER_TRIM, Layer::Primary, "<n>"),
    kind(STAGE, Layer::Primary, "main"),
    kind(DJ_SETS, Layer::Primary, "main"),
    kind(INTERFACES, Layer::Primary, "main"),
    kind(FORK_LATTICE, Layer::Tables, "<AB>"),
    kind(FORK_FOOT, Layer::Tables, "<n:03>"),
    kind(FORK_SHOE, Layer::Tables, "<k:03>"),
    kind(FORK_TIE_LAND, Layer::Tables, "<AB>"),
    kind(FORK_FACE_CUTS, Layer::Tables, "all"),
    kind(FORK_BRANCHES, Layer::Tables, "<AB>"),
    kind(FORK_NODE, Layer::Tables, "<k:03>"),
    kind(FORK_TIE, Layer::Tables, "<AB>"),
    kind(FORK_LINES, Layer::Tables, "<AB>.<Ccw|Cw>"),
    kind(DRUM_BAY, Layer::Fill, "k<k:03>"),
    kind(END_SCREEN, Layer::Fill, "<n>"),
    kind(COLUMN, Layer::Fill, "<id>"),
    kind(WALL_BASE, Layer::Fill, "k<k:03>"),
    kind(WALL_BASE_CORE, Layer::Fill, "<j>"),
    kind(FLOOR_AUDIENCE, Layer::Fill, "s<k>"),
    kind(FLOOR_RING, Layer::Fill, "k<k:03>"),
    kind(FLOOR_RUNNER, Layer::Fill, "main"),
    kind(FLOOR_INLAY, Layer::Fill, "<bands|joints|lines|slot>"),
    kind(ENTRANCE, Layer::Fill, "<Key>"),
    kind(LOBBY_CEILING, Layer::Fill, "main"),
    kind(DJ_SET, Layer::Fill, "<n>"),
    kind(WALL_LOUVRE, Layer::Fill, "k<k:03>"),
    kind(WALL_BAND, Layer::Fill, "k<k:03>"),
    kind(WALL_PANE, Layer::Fill, "k<k:03>"),
    kind(INNERWALL_PIERS, Layer::Fill, "main"),
    kind(INNERWALL, Layer::Fill, "s<n>"),
    kind(INNER_PIER, Layer::Fill, "<n:03>"),
    kind(FORK_GLASS, Layer::Fill, "<AB>.<cell>"),
    kind(WALL_LINE, Layer::Show, "<role>.<n>"),
    kind(FORK_RUNS, Layer::Show, "main"),
    kind(CHECK, Layer::Check, "<id>.<element> | <id>.main"),
];

/// The kind named `name`.
#[must_use]
pub fn kind_of(name: &str) -> Option<&'static Kind> {
    KINDS.iter().find(|k| k.name == name)
}
