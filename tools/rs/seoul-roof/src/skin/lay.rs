//! `roof.skin_low.l<k>.b<bay>` and `roof.skin_high.l<k>.b<bay>`: the low and high courses of one rib bay
//! ([`crate::skin::bay`]; rows `house.roof.skin_course.<NNNN>`, keep-outs `skin-inner`). A bay lifts its plates over
//! its tiles' `structure` and `lattice`; a high bay also over the `skin-inner` of the low bays it reads (its own and
//! its neighbours').

use graph::{BuildInputs, Node, NodeId, SourceId};
use keepout::KeepOut;
use seoul_core::consts::kit_refs::SEAM_W_PATH;
use seoul_core::consts::towers::KIT_TABLE;
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishSet;
use seoul_core::sources::{kit_bool_from, kit_number_from, kit_path};
use serde::{Deserialize, Serialize};

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::names::ids;
use crate::names::keepout::{LATTICE, SKIN_INNER, STRUCTURE, class};
use crate::names::kinds::{Layer, SKIN_HIGH, SKIN_LOW};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::shell_id;
use crate::ribs::reads::{read, registry};
use crate::skin::bay::{HeadJoint, Laid, Level, SkinCtx, bay_courses, lay_courses};
use crate::skin::consts::{kit_sources, rules_from};
use crate::skin::crest::CrestRules;
use crate::skin::crown::crown;
use crate::skin::domain::{SkinDomain, domain_id};
use crate::skin::emit::{self, finish_keys};
use crate::skin::lift::{LiftRule, Lifter, lattice_floor};

/// `CREST_SEAM`: the per-tower crest seam switches' key in `Kit.SeoulTowerKit` (brief 62 Q13 B).
pub const CREST_SEAM: &str = "CREST_SEAM";

/// A skin bay node's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct BaySpec {
    /// The lobe.
    pub lobe: u32,
    /// The bay.
    pub bay: u32,
    /// The towers in seat order (their crest seam switches and accent finishes).
    pub towers: Vec<TowerKey>,
    /// The keep-out tiles its region touches (`structure`, `lattice`).
    pub tiles: Vec<NodeId>,
    /// For a high bay, the low bays it reads (its own and its neighbours).
    pub low: Vec<u32>,
}

/// What a skin element exports: its head joints, the stretches it left without a part, its most lift, and its seam
/// splits with those whose strip found no part under an end.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct SkinOut {
    /// The head joints.
    pub joints: Vec<HeadJoint>,
    /// Stretches left without a part.
    pub dropped: Vec<String>,
    /// The most any plate lifted.
    pub lifted: f64,
    /// Seam splits laid.
    pub splits: u32,
    /// Seam splits whose strip found no part under an end.
    pub missed: u32,
}

impl SkinOut {
    /// A lay's facts.
    #[must_use]
    pub fn of(l: &Laid) -> Self {
        Self {
            joints: l.joints.clone(),
            dropped: l.dropped.clone(),
            lifted: l.lifted,
            splits: l.splits,
            missed: l.missed,
        }
    }
}

/// `Kit.SeoulTowerKit.CREST_SEAM.<T>`'s path.
#[must_use]
pub fn crest_seam_path(t: TowerKey) -> [&'static str; 3] {
    [KIT_TABLE, CREST_SEAM, t.key()]
}

/// The Kit values a skin element reads beside the skin's rules: SEAM_W and each tower's crest seam switch.
pub fn crest_sources(towers: &[TowerKey]) -> Result<Vec<SourceId>, RoofError> {
    let mut out = vec![kit_path(&SEAM_W_PATH)?];
    for &t in towers {
        out.push(kit_path(&crest_seam_path(t))?);
    }
    Ok(out)
}

/// `roof.skin_low.<key>`.
pub fn low_id(lobe: u32, bay: u32) -> Result<NodeId, RoofError> {
    ids::roof(SKIN_LOW, &ids::bay_key(lobe, bay))
}

/// `roof.skin_high.<key>`.
pub fn high_id(lobe: u32, bay: u32) -> Result<NodeId, RoofError> {
    ids::roof(SKIN_HIGH, &ids::bay_key(lobe, bay))
}

