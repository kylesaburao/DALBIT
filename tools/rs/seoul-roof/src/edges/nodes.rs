//! The edge nodes: each kind's build (its inputs decoded, its plan laid, its blocking checks asserted, its rows written
//! and its parts reserved) and its node.

use graph::{BuildError, BuildInputs, Node, NodeId, SourceId};
use seoul_core::consts::wall::{SHOE_END_REACH_ALONG, SHOE_REACH_ALONG, pier_bearings};
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{EndFrame, LineBand, MouthPlan, MouthTrim, SpineCurve};
use seoul_core::frames::PLAN_FROM_ARCHIVE;
use seoul_core::rows::writer::ElementWriter;
use seoul_core::sources::kit_path;
use seoul_core::{ElementId, ElementRows};
use seoul_roofshell::ShellEval;
use seoul_roofshell::slides::Shoes;

use crate::edges::consts::{EdgeKit, KIT_PATHS};
use crate::edges::emit::{Beam, beam_rows, model, sid, spine_rows, tower_rows};
use crate::edges::error::{self, EdgesError};
use crate::edges::frames::Role;
use crate::edges::mouth::Mouth;
use crate::edges::{arrival, checks, frames, lights, lineband, mouth, tower, trim};
use crate::element::ElementOut;
use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::keepout::structure_keep_outs;
use crate::names::kinds::{ARRIVAL, END_FRAMES, Layer, MOUTH, SPINE_CURVE, SPINE_LIGHTS, TOWER_EDGE};
use crate::names::rows::source;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::{shell_id, tower_kind_id};

/// `roof.end_frames.main`.
pub fn end_frames_id() -> Result<NodeId, RoofError> {
    ids::roof(END_FRAMES, MAIN)
}

/// An edges result as a build's.
fn built<T>(r: error::Result<T>) -> Result<T, BuildError> {
    r.map_err(|e| RoofError::from(e).into())
}

/// The wall's top shoes (`seoul_roof_edges.wall_shoes`): the radials at the pier bearings turned to plan angles, and
/// their reaches.
#[must_use]
pub fn wall_shoes() -> Shoes {
    Shoes {
        angles: pier_bearings().into_iter().map(|b| b + PLAN_FROM_ARCHIVE).collect(),
        reach: SHOE_REACH_ALONG,
        end_reach: SHOE_END_REACH_ALONG,
    }
}

/// `consts` and the Kit values' source items every edge node declares ([`KIT_PATHS`]) not already among them.
fn kit_sources(consts: &[SourceId]) -> Result<Vec<SourceId>, RoofError> {
    let mut out = consts.to_vec();
    for path in KIT_PATHS {
        let id = kit_path(path)?;
        if !out.contains(&id) {
            out.push(id);
        }
    }
    Ok(out)
}

/// The shell's output.
fn shell(inputs: &BuildInputs) -> Result<ShellData, BuildError> {
    Ok(inputs.node::<ElementOut<ShellData>>(&shell_id()?)?.facts)
}

/// The end frames' output.
fn frames_of(inputs: &BuildInputs) -> Result<Vec<[EndFrame; 2]>, BuildError> {
    Ok(inputs.node::<ElementOut<Vec<[EndFrame; 2]>>>(&end_frames_id()?)?.facts)
}

/// Tower t's spine curve.
fn curve_of(inputs: &BuildInputs, t: TowerKey) -> Result<SpineCurve, BuildError> {
    Ok(inputs
        .node::<ElementOut<SpineCurve>>(&tower_kind_id(SPINE_CURVE, t)?)?
        .facts)
}

/// Tower t's index in the shell's order.
fn seat_of(s: &ShellData, t: TowerKey) -> Result<usize, BuildError> {
    built(
        s.seats
            .iter()
            .position(|seat| seat.key == t)
            .ok_or(EdgesError::NoTower(t)),
    )
}

/// The mouth from tower `ab[0]` to `ab[1]`: its index, checked to run between them.
fn mouth_of(s: &ShellData, ab: [TowerKey; 2]) -> Result<usize, BuildError> {
    let k = seat_of(s, ab[0])?;
    let next = s.seats.get((k + 1) % s.seats.len()).map(|seat| seat.key);
    built(if next == Some(ab[1]) {
        Ok(k)
    } else {
        Err(EdgesError::NoTower(ab[1]))
    })
}

/// A node's writer.
fn writer(kind: &str, key: &str) -> Result<ElementWriter, RoofError> {
    Ok(ElementWriter::new(ElementId::new(ids::roof(kind, key)?.as_str())?))
}

