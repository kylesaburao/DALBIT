//! `production.compound.<n>` (layer 4, package PR1): a compound's `Compound%02d` Atomic model with its Ground, Fence,
//! Cabinets, Pylon and Ladder rows, then its Gate leaf model with its Gates row (`_one`,
//! `seoul_production_compounds.py:934`), its house ids numbered on from the compounds before it: the Python's
//! section-wide serial as a per-compound prefix sum ([`house_use`], [`HouseSerial`]).
//!
//! The node reads its own floor (the row before its riser), its riser, the floors of the compounds before it (their
//! house-id use) and the Plan values the climbing line and the riser guard read.

use std::collections::BTreeSet;

use datum::PLAN_SEGMENT;
use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::compact::{Spec, compact};
use seoul_core::facts::production::RiserBox;
use seoul_core::finishes::{FinishKey, FinishSet, Opaque, Swatches};
use seoul_core::rows::{Ref, Stream};
use seoul_core::sources::datum_item;
use seoul_core::{ElementId, ElementRows};

use crate::compounds::cabinets::cabinets;
use crate::compounds::detail::{CHUNK_LIMIT, Mat, sub};
use crate::compounds::fence::fence;
use crate::compounds::floor::{FloorOut, compound_floor_id};
use crate::compounds::gate::gate;
use crate::compounds::ground::ground;
use crate::compounds::ladder::{AVATAR_H, BALUSTRADE_H, HouseValues, climb, ladder};
use crate::compounds::pylon::pylon;
use crate::compounds::table::CompoundParts;
use crate::compounds::writer::{HouseSerial, Writer, component};
use crate::error::{ProductionError, Result};
use crate::names::ids::{self, link};
use crate::names::kinds::{COMPOUND, Layer};
use crate::names::rows::compound_model;
use crate::node::{BuildResult, ElementOut, Inputs, NodeCtx, element_node};
use crate::risers::riser_id;

/// A compound node's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CompoundSpec {
    /// The compound (1 to 8).
    pub n: u32,
    /// The source items it reads beyond its floors, its riser and the Plan values (none today).
    pub sources: Vec<SourceId>,
}

/// The house ids compound `parts` gives (`_ladder_extension`'s): one per archive stile and one per house rung, each in
/// its parent's group and role.
pub fn house_use(parts: &CompoundParts, house: HouseValues) -> Result<HouseSerial> {
    let climb = climb(parts, house)?;
    let mut out = HouseSerial::default();
    for s in &parts.pylon.ladder.stiles {
        let (group, role) = component(&s.id, None)?;
        out.next(&group, &role);
    }
    if let Some(first) = parts.pylon.ladder.rungs.first() {
        let (group, role) = component(&first.id, None)?;
        for _ in &climb.rungs {
            out.next(&group, &role);
        }
    }
    Ok(out)
}

/// The compound element's output: its rows; its layout the serial after its house ids.
pub type CompoundOut = ElementOut<(), HouseSerial>;

/// The finish keys the compounds write, one per material.
pub fn finish_keys() -> Result<Vec<FinishKey>> {
    Mat::ALL
        .iter()
        .map(|m| FinishKey::parse(&m.finish()).map_err(|e| ProductionError::Name(e.to_string())))
        .collect()
}

/// The rows compacted as the Production page is (`seoul_rows_compact`, per element, Production keeping no component):
/// duplicates and hidden rows go and touching boxes of one finish join; the gate's leaf moves, so its parts stay.
fn compacted(rows: &ElementRows, swatches: &impl Swatches) -> Result<ElementRows> {
    let opaque = Opaque::for_rows(swatches, rows).map_err(|e| ProductionError::Name(e.to_string()))?;
    let spec = Spec {
        opaque: &|f| opaque.is_opaque(f),
        keep_components: BTreeSet::new(),
        extra_refs: Vec::new(),
        moving: BTreeSet::new(),
    };
    Ok(compact(rows, &spec)?.rows)
}

