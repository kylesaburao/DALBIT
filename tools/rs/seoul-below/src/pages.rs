//! The committed Below pages (`studio/context/SeoulPlanBelow.luau` and the pages it requires), read with luaupage
//! (each renders back byte for byte) and written back with the committed paging kept.
//!
//! [`Pages::decode`] gives the whole section as one element with global indices. [`Pages::put_rows_at`] encodes the
//! edited rows with seoul-core's encoder (its whole-set encoding is the committed lists and Strings, cell for cell)
//! and puts them back: every row list and Strings in the section module, and the Parts rows over the same pages,
//! each page's count changed by the row differences of the changed blocks that start on it ([`Pages::put_rows`] for
//! one block). The pages' headers give the new Parts ranges. [`estimate`] refreshes `PartEstimate` from the records.

pub mod estimate;

use std::path::{Path, PathBuf};

use luaupage::{Expr, HeaderFor, Map, Page, PageRange, Value, read_page_file, resolve};
use seoul_core::ElementRows;
use seoul_core::assemble::headers::{MODULE_CAP, MODULE_EXT, header, section_module};
use seoul_core::assemble::{Numbering, encode};
use seoul_core::decode::{DecodedSection, decode_section};
use seoul_core::rows::names::{KEY_PARTS, KEY_STRINGS};

use crate::error::{Result, page};
use crate::names::SECTION;

/// One module: its name, file and parsed page.
#[derive(Clone, Debug)]
pub struct Module {
    /// The name (`SeoulPlanBelow3`).
    pub name: String,
    /// The file.
    pub path: PathBuf,
    /// The page.
    pub page: Page,
}

/// The section module, then its pages in require order.
#[derive(Clone, Debug)]
pub struct Pages {
    /// The modules.
    pub modules: Vec<Module>,
}

impl Pages {
    /// Reads the section module from `folder` and each page it requires.
    pub fn read(folder: &Path) -> Result<Self> {
        let name = section_module(SECTION);
        let path = folder.join(format!("{name}{MODULE_EXT}"));
        let first = read_page_file(&path)?;
        let mut modules = Vec::new();
        for r in &first.requires {
            let req = luaupage::resolve::require_name(&r.path).ok_or_else(|| page(format!("require {}", r.path)))?;
            let p = folder.join(format!("{req}{MODULE_EXT}"));
            modules.push(Module {
                name: req.to_owned(),
                page: read_page_file(&p)?,
                path: p,
            });
        }
        modules.insert(
            0,
            Module {
                name,
                path,
                page: first,
            },
        );
        Ok(Self { modules })
    }

    /// The tree decoded as rows.
    pub fn decode(&self) -> Result<DecodedSection> {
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
        let first = self.modules.first().ok_or_else(|| page("no section module"))?;
        match resolve(first.page.clone(), &first.name, &mut load)? {
            Value::Map(m) => Ok(decode_section(SECTION, &m)?),
            _ => Err(page("the Below module doesn't return a table")),
        }
    }

    /// Every module's file and text.
    pub fn texts(&self) -> Result<Vec<(PathBuf, String)>> {
        self.modules
            .iter()
            .map(|m| Ok((m.path.clone(), m.page.render()?)))
            .collect()
    }

    /// The section module's table.
    pub fn section_mut(&mut self) -> Result<&mut Map> {
        match self.modules.first_mut().map(|m| &mut m.page.ret) {
            Some(Value::Map(m)) => Ok(m),
            _ => Err(page("the Below module doesn't return a table")),
        }
    }

    /// The modules the Parts join names, in join order (indices into `modules`).
    fn parts_modules(&self) -> Result<Vec<usize>> {
        let section = &self.modules.first().ok_or_else(|| page("no section module"))?.page;
        let Some(Value::Expr(Expr::Join(slices))) = section.ret.as_map().and_then(|m| m.get(KEY_PARTS)) else {
            return Err(page("the Below module's Parts isn't a paging join"));
        };
        slices
            .iter()
            .map(|s| {
                let req = section
                    .requires
                    .iter()
                    .find(|r| r.local == s.local)
                    .ok_or_else(|| page("a join names no page"))?;
                let name = luaupage::resolve::require_name(&req.path).unwrap_or(&req.path);
                self.modules
                    .iter()
                    .position(|m| m.name == name)
                    .ok_or_else(|| page("a Parts page isn't read"))
            })
            .collect()
    }