/// The output: the rows, each part reserved as `structure` when `reserve`, and the facts.
fn out<F>(owner: &NodeId, rows: ElementRows, reserve: bool, facts: F) -> BuildResult<F> {
    let keep_outs = if reserve {
        structure_keep_outs(owner, &rows)?
    } else {
        Vec::new()
    };
    Ok(ElementOut {
        rows,
        keep_outs,
        facts,
        layout: (),
    })
}

/// The end frames: per tower in seat order, its left and right.
pub fn build_end_frames(inputs: &BuildInputs) -> BuildResult<Vec<[EndFrame; 2]>> {
    let s = shell(inputs)?;
    let frames = built(frames::end_frames(&s))?;
    let rows = writer(END_FRAMES, MAIN)?.finish();
    out(&end_frames_id()?, rows, false, frames)
}

/// Checks a mouth's ends are the end frames' (a meeting end has none).
fn same_ends(m: &Mouth, frames: &[[EndFrame; 2]], n: usize) -> Result<(), BuildError> {
    let left = frames.get(m.k).map(|f| &f[0]);
    let right = frames.get((m.k + 1) % n).map(|f| &f[1]);
    let ok = left == Some(&m.ends[0].frame()) && (m.ends[1].role == Role::Meet || right == Some(&m.ends[1].frame()));
    built(if ok { Ok(()) } else { Err(EdgesError::EndFrames(m.k)) })
}

/// A mouth's blocking checks.
fn mouth_checks(m: &Mouth) -> error::Result<()> {
    checks::light_line(&m.name, &m.at, &m.lit, m.length)?;
    checks::uplight_count(&m.name, m.uplights.len(), &m.windows, m.length)?;
    checks::uplight_window(m)
}

/// The output of a node laying mouth `m` (with any return) as `rows`: each part reserved as `structure`, then the
/// mouth's trim as `mouth-trim` and `line-front` (`trim`), and the facts `facts` makes of its plan and trim.
fn mouth_out<F>(
    owner: &NodeId,
    rows: ElementRows,
    m: &Mouth,
    kit: &EdgeKit,
    facts: impl FnOnce(MouthPlan, MouthTrim) -> F,
) -> BuildResult<F> {
    let mut keep_outs = structure_keep_outs(owner, &rows)?;
    let k = u32::try_from(m.k).map_err(|_| RoofError::from(EdgesError::Index("a mouth", m.k)))?;
    let t = trim::trim(owner, &rows, &m.name, k, kit)?;
    keep_outs.extend(t.keep_outs);
    Ok(ElementOut {
        rows,
        keep_outs,
        facts: facts(built(m.plan())?, t.trim),
        layout: (),
    })
}

/// A mouth: its rows, `structure`, `mouth-trim` and `line-front` keep-outs, its plan and its trim.
pub fn build_mouth(inputs: &BuildInputs, ab: [TowerKey; 2]) -> BuildResult<(MouthPlan, MouthTrim)> {
    let (s, frames, kit) = (shell(inputs)?, frames_of(inputs)?, EdgeKit::from_inputs(inputs)?);
    let k = mouth_of(&s, ab)?;
    if s.return_edge(k).is_some() {
        return Err(RoofError::from(EdgesError::Arrival(k)).into());
    }
    let m = built(mouth::mouth(&s, k, &wall_shoes(), &kit))?;
    same_ends(&m, &frames, s.seats.len())?;
    built(mouth_checks(&m))?;
    let key = ids::mouth_key(ab[0], ab[1]);
    let mut w = writer(MOUTH, &key)?;
    built(sid(source::MOUTH_EDGE, k).and_then(|id| {
        let at = model(&mut w, &m.name, id)?;
        beam_rows(&mut w, &at, &Beam::from(&m), &kit)
    }))?;
    mouth_out(&ids::roof(MOUTH, &key)?, w.finish(), &m, &kit, |plan, t| (plan, t))
}

/// The arrival mouth and its return: rows, `structure` keep-outs (the mouth's trim also `mouth-trim` and
/// `line-front`), the mouth's plan, the return's light band and the mouth's trim.
pub fn build_arrival(inputs: &BuildInputs, ab: [TowerKey; 2]) -> BuildResult<(MouthPlan, LineBand, MouthTrim)> {
    let (s, frames, kit) = (shell(inputs)?, frames_of(inputs)?, EdgeKit::from_inputs(inputs)?);
    let k = mouth_of(&s, ab)?;
    let (m, r) = built(arrival::arrival(&s, k, &wall_shoes(), &kit))?;
    same_ends(&m, &frames, s.seats.len())?;
    built(mouth_checks(&m))?;
    built(checks::light_line(&r.name, &[r.at], &r.lit, r.span))?;
    built(checks::uplight_count(&r.name, r.uplights.len(), &[], r.span))?;
    let key = ids::mouth_key(ab[0], ab[1]);
    let mut w = writer(ARRIVAL, &key)?;
    let rows = (|| {
        let at_m = model(&mut w, &m.name, sid(source::MOUTH_EDGE, k)?)?;
        let at_r = model(&mut w, &r.name, sid(source::RETURN_EDGE, k)?)?;
        beam_rows(&mut w, &at_m, &Beam::from(&m), &kit)?;
        beam_rows(&mut w, &at_r, &Beam::from(&r), &kit)
    })();
    built(rows)?;
    let band = built(lineband::line_band(&r).and_then(|b| b.fact()))?;
    mouth_out(&ids::roof(ARRIVAL, &key)?, w.finish(), &m, &kit, |plan, t| {
        (plan, band, t)
    })
}

