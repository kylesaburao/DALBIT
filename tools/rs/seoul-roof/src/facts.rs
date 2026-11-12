//! `roof.facts.main` (layer 2, package P11): the facts the Roof exports to Towers, Production and the client page
//! (`seoul_roof`'s published functions), each from the Shell and the end frames, in the Python's operation order.
//!
//! - [`springs`] (`springs_of`): per tower in seat order its spine's spring (on its face, at its seat's deck line less
//!   half the spine's depth, pointing at the root), then its left and right edge springs (each end frame's face less
//!   `SLOT_W` along its dir), except that the right spring of the tower the arrival's return lands on is the return's
//!   root ([`return_spring`]).
//! - [`edges`] (`roof_edge`): each tower's edge chain at its seat's deck line.
//! - [`roof_return`] (`roof_return_of`): the return's [E, J] at the deck line of the tower it lands on.
//! - [`dry_zone`] (`dry_zone_of`): the outline's convex pieces ([`convex_pieces`]), the street, the lowest S on the
//!   outline less the deepest member ([`depth_max`]) and the highest S over the root and the outline.
//!
//! The node reads the shell and the end frames; it also declares the seats and the spine curves (design section 5's
//! row), which these facts don't read. [`read_springs`] is the decoder `seoul-towers`' shoes node reads them with.

use geom::pymath::dist;
use geom::{Vec2, Vec3};
use graph::{BuildError, BuildInputs, Node, SourceId};
use poly::convex::is_convex;
use seoul_core::consts::RoofDims;
use seoul_core::consts::seat::SLOT_W;
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{DryZone, EndFrame, EndSide, MemberSection, RoofEdge, RoofReturn, RoofSpring, SpringRole};
use seoul_core::{ElementId, ElementRows};
use seoul_roofshell::ShellEval;
use seoul_roofshell::consts::EPS;
use seoul_roofshell::plane::unit2;
use serde::{Deserialize, Serialize};

use crate::edges::end_frames_id;
use crate::element::ElementOut;
use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{FACTS, Layer, SEAT, SPINE_CURVE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::{shell_id, tower_kind_id};

/// The exported facts.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoofFacts {
    /// The nine springs: per tower in seat order its spine, left edge and right edge (face points).
    pub springs: Vec<RoofSpring>,
    /// Each tower's edge chain, in seat order.
    pub edges: Vec<RoofEdge>,
    /// The arrival mouth's return.
    pub ret: RoofReturn,
    /// The dry zone.
    pub dry_zone: DryZone,
}

/// The edge members' section (`EDGE_W` by `EDGE_H`).
const EDGE_SECTION: MemberSection = MemberSection {
    w: RoofDims::EDGE_W,
    h: RoofDims::EDGE_H,
};

/// `_return_of(shell)`: the index of the tower the shell's return lands on, the return's mouth and its [E, J].
pub fn return_of(shell: &ShellData) -> Result<(usize, usize, [Vec2; 2]), RoofError> {
    let n = shell.seats.len();
    (0..n)
        .find_map(|k| shell.return_edge(k).map(|ends| ((k + 1) % n, k, ends)))
        .ok_or(RoofError::Fact(
            "the shell has no return (its params carry no arrival axis)",
        ))
}

/// `_spine_spring(ins, i)`: tower i's spine spring.
pub fn spine_spring(shell: &ShellData, i: usize) -> Result<RoofSpring, RoofError> {
    let seat = &shell.seats[i];
    let (xy, section) = (seat.spring, seat.spine_section);
    Ok(RoofSpring {
        tower: seat.key,
        role: SpringRole::Spine,
        point: Vec3::new(xy.x, xy.y, seat.deck_z - section.h / 2.0),
        dir: unit2(shell.root - xy, "the spine spring's dir")?,
        section,
    })
}

