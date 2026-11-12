//! `site.entry.<part>` (layer 3, package S4): the entry plaza on the arrival axis (`seoul_landscape_entry`): its
//! paving with the bollards across the boulevard's end ([`paving`]), the borders over the ring's cut courses, the
//! brass axis line and the wordmark inlay ([`marks`]), and the totem ([`totem`]).

pub mod marks;
pub mod paving;
pub mod totem;

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::fills::out::finish_keys;
use crate::fills::plaza::slab::{ENTRY_PLACEMENT, lay, start};
use crate::names::ids;
use crate::names::kinds::{ENTRY, Layer};
use crate::names::rows::finish::{F_BAND, F_BED, F_BRASS, F_DARK, F_SLAB, SIGN_FONT};
use crate::names::rows::role;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use seoul_core::finishes::FinishSet;
use seoul_core::rows::Ref;
use seoul_core::rows::names::SIGN_PLATE;

/// The finishes the entry lays.
pub const FINISHES: [&str; 5] = [F_BED, F_SLAB, F_BAND, F_DARK, F_BRASS];

/// `seoul.site.entry.<key>` (`key` one of `names::ids::ENTRY_PARTS`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(ENTRY, key)
}

/// The build of part `key`, reading `reads` (`fills::primaries`).
pub fn build(key: &str, reads: &[NodeId], inputs: &BuildInputs) -> BuildResult<FillFacts> {
    let (s, rules, mut out) = start(ENTRY, key, reads, inputs)?;
    let f = paving::EntryFrame::new(&s, &rules);
    let [paving, border, axis, inlay, totem] = ids::ENTRY_PARTS;
    match key {
        k if k == paving => {
            lay(
                &mut out,
                role::ENTRY_PAVING,
                ENTRY_PLACEMENT,
                &paving::paving(&f, &rules),
            )?;
            for p in paving::bollards(&f) {
                out.piece(&p.kind, p.at, p.yaw, p.seed)?;
            }
        }
        k if k == border => {
            lay(
                &mut out,
                role::ENTRY_BORDER,
                ENTRY_PLACEMENT,
                &marks::borders(&f, &rules),
            )?;
        }
        k if k == axis => {
            lay(&mut out, role::ENTRY_AXIS, ENTRY_PLACEMENT, &marks::axis(&f, &rules))?;
        }
        k if k == inlay => {
            lay(
                &mut out,
                role::ENTRY_INLAY,
                ENTRY_PLACEMENT,
                &marks::wordmark(&f, &rules),
            )?;
        }
        k if k == totem => {
            let mut landmarks = Vec::new();
            for f in &s.facts.footprints {
                landmarks.push((f.tower, f.centroid()?));
            }
            let parts = totem::totem(&f, &rules, &landmarks)?;
            let slabs: Vec<_> = parts.iter().map(|p| p.slab.clone()).collect();
            let at = lay(&mut out, role::ENTRY_TOTEM, ENTRY_PLACEMENT, &slabs)?;
            for (p, i) in parts.iter().zip(at) {
                if let Some((face, text)) = p.sign {
                    let w = out.writer();
                    w.sign(Ref::Local(i), face, text, SIGN_FONT, F_BRASS, SIGN_PLATE)
                        .map_err(SiteError::from)?;
                }
            }
        }
        other => return Err(SiteError::Name(format!("no entry part {other:?}")).into()),
    }
    let swatches = FinishSet::from_inputs(inputs, &finish_keys(&FINISHES)?)?;
    Ok(out.finish(FillFacts::default(), &swatches, &s.facts.district)?)
}

/// `seoul.site.entry.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .nodes(extra)?
        .sources(consts)
        .finishes(&finish_keys(&FINISHES)?)?;
    let (k, r) = (key.to_owned(), reads.to_vec());
    element_node(ctx, ENTRY, key, inputs, move |i: &BuildInputs| build(&k, &r, i))
}
