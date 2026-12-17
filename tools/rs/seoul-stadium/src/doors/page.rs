//! The committed Stadium pages, `studio/context/SeoulPlanStadium.luau` and the pages it requires, read with
//! `luaupage` (each renders back byte for byte), the closure's own rows taken off, and rendered.
//!
//! - [`Pages::read`] parses the section module and its pages; [`Pages::resolve`] gives the tree as one value (each
//!   paging join's slices in page order); [`Pages::texts`] renders every module.
//! - [`strip`] takes the closure's own rows off, so a run on pages that hold them gives the same bytes. They are the
//!   `DoorLeaf` models and every row after the first, their ModelAttrs and ModelTags rows, the
//!   `house.stadium.joint_closure` Meta rows and every Meta row after the first, the Parts rows on those Meta rows,
//!   and the strings no remaining row reads. Each is a tail of its list.
//! - [`super::append`] encodes the new rows after the existing ones.

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};

use luaupage::{Expr, Map, Page, Row, Value, parse_page, resolve};
use seoul_core::assemble::headers::{MODULE_EXT, section_module};
use seoul_core::decode::{DecodedSection, decode_section};
use seoul_core::rows::house::house_id;
use seoul_core::rows::names::{KEY_META, KEY_MODEL_ATTRS, KEY_MODEL_TAGS, KEY_MODELS, KEY_PARTS, KEY_STRINGS};

use super::{DoorsError, SECTION};
use crate::names::doors::{CLOSURE_ROLE, LEAF};
use crate::names::rows::group::STADIUM;

/// One module: its name, its file and its parsed page.
#[derive(Clone, Debug)]
pub struct Module {
    /// The module's name (`SeoulPlanStadium3`).
    pub name: String,
    /// Its file.
    pub path: PathBuf,
    /// Original bytes, including whitespace discarded when parsing.
    pub original: std::sync::Arc<str>,
    /// Its page.
    pub page: Page,
}

/// The section module, then the pages it requires, in its order.
#[derive(Clone, Debug)]
pub struct Pages {
    /// The modules.
    pub modules: Vec<Module>,
}

/// A value error.
pub(super) fn bad(what: impl Into<String>) -> DoorsError {
    DoorsError::Value(what.into())
}

impl Module {
    /// Keep the bytes and parse from the same read.
    fn read(name: String, path: PathBuf) -> Result<Self, DoorsError> {
        let text = std::fs::read_to_string(&path).map_err(|e| DoorsError::Io(format!("{}: {e}", path.display())))?;
        let page = parse_page(&text).map_err(|e| luaupage::Error::InModule {
            module: path.display().to_string(),
            source: Box::new(e),
        })?;
        Ok(Self {
            name,
            path,
            page,
            original: text.into(),
        })
    }
}

impl Pages {
    /// Reads the section module from `folder` and each page it requires.
    pub fn read(folder: &Path) -> Result<Self, DoorsError> {
        let name = section_module(SECTION);
        let path = folder.join(format!("{name}{MODULE_EXT}"));
        let root = Module::read(name, path)?;
        let mut modules = vec![];
        for r in &root.page.requires {
            let req = luaupage::resolve::require_name(&r.path).ok_or_else(|| bad(format!("require {}", r.path)))?;
            let p = folder.join(format!("{req}{MODULE_EXT}"));
            modules.push(Module::read(req.to_owned(), p)?);
        }
        modules.insert(0, root);
        Ok(Self { modules })
    }

    /// The tree as one value.
    pub fn resolve(&self) -> Result<Value, DoorsError> {
        let mut load = |path: &str| -> luaupage::Result<Page> {
            let name = luaupage::resolve::require_name(path).unwrap_or(path);
            self.modules
                .iter()
                .find(|m| m.name == name)
                .map(|m| m.page.clone())
                .ok_or_else(|| luaupage::Error::Resolve {
                    module: path.to_owned(),
                    problem: luaupage::ResolveProblem::RequirePath(path.to_owned()),
                })
        };
        let first = self.modules.first().ok_or_else(|| bad("no section module"))?;
        Ok(resolve(first.page.clone(), &first.name, &mut load)?)
    }

    /// The tree decoded as rows.
    pub fn decode(&self) -> Result<DecodedSection, DoorsError> {
        match self.resolve()? {
            Value::Map(m) => Ok(decode_section(SECTION, &m)?),
            _ => Err(bad("the Stadium module doesn't return a table")),
        }
    }

    /// Every module's file and text.
    pub fn texts(&self) -> Result<Vec<(PathBuf, String)>, DoorsError> {
        self.modules
            .iter()
            .map(|m| Ok((m.path.clone(), m.page.render()?)))
            .collect()
    }

    /// A module's returned table.
    pub(super) fn map_mut(&mut self, i: usize) -> Result<&mut Map, DoorsError> {
        match self.modules.get_mut(i).map(|m| &mut m.page.ret) {
            Some(Value::Map(m)) => Ok(m),
            _ => Err(bad("a Stadium module doesn't return a table")),
        }
    }

    /// The index of the module holding the Parts rows: the page the join's last slice names.
    pub(super) fn parts_module(&self) -> Result<usize, DoorsError> {
        let section = &self.modules.first().ok_or_else(|| bad("no section module"))?.page;
        let Some(Value::Expr(Expr::Join(slices))) = section.ret.as_map().and_then(|m| m.get(KEY_PARTS)) else {
            return Err(bad("the Stadium module's Parts isn't a paging join"));
        };
        let local = &slices.last().ok_or_else(|| bad("an empty Parts join"))?.local;
        let req = section
            .requires
            .iter()
            .find(|r| &r.local == local)
            .ok_or_else(|| bad("a join names no page"))?;
        let name = luaupage::resolve::require_name(&req.path).unwrap_or(&req.path);
        self.modules
            .iter()
            .position(|m| m.name == name)
            .ok_or_else(|| bad("the Parts page isn't read"))
    }
}

