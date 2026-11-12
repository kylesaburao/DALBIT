//! The Site's run end to end (design section 4, package S8) and its page: [`build_all`] runs layers 1 to 4, each as one
//! graph on an `Executor`, every node registered from plans read off the layers before ([`plans`]) and fed its source
//! items ([`sources`]), the pieces' keep-out tiles built in their layer ([`tiles`]); [`SiteBuild`] holds every node's
//! output, the fills and pieces in `FILL_ORDER`. [`page`] writes `SeoulPlanSite.luau` from it; [`entry`] is the page
//! entry (`site_plan`).
//!
//! - **Layers.** A node's input from an earlier layer is a source item of the producer's id text under its output hash
//!   (`names::ids::link`), so a layer's graph holds its own nodes and the items they declare.
//! - **The Towers' forms.** With Stage A's footprints (`RepoInputs::footprints`), `seoul.towers.form.<T>` runs in
//!   layer 1 (seoul-towers' node and sources): they read the placed forms as the Towers make them. Stage B's read b6's
//!   Towers facts instead.

pub mod entry;
pub mod page;
pub mod plans;
pub mod sources;
pub mod tiles;

use std::collections::{BTreeMap, BTreeSet};
use std::path::Path;

use graph::{Executor, Graph, InputId, NodeId, SourceId};
use seoul_core::facts::tower_key::TowerKey;
use serde::de::DeserializeOwned;

use crate::checks::outcome::SiteOutcome;
use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::node::NodeCtx;
use crate::primaries::footprint::FootprintSource;
use crate::primaries::view::{SiteView, ViewInputs};
use crate::register;
use crate::{ElementOut, inputs, primaries};
pub use sources::{NodeOutput, RepoInputs};

/// The Site built: every node's output by id, and the fills and pieces in `FILL_ORDER` (each kind's keys in its lay
/// order), before page writing.
#[derive(Clone, Debug)]
pub struct SiteBuild {
    /// Every node's output (layers 1 to 5, the Towers' forms and the keep-out tiles).
    pub outputs: BTreeMap<NodeId, NodeOutput>,
    /// The layer 1 and 2 facts.
    pub view: ViewInputs,
    /// The fills, in `register_fill`'s order (`FILL_ORDER`).
    pub fills: Vec<NodeId>,
    /// The pieces' nodes, in `register_pieces`' order.
    pub pieces: Vec<NodeId>,
    /// The check nodes layer 5 ran (`checks::plan`'s), in id order; none when the checks weren't asked for.
    pub checks: Vec<NodeId>,
}

impl SiteBuild {
    /// Node `id`'s output, decoded.
    pub fn get<T: DeserializeOwned>(&self, id: &NodeId) -> Result<T, SiteError> {
        decode(&self.outputs, id)
    }

    /// Every check node's outcomes, in id order.
    pub fn outcomes(&self) -> Result<Vec<SiteOutcome>, SiteError> {
        let mut out = Vec::new();
        for id in &self.checks {
            out.extend(self.get::<ElementOut<Vec<SiteOutcome>>>(id)?.facts);
        }
        Ok(out)
    }

    /// The Site's view of the layer 1 and 2 facts.
    pub fn site_view(&self) -> Result<SiteView, SiteError> {
        SiteView::assemble(self.view.clone())
    }

    /// The fills' and pieces' outputs in `FILL_ORDER`, with their ids.
    pub fn elements(&self) -> Result<Vec<(NodeId, ElementOut<FillFacts>)>, SiteError> {
        self.fills
            .iter()
            .chain(&self.pieces)
            .map(|id| Ok((id.clone(), self.get(id)?)))
            .collect()
    }
}

/// Node `id`'s output in `outputs`, decoded.
pub fn decode<T: DeserializeOwned>(outputs: &BTreeMap<NodeId, NodeOutput>, id: &NodeId) -> Result<T, SiteError> {
    let out = outputs
        .get(id)
        .ok_or_else(|| SiteError::Name(format!("the run has no output of {id}")))?;
    graph::decode(&out.bytes).map_err(|e| SiteError::Name(format!("{id}: {e}")))
}

/// A layer node's facts, decoded.
fn facts<T: DeserializeOwned>(outputs: &BTreeMap<NodeId, NodeOutput>, id: &NodeId) -> Result<T, SiteError> {
    Ok(decode::<ElementOut<T>>(outputs, id)?.facts)
}

