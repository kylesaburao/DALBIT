//! A section's committed page files as a peers node's source item ([`PageTexts`]: each module's name and text, its
//! fingerprint their text hash), and the section table they resolve to ([`PageTree`]).
//!
//! The files are the section module (`SeoulPlan<Section>.luau`), or any named module ([`PageTexts::read_module`]: a
//! page that isn't a section, such as `DistrictPlan`), and every module it requires, followed through the requires
//! (never a name pattern), read from one folder. The build resolves them in memory, so it reads nothing but
//! its input.

use std::collections::BTreeSet;
use std::path::Path;

use cache::{Fingerprint, FingerprintBuilder};
use graph::SourceId;
use luaupage::resolve::{MODULE_EXT, require_name};
use luaupage::{Map, Value, parse_page, read_tree};
use serde::{Deserialize, Serialize};

use crate::assemble::section_module;
use crate::error::SeoulError;
use crate::facts::PeerSection;
use crate::sources::{SourceItem, page_source};

/// The domain of a page source's fingerprint.
pub const PAGE_DOMAIN: &str = "seoul.roof.page";

/// One page file.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PageText {
    /// Its module name (the file name without its extension).
    pub name: String,
    /// Its text.
    pub text: String,
}

/// A section's page files: the section module first, then the modules it requires, in the order the requires name
/// them (depth first).
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PageTexts {
    /// The files.
    pub modules: Vec<PageText>,
}

/// A section table: the section module's value, every require, local and paging join resolved.
#[derive(Clone, Debug, PartialEq)]
pub struct PageTree {
    /// The table's keys, in the page's order.
    pub table: Map,
}

impl PageTexts {
    /// Reads `section`'s page files from `folder`.
    pub fn read(folder: &Path, section: PeerSection) -> Result<Self, SeoulError> {
        Self::read_module(folder, &section_module(section.key()))
    }

    /// Reads the page module `module` (its file name without the extension) and every module it requires from
    /// `folder`.
    pub fn read_module(folder: &Path, module: &str) -> Result<Self, SeoulError> {
        let entry = module.to_owned();
        let mut modules = Vec::new();
        let mut seen = BTreeSet::from([entry.clone()]);
        let mut stack = vec![entry];
        while let Some(name) = stack.pop() {
            let path = folder.join(&name).with_extension(MODULE_EXT);
            let text = std::fs::read_to_string(&path).map_err(|source| SeoulError::Io { path, source })?;
            let page = parse_page(&text).map_err(SeoulError::from)?;
            let mut next = Vec::new();
            for r in &page.requires {
                let required = require_name(&r.path).ok_or_else(|| page_error(module, &name, &r.path))?;
                if seen.insert(required.to_owned()) {
                    next.push(required.to_owned());
                }
            }
            stack.extend(next.into_iter().rev());
            modules.push(PageText { name, text });
        }
        Ok(Self { modules })
    }

    /// The fingerprint of the files' names and texts, in order.
    #[must_use]
    pub fn fingerprint(&self) -> Fingerprint {
        self.modules
            .iter()
            .fold(FingerprintBuilder::new(PAGE_DOMAIN), |b, m| b.str(&m.name).str(&m.text))
            .finish()
    }

    /// The source item for `section`: its id ([`page_source`]), fingerprint and encoded value.
    pub fn source(&self, section: PeerSection) -> Result<SourceItem, SeoulError> {
        self.source_as(page_source(section)?)
    }

    /// The source item under the id `id` (a page that isn't a section names its own, `page.<Module>`): its
    /// fingerprint and encoded value as [`Self::source`] gives them.
    pub fn source_as(&self, id: SourceId) -> Result<SourceItem, SeoulError> {
        let value = graph::encode(self).map_err(SeoulError::from)?;
        Ok((id, self.fingerprint(), value))
    }

    /// The section table the files resolve to.
    pub fn tree(&self) -> Result<PageTree, SeoulError> {
        let entry = self.modules.first().ok_or_else(empty_error)?;
        let page = parse_page(&entry.text).map_err(SeoulError::from)?;
        let mut load = |path: &str| {
            let text = require_name(path)
                .and_then(|name| self.modules.iter().find(|m| m.name == name))
                .map(|m| m.text.as_str())
                .ok_or_else(|| luaupage::Error::Resolve {
                    module: path.to_owned(),
                    problem: luaupage::ResolveProblem::RequirePath(path.to_owned()),
                })?;
            parse_page(text)
        };
        let value = luaupage::resolve(page, &entry.name, &mut load).map_err(SeoulError::from)?;
        PageTree::of(&entry.name, value)
    }
}

impl PageTree {
    /// Reads `section`'s table from `folder` through `luaupage::read_tree` (the same table [`PageTexts::tree`] gives).
    pub fn read(folder: &Path, section: PeerSection) -> Result<Self, SeoulError> {
        let entry = section_module(section.key());
        let value = read_tree(&folder.join(&entry).with_extension(MODULE_EXT)).map_err(SeoulError::from)?;
        Self::of(&entry, value)
    }

    fn of(module: &str, value: Value) -> Result<Self, SeoulError> {
        match value {
            Value::Map(table) => Ok(Self { table }),
            _ => Err(SeoulError::Page {
                section: module.to_owned(),
                reason: "the section module doesn't return a table of keys".to_owned(),
            }),
        }
    }
}

fn page_error(entry: &str, module: &str, path: &str) -> SeoulError {
    SeoulError::Page {
        section: entry.to_owned(),
        reason: format!("{module} requires {path}, which isn't a module beside it"),
    }
}

fn empty_error() -> SeoulError {
    SeoulError::Page {
        section: String::new(),
        reason: "no page files".to_owned(),
    }
}
