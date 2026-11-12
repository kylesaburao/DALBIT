//! What the Site's run reads from the repo ([`RepoInputs`]), and each graph source item a layer's nodes declare
//! resolved by its id's namespace ([`RepoInputs::resolve`]): an earlier layer's node output (its id text, under its
//! output hash), a committed page (`page.<Name>`; `page.Site` is the held Python page, `oracle::STAGE_A_PAGE`), an
//! archive object, a scene constant, a datum item, a finish swatch (`kit.Palette.<entry>`,
//! `kit.<table>.Finish.<entry>`, `context.Finish.<entry>`), a Kit number (`kit.<path>`) or b6's Towers facts
//! (`facts.towers`, read once at load).
//! The register plans name which items each node reads; this gives their values, so no value is copied.

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use cache::Fingerprint;
use datum::Datum;
use graph::{NodeId, Output, SourceId};
use kit::Kit;
use seoul_core::assemble::section_module;
use seoul_core::finishes::{FINISH_TABLE, FinishKey, FinishSource, Finishes, PALETTE_TABLE};
use seoul_core::peers::PageTexts;
use seoul_core::sources::{
    ARCHIVE_SOURCE, CONTEXT_SOURCE, KIT_SOURCE, PAGE_SOURCE, SCENE_SOURCE, SourceItem, frames_sources,
    kit_number_source, object_source, scene_constant_source,
};
use seoul_core::{Archive, SeoulError};
use seoul_towers::context::TowerContext;

use crate::error::SiteError;
use crate::inputs::towers_facts::{self, FACTS_SOURCE, TowersFacts};
use crate::names::ids::{PAGE_BELOW, PAGE_DISTRICT, PAGE_SITE};
use crate::oracle::{self, PAGES};
use crate::primaries::footprint::FootprintSource;

/// Separates a source id's segments.
const SEP: char = '.';

/// One node's output as a later layer reads it: the hash its readers key on and the bytes.
#[derive(Clone, Debug)]
pub struct NodeOutput {
    /// The sha256 of the bytes.
    pub hash: Fingerprint,
    /// The encoded `ElementOut`.
    pub bytes: Arc<[u8]>,
}

/// The repo's inputs, loaded once per run.
pub struct RepoInputs {
    /// The repo root.
    pub root: PathBuf,
    /// The committed pages' folder the `page.<Name>` items are read from (`<root>/studio/context`).
    pub pages: PathBuf,
    /// The archive.
    pub archive: Archive,
    /// The datum (the frames' items).
    pub datum: Datum,
    /// Kit (and Plan through it).
    pub kit: Arc<Kit>,
    /// The finishes' swatches.
    pub finishes: Finishes,
    /// The Towers' values (the placed forms' sources).
    pub towers: TowerContext,
    /// b6's Towers facts (Stage B's footprints and doors).
    pub towers_facts: TowersFacts,
    /// Where the footprints come from: Stage B's facts unless a Stage A oracle test sets the Towers' forms.
    pub footprints: FootprintSource,
}

impl std::fmt::Debug for RepoInputs {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("RepoInputs")
            .field("root", &self.root)
            .finish_non_exhaustive()
    }
}

/// A seoul-core failure as the crate's error.
fn core(e: impl Into<SeoulError>) -> SiteError {
    SiteError::Core(e.into())
}

/// The committed page module a page source names (`page.DistrictPlan`, `page.Site`, `page.Below`).
#[must_use]
pub fn page_module(name: &str) -> Option<String> {
    match name {
        PAGE_DISTRICT => Some(PAGE_DISTRICT.to_owned()),
        PAGE_SITE | PAGE_BELOW => Some(section_module(name)),
        _ => None,
    }
}