/// A row list of a table, as rows (an absent key is none).
pub(super) fn rows_mut<'m>(map: &'m mut Map, key: &str) -> Result<&'m mut Vec<Row>, DoorsError> {
    if map.get(key).is_none() {
        let after = if key == KEY_MODEL_TAGS {
            KEY_MODEL_ATTRS
        } else {
            KEY_MODELS
        };
        let mut entries = std::mem::take(map).into_entries();
        let at = entries
            .iter()
            .position(|(k, _)| k == after)
            .map_or(entries.len(), |i| i + 1);
        entries.insert(at, (key.to_owned(), Value::Rows(Vec::new())));
        *map = Map::from_entries(entries)?;
    }
    let v = map.get_mut(key).ok_or_else(|| bad(format!("no {key}")))?;
    if !matches!(v, Value::Rows(_)) {
        *v = Value::Rows(v.to_rows().ok_or_else(|| bad(format!("{key} isn't a list of rows")))?);
    }
    match v {
        Value::Rows(r) => Ok(r),
        _ => Err(bad(format!("{key} isn't a list of rows"))),
    }
}

/// The section's strings.
pub(super) fn strings(map: &Map) -> Result<Vec<String>, DoorsError> {
    let Some(Value::List(items)) = map.get(KEY_STRINGS) else {
        return Err(bad("the Stadium module has no Strings list"));
    };
    items
        .iter()
        .map(|v| match v {
            Value::Str(s) => Ok(s.clone()),
            _ => Err(bad("a Strings entry isn't a string")),
        })
        .collect()
}

/// Sets the section's strings.
pub(super) fn set_strings(map: &mut Map, list: &[String]) -> Result<(), DoorsError> {
    let v = map.get_mut(KEY_STRINGS).ok_or_else(|| bad("no Strings"))?;
    *v = Value::List(list.iter().map(|s| Value::Str(s.clone())).collect());
    Ok(())
}

/// The closure's Meta sourceIds' start, `house.stadium.joint_closure.`.
fn closure_prefix() -> String {
    let id = house_id(STADIUM, CLOSURE_ROLE, 1);
    id.rsplit_once('.').map_or(id.clone(), |(head, _)| format!("{head}."))
}

/// The base's row counts once the closure's rows are off (module doc).
fn base_counts(d: &DecodedSection) -> (usize, usize, usize, usize, usize) {
    let r = &d.rows;
    let models = r.models.iter().position(|m| m.name == LEAF).unwrap_or(r.models.len());
    let prefix = closure_prefix();
    let meta = r
        .meta
        .iter()
        .position(|m| m.source_id.starts_with(&prefix))
        .unwrap_or(r.meta.len());
    let parts = r
        .parts
        .iter()
        .position(|p| usize::try_from(p.meta).is_ok_and(|m| m > meta))
        .unwrap_or(r.parts.len());
    let attrs = r.models[..models].iter().map(|m| m.attrs.len()).sum();
    let tags = r.models[..models].iter().map(|m| m.tags.len()).sum();
    (models, meta, parts, attrs, tags)
}

/// Takes the closure's rows off (module doc), `ours` the strings its rows use. Errors when a closure row isn't in its
/// list's tail.
pub fn strip(pages: &mut Pages, ours: &BTreeSet<String>) -> Result<(), DoorsError> {
    let d = pages.decode()?;
    let (models, meta, parts, attrs, tags) = base_counts(&d);
    let r = &d.rows;
    if r.models[models..].iter().any(|m| m.name != LEAF)
        || r.meta[meta..]
            .iter()
            .any(|m| !m.source_id.starts_with(&closure_prefix()))
        || r.parts[parts..]
            .iter()
            .any(|p| usize::try_from(p.meta).is_ok_and(|m| m <= meta))
    {
        return Err(bad(
            "the closure's rows aren't the tails of their lists: rebuild the pages first",
        ));
    }
    let pm = pages.parts_module()?;
    let page_parts = rows_mut(pages.map_mut(pm)?, KEY_PARTS)?;
    let cut = r.parts.len() - parts;
    page_parts.truncate(
        page_parts
            .len()
            .checked_sub(cut)
            .ok_or_else(|| bad("the Parts page is short"))?,
    );
    let section = pages.map_mut(0)?;
    rows_mut(section, KEY_MODELS)?.truncate(models);
    rows_mut(section, KEY_META)?.truncate(meta);
    rows_mut(section, KEY_MODEL_ATTRS)?.truncate(attrs);
    rows_mut(section, KEY_MODEL_TAGS)?.truncate(tags);
    if tags == 0 {
        let entries = std::mem::take(section)
            .into_entries()
            .into_iter()
            .filter(|(k, _)| k != KEY_MODEL_TAGS);
        *section = Map::from_entries(entries)?;
    }
    let list = strings(section)?;
    let first = list.iter().rposition(|s| !ours.contains(s)).map_or(0, |i| i + 1);
    if first == list.len() {
        return Ok(());
    }
    // The normal closure owns the entire suffix. When a base row shares a string, find
    // the shortest valid prefix without discarding a reference or masking a broken base.
    set_strings(section, &list[..first])?;
    if pages.decode().is_ok() {
        return Ok(());
    }
    let (mut low, mut high) = (first + 1, list.len());
    while low < high {
        let mid = low + (high - low) / 2;
        set_strings(pages.map_mut(0)?, &list[..mid])?;
        if pages.decode().is_ok() {
            high = mid;
        } else {
            low = mid + 1;
        }
    }
    set_strings(pages.map_mut(0)?, &list[..low])?;
    pages.decode().map(|_| ())
}
