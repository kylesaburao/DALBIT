//! Page assembly (the construction plan's "Page assembly"): a section's elements, built in element-local form, become
//! its section table and pages.
//!
//! 1. The elements are sorted by id ([`Numbering`]): the graph's id order, never completion order, so a parallel run
//!    and a cold or warm run give the same bytes.
//! 2. They are encoded ([`encode::encode`]) in the Python's key and string order.
//! 3. The section table is a luaupage [`Map`] in the Python's key order: the section's extras that come before its
//!    rows, the row lists in `ENCODED_KEYS` order (only non-empty ones), `Strings`, then the [`ELEMENTS_KEY`] table when
//!    asked for, then the extras after (`seoul_plan_luau.outputs` writes the section's dict as its script built it:
//!    Production and Below put their data keys before the rows, the others after).
//! 4. luaupage's [`PageSet`] pages it under [`MODULE_CAP`] at element boundaries, with the Python's module names and
//!    headers ([`headers`]).
//!
//! # The Elements table
//!
//! [`ELEMENTS_KEY`] (`Elements`) is a list of flat numeric rows, one per element in id order:
//! `{ id, hash, page, first, last }`. `id` and `hash` are Strings indices (the strings appended after every row's, so
//! no row's index moves); `hash` is the first [`ELEMENT_HASH_HEX`] hex digits of the element's output hash
//! ([`ElementRows::output_hash`], the graph manifest's hash); `page` is the module holding its Parts rows, 0 for the
//! section module and n for page n; `first` and `last` are its Parts rows in the joined list (an element with no parts
//! has `last = first - 1`). The table sits in the section module, so its size takes part in the paging and its pages
//! are only known after it: the module is paged with a guess, the pages read back, and paged again until they agree
//! (at most [`ELEMENT_PAGE_ROUNDS`] times, an error otherwise).
//!
//! # Grouped pages
//!
//! [`Assembly::write_grouped`] ([`grouped`]) writes the section instead as self-contained pages, one per group of
//! elements the caller names, each numbering its own rows, which the section module puts back together; a change to one
//! element rewrites only its page. The Towers write theirs so.

pub mod columns;
pub mod encode;
pub mod grouped;
pub mod headers;
pub mod ledger;
pub mod number;

use cache::Fingerprint;
use luaupage::{ElementSpan, HeaderFor, Map, ModuleSpec, Number, PageSet, Paging, TypedKey, Value};

pub use headers::{MODULE_CAP, page_module, section_module};
pub use ledger::PartLedger;
pub use number::Numbering;

use crate::element::ElementRows;
use crate::error::{Result, SeoulError};
use crate::rows::names::{KEY_PARTS, KEY_STRINGS};

/// The Elements table's key.
pub const ELEMENTS_KEY: &str = "Elements";
/// Hex digits of an element's hash in the Elements table (64 bits).
pub const ELEMENT_HASH_HEX: usize = 16;
/// The most times the module is paged to settle the Elements table's pages.
pub const ELEMENT_PAGE_ROUNDS: usize = 4;

/// A section's table entries that aren't rows: those its script puts before the rows, those after, and the keys
/// written through typed locals (`luau_types`).
#[derive(Clone, Debug, Default)]
pub struct SectionExtras {
    /// The entries before the row lists.
    pub before: Vec<(String, Value)>,
    /// The entries after `Strings`.
    pub after: Vec<(String, Value)>,
    /// The typed keys (each a key of `before` or `after`).
    pub typed: Vec<TypedKey>,
}

/// One element's entry in the Elements table.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ElementEntry {
    /// The id.
    pub id: String,
    /// The output hash.
    pub hash: Fingerprint,
    /// The module holding its Parts rows: 0 the section module, n page n (on grouped pages, its group's page n).
    pub page: usize,
    /// Its first Parts row, from 1.
    pub first: usize,
    /// Its last Parts row (`first - 1` with none).
    pub last: usize,
}

/// A section's elements, numbered and encoded.
#[derive(Clone, Debug)]
pub struct Assembly {
    /// The section key (`Roof`).
    pub section: String,
    /// The elements, in id order.
    pub elements: Vec<ElementRows>,
    /// The numbering.
    pub numbering: Numbering,
    /// The encoded rows.
    pub encoded: encode::Encoded,
}

/// A section's written modules: the section module then its pages, and the Elements entries.
#[derive(Clone, Debug)]
pub struct SectionPages {
    /// The modules.
    pub pages: PageSet,
    /// The Elements entries (empty when the table wasn't asked for).
    pub elements: Vec<ElementEntry>,
}

impl Assembly {
    /// Sorts, numbers and encodes a section's elements.
    pub fn new(section: &str, mut elements: Vec<ElementRows>) -> Result<Self> {
        elements.sort_by(|a, b| a.id.cmp(&b.id));
        let numbering = Numbering::new(&elements)?;
        let encoded = encode::encode(&elements, &numbering)?;
        Ok(Self {
            section: section.to_owned(),
            elements,
            numbering,
            encoded,
        })
    }

