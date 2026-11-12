//! The Shell (the roof's surface S, its plan outline and its return) as data: `seoul_roof_geom.Shell`'s state after
//! construction, which `seoul-roofshell` builds (`build_shell`) and evaluates (`ShellEval`). Plan studs, x east, y
//! north; bearings in radians counter-clockwise from plan +x about `root`. Every value is the f64 the Python keeps
//! mid-geometry (no lattice rounding): S is numeric and its readers place parts from it.

use geom::Vec2;
use serde::{Deserialize, Serialize};

use crate::facts::rig::MemberFace;
use crate::facts::section::MemberSection;
use crate::facts::tower_key::TowerKey;
use crate::facts::truss::Truss;

/// What made a tower edge chain's vertex (design decision 2's tags).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub enum ChainSource {
    /// A corner of a bridged band outline offset by SLOT_W.
    Outline {
        /// The outline's index.
        r#loop: usize,
        /// The outline's side the offset corner follows.
        edge: usize,
    },
    /// A chord of the circumscribed arc round a member's keep-off corner (BEAM_GAP).
    MemberArc {
        /// The member's index in the seat's `members`.
        member: usize,
    },
    /// A point where two offset boundaries meet (a bridge between them).
    Bridge,
}

/// A tower edge chain's vertex with its source.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ChainVertex {
    /// The plan point.
    pub p: Vec2,
    /// What made it.
    pub source: ChainSource,
}

/// A tower's seat (`seoul_roof_geom.Seat` with the seat node's facts): the Shell reads `key`, `truss.angle` (the spine
/// bearing), `deck_z`, `face`, `edge` and `members`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Seat {
    /// The tower.
    pub key: TowerKey,
    /// The tower's truss; its angle is the spine's plan bearing.
    pub truss: Truss,
    /// The spine's section.
    pub spine_section: MemberSection,
    /// The spine's spring on the face (plan).
    pub spring: Vec2,
    /// The spring's centre height.
    pub spring_z: f64,
    /// S along the tower edge.
    pub deck_z: f64,
    /// The drum-side face, a plan chain counter-clockwise about the root over the face's span.
    pub face: Vec<Vec2>,
    /// The tower edge chain over the same rays, from its clockwise end.
    pub edge: Vec<ChainVertex>,
    /// The exposed members standing in the roof's band (a return lands on one).
    pub members: Vec<MemberFace>,
}

/// The Shell's parameters (`seoul_roof_geom.Params`, as `seoul_roof._params` resolves them).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct ShellParams {
    /// S at the root.
    pub centre_z: f64,
    /// S at each mouth's middle.
    pub mouth_crown_z: f64,
    /// The mouths' plan radius at their middles.
    pub mouth_r: f64,
    /// S's exponent.
    pub crown_power: f64,
    /// The mouth arch's power.
    pub arch_power: f64,
    /// The arch's offset under the power (a finite slope at the springs).
    pub arch_ease: f64,
    /// The smoothing window's widest half-width (radians).
    pub smooth_max: f64,
    /// The K table's steps per turn.
    pub smooth_grid: usize,
    /// The central-difference step of the normal (studs).
    pub normal_step: f64,
    /// The rib foci's distance behind the spine springs.
    pub focus_back: f64,
    /// The rib pitch.
    pub rib_pitch: f64,
    /// The fan's reference distance.
    pub fan_ref: f64,
    /// The most ribs per family.
    pub fan_max: usize,
    /// The outline window's reach in from the outline (studs of arc at most); 0 turns it off.
    pub outline_band: f64,
    /// The outline window's half-width in arc per stud in from the outline.
    pub outline_slope: f64,
    /// The arrival axis (plan radians): its mouth is mirrored and has a return.
    pub arrival_axis: Option<f64>,
    /// The tower edge's gap off an exposed member's face the return lands on.
    pub landing_gap: Option<f64>,
    /// How far the return's end stands off the arrival face (the shoe's depth).
    pub landing_depth: Option<f64>,
    /// The return beam's width.
    pub landing_width: Option<f64>,
    /// The return shoe's lip round the cut.
    pub landing_margin: Option<f64>,
}

/// A tower edge as the Shell holds it: its chain from its clockwise end, that end's bearing and its span.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ShellEdge {
    /// The chain's points (the seat's edge, or J then the seat's edge from `cut`).
    pub chain: Vec<Vec2>,
    /// The clockwise end's bearing (wrapped).
    pub a0: f64,
    /// How far counter-clockwise the other end lies.
    pub span: f64,
    /// For the edge a return lands on, the index into the seat's edge its chain continues from after J (J lies on
    /// the seat edge's chord ending there); None for an uncut edge.
    pub cut: Option<usize>,
}

/// A member's arrival face: its corner toward E and its outward normal (`arrival_face`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct ArrivalFace {
    /// The corner.
    pub corner: Vec2,
    /// The outward unit normal, along the member's front face.
    pub normal: Vec2,
}

/// The arrival mouth's return (`seoul_roof_geom._Return`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ShellReturn {
    /// The mouth it belongs to.
    pub mouth: usize,
    /// E: the mouth's counter-clockwise end, on the next tower edge's start ray.
    pub e: Vec2,
    /// J: where the return lands; the next tower's edge starts here.
    pub j: Vec2,
    /// E's bearing (the mouth's end ray).
    pub ray: f64,
    /// How far counter-clockwise J's bearing lies.
    pub width: f64,
    /// The arrival face the end is cut to (None without a landing depth).
    pub face: Option<ArrivalFace>,
    /// The landing member's index in the next seat's `members`.
    pub member: usize,
}

/// E's ease over a return's first half: how much R's slope rises across E's ray (`corner_rise`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct ReturnEase {
    /// The mouth.
    pub mouth: usize,
    /// The rise.
    pub jump: f64,
}