/// `_edge_spring(ins, frame)`: an edge's spring, its end face's centre less `slot_w` along its dir.
#[must_use]
pub fn edge_spring(frame: &EndFrame, slot_w: f64) -> RoofSpring {
    let (f, d) = (frame.point, frame.dir);
    RoofSpring {
        tower: frame.tower,
        role: match frame.side {
            EndSide::Left => SpringRole::EdgeL,
            EndSide::Right => SpringRole::EdgeR,
        },
        point: Vec3::new(f.x - slot_w * d.x, f.y - slot_w * d.y, f.z),
        dir: d,
        section: EDGE_SECTION,
    }
}

/// `return_spring(ins)`: the return's root at J, the right spring of the tower it lands on: the end plate's centre on
/// the cut at the deck line less half `EDGE_H`, its dir the arrival face's normal, its section the cut's width by
/// `EDGE_H`.
pub fn return_spring(shell: &ShellData) -> Result<RoofSpring, RoofError> {
    let (i, k, _) = return_of(shell)?;
    let face = shell.return_face(k).ok_or(RoofError::Fact(
        "the return lands on no member face (the shell has no landing depth)",
    ))?;
    let (j, inner) = shell.return_cut(k, RoofDims::EDGE_W)?;
    let z = shell.seats[i].deck_z - RoofDims::EDGE_H / 2.0;
    Ok(RoofSpring {
        tower: shell.seats[i].key,
        role: SpringRole::EdgeR,
        point: Vec3::new((j.x + inner.x) / 2.0, (j.y + inner.y) / 2.0, z),
        dir: face.normal,
        section: MemberSection {
            w: dist(j, inner),
            h: RoofDims::EDGE_H,
        },
    })
}

/// `springs_of(ins)` (module doc), from the end frames per tower in seat order.
pub fn springs(shell: &ShellData, frames: &[[EndFrame; 2]], slot_w: f64) -> Result<Vec<RoofSpring>, RoofError> {
    let root = return_spring(shell)?;
    let mut out = Vec::with_capacity(3 * shell.seats.len());
    for (i, seat) in shell.seats.iter().enumerate() {
        out.push(spine_spring(shell, i)?);
        for (side, role) in [(EndSide::Left, SpringRole::EdgeL), (EndSide::Right, SpringRole::EdgeR)] {
            if (seat.key, role) == (root.tower, root.role) {
                out.push(root.clone());
                continue;
            }
            let frame = frames
                .iter()
                .flatten()
                .find(|f| f.tower == seat.key && f.side == side)
                .ok_or(RoofError::Fact("an edge spring has no end frame"))?;
            out.push(edge_spring(frame, slot_w));
        }
    }
    Ok(out)
}

/// `roof_edge(ctx, tower)` for every tower in seat order.
pub fn edges(shell: &ShellData) -> Result<Vec<RoofEdge>, RoofError> {
    let mut out = Vec::with_capacity(shell.seats.len());
    for (i, seat) in shell.seats.iter().enumerate() {
        let z = seat.deck_z;
        out.push(RoofEdge {
            tower: seat.key,
            chain: shell
                .tower_edge(i)?
                .into_iter()
                .map(|p| Vec3::new(p.x, p.y, z))
                .collect(),
        });
    }
    Ok(out)
}

/// `roof_return_of(ins)`.
pub fn roof_return(shell: &ShellData) -> Result<RoofReturn, RoofError> {
    let (i, _, ends) = return_of(shell)?;
    let z = shell.seats[i].deck_z;
    Ok(RoofReturn {
        tower: shell.seats[i].key,
        points: ends.map(|p| Vec3::new(p.x, p.y, z)),
        section: EDGE_SECTION,
    })
}

/// `depth_max(ins)`: the deepest member under S: the spines, the edge beam with its light line, the tower edge and a
/// rib.
#[must_use]
pub fn depth_max(shell: &ShellData) -> f64 {
    shell
        .seats
        .iter()
        .map(|s| s.spine_section.h)
        .chain([
            RoofDims::EDGE_H + RoofDims::EDGE_LIGHT_T,
            RoofDims::TOWER_EDGE_H,
            RoofDims::RIB_H,
        ])
        .fold(f64::NEG_INFINITY, f64::max)
}