/// Adds every source item a node of `g` declares that `g` lacks, then runs the graph and keeps each node's output.
fn run_layer(
    mut g: Graph,
    exec: &Executor<'_>,
    repo: &RepoInputs,
    outputs: &mut BTreeMap<NodeId, NodeOutput>,
) -> Result<(), SiteError> {
    let missing: BTreeSet<SourceId> = g
        .nodes()
        .flat_map(|n| n.inputs().iter())
        .filter_map(|i| match i {
            InputId::Source(s) => Some(s.clone()),
            InputId::Node(_) => None,
        })
        .filter(|s| g.source(s).is_none())
        .collect();
    for s in missing {
        let (id, fp, value) = repo.resolve(&s, outputs)?;
        g.add_source(id, fp, value)?;
    }
    let report = exec.run(&g, &g.select_all())?;
    for (id, r) in report.nodes() {
        outputs.insert(
            id.clone(),
            NodeOutput {
                hash: r.output_hash,
                bytes: r.output.clone(),
            },
        );
    }
    Ok(())
}

/// The layer 1 and 2 facts from the outputs.
fn view_inputs(outputs: &BTreeMap<NodeId, NodeOutput>, towers: &[TowerKey]) -> Result<ViewInputs, SiteError> {
    let mut footprints = Vec::new();
    for id in primaries::footprint_ids(towers)? {
        footprints.push(facts(outputs, &id)?);
    }
    let mut openings = Vec::new();
    for o in crate::names::ids::OPENINGS {
        openings.push(facts(outputs, &primaries::opening::id(o)?)?);
    }
    let mut heads = Vec::new();
    for h in crate::names::ids::HEADS {
        heads.push(facts(outputs, &primaries::head::id(h)?)?);
    }
    Ok(ViewInputs {
        district: facts(outputs, &inputs::district::id()?)?,
        block: facts(outputs, &inputs::district_block::id()?)?,
        archive: facts(outputs, &inputs::archive::id()?)?,
        frame: facts(outputs, &primaries::frame::id()?)?,
        plate: facts(outputs, &primaries::plate::id()?)?,
        footprints,
        openings,
        heads,
    })
}

/// The Site built from the repo at `root` on `exec` (module doc), with layer 5's checks (`checks::plan` over every fill
/// and piece) when `run_checks`.
pub fn build_all(root: &Path, exec: &Executor<'_>, run_checks: bool) -> Result<SiteBuild, SiteError> {
    let repo = RepoInputs::load(root)?;
    build_from(&repo, exec, run_checks)
}

/// [`build_all`] from loaded inputs.
pub fn build_from(repo: &RepoInputs, exec: &Executor<'_>, run_checks: bool) -> Result<SiteBuild, SiteError> {
    let ctx = NodeCtx::new()?;
    let towers = TowerKey::ALL.to_vec();
    let mut outputs = BTreeMap::new();

    let mut g = Graph::new();
    let interface = plans::interface(&mut g, repo)?;
    register::register_interface(&mut g, &ctx, &interface)?;
    if repo.footprints == FootprintSource::Towers {
        plans::tower_forms(&mut g, repo)?;
    }
    run_layer(g, exec, repo, &mut outputs)?;

    let mut g = Graph::new();
    register::register_primary(&mut g, &ctx, &plans::primary(&towers, repo.footprints)?)?;
    run_layer(g, exec, repo, &mut outputs)?;
    let view = view_inputs(&outputs, &towers)?;

    let mut g = Graph::new();
    let doors = (repo.footprints == FootprintSource::Facades).then_some(&repo.towers_facts);
    let fill = plans::fill(&SiteView::assemble(view.clone())?, &towers, doors)?;
    let fills = register::register_fill(&mut g, &ctx, &fill)?;
    run_layer(g, exec, repo, &mut outputs)?;

    let mut g = Graph::new();
    let mut produced = Vec::with_capacity(fills.len());
    for id in &fills {
        produced.push((id.clone(), decode::<ElementOut<FillFacts>>(&outputs, id)?));
    }
    let tile_nodes = tiles::tile_nodes(&ctx, &plans::keep_outs(&produced))?;
    let tile_ids: Vec<NodeId> = tile_nodes.iter().map(|n| n.id().clone()).collect();
    for n in tile_nodes {
        g.add_node(n)?;
    }
    let pieces = plans::pieces(&towers, &produced, &tile_ids)?;
    register::register_pieces(&mut g, &ctx, &pieces)?;
    run_layer(g, exec, repo, &mut outputs)?;

    let piece_ids = plans::piece_ids()?;
    let mut checks = Vec::new();
    if run_checks {
        let placers: Vec<NodeId> = fills.iter().chain(&piece_ids).cloned().collect();
        let mut g = Graph::new();
        register::register_check(&mut g, &ctx, &crate::checks::plan(&towers, &placers)?)?;
        checks = g.nodes().map(|n| n.id().clone()).collect();
        checks.sort();
        run_layer(g, exec, repo, &mut outputs)?;
    }
    Ok(SiteBuild {
        outputs,
        view,
        fills,
        pieces: piece_ids,
        checks,
    })
}
