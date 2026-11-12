//! The diamond cross pieces (package P14): `roof.cross.l<k>` (rows `house.roof.rib.<k>.2.<idx:03d>`, keep-outs
//! `lattice`), after every rib of its lobe (`seoul_roof_ribs_cross.lobe`).
//!
//! Along each built rib with a neighbour in its family (the next in the fan, the previous for the last), every stretch
//! of its built range (a first family rib's whole range, a second's runs) uncrossed for [`UNCROSSED_PITCHES`] pitches
//! takes a cross piece every pitch (wider where its bearing is shallow): from the rib toward its neighbour along the
//! bearing, from the rib's side to the first built rib of either family it crosses within [`CROSS_REACH_PITCHES`]
//! pitches, laid as a run of family `CROSS` (`ribs::lay`) and its parts as a rib's (`ribs::parts`). Every try takes
//! the next index, so the sourceIds count the pieces left out (`seoul_roof_ribs_cross.py:176`). The pieces read the
//! ribs' built parts (their ends, ranges and side solids), so the node comes after them.
//!
//! [`UNCROSSED_PITCHES`]: crate::ribs::cross_lay::UNCROSSED_PITCHES
//! [`CROSS_REACH_PITCHES`]: crate::ribs::cross_lay::CROSS_REACH_PITCHES

use geom::{Aabb3, Vec2};
use graph::{BuildInputs, Node, NodeId};
use keepout::{Hit, KeepOut, KeepOutSource};
use seoul_core::consts::RoofDims;
use seoul_roofshell::ShellData;
use serde::{Deserialize, Serialize};

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::joint::{Section, py_max};
use crate::lattice::lines::{Line, LobeLines};
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::keepout::{LATTICE, class};
use crate::names::kinds::{CROSS as CROSS_KIND, Layer};
use crate::names::rows::family::{CROSS, FIRST, SECOND};
use crate::names::rows::rib_id as rib_source;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::shell_id;
use crate::ribs::RibKey;
use crate::ribs::cross_lay::{
    CROSS_CLEAR_WIDTHS, CROSS_REACH_PITCHES, End, FAMILY_STRIDE, UNCROSSED_PITCHES, cross2, crossings, ends_of,
    nearest, runs, uncrossed,
};
use crate::ribs::emit::{LatticeRows, keep_outs};
use crate::ribs::face::Face;
use crate::ribs::frames::{RibFrames, ribframes_id};
use crate::ribs::lay::{LobeCtx, fill_back, lay_run};
use crate::ribs::members::Members;
use crate::ribs::nodes::{NodesOut, nodes_id};
use crate::ribs::parts::{Landing, RibCounts, RibOut, classes, part_planes, rib_id, rib_parts, write_parts};
use crate::ribs::pieces::{LatticePart, PadRule, PartCtx, PartKind};
use crate::ribs::reads::{kit_sources, read, registry, rules_from};
use crate::ribs::reserve::Reserve;
use crate::ribs::rib::RibLine;
use crate::ribs::runs::{Hole, hole, rib_line};
use crate::ribs::stations::Run;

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

/// What came of one cross piece's try.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Try {
    /// Laid.
    Built,
    /// Left out: no rib of either family met within reach (`N_CROSS_LEFT`).
    Left,
    /// No diamond to fill: the two ribs' sections meet along its line.
    Short,
}

/// One cross piece's try: its index, the rib it starts from, and what came of it.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CrossTry {
    /// Its index (the sourceId's).
    pub index: u32,
    /// The rib it starts from.
    pub rib: RibKey,
    /// What came of it.
    pub what: Try,
}

/// A lobe's cross pieces (node `roof.cross.l<k>`'s facts).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CrossOut {
    /// Each laid piece: its index and its parts.
    pub pieces: Vec<(u32, Vec<LatticePart>)>,
    /// Every try, in order.
    pub tries: Vec<CrossTry>,
    /// Stretches left with no bearing (`N_CROSS_LEFT`'s other half).
    pub no_bearing: u32,
    /// What laying the pieces counted.
    pub counts: RibCounts,
}

