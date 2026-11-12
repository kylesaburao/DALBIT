//! The diamond cross pieces (package P14): `roof.cross.l<k>` (rows `house.roof.rib.<k>.2.<idx:03d>`, keep-outs
//! `lattice`), after every rib of its lobe (`seoul_roof_ribs_cross.lobe`).
//!
//! Along each built rib with a neighbour in its family (the next in the fan, the previous for the last), every stretch
//! of its built range (a first family rib's whole range, a second's runs) uncrossed for [`UNCROSSED_PITCHES`] pitches
//! takes a cross piece every pitch (wider where its bearing is shallow): from the rib toward its neighbour along the
//! bearing, from the rib's side to the first built rib of either family it crosses within [`CROSS_REACH_PITCHES`]
//! pitches, laid as a run of family `CROSS` (`ribs::lay`) and its parts as a rib's (`ribs::parts`; `ribs::cross_lobe` lays a
//! lobe's, `ribs::cross_piece` each try). Every try takes
//! the next index, so the sourceIds count the pieces left out (`seoul_roof_ribs_cross.py:176`). The pieces read the
//! ribs' built parts (their ends, ranges and side solids), so the node comes after them.
//!
//! [`UNCROSSED_PITCHES`]: crate::ribs::cross_lay::UNCROSSED_PITCHES
//! [`CROSS_REACH_PITCHES`]: crate::ribs::cross_lay::CROSS_REACH_PITCHES

use graph::{BuildInputs, Node, NodeId};
use keepout::KeepOut;
use seoul_roofshell::ShellData;

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::joint::Section;
use crate::lattice::lines::LobeLines;
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::keepout::{LATTICE, class};
use crate::names::kinds::{CROSS as CROSS_KIND, Layer};
use crate::names::rows::family::CROSS;
use crate::names::rows::rib_id as rib_source;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::shell_id;
use crate::ribs::RibKey;
pub use crate::ribs::cross_lobe::{CrossCtx, CrossOut, CrossTry, LobeRib, Try, lobe_cross};
use crate::ribs::emit::{LatticeRows, keep_outs};
use crate::ribs::frames::{RibFrames, ribframes_id};
use crate::ribs::lay::{LobeCtx, fill_back};
use crate::ribs::members::Members;
use crate::ribs::nodes::{NodesOut, nodes_id};
use crate::ribs::parts::{RibOut, rib_id, write_parts};
use crate::ribs::pieces::PartCtx;
use crate::ribs::reads::{kit_sources, read, registry, rules_from};
use crate::ribs::runs::rib_line;

/// A lobe's cross node's reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CrossSpec {
    /// The lobe.
    pub lobe: u32,
    /// The lobe's ribs, in key order.
    pub ribs: Vec<RibKey>,
    /// The lobe's node groups (their FIRST rib indices).
    pub nodes: Vec<u32>,
    /// The keep-out tiles its region touches (`structure`, `hub`).
    pub tiles: Vec<NodeId>,
}

/// The cross pieces' rows and `lattice` keep-outs, its facts [`CrossOut`].
pub fn build_cross(inputs: &BuildInputs, spec: &CrossSpec) -> BuildResult<CrossOut> {
    let id = ids::roof(CROSS_KIND, &ids::lobe_key(spec.lobe))?;
    let shell: ElementOut<ShellData> = read(inputs, &shell_id()?)?;
    let lines: ElementOut<LobeLines> = read(inputs, &lines_id(spec.lobe)?)?;
    let (rules, joint) = rules_from(inputs)?;
    let sh = &shell.facts;
    let sections: Vec<Section> = sh
        .seats
        .iter()
        .map(|s| Section {
            w: s.spine_section.w,
            h: s.spine_section.h,
        })
        .collect();
    let members = Members::stand_ins(sh, &sections)?;
    let mut frames = Vec::with_capacity(spec.ribs.len());
    let mut outs = Vec::with_capacity(spec.ribs.len());
    for &r in &spec.ribs {
        let f: ElementOut<RibFrames> = read(inputs, &ribframes_id(r)?)?;
        frames.push(f.facts);
        let o: ElementOut<RibOut> = read(inputs, &rib_id(r)?)?;
        outs.push(o);
    }
    let mut node_outs = Vec::with_capacity(spec.nodes.len());
    for &f in &spec.nodes {
        let o: ElementOut<NodesOut> = read(inputs, &nodes_id(spec.lobe, f)?)?;
        node_outs.push(o.keep_outs);
    }
    let mut lists: Vec<&[KeepOut]> = outs.iter().map(|o| o.keep_outs.as_slice()).collect();
    lists.extend(node_outs.iter().map(Vec::as_slice));
    let reg = registry(inputs, &spec.tiles, &lists)?;
    let mut ribs = Vec::with_capacity(frames.len());
    for (f, o) in frames.iter().zip(&outs) {
        let fam = lines
            .facts
            .families
            .get(f.rib.family as usize)
            .ok_or(RoofError::Rib("a cross node's rib of no family"))?;
        let line = fam.get(f.pos).ok_or(RoofError::Rib("a cross node's rib of no line"))?;
        ribs.push(LobeRib {
            line: rib_line(&members, f.rib.family, f.pos, line)?,
            frames: f,
            out: &o.facts,
        });
    }
    let c = CrossCtx {
        lobe: LobeCtx {
            sh,
            rules: &rules,
            members: &members,
            lines: &lines.facts,
            back: fill_back,
        },
        parts: PartCtx {
            sh,
            rules: &rules,
            joint: &joint,
        },
        source: &reg,
        owner: &id,
    };
    let out = lobe_cross(&c, spec.lobe, &ribs)?;
    let mut rows = LatticeRows::new(&id)?;
    for (index, parts) in &out.pieces {
        write_parts(&mut rows, parts, &rib_source(spec.lobe, CROSS, *index))?;
    }
    let rows = rows.finish();
    let keep = keep_outs(&id, &class(LATTICE)?, &rows)?;
    Ok(ElementOut {
        rows,
        keep_outs: keep,
        facts: out,
        layout: (),
    })
}

/// `roof.cross.l<k>`: the shell, the lobe's lines, its ribs' frames and parts, its node groups, the tiles, then
/// Kit.Detail's values.
pub fn cross_node(ctx: &NodeCtx, spec: &CrossSpec) -> Result<Node, RoofError> {
    let frames = spec
        .ribs
        .iter()
        .map(|&r| ribframes_id(r))
        .collect::<Result<Vec<_>, _>>()?;
    let ribs = spec.ribs.iter().map(|&r| rib_id(r)).collect::<Result<Vec<_>, _>>()?;
    let nodes = spec
        .nodes
        .iter()
        .map(|&f| nodes_id(spec.lobe, f))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&shell_id()?)?
        .node(&lines_id(spec.lobe)?)?
        .nodes(&frames)?
        .nodes(&ribs)?
        .nodes(&nodes)?
        .nodes(&spec.tiles)?
        .sources(&kit_sources()?);
    let spec = spec.clone();
    element_node(ctx, CROSS_KIND, &ids::lobe_key(spec.lobe), inputs, move |i| {
        build_cross(i, &spec)
    })
}