impl RepoInputs {
    /// Loads the archive, datum, Kit, finishes, the Towers' values and b6's Towers facts under `root`.
    pub fn load(root: &Path) -> Result<Self, SiteError> {
        let kit = Arc::new(Kit::load(root).map_err(core)?);
        Ok(Self {
            root: root.to_owned(),
            pages: root.join(PAGES),
            archive: Archive::load(root)?,
            datum: Datum::from_kit(Arc::clone(&kit)).map_err(core)?,
            finishes: Finishes::with_kit(root, Arc::clone(&kit))?,
            kit,
            towers: TowerContext::load(root).map_err(|e| SiteError::Name(e.to_string()))?,
            towers_facts: towers_facts::from_repo(root)?,
            footprints: FootprintSource::default(),
        })
    }

    /// The item `id`: an earlier node's output from `earlier`, else the repo's value (module doc).
    pub fn resolve(&self, id: &SourceId, earlier: &BTreeMap<NodeId, NodeOutput>) -> Result<SourceItem, SiteError> {
        if let Ok(node) = NodeId::new(id.as_str())
            && let Some(out) = earlier.get(&node)
        {
            return Ok((id.clone(), out.hash, Output::from_bytes(out.bytes.to_vec())));
        }
        let text = id.as_str();
        let (space, rest) = text
            .split_once(SEP)
            .ok_or_else(|| SiteError::Name(format!("source {text} has no namespace")))?;
        let unknown = || SiteError::Name(format!("the Site's run has no value for source {text}"));
        match space {
            // The Site page is held: the Python's ([`crate::oracle::STAGE_A_PAGE`]), never the page a run wrote.
            PAGE_SOURCE if rest == PAGE_SITE => Ok(oracle::stage_a_texts(&self.root)?.source_as(id.clone())?),
            PAGE_SOURCE => {
                let module = page_module(rest).ok_or_else(unknown)?;
                let texts = PageTexts::read_module(&self.pages, &module)?;
                Ok(texts.source_as(id.clone())?)
            }
            ARCHIVE_SOURCE => Ok(object_source(self.archive.object(rest)?)?),
            SCENE_SOURCE => Ok(scene_constant_source(self.archive.constant(rest)?)?),
            datum::SOURCE_PREFIX => frames_sources(&self.datum)?
                .into_iter()
                .find(|(s, _, _)| s == id)
                .ok_or_else(unknown),
            KIT_SOURCE | CONTEXT_SOURCE => {
                let path: Vec<&str> = rest.split(SEP).collect();
                match finish_key(space, &path) {
                    Some(key) => Ok(self.finishes.source(&key)?),
                    None if space == KIT_SOURCE => Ok(kit_number_source(&self.kit, &path)?),
                    None => Err(unknown()),
                }
            }
            FACTS_SOURCE if *id == towers_facts::source_id()? => self.towers_facts.source(),
            _ => Err(unknown()),
        }
    }
}

/// The finish key whose swatch a `kit.` or `context.` path names (`FinishKey::source_id` read back), if it names one.
fn finish_key(space: &str, path: &[&str]) -> Option<FinishKey> {
    let source = match (space, path) {
        (KIT_SOURCE, [PALETTE_TABLE, entry]) => FinishSource::Palette((*entry).to_owned()),
        (KIT_SOURCE, [table, FINISH_TABLE, entry]) => FinishSource::Kit {
            table: (*table).to_owned(),
            entry: (*entry).to_owned(),
        },
        (CONTEXT_SOURCE, [FINISH_TABLE, entry]) => FinishSource::Context((*entry).to_owned()),
        _ => return None,
    };
    Some(FinishKey { source, tone: None })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_finish_path_reads_back_as_its_key() {
        for text in ["P:Stone", "F:TowerGlass", "K:SeoulTowers.TowerWhite"] {
            let key = FinishKey::parse(text).unwrap();
            let id = key.source_id().unwrap();
            let (space, rest) = id.as_str().split_once(SEP).unwrap();
            let path: Vec<&str> = rest.split(SEP).collect();
            assert_eq!(finish_key(space, &path), Some(key), "{text}");
        }
        assert_eq!(finish_key(KIT_SOURCE, &["Detail", "COPLANAR_SET"]), None);
        assert_eq!(page_module(PAGE_SITE).as_deref(), Some("SeoulPlanSite"));
    }
}
