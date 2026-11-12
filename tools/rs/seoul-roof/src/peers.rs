//! `roof.peers.<Section>` (layer 1, package P7): one section's committed pages, read through `luaupage`, as the Roof's
//! check peers (design section 8): its Parts rows as classed solids ([`rows`]), Towers' terraces and Production's rig
//! and fixtures ([`tables`]).
//!
//! The node's one input is the section's page files ([`source::PageTexts`], source id `page.<Section>`), fingerprinted
//! by their text, so a regenerated page rebuilds it. Its build resolves the files in memory ([`source::PageTree`]) and
//! reads them with [`peers`].

pub mod rows;
pub mod source;
pub mod tables;
pub mod value;

use std::slice;

use graph::{BuildInputs, Node, SourceId};
use seoul_core::facts::{PagePeers, PeerSection};
use seoul_core::{ElementId, ElementRows};

pub use source::{PageText, PageTexts, PageTree};

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::names::ids::{self, peer_key};
use crate::names::kinds::{Layer, PEERS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::peers::tables::Rig;
use crate::peers::value::At;

/// `section`'s peers from its section table.
pub fn peers(tree: &PageTree, section: PeerSection) -> Result<PagePeers, RoofError> {
    let at = At::new(peer_key(section));
    let (rig, terraces, fixtures) = match section {
        PeerSection::Stadium => (Rig::default(), Vec::new(), Vec::new()),
        PeerSection::Towers => (Rig::default(), tables::terraces(at, &tree.table)?, Vec::new()),
        PeerSection::Production => (
            tables::rig(at, &tree.table)?,
            Vec::new(),
            tables::fixtures(at, &tree.table)?,
        ),
    };
    let rows = rows::peer_rows(&tree.table, section, &rig)?;
    Ok(PagePeers {
        section,
        rows,
        terraces,
        rings: rig.rings,
        hangers: rig.hangers,
        trusses: rig.trusses,
        fixtures,
    })
}

/// The build: the page files of source `page` resolved and read as `section`'s [`PagePeers`]. It places no part and
/// reserves no keep-out.
pub fn build(inputs: &BuildInputs, section: PeerSection, page: &SourceId) -> BuildResult<PagePeers> {
    let texts: PageTexts = inputs.source(page)?;
    let facts = peers(&texts.tree().map_err(RoofError::from)?, section)?;
    let id = ids::roof(PEERS, peer_key(section))?;
    let element = ElementId::new(id.as_str()).map_err(RoofError::from)?;
    Ok(ElementOut {
        rows: ElementRows::new(element),
        keep_outs: Vec::new(),
        facts,
        layout: (),
    })
}

/// The node of `section`, reading its page files as the source item `page` ([`PageTexts::source`]); its build
/// captures `section` and `page`.
pub fn node(ctx: &NodeCtx, section: PeerSection, page: &SourceId) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Interface).sources(slice::from_ref(page));
    let page = page.clone();
    element_node(ctx, PEERS, peer_key(section), inputs, move |i| build(i, section, &page))
}