/// `compound_rows(n, .., house_base)`: compound `parts.index`'s rows (`_one`), its house ids numbered on from
/// `house_base`, compacted; an error past `CHUNK_LIMIT` parts in a model, or where the Python raises.
pub fn compound_rows(
    owner: ElementId,
    parts: &CompoundParts,
    riser: &RiserBox,
    house: HouseValues,
    house_base: HouseSerial,
    swatches: &impl Swatches,
) -> Result<CompoundOut> {
    let n = parts.index;
    let mut w = Writer::new(owner, n, house_base);
    let top = w.model(&compound_model(n), Ref::None, Stream::Atomic)?;
    let climb = climb(parts, house)?;
    let mut models = vec![top.clone()];
    let ground_m = w.model(sub::GROUND, top.clone(), Stream::Default)?;
    ground(&mut w, parts, riser, house, &ground_m)?;
    let fence_m = w.model(sub::FENCE, top.clone(), Stream::Default)?;
    fence(&mut w, parts, &fence_m)?;
    let cabinets_m = w.model(sub::CABINETS, top.clone(), Stream::Default)?;
    cabinets(&mut w, parts, &cabinets_m)?;
    let pylon_m = w.model(sub::PYLON, top.clone(), Stream::Default)?;
    pylon(&mut w, parts, &climb, &pylon_m)?;
    let ladder_m = w.model(sub::LADDER, top.clone(), Stream::Default)?;
    ladder(&mut w, parts, &climb, &ladder_m)?;
    models.extend([ground_m, fence_m, cabinets_m, pylon_m, ladder_m]);
    models.push(gate(&mut w, parts, &top)?);
    for m in &models {
        let count = w.parts_in(m);
        if count > CHUNK_LIMIT {
            return Err(ProductionError::Name(format!(
                "seoul_production_compounds: compound {n}'s model {m:?} has {count} parts, over {CHUNK_LIMIT}"
            )));
        }
    }
    let serial = w.serial().clone();
    Ok(ElementOut {
        rows: compacted(&w.finish(), swatches)?,
        keep_outs: Vec::new(),
        facts: (),
        layout: serial,
    })
}

/// `production.compound.<n>`.
pub fn compound_id(n: u32) -> Result<NodeId> {
    ids::production(COMPOUND, &ids::number_key(n))
}

/// A Plan value's source id (`datum.P.<key>`).
fn plan_source(key: &str) -> Result<SourceId> {
    Ok(datum_item(&format!("{PLAN_SEGMENT}.{key}"))?)
}

/// The compounds before `n` (numbered from 1, as `tower_index` numbers them).
fn before(n: u32) -> std::ops::Range<u32> {
    1..n
}

/// A compound's rows from its floor, its riser, the floors before it and the Plan values.
pub fn build_compound(inputs: &BuildInputs, n: u32) -> BuildResult<()> {
    let house = HouseValues {
        avatar_h: inputs.source(&plan_source(AVATAR_H)?)?,
        balustrade_h: inputs.source(&plan_source(BALUSTRADE_H)?)?,
    };
    let mut base = HouseSerial::default();
    for k in before(n) {
        let floor: FloorOut = inputs.get(&link(Layer::Fill, &compound_floor_id(k)?)?)?;
        base = base.add(&house_use(&floor.layout.parts, house)?);
    }
    let floor: FloorOut = inputs.get(&link(Layer::Fill, &compound_floor_id(n)?)?)?;
    let riser = inputs
        .get::<ElementOut<RiserBox>>(&link(Layer::Fill, &riser_id(n)?)?)?
        .facts;
    let owner = ElementId::new(compound_id(n)?.as_str()).map_err(ProductionError::from)?;
    let swatches = FinishSet::from_inputs(inputs, &finish_keys()?)?;
    let out = compound_rows(owner, &floor.layout.parts, &riser, house, base, &swatches)?;
    Ok(ElementOut {
        rows: out.rows,
        keep_outs: out.keep_outs,
        facts: (),
        layout: (),
    })
}

/// `production.compound.<n>`: its floor, its riser, the floors of the compounds before it, the Plan values, then the
/// spec's sources.
pub fn compound_node(ctx: &NodeCtx, spec: &CompoundSpec) -> Result<Node> {
    let n = spec.n;
    let floors = before(n).map(compound_floor_id).collect::<Result<Vec<_>>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&compound_floor_id(n)?)?
        .node(&riser_id(n)?)?
        .nodes(&floors)?
        .sources(&[plan_source(AVATAR_H)?, plan_source(BALUSTRADE_H)?])
        .finishes(&finish_keys()?)?
        .sources(&spec.sources);
    element_node(ctx, COMPOUND, &ids::number_key(n), inputs, move |i| {
        build_compound(i, n)
    })
}
