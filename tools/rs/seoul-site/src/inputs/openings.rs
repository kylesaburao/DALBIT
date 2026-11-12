//! `site.openings.main` (layer 1, package S1): Below's PlateOpenings, read from the committed Below pages through
//! seoul-core's page reader, each keyed by `names::ids::OPENINGS` and given its door face (Below's, else
//! `consts::site::OPENING_DOORS`') and its door span (Below's when it gives one from < to: `door_span`,
//! `seoul_landscape_base.py:591`). [`read`] gives them from the page's table, in `OPENINGS` order, at page precision.

use graph::{BuildInputs, Node, NodeId, SourceId};
use luaupage::Map;
use seoul_core::peers::{At, PageTree};

use crate::consts::site::OPENING_DOORS;
use crate::error::SiteError;
use crate::facts::{Face, PlateOpening};
use crate::inputs::read::{facts_out, page_tree, rect_map, repo_tree};
use crate::names::ids::{self, OPENINGS as OPENING_NAMES, OpeningName, PAGE_BELOW};
use crate::names::kinds::{Layer, OPENINGS};
use crate::names::rows::key;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};

/// The door faces by the letter the pages write (`W`, `S`, `E`, `N`; "" is none).
pub const FACES: [(Face, &str); 4] = [(Face::W, "W"), (Face::S, "S"), (Face::E, "E"), (Face::N, "N")];

/// `seoul.site.openings.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(OPENINGS)
}

/// The build: [`read`] on the Below pages. It places no part and reserves no keep-out.
pub fn build(inputs: &BuildInputs) -> BuildResult<Vec<PlateOpening>> {
    let tree = page_tree(inputs, PAGE_BELOW)?;
    facts_out(OPENINGS, read(&tree)?)
}

/// `seoul.site.openings.main`: the Below pages (`page.Below`).
pub fn node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, SiteError> {
    element_node(
        ctx,
        OPENINGS,
        ids::MAIN,
        Inputs::new(Layer::Interface).sources(sources),
        build,
    )
}

/// Below's openings from the repo's committed Below pages ([`read`], as the build).
pub fn from_repo(repo: &std::path::Path) -> Result<Vec<PlateOpening>, SiteError> {
    read(&repo_tree(repo, &seoul_core::assemble::section_module(PAGE_BELOW))?)
}

/// The face a page letter names (`None` for "" or any other text).
#[must_use]
pub fn face(letter: &str) -> Option<Face> {
    FACES.iter().find(|(_, l)| *l == letter).map(|(f, _)| *f)
}

/// Below's four openings from the Below page's table (`PlateOpenings`), in `OPENINGS` order; a missing one is a page
/// error.
pub fn read(tree: &PageTree) -> Result<Vec<PlateOpening>, SiteError> {
    let a = At::new(PAGE_BELOW);
    let list = a.list(
        a.get(&tree.table, key::PLATE_OPENINGS, key::PLATE_OPENINGS)?,
        key::PLATE_OPENINGS,
    )?;
    let mut rows = Vec::new();
    for (n, v) in list.iter().enumerate() {
        let place = format!("{}[{}]", key::PLATE_OPENINGS, n + 1);
        let m = a.map(v, &place)?;
        rows.push((a.string_at(m, key::NAME, &place)?, m.clone(), place));
    }
    OPENING_NAMES
        .iter()
        .map(|o| {
            let (_, m, place) = rows
                .iter()
                .find(|(name, _, _)| name == o.name)
                .ok_or_else(|| a.error(key::PLATE_OPENINGS, &format!("no opening named {}", o.name)))?;
            opening(a, *o, m, place)
        })
        .collect()
}

/// One opening's fact from its page row.
fn opening(a: At<'_>, o: OpeningName, m: &Map, place: &str) -> Result<PlateOpening, SiteError> {
    let given = a.string_at(m, key::DOOR, place)?;
    let door = if given.is_empty() {
        OPENING_DOORS
            .iter()
            .find(|(name, _)| *name == o.name)
            .and_then(|(_, l)| face(l))
    } else {
        Some(face(&given).ok_or_else(|| a.error(place, &format!("door {given} isn't a face")))?)
    };
    let (from, to) = (
        a.number_at(m, key::DOOR_FROM, place)?,
        a.number_at(m, key::DOOR_TO, place)?,
    );
    Ok(PlateOpening {
        key: o.key.to_owned(),
        rect: rect_map(a, m, place)?,
        door,
        span: (to > from).then_some([from, to]),
    })
}
