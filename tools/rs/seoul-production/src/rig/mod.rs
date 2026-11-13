//! The rig's members (package PR3): the rings ([`rings`], `seoul_production_rings.py` and the Rig table's `_rings`),
//! the cross members ([`cross`]), the PA hangs ([`pa`]) with their rams ([`rams`], `seoul_production_rams.py`), and
//! the ring hangers under the Roof's spine curves ([`hangers`], `seoul_production_spines.py`). Each member's pure rule
//! reads archive objects as a slice ([`of_role`] picks a role's, in the slice's order) and the frames; its node reads
//! the same objects from its declared source items ([`archive_objects`]).

pub mod cross;
pub mod hangers;
pub mod pa;
pub mod rams;
pub mod rings;

use graph::{BuildError, BuildInputs, NodeId, SourceId};
use seoul_core::ElementId;
use seoul_core::archive::Object;
use seoul_core::facts::RigRing;
use seoul_core::sources::{ARCHIVE_SOURCE, object_from};

use crate::error::ProductionError;
use crate::names::ids::link;
use crate::names::kinds::Layer;
use crate::node::ElementOut;
use crate::rig::rings::ring_ids;

/// The objects of `role`, in `objects`' order (`ctx.role`).
#[must_use]
pub fn of_role<'a>(objects: &'a [Object], role: &str) -> Vec<&'a Object> {
    objects.iter().filter(|o| o.role == role).collect()
}

/// The objects of `role`, by id (`sorted(ctx.role(role), key=lambda o: o["id"])`).
#[must_use]
pub fn by_id<'a>(objects: &'a [Object], role: &str) -> Vec<&'a Object> {
    let mut out = of_role(objects, role);
    out.sort_by(|a, b| a.id.cmp(&b.id));
    out
}

/// `_one`: the one object of `role`; an error for none or several.
pub fn one<'a>(objects: &'a [Object], role: &str) -> Result<&'a Object, ProductionError> {
    match of_role(objects, role).as_slice() {
        [o] => Ok(o),
        found => Err(ProductionError::Name(format!(
            "the archive has {} {role}, expected one",
            found.len()
        ))),
    }
}

/// Every archive object among a node's declared source items (`archive.<id>`), in their order.
pub fn archive_objects(inputs: &BuildInputs, sources: &[SourceId]) -> Result<Vec<Object>, BuildError> {
    let prefix = format!("{ARCHIVE_SOURCE}.");
    sources
        .iter()
        .filter_map(|s| s.as_str().strip_prefix(&prefix))
        .map(|id| object_from(inputs, id))
        .collect()
}

/// The element id of a node.
pub fn element_of(id: &NodeId) -> Result<ElementId, ProductionError> {
    Ok(ElementId::new(id.as_str())?)
}

/// The rings' facts from their nodes, in order.
pub fn rings_from(inputs: &BuildInputs, reader: Layer, rings: &[String]) -> Result<Vec<RigRing>, graph::BuildError> {
    ring_ids(rings)?
        .iter()
        .map(|id| Ok(inputs.get::<ElementOut<RigRing>>(&link(reader, id)?)?.facts))
        .collect()
}
