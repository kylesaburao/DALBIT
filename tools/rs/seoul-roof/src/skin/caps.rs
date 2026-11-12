//! `roof.skin_cap.<T>` and `roof.skin_crown.main`: the spine caps (rows `house.roof.spine_cap.<i+1:03d>`, laid over the
//! caps' outline of the lobe the spine starts, [`crate::skin::bay::lay_cap`]) and the crown cap
//! (`house.roof.crown_cap.001`), each reserving `skin-inner`. The caps stand `cap_lift` over the boards' line, clear of
//! both course levels, and lift over nothing.

use graph::{BuildInputs, Node, NodeId};
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishSet;

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{Layer, SKIN_CAP, SKIN_CROWN, SLOT};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::{shell_id, tower_kind_id};
use crate::ribs::reads::read;
use crate::skin::bay::{Laid, SkinCtx, lay_cap, lay_crown};
use crate::skin::consts::{SkinRules, kit_sources, rules_from};
use crate::skin::crown::crown;
use crate::skin::domain::{SkinDomain, domain_id};
use crate::skin::emit::{self, finish_keys};
use crate::skin::lay::SkinOut;
use crate::spines::crown_id;

/// An element's output from its laid parts, its finishes read from its inputs (the skin's own, no tower's accent).
fn element(inputs: &BuildInputs, id: &NodeId, laid: &Laid, rules: &SkinRules) -> BuildResult<SkinOut> {
    let declared = FinishSet::from_inputs(inputs, &finish_keys(&[])?)?;
    Ok(ElementOut {
        rows: emit::rows(id, declared, &laid.parts)?,
        keep_outs: emit::keep_outs(id, &laid.parts, rules.coplanar_set)?,
        facts: SkinOut::of(laid),
        layout: (),
    })
}

/// The shell, the rules and the crown from a node's inputs.
fn shell_rules(inputs: &BuildInputs) -> Result<(ElementOut<ShellData>, SkinRules), graph::BuildError> {
    Ok((read(inputs, &shell_id()?)?, rules_from(inputs)?))
}

/// Spine `i`'s cap (tower `t`'s): its rows and `skin-inner` keep-outs.
pub fn build_cap(inputs: &BuildInputs, t: TowerKey, i: u32) -> BuildResult<SkinOut> {
    let (shell, rules) = shell_rules(inputs)?;
    let domain: ElementOut<SkinDomain> = read(inputs, &domain_id(i)?)?;
    let cr = crown(&shell.facts, &rules)?;
    let ctx = SkinCtx {
        shell: &shell.facts,
        rules,
        crown: &cr,
        crest: None,
    };
    let laid = lay_cap(&ctx, &domain.facts, i as usize, None)?;
    element(inputs, &ids::roof(SKIN_CAP, ids::tower_key(t))?, &laid, &rules)
}

/// The crown cap's rows and `skin-inner` keep-outs.
pub fn build_crown(inputs: &BuildInputs) -> BuildResult<SkinOut> {
    let (shell, rules) = shell_rules(inputs)?;
    let cr = crown(&shell.facts, &rules)?;
    let ctx = SkinCtx {
        shell: &shell.facts,
        rules,
        crown: &cr,
        crest: None,
    };
    element(inputs, &ids::roof(SKIN_CROWN, MAIN)?, &lay_crown(&ctx)?, &rules)
}

/// `roof.skin_cap.<T>` for spine `i`: the shell, the crown, the tower's slot, the domain of lobe `i` (its caps'
/// outline), then the skin's Kit values and finish.
pub fn cap_node(ctx: &NodeCtx, t: TowerKey, i: u32) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&shell_id()?)?
        .node(&crown_id()?)?
        .node(&tower_kind_id(SLOT, t)?)?
        .node(&domain_id(i)?)?
        .sources(&kit_sources()?)
        .finishes(&finish_keys(&[])?)?;
    element_node(ctx, SKIN_CAP, ids::tower_key(t), inputs, move |inp| {
        build_cap(inp, t, i)
    })
}

/// `roof.skin_crown.main`: the shell, the crown, the slots in seat order, then the skin's Kit values and finish.
pub fn crown_node(ctx: &NodeCtx, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let slots = towers
        .iter()
        .map(|&t| tower_kind_id(SLOT, t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&shell_id()?)?
        .node(&crown_id()?)?
        .nodes(&slots)?
        .sources(&kit_sources()?)
        .finishes(&finish_keys(&[])?)?;
    element_node(ctx, SKIN_CROWN, MAIN, inputs, build_crown)
}
