//! `roof.skin_domain.l<k>`: the lobe's skin domain (design decision 3): its bounds with each tower edge set back
//! `tower_set` normal to the edge (the `slot` keep-out, whose edge the chain is, offset by the skin's set-back; no
//! near-foot exemption) and less `spine_setback` along both spines' lines; its course and head pencils; the first
//! course number (the courses of the lobes before it, from their own domains' pencils); the caps' outline (the whole
//! outline set back the same way); and the crest seams.

use geom::Vec2;
use graph::{BuildInputs, Node, NodeId};
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::{ElementId, ElementRows};
use serde::{Deserialize, Serialize};

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::lattice::lines::{Bound, BoundKind, LobeLines};
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::kinds::{Layer, SKIN_DOMAIN, SLOT};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::{shell_id, tower_kind_id};
use crate::ribs::reads::read;
use crate::skin::consts::{SkinRules, kit_sources, rules_from};
use crate::skin::courses::{off_spines, pencils};
use crate::skin::seam::{Seam, seams};
use crate::skin::strip::Pencil;
use crate::spines::crown_id;
use crate::tower_offset::{faces_after, outline};

/// A lobe's skin domain (P15's `SkinDomain`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SkinDomain {
    /// The lobe.
    pub lobe: usize,
    /// The domain, counter-clockwise.
    pub poly: Vec<Vec2>,
    /// The course pencil and the head pencil over it.
    pub pencils: (Pencil, Pencil),
    /// The courses of the lobes before it (its first course is numbered one more).
    pub before: u32,
    /// The caps' outline: the whole roof outline with its tower edges set back.
    pub outline: Vec<Vec2>,
    /// The crest seams.
    pub seams: Vec<Seam>,
}

/// `bounds` as an outline with each tower edge set back `tower_set` normal to it.
fn set_back(bounds: &[Bound], rules: &SkinRules) -> Result<Vec<Vec2>, RoofError> {
    let fs = faces_after(Vec::new(), bounds, rules.tower_set(), rules.joint_tol)?;
    Ok(outline(&fs)?.into_iter().map(|c| c.p).collect())
}

/// Lobe `k`'s domain polygon from its bounds (module doc).
pub fn skin_poly(shell: &ShellData, k: usize, bounds: &[Bound], rules: &SkinRules) -> Result<Vec<Vec2>, RoofError> {
    off_spines(shell, k, &set_back(bounds, rules)?, rules)
}

/// How many courses a lobe's course pencil lays.
pub fn course_count(pens: &(Pencil, Pencil)) -> Result<u32, RoofError> {
    u32::try_from(pens.0.last - pens.0.first).map_err(|_| RoofError::Fact("a lobe's course count is negative"))
}

/// Lobe `k`'s skin domain from every lobe's lines, in lobe order (module doc).
pub fn skin_domain(
    k: usize,
    lines: &[LobeLines],
    shell: &ShellData,
    rules: &SkinRules,
) -> Result<SkinDomain, RoofError> {
    let mut before = 0;
    let mut found = None;
    for l in lines {
        let poly = skin_poly(shell, l.lobe, &l.bounds, rules)?;
        let pens = pencils(shell, l.lobe, &poly)?;
        if l.lobe == k {
            found = Some((poly, pens));
            break;
        }
        before += course_count(&pens)?;
    }
    let (poly, pens) = found.ok_or(RoofError::Fact("a skin domain's lobe has no lines"))?;
    let rim: Vec<Bound> = lines
        .iter()
        .flat_map(|l| l.bounds.iter().copied())
        .filter(|b| b.of.kind != BoundKind::Spine)
        .collect();
    Ok(SkinDomain {
        lobe: k,
        poly,
        pencils: pens,
        before,
        outline: set_back(&rim, rules)?,
        seams: seams(shell)?,
    })
}

/// `roof.skin_domain.l<k>`.
pub fn domain_id(k: u32) -> Result<NodeId, RoofError> {
    ids::roof(SKIN_DOMAIN, &ids::lobe_key(k))
}

/// A lobe's skin domain from its inputs ([`domain_node`]'s). The slots and the crown are read for their fingerprints:
/// the chain is the slot's edge, and the hub lies under the crown cap, not out of the domain.
pub fn build_domain(inputs: &BuildInputs, lobes: &[u32], lobe: u32) -> BuildResult<SkinDomain> {
    let shell: ElementOut<ShellData> = read(inputs, &shell_id()?)?;
    let mut lines = Vec::with_capacity(lobes.len());
    for &l in lobes {
        lines.push(read::<ElementOut<LobeLines>>(inputs, &lines_id(l)?)?.facts);
    }
    let rules = rules_from(inputs)?;
    let id = domain_id(lobe)?;
    Ok(ElementOut {
        rows: ElementRows::new(ElementId::new(id.as_str()).map_err(RoofError::from)?),
        keep_outs: Vec::new(),
        facts: skin_domain(lobe as usize, &lines, &shell.facts, &rules)?,
        layout: (),
    })
}

/// `roof.skin_domain.l<k>`: every lobe's lines (the numbering and the caps' outline), the shell, the slots in seat
/// order, the crown (the hub), then the skin's Kit values.
pub fn domain_node(ctx: &NodeCtx, k: u32, lobes: &[u32], towers: &[TowerKey]) -> Result<Node, RoofError> {
    let lines = lobes.iter().map(|&l| lines_id(l)).collect::<Result<Vec<_>, _>>()?;
    let per = |kind| {
        towers
            .iter()
            .map(|&t| tower_kind_id(kind, t))
            .collect::<Result<Vec<_>, _>>()
    };
    let inputs = Inputs::new(Layer::Fill)
        .nodes(&lines)?
        .node(&shell_id()?)?
        .nodes(&per(SLOT)?)?
        .node(&crown_id()?)?
        .sources(&kit_sources()?);
    let lobes = lobes.to_vec();
    element_node(ctx, SKIN_DOMAIN, &ids::lobe_key(k), inputs, move |i| {
        build_domain(i, &lobes, k)
    })
}
