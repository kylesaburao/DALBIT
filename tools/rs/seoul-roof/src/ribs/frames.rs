//! Rib frames and the kept crossings (package P13): `roof.ribframes.l<k>.f<fam>.<idx:03>` (a rib's span, its laid
//! runs with their stations, frames, draw-backs and end stops, and its built range; no rows) and `roof.crossings.l<k>`
//! (the kept crossings with their NODE numbers, from every rib's span).
//!
//! The graph stays acyclic (design section 5): a first family rib's inner stations are the crossings kept on it, so its
//! node works out the spans of the second family ribs it crosses itself ([`rib_frames`]) and keys each crossing by the
//! second rib's place, never by its NODE number, which only `roof.crossings.l<k>` gives. A second family rib reads the
//! lobe's first family frames: their built ranges make its holes and their pieces' frames its end faces' planes (rule
//! B6). Nothing here reads a built solid.
//!
//! The members are [`Members::stand_ins`] on the shell, with each seat's spine section, until the `structure` keep-outs
//! of packages P9 and P10 land; the tiles the node declares are their future inputs.

use geom::pymath::dist;
use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH};
use seoul_core::sources::{kit_number_from, kit_path};
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_core::{ElementId, ElementRows};
use seoul_roofshell::ShellData;
use serde::{Deserialize, Serialize};

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::joint::wedge::RunFrame;
use crate::joint::{Section, py_max, py_min};
use crate::lattice::crossings::{KeptCrossings, RibSpan, kept_crossings};
use crate::lattice::lines::LobeLines;
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::kinds::{CROSSINGS, Layer, RIBFRAMES};
use crate::names::rows::family::{FIRST, SECOND};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::shell_id;
use crate::ribs::RibKey;
pub use crate::ribs::lay::LobeCtx;
use crate::ribs::lay::{RunFrames, fill_back, lay_run};
use crate::ribs::members::Members;
use crate::ribs::rib::RibRules;
use crate::ribs::runs::{hole, rib_line, second_runs, span};
use crate::ribs::stations::Run;

/// A rib frame node's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RibFrameSpec {
    /// The rib.
    pub rib: RibKey,
    /// The keep-out tiles its region touches (`structure`, `hub`).
    pub tiles: Vec<NodeId>,
    /// For a SECOND rib, the lobe's FIRST rib indices whose frames it reads: every one of the lobe's (a hole may come
    /// from any).
    pub first: Vec<u32>,
}

/// A rib's frames (node `roof.ribframes.<key>`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RibFrames {
    /// The rib (its index the line's, from 1).
    pub rib: RibKey,
    /// Its place in its family's lines (from 0), as the crossings key it.
    pub pos: usize,
    /// Its run between the faces its ends meet (`Builder.span`'s s0 and s1), which the kept crossings read.
    pub span: RibSpan,
    /// Its laid runs: none when its span is empty, one for a first family rib, one per stretch between holes for a
    /// second.
    pub runs: Vec<RunFrames>,
    /// Its built plan range along its line over all its runs.
    pub extent: Option<(f64, f64)>,
}

impl RibFrames {
    /// Its pieces over all its runs: each one's stations along the line and its frame.
    #[must_use]
    pub fn pieces(&self) -> Vec<(f64, f64, RunFrame)> {
        self.runs.iter().flat_map(RunFrames::pieces).collect()
    }
}

/// The crossings kept on first family rib `pos` (span `s0..s1`): (parameter, the second rib's place).
fn kept_on(c: &LobeCtx<'_>, pos: usize, (s0, s1): (f64, f64)) -> Result<Vec<(f64, usize)>, RoofError> {
    let line = &c.lines.families[FIRST as usize][pos];
    let mut inner = Vec::new();
    for x in c.lines.crossings.iter().filter(|x| x.first == pos) {
        let sa = dist(line.a, x.xy);
        if !(s0 < sa && sa < s1) {
            continue;
        }
        let second = c.lines.families[SECOND as usize]
            .get(x.second)
            .ok_or(RoofError::Rib("a crossing of no second rib"))?;
        let sb = dist(second.a, x.xy);
        let s2 = span(
            c.sh,
            c.rules,
            c.members,
            &rib_line(c.members, SECOND, x.second, second)?,
        )?;
        if s2.s0 < sb && sb < s2.s1 {
            inner.push((sa, x.second));
        }
    }
    Ok(inner)
}

