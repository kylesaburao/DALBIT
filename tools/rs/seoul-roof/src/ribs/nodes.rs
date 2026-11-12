//! The node groups (package P14): `roof.nodes.l<k>.<first idx>`, the nodes on one FIRST rib (rows
//! `house.roof.node.<k>.<NNNN>`, keep-outs `node`), reserved before the rib parts (decision 8).
//!
//! A node (`Builder.node`, `node_depth` in `seoul_roof_ribs_layout.py`) stands at a kept crossing: a bronze plate square
//! to S's normal there, its top under S by the most of the ribs' depth and `COPLANAR_SET` and `COPLANAR_SET` under each
//! crossing piece's underside at the plate's corners (the FIRST rib's pieces either side of the crossing's station and
//! the SECOND rib's pieces ending at the FIRST rib's sides there), `NODE_BOLTS` brass bolt caps under it and two oak
//! tenon ends, one along each rib. A node any of whose parts meets a member (`structure`) or the crown `hub` is left
//! out whole (a candidate rule: keep, or drop the node).

use geom::{Vec2, Vec3};
use graph::{BuildInputs, Node, NodeId};
use keepout::{KeepOutClass, KeepOutSource, first_clear};
use seoul_core::consts::{PyDatum, PyValue, RoofDims};
use seoul_core::rows::Shape as RowShape;
use seoul_roofshell::{ShellData, ShellEval};
use serde::{Deserialize, Serialize};

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::joint::mitre::Shape;
use crate::joint::wedge::RunFrame;
use crate::joint::{at, py_max};
use crate::lattice::crossings::{KeptCrossing, KeptCrossings};
use crate::lattice::lines::{Line, LobeLines};
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::keepout::{HUB, NODE, STRUCTURE, class};
use crate::names::kinds::{Layer, NODES};
use crate::names::rows::component::{NODE_BOLT, NODE_PLATE, NODE_TENON};
use crate::names::rows::family::{FIRST, SECOND};
use crate::names::rows::node_id as node_source;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::shell_id;
use crate::ribs::RibKey;
use crate::ribs::emit::{LatticeRows, Look, keep_outs};
use crate::ribs::face::FaceKind;
use crate::ribs::frames::{RibFrames, crossings_id, ribframes_id};
use crate::ribs::reads::{kit_sources, read, registry, rules_from};
use crate::ribs::rib::{LAYOUT_PY, RibRules};

/// A node's tenon end is this share of the rib's width square (`seoul_roof_ribs_layout.py:76`).
pub const NODE_TENON_SHARE: f64 = 0.25;
/// Each tenon end stands this share of the plate's side from the crossing along its rib
/// (`seoul_roof_ribs_layout.py:78`).
pub const NODE_TENON_AT: f64 = 0.25;
/// A square's corners, counter-clockwise (`CORNER_SIGNS`, `seoul_roof_ribs_layout.py:88`).
pub const CORNER_SIGNS: [(f64, f64); 4] = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)];
/// [`CORNER_SIGNS`]' Python text.
const CORNER_SIGNS_PY: &str = "((-1, -1), (1, -1), (1, 1), (-1, 1))";

/// The datum rows of the constants above, for the drift test.
pub const DATUMS: &[PyDatum] = &[
    datum("NODE_TENON_SHARE", 76, PyValue::Float(NODE_TENON_SHARE)),
    datum("NODE_TENON_AT", 78, PyValue::Float(NODE_TENON_AT)),
    datum("CORNER_SIGNS", 88, PyValue::Expr(CORNER_SIGNS_PY)),
];

const fn datum(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: LAYOUT_PY,
        line,
        item: None,
        value,
    }
}

/// A node group's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct NodesSpec {
    /// The lobe.
    pub lobe: u32,
    /// The FIRST rib's index.
    pub first: u32,
    /// The SECOND ribs ending on it.
    pub second: Vec<u32>,
    /// The keep-out tiles its region touches (`structure`, `hub`).
    pub tiles: Vec<NodeId>,
}

/// One node laid.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct NodeOut {
    /// Its number in its lobe.
    pub number: usize,
    /// The crossing's point on S.
    pub p: Vec3,
    /// How far under it the plate's top stands.
    pub top: f64,
    /// Its plate.
    pub plate: Shape,
    /// Its bolt caps.
    pub bolts: [Shape; RoofDims::NODE_BOLTS as usize],
    /// Its tenon ends: the FIRST rib's, then the SECOND's.
    pub tenons: [Shape; 2],
}

/// A node group's facts: its nodes and the numbers of those left out where they meet a member or the hub.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct NodesOut {
    /// The nodes laid, by number.
    pub nodes: Vec<NodeOut>,
    /// The nodes left out.
    pub left_out: Vec<usize>,
}

/// A node's sizes from the roof dims (`Sizes`' node fields).
struct NodeSizes {
    w: f64,
    t: f64,
    tenon_w: f64,
    tenon_off: f64,
    bolt_d: f64,
    bolt_h: f64,
    bolt_at: f64,
    proud: f64,
}