/// A bay's element at `level` from its inputs (module doc).
fn build_bay(inputs: &BuildInputs, spec: &BaySpec, level: Level) -> BuildResult<SkinOut> {
    let id = match level {
        Level::Low => low_id(spec.lobe, spec.bay)?,
        Level::High => high_id(spec.lobe, spec.bay)?,
    };
    let shell: ElementOut<ShellData> = read(inputs, &shell_id()?)?;
    let domain: ElementOut<SkinDomain> = read(inputs, &domain_id(spec.lobe)?)?;
    let rules = rules_from(inputs)?;
    let mut on = Vec::new();
    for &t in &spec.towers {
        if kit_bool_from(inputs, &crest_seam_path(t))? {
            on.push(t);
        }
    }
    let cr = crown(&shell.facts, &rules)?;
    let ctx = SkinCtx {
        shell: &shell.facts,
        rules,
        crown: &cr,
        crest: Some(CrestRules {
            seam_w: kit_number_from(inputs, &SEAM_W_PATH)?,
            coplanar_set: rules.coplanar_set,
            on: &on,
        }),
    };
    let mut lows: Vec<Vec<KeepOut>> = Vec::new();
    let mut lift = vec![
        LiftRule {
            class: class(STRUCTURE)?,
            floor: 0.0,
        },
        LiftRule {
            class: class(LATTICE)?,
            floor: lattice_floor(rules.coplanar_set),
        },
    ];
    if level == Level::High {
        for &b in &spec.low {
            lows.push(read::<ElementOut<SkinOut>>(inputs, &low_id(spec.lobe, b)?)?.keep_outs);
        }
        lift.push(LiftRule {
            class: class(SKIN_INNER)?,
            floor: 0.0,
        });
    }
    let lists: Vec<&[KeepOut]> = lows.iter().map(Vec::as_slice).collect();
    let reg = registry(inputs, &spec.tiles, &lists)?;
    let lifter = Lifter {
        source: &reg,
        rules: &lift,
        pen_tol: rules.coplanar_tol,
    };
    let list = bay_courses(&domain.facts, &rules, i64::from(spec.bay), level)?;
    let laid = lay_courses(&ctx, &domain.facts, &list, Some(lifter))?;
    let declared = FinishSet::from_inputs(inputs, &finish_keys(&spec.towers)?)?;
    Ok(ElementOut {
        rows: emit::rows(&id, declared, &laid.parts)?,
        keep_outs: emit::keep_outs(&id, &laid.parts, rules.coplanar_set)?,
        facts: SkinOut::of(&laid),
        layout: (),
    })
}

/// A low bay's rows and `skin-inner` keep-outs.
pub fn build_low(inputs: &BuildInputs, spec: &BaySpec) -> BuildResult<SkinOut> {
    build_bay(inputs, spec, Level::Low)
}

/// A high bay's rows and `skin-inner` keep-outs.
pub fn build_high(inputs: &BuildInputs, spec: &BaySpec) -> BuildResult<SkinOut> {
    build_bay(inputs, spec, Level::High)
}

/// A bay node's inputs: the lobe's domain, the shell, the tiles, `low`, then the Kit values and finishes.
fn bay_inputs(spec: &BaySpec, low: &[NodeId]) -> Result<Inputs, RoofError> {
    Inputs::new(Layer::Fill)
        .node(&domain_id(spec.lobe)?)?
        .node(&shell_id()?)?
        .nodes(&spec.tiles)?
        .nodes(low)?
        .sources(&kit_sources()?)
        .sources(&crest_sources(&spec.towers)?)
        .finishes(&finish_keys(&spec.towers)?)
}

/// `roof.skin_low.<key>`: the lobe's domain, the shell, the tiles, then the Kit values and finishes.
pub fn low_node(ctx: &NodeCtx, spec: &BaySpec) -> Result<Node, RoofError> {
    let inputs = bay_inputs(spec, &[])?;
    let spec = spec.clone();
    element_node(ctx, SKIN_LOW, &ids::bay_key(spec.lobe, spec.bay), inputs, move |i| {
        build_low(i, &spec)
    })
}

/// `roof.skin_high.<key>`: the lobe's domain, the shell, the tiles, the low bays it reads, then the Kit values and
/// finishes.
pub fn high_node(ctx: &NodeCtx, spec: &BaySpec) -> Result<Node, RoofError> {
    let low = spec
        .low
        .iter()
        .map(|&b| low_id(spec.lobe, b))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = bay_inputs(spec, &low)?;
    let spec = spec.clone();
    element_node(ctx, SKIN_HIGH, &ids::bay_key(spec.lobe, spec.bay), inputs, move |i| {
        build_high(i, &spec)
    })
}
