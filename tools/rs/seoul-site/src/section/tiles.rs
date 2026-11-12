//! The keep-out tiles the pieces read (design section 3: the lamps read `paved`, the groves `paved` and `lawn`): one
//! node per tile of [`grid`] a fill's keep-outs touch (`keepout::TileGrid`), built in the pieces' layer from the fills
//! whose keep-out bounds touch it, its output their keep-outs there (`keepout::TileKeepOuts`). A piece node reads every
//! tile, so a fill's tops changing rebuilds the tiles it touches and the pieces, and nothing else.

use std::collections::{BTreeMap, BTreeSet};

use cache::FingerprintBuilder;
use geom::Vec3;
use graph::{BuildInputs, Node, NodeId};
use keepout::{KeepOut, TILE_KIND, TileGrid, TileKeepOuts, TileKey, bounds_of, tile_node_id};
use seoul_core::element::TOOL;
use seoul_core::node::{NodeCode, link, params_domain};

use crate::ElementOut;
use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids::SECTION;
use crate::names::kinds::Layer;
use crate::node::NodeCtx;

/// A tile's edge, studs. The tiles only group the fills' keep-outs for the cache (a piece reads every tile, so its
/// result never depends on this); one tile spans a few hundred paving slabs, so a fill's change rebuilds a handful.
pub const TILE_EDGE: f64 = 256.0;

/// The tile grid, from the plan's origin.
pub fn grid() -> Result<TileGrid, SiteError> {
    Ok(TileGrid::new(Vec3::ZERO, TILE_EDGE)?)
}

/// The tile nodes over `fills` (each fill's id and keep-outs), in key order, each reading the fills that touch it.
pub fn tile_nodes(ctx: &NodeCtx, fills: &[(NodeId, Vec<KeepOut>)]) -> Result<Vec<Node>, SiteError> {
    let g = grid()?;
    let mut producers = Vec::new();
    let mut keys = BTreeSet::new();
    for (id, keep_outs) in fills {
        if let Some(b) = bounds_of(keep_outs)? {
            keys.extend(g.tiles_touching(&b)?);
            producers.push((id.clone(), b));
        }
    }
    keys.into_iter()
        .map(|key| {
            let inputs = g.tile_producers(&producers, key)?;
            tile_node(ctx, g, key, inputs)
        })
        .collect()
}

/// A tile's key as its node's key text.
fn key_text(key: TileKey) -> String {
    format!("{}.{}.{}", key.i, key.j, key.k)
}

/// The tile `key`'s node over the fills `fills`.
fn tile_node(ctx: &NodeCtx, g: TileGrid, key: TileKey, fills: Vec<NodeId>) -> Result<Node, SiteError> {
    let id = tile_node_id(TOOL, SECTION, key)?;
    let inputs = fills
        .iter()
        .map(|f| link(Layer::Pieces, f))
        .collect::<Result<Vec<_>, SiteError>>()?;
    let params = FingerprintBuilder::new(&params_domain(SECTION))
        .str(TILE_KIND)
        .str(&key_text(key))
        .finish();
    Ok(Node::new(
        id,
        TILE_KIND,
        ctx.code(),
        params,
        inputs.clone(),
        move |i: &BuildInputs| {
            let mut lists = Vec::with_capacity(inputs.len());
            for input in &inputs {
                let out: ElementOut<FillFacts> = i.get(input)?;
                lists.push(out.keep_outs);
            }
            let tile = TileKeepOuts::build(&g, key, &lists).map_err(SiteError::from)?;
            Ok(graph::encode(&tile)?)
        },
    ))
}

/// The tiles' ids among `outputs`' keys, in order.
#[must_use]
pub fn tile_ids<V>(outputs: &BTreeMap<NodeId, V>) -> Vec<NodeId> {
    outputs.keys().filter(|id| id.kind() == TILE_KIND).cloned().collect()
}
