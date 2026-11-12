//! `production.fixture.<BindingKey>` and `production.sensor.<archive id>` (layer 3, package PR5): one fixture's model
//! `Rig/<group>/<BindingKey>` with its `Fixture*` attributes, meeting its mount surface, reserving `ring-mount` (a
//! ring-hung unit) and `stadium-rig-clearance`; and a sensor's or monitor's model under `Sensors`, tagged
//! `SeoulNonShow`, reserving `stadium-rig-clearance`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::ProductionError;
use crate::names::ids;
use crate::names::kinds::{FIXTURE, Layer, SENSOR};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::show::fixturelist::fixture_rows_id;
use crate::show::monitors::monitors_id;

/// A fixture node's key and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct FixtureSpec {
    /// Its BindingKey.
    pub key: String,
    /// The nodes whose outputs give its mount surface (a ring, a portal member, a compound's index, the Stadium's
    /// interfaces for the fascia).
    pub mounts: Vec<NodeId>,
    /// The source items its model reads (Kit.Detail and Kit.Light fields, a mounting archive box).
    pub sources: Vec<SourceId>,
}

/// `production.fixture.<BindingKey>`.
pub fn fixture_id(key: &str) -> Result<NodeId, ProductionError> {
    ids::production(FIXTURE, key)
}

/// `production.sensor.<archive id>`.
pub fn sensor_id(id: &str) -> Result<NodeId, ProductionError> {
    ids::production(SENSOR, id)
}

/// A fixture's model.
pub fn build_fixture(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(FIXTURE)
}

/// A sensor's or monitor's model.
pub fn build_sensor(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(SENSOR)
}

/// `production.fixture.<BindingKey>`: the fixture rows, its mounts, then its sources.
pub fn fixture_node(ctx: &NodeCtx, spec: &FixtureSpec) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&fixture_rows_id()?)?
        .nodes(&spec.mounts)?
        .sources(&spec.sources);
    element_node(ctx, FIXTURE, &spec.key, inputs, build_fixture)
}

/// `production.sensor.<archive id>`: the monitors (a moved monitor's place), then its archive object.
pub fn sensor_node(ctx: &NodeCtx, id: &str, sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Tables).node(&monitors_id()?)?.sources(sources);
    element_node(ctx, SENSOR, id, inputs, build_sensor)
}
