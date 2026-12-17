//! The Site's page (design section 4, "Page assembly"): `studio/context/SeoulPlanSite.luau` from a [`SiteBuild`],
//! through seoul-core's page writer (`assemble::Assembly`: elements in id order, the Site's header).
//!
//! 1. The fills' rows in `FILL_ORDER` (the pieces write none).
//! 2. [`hidden`]: the section's hidden pass, the Python's section-wide compaction across elements.
//! 3. [`chunks`]: the family models chunked into `<family><n>` in `FILL_ORDER`, one page element holding them.
//! 4. The row block (Models, Parts, Meta, Lights, Gates, Signs, Strings), then [`extras`]: Pieces, PieceKinds, Lowest,
//!    District.

pub mod chunks;
pub mod extras;
pub mod hidden;

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use graph::NodeId;
use luaupage::ModuleText;
use seoul_core::assemble::headers::MODULE_EXT;
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::finishes::{FinishKey, Finishes};
use seoul_core::rows::Finish;
use seoul_core::{ElementRows, SeoulError};

use crate::ElementOut;
use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::oracle::SECTION;
use crate::section::SiteBuild;

/// The written page and what assembly did.
#[derive(Clone, Debug)]
pub struct Page {
    /// The section module, then its pages.
    pub modules: Vec<ModuleText>,
    /// The elements as written (the fills after the hidden pass, then the chunk models), in `FILL_ORDER`.
    pub elements: Vec<ElementRows>,
    /// Each fill's parts the hidden pass dropped, in `FILL_ORDER` (fills that lost none left out).
    pub hidden: Vec<(NodeId, usize)>,
}

/// Which finishes hide what they hold, for every finish `elements` write (`Finishes::opaque`).
fn opaque_map(elements: &[ElementRows], finishes: &Finishes) -> Result<BTreeMap<Finish, bool>, SiteError> {
    let mut out = BTreeMap::new();
    for p in elements.iter().flat_map(|e| e.parts.iter()) {
        if !out.contains_key(&p.finish) {
            let key = FinishKey::of(&p.finish).map_err(SeoulError::from)?;
            out.insert(p.finish.clone(), finishes.opaque(&key).map_err(SeoulError::from)?);
        }
    }
    Ok(out)
}

/// The page of `build` (module doc), `finishes` saying which finishes are opaque.
pub fn page(build: &SiteBuild, finishes: &Finishes) -> Result<Page, SiteError> {
    let all = build.elements()?;
    let pieces: Vec<_> = all.iter().flat_map(|(_, e)| e.facts.pieces.iter().cloned()).collect();
    let mut elements: Vec<ElementRows> = build
        .fills
        .iter()
        .map(|id| Ok(build.get::<ElementOut<FillFacts>>(id)?.rows))
        .collect::<Result<_, SiteError>>()?;
    let opaque = opaque_map(&elements, finishes)?;
    let dropped = hidden::hide_across(&mut elements, &|f| opaque.get(f).copied().unwrap_or(false))?;
    let hidden = build
        .fills
        .iter()
        .zip(dropped)
        .filter(|(_, n)| *n > 0)
        .map(|(id, n)| (id.clone(), n))
        .collect();
    let models = chunks::rechunk(&mut elements)?;
    elements.push(models);
    let extras = SectionExtras {
        before: Vec::new(),
        after: extras::after(&pieces, &elements, &build.view.block)?,
        typed: Vec::new(),
    };
    let written = Assembly::new(SECTION, elements.clone())?.write(&extras, false)?;
    Ok(Page {
        modules: written.pages.modules,
        elements,
        hidden,
    })
}

/// Each module's path under the pages folder `folder`.
#[must_use]
pub fn paths(folder: &Path, page: &Page) -> Vec<PathBuf> {
    page.modules
        .iter()
        .map(|m| folder.join(format!("{}{MODULE_EXT}", m.name)))
        .collect()
}

/// Writes the page's modules into `folder` (made when missing); returns their paths.
pub fn write(folder: &Path, page: &Page) -> Result<Vec<PathBuf>, SiteError> {
    let io = |p: &Path, e: std::io::Error| SiteError::Name(format!("{}: {e}", p.display()));
    std::fs::create_dir_all(folder).map_err(|e| io(folder, e))?;
    let out = paths(folder, page);
    seoul_core::publish::publish(
        out.iter()
            .zip(&page.modules)
            .map(|(path, m)| (path.as_path(), m.text.as_str())),
    )?;
    Ok(out)
}