/// One rib of the lobe as the cross pieces read it: its line, its frames and its built parts.
pub struct LobeRib<'a> {
    /// Its line with its faces.
    pub line: RibLine,
    /// Its frames.
    pub frames: &'a RibFrames,
    /// Its built parts.
    pub out: &'a RibOut,
}

impl LobeRib<'_> {
    /// Its pieces' shapes.
    fn pieces(&self) -> impl Iterator<Item = &crate::joint::mitre::Shape> {
        self.out
            .parts
            .iter()
            .filter(|p| p.kind == PartKind::Piece)
            .map(|p| &p.shape)
    }
}

/// Two keep-out sources as one, their hits in key order.
pub struct Both<'a, A: ?Sized, B: ?Sized>(pub &'a A, pub &'a B);

impl<A: KeepOutSource + ?Sized, B: KeepOutSource + ?Sized> KeepOutSource for Both<'_, A, B> {
    fn near(&self, region: &Aabb3, classes: &[keepout::KeepOutClass]) -> keepout::Result<Vec<Hit<'_>>> {
        let mut out = self.0.near(region, classes)?;
        out.extend(self.1.near(region, classes)?);
        out.sort_by(|a, b| (a.keep_out.owner(), a.index).cmp(&(b.keep_out.owner(), b.index)));
        Ok(out)
    }
}

/// What a lobe's cross pieces are laid with.
pub struct CrossCtx<'a, S: KeepOutSource + ?Sized> {
    /// The frames' context (stand-in members, the lobe's lines).
    pub lobe: LobeCtx<'a>,
    /// The parts' context.
    pub parts: PartCtx<'a>,
    /// The keep-outs placed before the node.
    pub source: &'a S,
    /// The node's id (its keep-outs' owner).
    pub owner: &'a NodeId,
}

/// The lobe's cross pieces (module doc), `ribs` in key order.
pub fn lobe_cross<S: KeepOutSource + ?Sized>(
    c: &CrossCtx<'_, S>,
    k: u32,
    ribs: &[LobeRib<'_>],
) -> Result<CrossOut, RoofError> {
    let mut b = Builder {
        c,
        k,
        ribs,
        out: CrossOut {
            pieces: Vec::new(),
            tries: Vec::new(),
            no_bearing: 0,
            counts: RibCounts::default(),
        },
        index: 0,
        kept: Vec::new(),
    };
    let sec = c.parts.rules.sec;
    let pitch = RoofDims::RIB_PITCH;
    let least = f64::from(CROSS_CLEAR_WIDTHS) * sec.w / pitch;
    for fam in [FIRST, SECOND] {
        let built: Vec<&LobeRib<'_>> = ribs
            .iter()
            .filter(|r| r.line.family == fam && r.out.extent.is_some())
            .collect();
        for (n, rib) in built.iter().enumerate() {
            let neighbour = built.get(n + 1).or_else(|| n.checked_sub(1).and_then(|m| built.get(m)));
            let Some(neighbour) = neighbour else { continue };
            let own = runs(rib.line.line.a, rib.line.d, rib.pieces(), sec.w);
            let ends = b.ends(fam)?;
            b.along(rib, neighbour, &ends, &own, (pitch, least))?;
        }
    }
    Ok(b.out)
}

struct Builder<'a, 'r, S: KeepOutSource + ?Sized> {
    c: &'a CrossCtx<'a, S>,
    k: u32,
    ribs: &'a [LobeRib<'r>],
    out: CrossOut,
    index: u32,
    kept: Vec<KeepOut>,
}

impl<S: KeepOutSource + ?Sized> Builder<'_, '_, S> {
    /// Every built piece end of the families other than `fam`, the cross pieces laid so far included (`_ends`).
    fn ends(&self, fam: u32) -> Result<Vec<End>, RoofError> {
        let mut shapes: Vec<&crate::joint::mitre::Shape> = Vec::new();
        for r in self.ribs.iter().filter(|r| r.line.family != fam) {
            shapes.extend(r.pieces());
        }
        for (_, parts) in &self.out.pieces {
            shapes.extend(parts.iter().filter(|p| p.kind == PartKind::Piece).map(|p| &p.shape));
        }
        ends_of(shapes)
    }