    /// Each Parts page's row count, in join order.
    pub fn parts_counts(&self) -> Result<Vec<usize>> {
        self.parts_modules()?
            .iter()
            .map(|&i| Ok(page_parts(&self.modules[i].page)?.len()))
            .collect()
    }

    /// Puts `rows` (the whole section, global indices) back (module doc) with one changed block: `block` is its first
    /// Parts row (from 1) on the committed pages, and its page takes the whole count's difference.
    pub fn put_rows(&mut self, rows: &ElementRows, block: usize) -> Result<()> {
        let total: usize = self.parts_counts()?.iter().sum();
        let delta = signed(rows.parts.len())? - signed(total)?;
        self.put_rows_at(rows, &[(block, delta)])
    }

    /// Puts `rows` (the whole section, global indices) back (module doc); `changes` holds each changed block's first
    /// Parts row (from 1) on the committed pages and its row count's difference, which its page takes.
    pub fn put_rows_at(&mut self, rows: &ElementRows, changes: &[(usize, i64)]) -> Result<()> {
        let elements = vec![rows.clone()];
        let encoded = encode::encode(&elements, &Numbering::new(&elements)?)?;
        let homes = self.parts_modules()?;
        let mut counts = self.parts_counts()?;
        let mut moved: Vec<i64> = counts.iter().map(|&n| signed(n)).collect::<Result<_>>()?;
        for &(block, delta) in changes {
            let k = page_of(&counts, block).ok_or_else(|| page(format!("Parts row {block} is on no page")))?;
            moved[k] += delta;
        }
        for (count, n) in counts.iter_mut().zip(&moved) {
            *count = usize::try_from(*n).map_err(|_| page("a changed page would hold fewer than no rows"))?;
        }
        let parts = encoded
            .lists
            .iter()
            .find(|l| l.key == KEY_PARTS)
            .ok_or_else(|| page("no Parts list"))?;
        if counts.iter().sum::<usize>() != parts.rows.len() {
            return Err(page(format!(
                "the changes' differences give {} Parts rows, the rows hold {}",
                counts.iter().sum::<usize>(),
                parts.rows.len()
            )));
        }
        let section = self.section_mut()?;
        for list in &encoded.lists {
            if list.key == KEY_PARTS {
                continue;
            }
            match section.get_mut(list.key) {
                Some(v) => *v = Value::Rows(list.rows.clone()),
                None if list.rows.is_empty() => {}
                None => {
                    return Err(page(format!(
                        "the Below module has no {} list to put rows in",
                        list.key
                    )));
                }
            }
        }
        *section.get_mut(KEY_STRINGS).ok_or_else(|| page("no Strings"))? = encoded.strings.to_value();
        let mut at = 0;
        for (n, (&i, &count)) in homes.iter().zip(&counts).enumerate() {
            let module = &mut self.modules[i];
            let slice = parts.rows[at..at + count].to_vec();
            match &mut module.page.ret {
                Value::Map(m) => {
                    *m.get_mut(KEY_PARTS).ok_or_else(|| page("a page with no Parts"))? = Value::Rows(slice)
                }
                _ => return Err(page("a page doesn't return a table")),
            }
            let ranges = [PageRange {
                key: KEY_PARTS.to_owned(),
                first: at + 1,
                last: at + count,
            }];
            module.page.header = header(
                SECTION,
                &module.name,
                HeaderFor::Page {
                    n: n + 1,
                    ranges: &ranges,
                },
            )?;
            at += count;
        }
        for (path, text) in self.texts()? {
            if text.len() > MODULE_CAP {
                return Err(page(format!(
                    "{} would be {} bytes, over MODULE_CAP",
                    path.display(),
                    text.len()
                )));
            }
        }
        Ok(())
    }
}

/// A page's Parts rows.
fn page_parts(p: &Page) -> Result<Vec<luaupage::Row>> {
    p.ret
        .as_map()
        .and_then(|m| m.get(KEY_PARTS))
        .and_then(Value::to_rows)
        .ok_or_else(|| page("a page with no Parts rows"))
}

/// The page (index in join order) whose rows, `counts` of them a page, hold Parts row `row` (from 1).
fn page_of(counts: &[usize], row: usize) -> Option<usize> {
    let mut first = 1;
    for (k, &n) in counts.iter().enumerate() {
        if row >= first && row < first + n {
            return Some(k);
        }
        first += n;
    }
    None
}

/// A row count as a signed number.
fn signed(n: usize) -> Result<i64> {
    i64::try_from(n).map_err(|_| page("a row count past i64"))
}