/// `seoul_roof_pieces.convex_pieces(root, outline)`: a star-shaped outline (counter-clockwise about root) cut into
/// convex counter-clockwise fans from the root over consecutive outline points, each grown while it stays convex (no
/// turn right beyond `EPS`, `poly::convex::is_convex`).
#[must_use]
pub fn convex_pieces(root: Vec2, outline: &[Vec2]) -> Vec<Vec<Vec2>> {
    let n = outline.len();
    let mut out = Vec::new();
    let mut k = 0;
    while k < n {
        let mut piece = vec![root, outline[k], outline[(k + 1) % n]];
        let mut m = k + 1;
        while m < n {
            piece.push(outline[(m + 1) % n]);
            if !is_convex(&piece, EPS) {
                piece.pop();
                break;
            }
            m += 1;
        }
        out.push(piece);
        k = m;
    }
    out
}

/// `dry_zone_of(ins)` (module doc).
pub fn dry_zone(shell: &ShellData) -> Result<DryZone, RoofError> {
    let outline = shell.outline(RoofDims::EDGE_SAMPLES as usize)?;
    let mut low = f64::INFINITY;
    for p in &outline {
        low = low.min(shell.height(*p)?);
    }
    let mut top = f64::NEG_INFINITY;
    for p in std::iter::once(&shell.root).chain(&outline) {
        top = top.max(shell.height(*p)?);
    }
    Ok(DryZone {
        polygons: convex_pieces(shell.root, &outline),
        z_min: RoofDims::STREET_Z,
        z_max: low - depth_max(shell),
        z_top: top,
    })
}

/// The facts (module doc), the edges' springs `SLOT_W` off their end faces (`slot_w()`, the seat's).
pub fn roof_facts(shell: &ShellData, frames: &[[EndFrame; 2]]) -> Result<RoofFacts, RoofError> {
    Ok(RoofFacts {
        springs: springs(shell, frames, SLOT_W)?,
        edges: edges(shell)?,
        ret: roof_return(shell)?,
        dry_zone: dry_zone(shell)?,
    })
}

/// The build: the shell and the end frames. It places no part and reserves no keep-out.
pub fn build(inputs: &BuildInputs) -> BuildResult<RoofFacts> {
    let shell: ElementOut<ShellData> = inputs.node(&shell_id()?)?;
    let frames: ElementOut<Vec<[EndFrame; 2]>> = inputs.node(&end_frames_id()?)?;
    let element = ElementId::new(ids::roof(FACTS, MAIN)?.as_str()).map_err(RoofError::from)?;
    Ok(ElementOut {
        rows: ElementRows::new(element),
        keep_outs: Vec::new(),
        facts: roof_facts(&shell.facts, &frames.facts)?,
        layout: (),
    })
}

/// The springs of `roof.facts.main`'s output, given as the source `source` (`seoul_towers::shoes::SpringsReader`).
pub fn read_springs(inputs: &BuildInputs, source: &SourceId) -> Result<Vec<RoofSpring>, BuildError> {
    let out: ElementOut<RoofFacts> = inputs.source(source)?;
    Ok(out.facts.springs)
}

/// `roof.facts.main`: the shell, the seats in seat order, the end frames, then the spine curves in seat order.
pub fn node(ctx: &NodeCtx, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let seats = towers
        .iter()
        .map(|&t| tower_kind_id(SEAT, t))
        .collect::<Result<Vec<_>, _>>()?;
    let curves = towers
        .iter()
        .map(|&t| tower_kind_id(SPINE_CURVE, t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .nodes(&seats)?
        .node(&end_frames_id()?)?
        .nodes(&curves)?;
    element_node(ctx, FACTS, MAIN, inputs, build)
}