/// The rib of `family` at `pos` in its lines: its span and its laid runs (module doc). A second family rib reads
/// `firsts`, the lobe's first family frames.
pub fn rib_frames(c: &LobeCtx<'_>, family: u32, pos: usize, firsts: &[RibFrames]) -> Result<RibFrames, RoofError> {
    let fam = c
        .lines
        .families
        .get(family as usize)
        .ok_or(RoofError::Rib("a rib of no family"))?;
    let line = fam.get(pos).ok_or(RoofError::Rib("a rib of no line"))?;
    let r = rib_line(c.members, family, pos, line)?;
    let sp = span(c.sh, c.rules, c.members, &r)?;
    let mut runs = Vec::new();
    if family == FIRST {
        if sp.s0 < sp.s1 {
            let run = Run {
                a: sp.s0,
                b: sp.s1,
                start: Some(sp.start.clone()),
                end: Some(sp.end.clone()),
                inner: kept_on(c, pos, (sp.s0, sp.s1))?,
            };
            runs.push(lay_run(c, &r, &run)?);
        }
    } else {
        let mut holes = Vec::new();
        for f in firsts {
            let Some(extent) = f.extent else { continue };
            let first_line = c.lines.families[FIRST as usize]
                .get(f.pos)
                .ok_or(RoofError::Rib("a first family frame of no line"))?;
            let first = rib_line(c.members, FIRST, f.pos, first_line)?;
            if let Some(h) = hole(c.sh, c.rules, &r, &first, &f.pieces(), extent)? {
                holes.push(h);
            }
        }
        if sp.s0 < sp.s1 {
            for run in second_runs(c.rules, &sp, &holes) {
                runs.push(lay_run(c, &r, &run)?);
            }
        }
    }
    let mut extent: Option<(f64, f64)> = None;
    for e in runs.iter().filter_map(|r| r.extent) {
        let was = extent.unwrap_or(e);
        extent = Some((py_min(was.0, e.0), py_max(was.1, e.1)));
    }
    Ok(RibFrames {
        rib: RibKey {
            lobe: line.lobe as u32,
            family,
            index: line.index as u32,
        },
        pos,
        span: RibSpan { s0: sp.s0, s1: sp.s1 },
        runs,
        extent,
    })
}

/// The lobe's kept crossings from every rib's frames (their spans); an error when a rib's frames are missing.
pub fn crossings_of(lines: &LobeLines, frames: &[RibFrames]) -> Result<KeptCrossings, RoofError> {
    let mut spans: [Vec<Option<RibSpan>>; 2] =
        [vec![None; lines.families[0].len()], vec![None; lines.families[1].len()]];
    for f in frames {
        if let Some(slot) = spans.get_mut(f.rib.family as usize).and_then(|s| s.get_mut(f.pos)) {
            *slot = Some(f.span);
        }
    }
    let mut full: [Vec<RibSpan>; 2] = [Vec::new(), Vec::new()];
    for (family, list) in spans.iter().enumerate() {
        for (index, s) in list.iter().enumerate() {
            full[family].push(s.ok_or(RoofError::NoRun {
                lobe: lines.lobe,
                family: family as u32,
                index,
            })?);
        }
    }
    kept_crossings(lines, [&full[0], &full[1]])
}

/// `roof.ribframes.l<k>.f<fam>.<idx:03>`.
pub fn ribframes_id(rib: RibKey) -> Result<NodeId, RoofError> {
    ids::roof(RIBFRAMES, &ids::rib_key(rib.lobe, rib.family, rib.index))
}

/// `roof.crossings.l<k>`.
pub fn crossings_id(k: u32) -> Result<NodeId, RoofError> {
    ids::roof(CROSSINGS, &ids::lobe_key(k))
}

/// The Kit values the frames read, as source items.
fn kit_sources() -> Result<Vec<SourceId>, RoofError> {
    Ok(vec![
        kit_path(&JOINT_TOL_PATH)?,
        kit_path(&COPLANAR_SET_PATH)?,
        kit_path(&COPLANAR_TOL_PATH)?,
    ])
}