const SIZES: NodeSizes = NodeSizes {
    w: RoofDims::NODE_W,
    t: RoofDims::NODE_T,
    tenon_w: RoofDims::RIB_W * NODE_TENON_SHARE,
    tenon_off: RoofDims::NODE_W * NODE_TENON_AT,
    bolt_d: RoofDims::BOLT_CAP_D,
    bolt_h: RoofDims::BOLT_CAP_H,
    bolt_at: RoofDims::NODE_W / 2.0 - RoofDims::BOLT_CAP_D,
    proud: RoofDims::TENON_PROUD,
};

/// How far under S's point `p` the plate's top sits (`node_depth`; module doc).
#[must_use]
pub fn node_depth(rules: &RibRules, frames: &[RunFrame], p: Vec3, n: Vec3, ta: Vec3, ba: Vec3) -> f64 {
    let h = rules.sec.h;
    let mut d = h + rules.coplanar_set;
    for f in frames {
        let bottom = at(f.o, &[(f.up, -h)]);
        for (i, j) in CORNER_SIGNS {
            let corner = at(p, &[(ta, i * SIZES.w / 2.0), (ba, j * SIZES.w / 2.0)]);
            d = py_max(d, ((corner - bottom).dot(f.up) + rules.coplanar_set) / n.dot(f.up));
        }
    }
    d
}

/// The node at crossing `xy` of the FIRST line `first` and the SECOND line `second`, its plate's top under S given the
/// crossing pieces' `frames` (`Builder.node`).
pub fn node(
    sh: &ShellData,
    rules: &RibRules,
    number: usize,
    (first, second): (&Line, &Line),
    xy: Vec2,
    frames: &[RunFrame],
) -> Result<NodeOut, RoofError> {
    let d = |l: &Line| seoul_roofshell::plane::unit2(l.b - l.a, "a node's rib line");
    let (n, ta, ba) = sh.frame(xy, d(first)?)?;
    let (_, tb, _) = sh.frame(xy, d(second)?)?;
    let tb = if ta.dot(tb) < 0.0 { tb * -1.0 } else { tb };
    let p = sh.point(xy)?;
    let top = node_depth(rules, frames, p, n, ta, ba);
    let under = top + SIZES.t;
    let plate = Shape {
        c: at(p, &[(n, -(top + SIZES.t / 2.0))]),
        ex: ta,
        ey: n,
        size: [SIZES.w, SIZES.w, SIZES.t],
    };
    let bolts = CORNER_SIGNS.map(|(i, j)| Shape {
        c: at(
            p,
            &[
                (n, -(under + SIZES.bolt_h / 2.0)),
                (ta, i * SIZES.bolt_at),
                (ba, j * SIZES.bolt_at),
            ],
        ),
        ex: n,
        ey: ta,
        size: [SIZES.bolt_h, SIZES.bolt_d, SIZES.bolt_d],
    });
    let tenons = [(ta, -1.0), (tb, 1.0)].map(|(t, k)| Shape {
        c: at(p, &[(n, -(under + SIZES.proud / 2.0)), (t, k * SIZES.tenon_off)]),
        ex: t,
        ey: n,
        size: [SIZES.tenon_w, SIZES.tenon_w, SIZES.proud],
    });
    Ok(NodeOut {
        number,
        p,
        top,
        plate,
        bolts,
        tenons,
    })
}

/// The frames a node's depth reads at crossing `x` (`first_frames` then `second_frames`): the FIRST rib's pieces
/// either side of the crossing's station, then each piece of the crossing's SECOND rib whose end stopped at the FIRST
/// rib's side.
#[must_use]
pub fn crossing_frames(x: &KeptCrossing, first: &RibFrames, seconds: &[RibFrames]) -> Vec<RunFrame> {
    let mut out = Vec::new();
    for run in &first.runs {
        for &(second, i) in &run.crossings {
            if second == x.at.second && i > 0 {
                out.extend(run.frames.get(i - 1..=i).into_iter().flatten().copied());
            }
        }
    }
    for s in seconds.iter().filter(|s| s.pos == x.at.second) {
        for run in &s.runs {
            for (face, stop) in [run.start, run.end].iter().zip(&run.stops) {
                if let (Some(face), Some(stop)) = (face, stop)
                    && face.kind == FaceKind::Rib
                    && face.key == first.pos
                    && let Some(f) = run.frames.get(stop.piece)
                {
                    out.push(*f);
                }
            }
        }
    }
    out
}

/// Whether every one of a node's parts clears the keep-outs of `classes` (contact within `tol` touches).
fn clear<S: KeepOutSource + ?Sized>(
    n: &NodeOut,
    source: &S,
    classes: &[KeepOutClass],
    tol: f64,
) -> Result<bool, RoofError> {
    let mut solids = vec![n.plate.block_solid()?];
    for b in n.bolts.iter().chain(&n.tenons) {
        solids.push(b.block_solid()?);
    }
    for s in &solids {
        if first_clear(std::slice::from_ref(s), source, classes, tol)?.is_none() {
            return Ok(false);
        }
    }
    Ok(true)
}