    /// The pieces along one rib's uncrossed stretches (`_along`).
    fn along(
        &mut self,
        rib: &LobeRib<'_>,
        neighbour: &LobeRib<'_>,
        ends: &[End],
        own: &[(f64, f64)],
        (pitch, least): (f64, f64),
    ) -> Result<(), RoofError> {
        let sec = self.c.parts.rules.sec;
        let found = crossings(rib.line.line.a, rib.line.d, ends, sec.w + sec.h);
        let extents: Vec<(f64, f64)> = if rib.line.family == FIRST {
            rib.out.extent.into_iter().collect()
        } else {
            own.to_vec()
        };
        for extent in extents {
            let limit = f64::from(UNCROSSED_PITCHES) * pitch;
            for (a, z, bearing) in uncrossed(extent, &found, limit, rib.line.d, least) {
                let Some(bearing) = bearing.or_else(|| nearest(ends, rib.line.xy(a), rib.line.d, least)) else {
                    self.out.no_bearing += 1;
                    continue;
                };
                let step = py_max(
                    pitch,
                    f64::from(CROSS_CLEAR_WIDTHS) * sec.w / cross2(rib.line.d, bearing).abs(),
                );
                let mut s = a + step;
                while s <= z - step {
                    self.piece(rib, neighbour, rib.line.xy(s), bearing)?;
                    s += step;
                }
            }
        }
        Ok(())
    }

    /// The hole a cross line `r` makes in built rib `other`, its faces holding `other`'s built solids there (not its
    /// side planes), when `other` is built where they meet and `r` crosses it (`_crosses`).
    fn hole_in(&self, r: &RibLine, other: &LobeRib<'_>) -> Result<Option<Hole>, RoofError> {
        let Some(extent) = other.out.extent else {
            return Ok(None);
        };
        let p = &self.c.parts;
        let Some((lo, hi, f0, f1)) = hole(p.sh, p.rules, r, &other.line, &other.frames.pieces(), extent)? else {
            return Ok(None);
        };
        let od = other.line.d;
        let rel = r.line.a - other.line.line.a;
        let (x0, x1) = (rel.x * od.x + rel.y * od.y, r.d.x * od.x + r.d.y * od.y);
        let (e0, e1) = (x0 + lo * x1, x0 + hi * x1);
        let (a0, a1) = if e1 < e0 { (e1, e0) } else { (e0, e1) };
        let slack = p.rules.slack;
        let mut solids = Vec::new();
        for bp in &other.out.pieces {
            if bp.s0 <= a1 + slack
                && bp.s1 >= a0 - slack
                && let Some(part) = other.out.parts.get(bp.part)
            {
                solids.push(part_planes(part)?);
            }
        }
        for part in other.out.parts.iter().filter(|p| p.kind != PartKind::Piece) {
            solids.push(part_planes(part)?);
        }
        if solids.is_empty() {
            return Ok(None);
        }
        let with = |f: Face| Face {
            solids: solids.clone(),
            sides: Vec::new(),
            ..f
        };
        let (f0, f1) = (with(f0), with(f1));
        let crosses = f0.near.m.x * f1.near.m.x + f0.near.m.y * f1.near.m.y < 0.0;
        Ok(crosses.then_some((lo, hi, f0, f1)))
    }