    /// The row block: each non-empty list in `ENCODED_KEYS` order, then `Strings` when there are any.
    #[must_use]
    pub fn row_entries(&self, strings: &luaupage::StringPool) -> Vec<(String, Value)> {
        let mut out: Vec<(String, Value)> = self
            .encoded
            .lists
            .iter()
            .filter(|l| !l.rows.is_empty())
            .map(|l| (l.key.to_owned(), Value::Rows(l.rows.clone())))
            .collect();
        if !strings.is_empty() {
            out.push((KEY_STRINGS.to_owned(), strings.to_value()));
        }
        out
    }

    /// The section table (module doc, step 3), with the Elements rows when given, and its pageable lists' spans.
    fn module(&self, extras: &SectionExtras, elements: Option<&[ElementEntry]>) -> Result<ModuleSpec> {
        let mut strings = self.encoded.strings.clone();
        let mut table_rows = Vec::new();
        if let Some(entries) = elements {
            for e in entries {
                let hex = e.hash.to_hex();
                let hash = hex.get(..ELEMENT_HASH_HEX).unwrap_or(&hex);
                table_rows.push(vec![
                    strings.cell(&e.id)?,
                    strings.cell(hash)?,
                    int(e.page)?,
                    int(e.first)?,
                    int(e.last)?,
                ]);
            }
        }
        let mut entries = extras.before.clone();
        entries.extend(self.row_entries(&strings));
        if elements.is_some() {
            entries.push((ELEMENTS_KEY.to_owned(), Value::Rows(table_rows)));
        }
        entries.extend(extras.after.iter().cloned());
        let table = Map::from_entries(entries)?;
        let spans: Vec<(String, Vec<ElementSpan>)> = self
            .encoded
            .lists
            .iter()
            .filter(|l| !l.rows.is_empty())
            .map(|l| (l.key.to_owned(), l.spans.clone()))
            .collect();
        Ok(ModuleSpec {
            name: section_module(&self.section),
            table,
            typed: extras.typed.clone(),
            elements: spans,
        })
    }

    /// The paging rule: [`MODULE_CAP`], the Python's page names and headers.
    fn split(&self, spec: &ModuleSpec) -> Result<PageSet> {
        let key = self.section.clone();
        let page_name = |n: usize| page_module(&key, n);
        let header = |name: &str, which: HeaderFor<'_>| headers::header(&key, name, which).map_err(to_luau);
        Ok(PageSet::split(
            spec,
            &Paging {
                cap: MODULE_CAP,
                page_name: &page_name,
                header: &header,
            },
        )?)
    }

    /// The section's modules (module doc), with the Elements table when `elements_table`.
    pub fn write(&self, extras: &SectionExtras, elements_table: bool) -> Result<SectionPages> {
        if !elements_table {
            let pages = self.split(&self.module(extras, None)?)?;
            return Ok(SectionPages {
                pages,
                elements: Vec::new(),
            });
        }
        let mut entries = self.element_entries()?;
        for _ in 0..ELEMENT_PAGE_ROUNDS {
            let pages = self.split(&self.module(extras, Some(&entries))?)?;
            let settled = self.with_pages(&entries, &pages);
            if settled == entries {
                return Ok(SectionPages {
                    pages,
                    elements: entries,
                });
            }
            entries = settled;
        }
        Err(SeoulError::Page {
            section: self.section.clone(),
            reason: format!("the Elements table's pages didn't settle in {ELEMENT_PAGE_ROUNDS} rounds"),
        })
    }

    /// Each element's entry with its hash and Parts range, page 0.
    fn element_entries(&self) -> Result<Vec<ElementEntry>> {
        let mut out = Vec::with_capacity(self.elements.len());
        let mut first = 1;
        for e in &self.elements {
            out.push(ElementEntry {
                id: e.id.to_string(),
                hash: e.output_hash()?,
                page: 0,
                first,
                last: first + e.parts.len() - 1,
            });
            first += e.parts.len();
        }
        Ok(out)
    }

    /// The entries with each element's Parts page read from a page set (the section module is page 0).
    fn with_pages(&self, entries: &[ElementEntry], pages: &PageSet) -> Vec<ElementEntry> {
        let numbers: std::collections::BTreeMap<String, usize> = (1..pages.modules.len())
            .map(|n| (page_module(&self.section, n), n))
            .collect();
        let homes: std::collections::BTreeMap<&str, usize> = pages
            .placements
            .iter()
            .filter(|p| p.key == KEY_PARTS)
            .map(|p| (p.element.as_str(), numbers.get(&p.module).copied().unwrap_or(0)))
            .collect();
        let mut out = entries.to_vec();
        for e in &mut out {
            e.page = homes.get(e.id.as_str()).copied().unwrap_or(0);
        }
        out
    }
}

/// An integer cell.
fn int(v: usize) -> Result<Number> {
    let v = i64::try_from(v).map_err(|_| SeoulError::Page {
        section: String::new(),
        reason: format!("{v} is past an i64"),
    })?;
    Ok(Number::int(v)?)
}

/// A crate error as the page writer's (a header the writer asked for).
fn to_luau(e: SeoulError) -> luaupage::Error {
    match e {
        SeoulError::Luau(e) => e,
        other => luaupage::Error::Name {
            name: other.to_string(),
            reason: "is a header seoul-core couldn't make",
        },
    }
}