/// Which corner an outline-window bridge spans.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum BridgeKind {
    /// J's beak, from the return's middle as far again past J's ray.
    ReturnJ {
        /// The mouth.
        mouth: usize,
    },
    /// E's beak, from as far before E's ray to the return's middle.
    ReturnE {
        /// The mouth.
        mouth: usize,
    },
    /// A beak inside a tower edge.
    Beak {
        /// The tower (edge) index.
        tower: usize,
        /// The vertex's index in the edge's chain.
        vertex: usize,
    },
}

/// A cubic Hermite bridge under a beak (`seoul_roof_window.Bridge`): over `width` radians from bearing `start` (not
/// wrapped), R `r0` and slope `d0` (per radian) at its start, `r1` and `d1` at its end.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct WindowBridge {
    /// Which corner.
    pub kind: BridgeKind,
    /// The start bearing.
    pub start: f64,
    /// The width in bearing.
    pub width: f64,
    /// R at the start.
    pub r0: f64,
    /// R at the end.
    pub r1: f64,
    /// R's slope at the start.
    pub d0: f64,
    /// R's slope at the end.
    pub d1: f64,
}

/// K's first and second integrals over the grid (`Shell._table`): `cum` by the trapezoid rule, `cum2` exactly over it,
/// each `smooth_grid + 1` long.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KTable {
    /// The grid step (TURN / smooth_grid).
    pub step: f64,
    /// I1 at the grid points.
    pub cum: Vec<f64>,
    /// I2 at the grid points.
    pub cum2: Vec<f64>,
}

/// A tower edge chain's chords by bearing (`seoul_roof_geom.Fan`): when `steady`, chord j can meet a ray only between
/// `lo[j]` and `hi[j]` counter-clockwise of `a0`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ChainFan {
    /// The chain's chord count.
    pub count: usize,
    /// Whether the chain turns steadily counter-clockwise (else every chord is a candidate).
    pub steady: bool,
    /// The first point's bearing (atan2's, not wrapped).
    pub a0: f64,
    /// Each chord's least offset, less FAN_MARGIN.
    pub lo: Vec<f64>,
    /// Each chord's greatest offset, plus FAN_MARGIN.
    pub hi: Vec<f64>,
}

/// Bearing arcs indexed once: `breaks` sorted over [0, TURN], cell c from `breaks[c]` to `breaks[c + 1]` holding the
/// arcs that may contain a bearing there, in the arcs' priority order (a superset: each arc grown by FAN_MARGIN).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct BearingIndex {
    /// The cells' bounds.
    pub breaks: Vec<f64>,
    /// Each cell's candidate arcs.
    pub cells: Vec<Vec<u32>>,
}

/// What a crease line bounds: the analytic pieces of S on its two sides.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum CreaseKind {
    /// A tower edge's clockwise end (J on the edge a return lands on).
    TowerStart {
        /// The tower.
        tower: usize,
    },
    /// A tower edge's counter-clockwise end (a mouth's spring).
    TowerEnd {
        /// The tower.
        tower: usize,
    },
    /// A return's E (the arrival mouth's end).
    ReturnE {
        /// The mouth.
        mouth: usize,
    },
    /// An inner vertex of a tower edge chain (K's chord changes).
    ChainVertex {
        /// The tower.
        tower: usize,
        /// The vertex's index in the edge's chain.
        vertex: usize,
    },
    /// An outline-window bridge's start.
    BridgeStart(BridgeKind),
    /// An outline-window bridge's end.
    BridgeEnd(BridgeKind),
    /// The end of E's ease, at the return's middle.
    EaseEnd {
        /// The mouth.
        mouth: usize,
    },
}

/// A crease of S (design decision 4): a boundary between two of S's analytic pieces, a ray from the outline inward as
/// far as the outline window reads the piece's R.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CreaseLine {
    /// The lobe it lies in (between spine `lobe` and the next).
    pub lobe: usize,
    /// The pieces it bounds.
    pub kind: CreaseKind,
    /// Its bearing (wrapped).
    pub bearing: f64,
    /// Plan points from the outline inward.
    pub polyline: Vec<Vec2>,
    /// S's bend across the line at each point: the second difference of S across the ray over TANGENT_STEP of
    /// bearing, per stud of arc (positive a valley, negative a crest).
    pub bend: Vec<f64>,
}

/// The Shell: the seats by spine bearing, its parameters, the tower edges after the return's cut, the returns, eases
/// and bridges, `r_in`, the K table, the bearing indexes and the crease lines.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ShellData {
    /// The stage's centre (plan).
    pub root: Vec2,
    /// The seats, sorted by wrapped spine bearing.
    pub seats: Vec<Seat>,
    /// The parameters.
    pub params: ShellParams,
    /// The tower edges in seat order, after the return's cut.
    pub edges: Vec<ShellEdge>,
    /// The returns, by mouth.
    pub returns: Vec<ShellReturn>,
    /// E's eases, by mouth.
    pub eases: Vec<ReturnEase>,
    /// The outline window's bridges in the order the window reads them: J's, E's, then the tower edges' beaks.
    pub bridges: Vec<WindowBridge>,
    /// The outline's least radius on the grid and the chains, less EPS.
    pub r_in: f64,
    /// K's integrals.
    pub table: KTable,
    /// Each edge's fan.
    pub fans: Vec<ChainFan>,
    /// The sectors' index: arcs 0..n the tower edges, n..2n the mouths, then the returns.
    pub sector_index: BearingIndex,
    /// The bridges' index: arc b is `bridges[b]`.
    pub bridge_index: BearingIndex,
    /// S's crease lines, by bearing.
    pub creases: Vec<CreaseLine>,
}