    /// One cross piece from `rib` at plan point `x` toward `neighbour` along `bearing` (`_piece`).
    fn piece(&mut self, rib: &LobeRib<'_>, neighbour: &LobeRib<'_>, x: Vec2, bearing: Vec2) -> Result<(), RoofError> {
        let nl = &neighbour.line;
        let along = (x.x - nl.line.a.x) * nl.d.x + (x.y - nl.line.a.y) * nl.d.y;
        let r#ref = nl.xy(along.clamp(0.0, nl.length));
        let side = cross2(rib.line.d, r#ref - x);
        let d = if cross2(rib.line.d, bearing) * side > 0.0 {
            bearing
        } else {
            bearing * -1.0
        };
        let length = f64::from(CROSS_REACH_PITCHES) * RoofDims::RIB_PITCH;
        self.index += 1;
        let index = self.index;
        if index >= FAMILY_STRIDE {
            return Err(RoofError::Rib("a lobe holds more cross pieces than FAMILY_STRIDE"));
        }
        let line = Line {
            index: index as usize,
            a: x - d * length,
            b: x + d * length,
            ..rib.line.line
        };
        let r = RibLine {
            family: CROSS,
            pos: index as usize,
            line,
            d,
            length: 2.0 * length,
            ..rib.line.clone()
        };
        let key = RibKey {
            lobe: self.k,
            family: CROSS,
            index,
        };
        let mut holes: Vec<(Hole, usize)> = Vec::new();
        for (i, other) in self.ribs.iter().enumerate() {
            if let Some(h) = self.hole_in(&r, other)? {
                holes.push((h, i));
            }
        }
        let me = self
            .ribs
            .iter()
            .position(|o| o.line.family == rib.line.family && o.line.pos == rib.line.pos);
        let own = holes
            .iter()
            .position(|(h, o)| Some(*o) == me && h.0 <= length && length <= h.1);
        let after = own.and_then(|j| {
            let end = holes[j].0.1;
            holes
                .iter()
                .enumerate()
                .filter(|(_, (h, _))| h.0 > end)
                .min_by(|a, b| a.1.0.0.total_cmp(&b.1.0.0))
                .map(|(i, _)| i)
        });
        let (Some(start), Some(end)) = (own, after) else {
            self.out.tries.push(CrossTry {
                index,
                rib: rib.out.rib,
                what: Try::Left,
            });
            return Ok(());
        };
        let (s, e) = (&holes[start].0, &holes[end].0);
        if e.0 - s.1 < self.c.parts.rules.coplanar_set {
            self.out.tries.push(CrossTry {
                index,
                rib: rib.out.rib,
                what: Try::Short,
            });
            return Ok(());
        }
        let (mut first, mut last) = (s.3.clone(), e.2.clone());
        for (i, (h, _)) in holes.iter().enumerate() {
            if i != start && h.0 < s.1 && h.1 > s.0 {
                first = first.merged(&h.3);
            }
            if i != end && h.0 < e.1 && h.1 > e.0 {
                last = last.merged(&h.2);
            }
        }
        let run = Run {
            a: s.1,
            b: e.0,
            start: Some(first),
            end: Some(last),
            inner: Vec::new(),
        };
        let laid = lay_run(&self.c.lobe, &r, &run)?;
        let frames = RibFrames {
            rib: key,
            pos: r.pos,
            span: crate::lattice::crossings::RibSpan { s0: run.a, s1: run.b },
            runs: vec![laid],
            extent: None,
        };
        self.lay(&frames)?;
        self.out.tries.push(CrossTry {
            index,
            rib: rib.out.rib,
            what: Try::Built,
        });
        Ok(())
    }

    /// A built cross piece's parts, landed on the lobe's ribs and placed against the keep-outs and the pieces before.
    fn lay(&mut self, frames: &RibFrames) -> Result<(), RoofError> {
        let [clear, pad, land] = classes()?;
        let own = class(LATTICE)?;
        let both = Both(self.c.source, self.kept.as_slice());
        let mut landed = Vec::new();
        for r in self.ribs {
            for p in &r.out.parts {
                landed.push((p.shape.c, part_planes(p)?));
            }
        }
        let landing = Landing {
            source: &both,
            classes: &land,
            landed,
        };
        let pads = PadRule {
            source: &both,
            classes: &pad,
            owner: self.c.owner,
            own: &own,
        };
        let reserve = Reserve {
            source: &both,
            classes: &clear,
            least: self.c.parts.rules.coplanar_set,
            tol: self.c.parts.joint.tol,
        };
        let got = rib_parts(&self.c.parts, frames, &landing, &pads, &reserve)?;
        self.out.counts = self.out.counts.plus(got.counts);
        let contact = keepout::Clearance::new(crate::names::keepout::CONTACT, 0.0)?;
        for p in &got.parts {
            let solid = if p.kind.wedge() {
                p.shape.wedge_solid()?
            } else {
                p.shape.block_solid()?
            };
            self.kept.push(KeepOut::inflated(
                self.c.owner.clone(),
                own.clone(),
                &solid,
                contact.clone(),
            )?);
        }
        self.out.pieces.push((frames.rib.index, got.parts));
        Ok(())
    }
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