/// The nodes on FIRST rib `first` (module doc): each kept crossing on it in number order, left out where it meets the
/// keep-outs of `classes` in `source`.
pub fn node_group<S: KeepOutSource + ?Sized>(
    sh: &ShellData,
    rules: &RibRules,
    (lines, kept): (&LobeLines, &KeptCrossings),
    (first, seconds): (&RibFrames, &[RibFrames]),
    (source, classes): (&S, &[KeepOutClass]),
) -> Result<NodesOut, RoofError> {
    let mut out = NodesOut {
        nodes: Vec::new(),
        left_out: Vec::new(),
    };
    let line = |family: u32, pos: usize| {
        lines.families[family as usize]
            .get(pos)
            .ok_or(RoofError::Rib("a node on no rib line"))
    };
    for x in kept.kept.iter().filter(|x| x.at.first == first.pos) {
        let frames = crossing_frames(x, first, seconds);
        let lines = (line(FIRST, x.at.first)?, line(SECOND, x.at.second)?);
        let n = node(sh, rules, x.number, lines, x.at.xy, &frames)?;
        if clear(&n, source, classes, rules.joint_tol)? {
            out.nodes.push(n);
        } else {
            out.left_out.push(x.number);
        }
    }
    Ok(out)
}

/// Writes a node group's rows.
pub fn write_nodes(rows: &mut LatticeRows, lobe: u32, nodes: &[NodeOut]) -> Result<(), RoofError> {
    for n in nodes {
        let number = u32::try_from(n.number).map_err(|_| RoofError::Rib("a node number past u32"))?;
        let sid = node_source(lobe, number);
        rows.part(RowShape::Box, &n.plate, &sid, NODE_PLATE, Look::Bronze)?;
        for b in &n.bolts {
            rows.part(RowShape::Cyl, b, &sid, NODE_BOLT, Look::Brass)?;
        }
        for t in &n.tenons {
            rows.part(RowShape::Box, t, &sid, NODE_TENON, Look::OakDecor)?;
        }
    }
    Ok(())
}

/// `roof.nodes.l<k>.<first idx>`.
pub fn nodes_id(lobe: u32, first: u32) -> Result<NodeId, RoofError> {
    ids::roof(NODES, &ids::nodes_key(lobe, first))
}

/// A node group's rows and `node` keep-outs, its facts [`NodesOut`].
pub fn build_nodes(inputs: &BuildInputs, spec: &NodesSpec) -> BuildResult<NodesOut> {
    let id = nodes_id(spec.lobe, spec.first)?;
    let shell: ElementOut<ShellData> = read(inputs, &shell_id()?)?;
    let lines: ElementOut<LobeLines> = read(inputs, &lines_id(spec.lobe)?)?;
    let kept: ElementOut<KeptCrossings> = read(inputs, &crossings_id(spec.lobe)?)?;
    let rib = |family, index| RibKey {
        lobe: spec.lobe,
        family,
        index,
    };
    let first: ElementOut<RibFrames> = read(inputs, &ribframes_id(rib(FIRST, spec.first))?)?;
    let mut seconds = Vec::with_capacity(spec.second.len());
    for &i in &spec.second {
        let s: ElementOut<RibFrames> = read(inputs, &ribframes_id(rib(SECOND, i))?)?;
        seconds.push(s.facts);
    }
    let (rules, _) = rules_from(inputs)?;
    let reg = registry(inputs, &spec.tiles, &[])?;
    let classes = [class(STRUCTURE)?, class(HUB)?];
    let out = node_group(
        &shell.facts,
        &rules,
        (&lines.facts, &kept.facts),
        (&first.facts, &seconds),
        (&reg, &classes),
    )?;
    let mut rows = LatticeRows::new(&id)?;
    write_nodes(&mut rows, spec.lobe, &out.nodes)?;
    let rows = rows.finish();
    let keep = keep_outs(&id, &class(NODE)?, &rows)?;
    Ok(ElementOut {
        rows,
        keep_outs: keep,
        facts: out,
        layout: (),
    })
}

/// `roof.nodes.<key>`: the shell, the lobe's lines and kept crossings, the FIRST frame, the SECOND frames ending there,
/// the tiles, then Kit.Detail's values.
pub fn nodes_node(ctx: &NodeCtx, spec: &NodesSpec) -> Result<Node, RoofError> {
    let rib = |family, index| {
        ribframes_id(RibKey {
            lobe: spec.lobe,
            family,
            index,
        })
    };
    let second = spec
        .second
        .iter()
        .map(|&i| rib(SECOND, i))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&shell_id()?)?
        .node(&lines_id(spec.lobe)?)?
        .node(&crossings_id(spec.lobe)?)?
        .node(&rib(FIRST, spec.first)?)?
        .nodes(&second)?
        .nodes(&spec.tiles)?
        .sources(&kit_sources()?);
    let spec = spec.clone();
    element_node(ctx, NODES, &ids::nodes_key(spec.lobe, spec.first), inputs, move |i| {
        build_nodes(i, &spec)
    })
}
