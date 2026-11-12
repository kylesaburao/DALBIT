//! What the layer-1 inputs share: a committed page's table from a build's inputs ([`page_tree`]: the `PageTexts` source
//! item `page.<name>` resolved in memory) and the plan rects the pages write ([`rect_list`], `{x0, y0, x1, y1}` as a
//! list; [`rect_map`], as a map keyed by `names::rows::key::RECT`), and an input's output ([`facts_out`]: no rows, no
//! keep-outs). A page's table from the repo ([`repo_tree`]) feeds each input's `from_repo`, the same reader its build
//! runs.

use std::path::Path;

use graph::BuildInputs;
use luaupage::{Map, Value};
use seoul_core::element::{ElementId, ElementRows};
use seoul_core::peers::{At, PageTexts, PageTree};

use crate::error::SiteError;
use crate::facts::PlanRect;
use crate::names::ids;
use crate::names::rows::key;
use crate::node::BuildResult;
use crate::oracle::PAGES;

/// The output of the singleton `site.<kind>.main`: its facts, with no rows and no keep-outs.
pub fn facts_out<F>(kind: &str, facts: F) -> BuildResult<F> {
    let element = ElementId::of(ids::SECTION, kind, ids::MAIN).map_err(SiteError::from)?;
    Ok(seoul_core::ElementOut {
        rows: ElementRows::new(element),
        keep_outs: Vec::new(),
        facts,
        layout: (),
    })
}

/// The table of the page `name` (`names::ids::PAGE_*`), from its source item in `inputs`.
pub fn page_tree(inputs: &BuildInputs, name: &str) -> Result<PageTree, graph::BuildError> {
    let texts: PageTexts = inputs.source(&ids::page_source(name)?)?;
    Ok(texts.tree().map_err(SiteError::from)?)
}

/// The table of the committed page module `module` (and the modules it requires) in the repo's pages folder.
pub fn repo_tree(repo: &Path, module: &str) -> Result<PageTree, SiteError> {
    Ok(PageTexts::read_module(&repo.join(PAGES), module)?.tree()?)
}

/// A rect written as a list of its four corners' coordinates.
pub fn rect_list(at: At<'_>, v: &Value, place: &str) -> Result<PlanRect, SiteError> {
    let items = at.list(v, place)?;
    let mut out = [0.0; 4];
    if items.len() != out.len() {
        return Err(at
            .error(
                place,
                &format!("{} coordinates, not a rect's {}", items.len(), out.len()),
            )
            .into());
    }
    for (o, x) in out.iter_mut().zip(&items) {
        *o = at.number(x, place)?;
    }
    Ok(out)
}

/// A rect written as a map of its corners (`x0`, `y0`, `x1`, `y1`).
pub fn rect_map(at: At<'_>, m: &Map, place: &str) -> Result<PlanRect, SiteError> {
    let mut out = [0.0; 4];
    for (o, k) in out.iter_mut().zip(key::RECT) {
        *o = at.number_at(m, k, place)?;
    }
    Ok(out)
}