/// A tower edge: rows and `structure` keep-outs.
pub fn build_tower_edge(inputs: &BuildInputs, t: TowerKey) -> BuildResult<()> {
    let (s, frames, kit) = (shell(inputs)?, frames_of(inputs)?, EdgeKit::from_inputs(inputs)?);
    let curve = curve_of(inputs, t)?;
    let i = seat_of(&s, t)?;
    let f = built(frames.get(i).ok_or(EdgesError::NoTower(t)))?;
    let te = built(tower::tower_edge(&s, i, f, &curve, &kit))?;
    built(checks::uplights_some(
        &te.name,
        te.runs.iter().map(|r| r.uplights.len()).sum(),
    ))?;
    let key = ids::tower_key(t);
    let mut w = writer(TOWER_EDGE, key)?;
    built(sid(source::TOWER_EDGE, i).and_then(|id| {
        let at = model(&mut w, &te.name, id)?;
        tower_rows(&mut w, &at, &te, &kit)
    }))?;
    out(&ids::roof(TOWER_EDGE, key)?, w.finish(), true, ())
}

/// A spine's uplights.
pub fn build_spine_lights(inputs: &BuildInputs, t: TowerKey) -> BuildResult<()> {
    let (s, kit) = (shell(inputs)?, EdgeKit::from_inputs(inputs)?);
    let curve = curve_of(inputs, t)?;
    let i = seat_of(&s, t)?;
    let sp = built(lights::spine_lights(i, &curve, &kit))?;
    built(checks::uplights_some(&sp.name, sp.stations))?;
    let key = ids::tower_key(t);
    let mut w = writer(SPINE_LIGHTS, key)?;
    built(sid(source::SPINE_LIGHT, i).and_then(|id| {
        let at = model(&mut w, &sp.name, id)?;
        spine_rows(&mut w, &at, &sp)
    }))?;
    out(&ids::roof(SPINE_LIGHTS, key)?, w.finish(), false, ())
}

/// `roof.end_frames.main`: the shell.
pub fn end_frames_node(ctx: &NodeCtx) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary).node(&shell_id()?)?;
    element_node(ctx, END_FRAMES, MAIN, inputs, build_end_frames)
}

/// `roof.mouth.<AB>`: the shell, the end frames, then `consts` (the Kit fields it reads) and the edges' Kit values.
pub fn mouth_node(ctx: &NodeCtx, ab: [TowerKey; 2], consts: &[SourceId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .node(&end_frames_id()?)?
        .sources(&kit_sources(consts)?);
    element_node(ctx, MOUTH, &ids::mouth_key(ab[0], ab[1]), inputs, move |i| {
        build_mouth(i, ab)
    })
}

/// `roof.arrival.<AB>`: the shell, the end frames, then `consts` and the edges' Kit values.
pub fn arrival_node(ctx: &NodeCtx, ab: [TowerKey; 2], consts: &[SourceId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .node(&end_frames_id()?)?
        .sources(&kit_sources(consts)?);
    element_node(ctx, ARRIVAL, &ids::mouth_key(ab[0], ab[1]), inputs, move |i| {
        build_arrival(i, ab)
    })
}

/// `roof.tower_edge.<T>`: the shell, the end frames, the tower's spine curve and the edges' Kit values.
pub fn tower_edge_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .node(&end_frames_id()?)?
        .node(&tower_kind_id(SPINE_CURVE, t)?)?
        .sources(&kit_sources(&[])?);
    element_node(ctx, TOWER_EDGE, ids::tower_key(t), inputs, move |i| {
        build_tower_edge(i, t)
    })
}

/// `roof.spine_lights.<T>`: the shell (the tower's place in its order), the tower's spine curve and the edges' Kit
/// values.
pub fn spine_lights_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .node(&tower_kind_id(SPINE_CURVE, t)?)?
        .sources(&kit_sources(&[])?);
    element_node(ctx, SPINE_LIGHTS, ids::tower_key(t), inputs, move |i| {
        build_spine_lights(i, t)
    })
}
