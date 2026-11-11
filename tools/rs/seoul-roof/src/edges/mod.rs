//! The edges (layer 2, package P10): the end frames, the mouths and the arrival with its return, the tower edges and
//! the spines' uplights; the mouths, arrival and tower edges reserve `structure`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::{EndFrame, LineBand, MouthPlan};

use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{ARRIVAL, END_FRAMES, Layer, MOUTH, SPINE_CURVE, SPINE_LIGHTS, TOWER_EDGE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::{shell_id, tower_kind_id};
use seoul_core::facts::tower_key::TowerKey;

/// `roof.end_frames.main`.
pub fn end_frames_id() -> Result<NodeId, RoofError> {
    ids::roof(END_FRAMES, MAIN)
}

/// The end frames: per tower in seat order, its left and right.
pub fn build_end_frames(_inputs: &BuildInputs) -> BuildResult<Vec<[EndFrame; 2]>> {
    unported(END_FRAMES)
}

/// A mouth: its rows, `structure` keep-outs and plan.
pub fn build_mouth(_inputs: &BuildInputs, _towers: [TowerKey; 2]) -> BuildResult<MouthPlan> {
    unported(MOUTH)
}

/// The arrival mouth and its return: rows, `structure` keep-outs, its plan and the return's light band.
pub fn build_arrival(_inputs: &BuildInputs, _towers: [TowerKey; 2]) -> BuildResult<(MouthPlan, LineBand)> {
    unported(ARRIVAL)
}

/// A tower edge: rows and `structure` keep-outs.
pub fn build_tower_edge(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<()> {
    unported(TOWER_EDGE)
}

/// A spine's uplights.
pub fn build_spine_lights(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<()> {
    unported(SPINE_LIGHTS)
}

/// `roof.end_frames.main`: the shell.
pub fn end_frames_node(ctx: &NodeCtx) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary).node(&shell_id()?)?;
    element_node(ctx, END_FRAMES, MAIN, inputs, build_end_frames)
}

/// `roof.mouth.<AB>`: the shell, the end frames, then `consts` (the Kit fields it reads).
pub fn mouth_node(ctx: &NodeCtx, ab: [TowerKey; 2], consts: &[SourceId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .node(&end_frames_id()?)?
        .sources(consts);
    element_node(ctx, MOUTH, &ids::mouth_key(ab[0], ab[1]), inputs, move |i| {
        build_mouth(i, ab)
    })
}

/// `roof.arrival.<AB>`: the shell, the end frames, then `consts`.
pub fn arrival_node(ctx: &NodeCtx, ab: [TowerKey; 2], consts: &[SourceId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .node(&end_frames_id()?)?
        .sources(consts);
    element_node(ctx, ARRIVAL, &ids::mouth_key(ab[0], ab[1]), inputs, move |i| {
        build_arrival(i, ab)
    })
}

/// `roof.tower_edge.<T>`: the shell, the end frames, the tower's spine curve, then the keep-out tiles holding its fin.
pub fn tower_edge_node(ctx: &NodeCtx, t: TowerKey, fin_tiles: &[NodeId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .node(&end_frames_id()?)?
        .node(&tower_kind_id(SPINE_CURVE, t)?)?
        .nodes(fin_tiles)?;
    element_node(ctx, TOWER_EDGE, ids::tower_key(t), inputs, move |i| {
        build_tower_edge(i, t)
    })
}

/// `roof.spine_lights.<T>`: the tower's spine curve, then the keep-out tiles holding its fin.
pub fn spine_lights_node(ctx: &NodeCtx, t: TowerKey, fin_tiles: &[NodeId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&tower_kind_id(SPINE_CURVE, t)?)?
        .nodes(fin_tiles)?;
    element_node(ctx, SPINE_LIGHTS, ids::tower_key(t), inputs, move |i| {
        build_spine_lights(i, t)
    })
}