/// An element with no rows and no keep-outs.
fn element<F>(id: &NodeId, facts: F) -> BuildResult<F> {
    Ok(ElementOut {
        rows: ElementRows::new(ElementId::new(id.as_str()).map_err(RoofError::from)?),
        keep_outs: Vec::new(),
        facts,
        layout: (),
    })
}

/// A rib's frames: from the shell, the lobe's lines, Kit.Detail's tolerances and, for a SECOND rib, the FIRST frames.
pub fn build_ribframes(inputs: &BuildInputs, spec: &RibFrameSpec) -> BuildResult<RibFrames> {
    let rib = spec.rib;
    let shell: ElementOut<ShellData> = inputs.get(&ids::link(Layer::Fill, &shell_id()?)?)?;
    let lines: ElementOut<LobeLines> = inputs.get(&ids::link(Layer::Fill, &lines_id(rib.lobe)?)?)?;
    let mut firsts = Vec::with_capacity(spec.first.len());
    for &index in &spec.first {
        let id = ribframes_id(RibKey {
            family: FIRST,
            index,
            ..rib
        })?;
        let f: ElementOut<RibFrames> = inputs.get(&ids::link(Layer::Fill, &id)?)?;
        firsts.push(f.facts);
    }
    let rules = RibRules::new(
        kit_number_from(inputs, &JOINT_TOL_PATH)?,
        kit_number_from(inputs, &COPLANAR_SET_PATH)?,
        kit_number_from(inputs, &COPLANAR_TOL_PATH)?,
    );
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
    let pos = lines
        .facts
        .families
        .get(rib.family as usize)
        .and_then(|f| f.iter().position(|l| l.index == rib.index as usize))
        .ok_or(RoofError::Rib("a rib frame node of no line"))?;
    let ctx = LobeCtx {
        sh,
        rules: &rules,
        members: &members,
        lines: &lines.facts,
        back: fill_back,
    };
    element(&ribframes_id(rib)?, rib_frames(&ctx, rib.family, pos, &firsts)?)
}

/// A lobe's kept crossings from its lines and its ribs' frames.
pub fn build_crossings(inputs: &BuildInputs, lobe: u32, ribs: &[RibKey]) -> BuildResult<KeptCrossings> {
    let lines: ElementOut<LobeLines> = inputs.get(&ids::link(Layer::Fill, &lines_id(lobe)?)?)?;
    let mut frames = Vec::with_capacity(ribs.len());
    for &r in ribs {
        let f: ElementOut<RibFrames> = inputs.get(&ids::link(Layer::Fill, &ribframes_id(r)?)?)?;
        frames.push(f.facts);
    }
    element(&crossings_id(lobe)?, crossings_of(&lines.facts, &frames)?)
}

/// `roof.ribframes.<key>`: the shell (whose seats carry the spine sections), the lobe's lines, the tiles, then the
/// FIRST frames a SECOND rib reads, and Kit.Detail's tolerances.
pub fn ribframes_node(ctx: &NodeCtx, spec: &RibFrameSpec) -> Result<Node, RoofError> {
    let first = spec
        .first
        .iter()
        .map(|&index| {
            ribframes_id(RibKey {
                family: FIRST,
                index,
                ..spec.rib
            })
        })
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&shell_id()?)?
        .node(&lines_id(spec.rib.lobe)?)?
        .nodes(&spec.tiles)?
        .nodes(&first)?
        .sources(&kit_sources()?);
    let key = ids::rib_key(spec.rib.lobe, spec.rib.family, spec.rib.index);
    let spec = spec.clone();
    element_node(ctx, RIBFRAMES, &key, inputs, move |i| build_ribframes(i, &spec))
}

/// `roof.crossings.l<k>`: the lobe's lines and its rib frames, in key order.
pub fn crossings_node(ctx: &NodeCtx, k: u32, ribs: &[RibKey]) -> Result<Node, RoofError> {
    let frames = ribs.iter().map(|&r| ribframes_id(r)).collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill).node(&lines_id(k)?)?.nodes(&frames)?;
    let ribs = ribs.to_vec();
    element_node(ctx, CROSSINGS, &ids::lobe_key(k), inputs, move |i| {
        build_crossings(i, k, &ribs)
    })
}
