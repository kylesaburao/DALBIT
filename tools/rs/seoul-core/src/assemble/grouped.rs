//! A section written as self-contained pages, one per group of elements (brief 62 item 7a), so a change to one element
//! rewrites only its own page: [`Assembly::write_grouped`].
//!
//! - **Groups.** The caller names each page's group by its start: an element id, or a prefix of one. A page holds the
//!   elements from its start up to the next start, in id order, so the pages joined in order hold the rows in the
//!   order [`Assembly::write`] gives them, and an element's page never depends on another element's size. A start that
//!   begins no element, an element before the first start, or a page above [`MODULE_CAP`] is an error naming the
//!   group: the caller splits a group by adding a start.
//! - **A page** is [`luaupage::page_value`]'s: each of its lists in [`ENCODED_KEYS`] order, then its Elements rows, all
//!   numbered and encoded on the page alone ([`Numbering::new`] of its elements with links, [`encode::encode`]), with
//!   its own Strings; a reference to another page's element is a link (a model's parent in its tower's container, say).
//!   Its Elements rows are `{ id, hash, page, first, last, model }` ([`ELEMENT_COLUMNS`]): the strings, the page's
//!   number, its first and last Parts rows (`last = first - 1` with none) and its first Models row.
//! - **The section module** requires the pages in order and holds the rebasing join ([`luaupage::section_page`], its
//!   spec from the schema, [`super::columns`]): its table is the extras before, `rejoin("<key>")` for each list a page
//!   holds, `joinStrings()`, `rejoin("Elements")` and the extras after. An extra naming a row writes it as an anchor,
//!   [`anchor`].
//!
//! Joined, every list holds [`Assembly::write`]'s rows in its order with the same references, so the readers read it
//! as they read a section paged by size; Strings repeats a string each page uses, and Meta a tuple two pages use.

use luaupage::rejoin::Spec;
use luaupage::{Anchor, Expr, Map, ModuleText, Number, Page, PageSet, Placement, Row, Value, page_value, section_page};

use super::columns::{self, Holds};
use super::encode::{self, EncodedLink};
use super::headers::{Grouped, MODULE_CAP, grouped_header, page_module, section_module};
use super::number::Numbering;
use super::{Assembly, ELEMENT_HASH_HEX, ELEMENTS_KEY, ElementEntry, SectionExtras, SectionPages};
use crate::element::{ElementId, ElementRows, count_u32};
use crate::error::{Result, SeoulError};
use crate::rows::names::{ENCODED_KEYS, KEY_MODELS, KEY_PARTS, KEY_STRINGS};

/// A grouped page's Elements row: id and hash (Strings), the page's number, the first and last Parts rows and the
/// first Models row.
pub const ELEMENT_COLUMNS: [Holds; 6] = [
    Holds::Text,
    Holds::Text,
    Holds::Number,
    Holds::Row(KEY_PARTS),
    Holds::Row(KEY_PARTS),
    Holds::Row(KEY_MODELS),
];
/// [`ELEMENT_COLUMNS`]' id, first Parts row and first Models row, from 1.
const ELEMENT_ID: usize = 1;
/// See [`ELEMENT_ID`].
const ELEMENT_FIRST: usize = 4;
/// See [`ELEMENT_ID`].
const ELEMENT_MODEL: usize = 6;
/// The lists whose rows an anchor or a link can name: each with the Elements column of an element's first row of it.
const FIRSTS: [(&str, usize); 2] = [(KEY_PARTS, ELEMENT_FIRST), (KEY_MODELS, ELEMENT_MODEL)];

/// A row of `element` in a joined list, for a table besides the rows: row `index` (from 1) of its rows of `list`, as the
/// section module's `anchor(...)` (only Models and Parts rows, whose first row the Elements rows give).
#[must_use]
pub fn anchor(element: &ElementId, list: &str, index: u32) -> Value {
    Value::Expr(Expr::Anchor(Anchor {
        element: element.to_string(),
        list: list.to_owned(),
        index: i64::from(index),
    }))
}

/// The rebasing join's spec of a section whose pages hold `keys` (module doc).
pub fn spec(keys: &[&str]) -> Result<Spec> {
    let mut rows = Vec::with_capacity(keys.len() + 1);
    for key in keys {
        rows.push(((*key).to_owned(), columns::shifts(key)?));
    }
    let elements = ELEMENT_COLUMNS
        .iter()
        .enumerate()
        .filter(|(_, h)| **h != Holds::Number)
        .map(|(i, h)| luaupage::Shift {
            column: i + 1,
            list: match h {
                Holds::Row(list) => (*list).to_owned(),
                _ => KEY_STRINGS.to_owned(),
            },
            when: None,
            always: matches!(h, Holds::Row(_)),
        })
        .collect();
    rows.push((ELEMENTS_KEY.to_owned(), elements));
    Ok(Spec {
        rows,
        elements: ELEMENTS_KEY.to_owned(),
        id: ELEMENT_ID,
        firsts: FIRSTS
            .iter()
            .map(|(list, column)| ((*list).to_owned(), *column))
            .collect(),
    })
}

/// One written page and what the section takes from it.
struct Written {
    /// Its module.
    module: ModuleText,
    /// Its lists' keys that hold rows.
    keys: Vec<&'static str>,
    /// Each list's rows, for the placements: its key and its elements' spans.
    spans: Vec<(&'static str, Vec<luaupage::ElementSpan>)>,
}

impl Assembly {
    /// The section's modules as grouped pages (module doc), a page per start in `starts` (in id order), the extras in
    /// the section module.
    pub fn write_grouped(&self, extras: &SectionExtras, starts: &[String]) -> Result<SectionPages> {
        if !extras.typed.is_empty() {
            return Err(self.error("a grouped section's extras take no typed keys".to_owned()));
        }
        let groups = self.groups(starts)?;
        let mut written = Vec::with_capacity(groups.len());
        let mut elements = Vec::with_capacity(self.elements.len());
        let mut parts = 0;
        for (g, range) in groups.iter().enumerate() {
            let slice = &self.elements[range.clone()];
            written.push(self.page(g + 1, &starts[g], slice)?);
            for e in slice {
                elements.push(ElementEntry {
                    id: e.id.to_string(),
                    hash: e.output_hash()?,
                    page: g + 1,
                    first: parts + 1,
                    last: parts + e.parts.len(),
                });
                parts += e.parts.len();
            }
        }
        let keys: Vec<&str> = ENCODED_KEYS
            .iter()
            .copied()
            .filter(|k| written.iter().any(|w| w.keys.contains(k)))
            .collect();
        let mut entries = extras.before.clone();
        for key in &keys {
            entries.push(((*key).to_owned(), Value::Expr(Expr::Rejoin((*key).to_owned()))));
        }
        entries.push((KEY_STRINGS.to_owned(), Value::Expr(Expr::JoinStrings)));
        entries.push((
            ELEMENTS_KEY.to_owned(),
            Value::Expr(Expr::Rejoin(ELEMENTS_KEY.to_owned())),
        ));
        entries.extend(extras.after.iter().cloned());
        let name = section_module(&self.section);
        let header = grouped_header(&self.section, &name, Grouped::Section { pages: written.len() })?;
        let names: Vec<String> = written.iter().map(|w| w.module.name.clone()).collect();
        let page = section_page(header, &names, &spec(&keys)?, Value::Map(Map::from_entries(entries)?))?;
        let text = page.render()?;
        self.fits(&name, &text, "the section module")?;
        let placements = placements(&written);
        let mut modules = vec![ModuleText { name, text }];
        modules.extend(written.into_iter().map(|w| w.module));
        Ok(SectionPages {
            pages: PageSet { modules, placements },
            elements,
        })
    }

    /// Each start's elements, as ranges of the sorted elements (module doc).
    fn groups(&self, starts: &[String]) -> Result<Vec<std::ops::Range<usize>>> {
        if starts.is_empty() || starts.windows(2).any(|w| w[0] >= w[1]) {
            return Err(self.error("the group starts must be given, in id order, no start twice".to_owned()));
        }
        if let Some(first) = self.elements.first()
            && first.id.as_str() < starts[0].as_str()
        {
            return Err(self.error(format!("element {} comes before the first group's start", first.id)));
        }
        let mut out = Vec::with_capacity(starts.len());
        let mut at = 0;
        for (g, start) in starts.iter().enumerate() {
            let end = starts.get(g + 1).map_or(self.elements.len(), |next| {
                at + self.elements[at..]
                    .iter()
                    .take_while(|e| e.id.as_str() < next.as_str())
                    .count()
            });
            if end == at {
                return Err(self.error(format!("the group from {start} holds no element: drop its start")));
            }
            out.push(at..end);
            at = end;
        }
        Ok(out)
    }

    /// Page `n`, holding `slice`, the group from `start` (module doc).
    fn page(&self, n: usize, start: &str, slice: &[ElementRows]) -> Result<Written> {
        let numbering = Numbering::new(slice)?.with_links();
        let encoded = encode::encode(slice, &numbering)?;
        let mut strings = encoded.strings;
        let mut rows: Vec<(String, Vec<Row>)> = Vec::with_capacity(encoded.lists.len() + 1);
        let mut keys = Vec::new();
        let mut spans = Vec::new();
        for list in encoded.lists {
            if !list.rows.is_empty() {
                keys.push(list.key);
            }
            spans.push((list.key, list.spans));
            rows.push((list.key.to_owned(), list.rows));
        }
        let mut table = Vec::with_capacity(slice.len());
        for (pos, e) in slice.iter().enumerate() {
            let hex = e.output_hash()?.to_hex();
            let hash = hex.get(..ELEMENT_HASH_HEX).unwrap_or(&hex);
            let first = numbering.first_part(pos);
            table.push(vec![
                strings.cell(e.id.as_str())?,
                strings.cell(hash)?,
                int(n)?,
                Number::int(i64::from(first))?,
                Number::int(i64::from(first) + i64::from(count_u32(e.parts.len())?) - 1)?,
                Number::int(i64::from(numbering.first_model(pos)))?,
            ]);
        }
        rows.push((ELEMENTS_KEY.to_owned(), table));
        let links = link_rows(&encoded.links, &mut strings)?;
        let name = page_module(&self.section, n);
        let which = Grouped::Page {
            n,
            start,
            count: slice.len(),
        };
        let header = grouped_header(&self.section, &name, which)?;
        let text = Page::new(header, page_value(rows, &strings, links)?).render()?;
        self.fits(&name, &text, &format!("the group from {start}"))?;
        Ok(Written {
            module: ModuleText { name, text },
            keys,
            spans,
        })
    }

    /// An error unless module `name`'s text is within [`MODULE_CAP`].
    fn fits(&self, name: &str, text: &str, what: &str) -> Result<()> {
        if text.len() <= MODULE_CAP {
            return Ok(());
        }
        Err(self.error(format!(
            "{name} ({what}) is {} bytes, above MODULE_CAP {MODULE_CAP}: split its group with another start",
            text.len()
        )))
    }

    /// A page error of this section.
    fn error(&self, reason: String) -> SeoulError {
        SeoulError::Page {
            section: self.section.clone(),
            reason,
        }
    }
}

/// The links as each list's link rows (`{ row, column, element, index }`), in [`ENCODED_KEYS`] order, each element's
/// id a string of the page.
fn link_rows(links: &[EncodedLink], strings: &mut luaupage::StringPool) -> Result<Vec<(String, Vec<Row>)>> {
    let mut out: Vec<(String, Vec<Row>)> = Vec::new();
    for key in ENCODED_KEYS {
        let mut rows = Vec::new();
        for l in links.iter().filter(|l| l.key == key) {
            let list = columns::shifts(key)?
                .into_iter()
                .find(|s| s.column == l.column)
                .map(|s| s.list);
            if !list
                .as_deref()
                .is_some_and(|list| FIRSTS.iter().any(|(k, _)| *k == list))
            {
                return Err(crate::error::row_error(
                    format!("{key} row {}", l.row),
                    format!(
                        "a reference to element {}'s {list:?} rows on another page; only Models and Parts rows link",
                        l.element
                    ),
                ));
            }
            rows.push(vec![
                int(l.row)?,
                int(l.column)?,
                strings.cell(l.element.as_str())?,
                Number::int(i64::from(l.index))?,
            ]);
        }
        if !rows.is_empty() {
            out.push((key.to_owned(), rows));
        }
    }
    Ok(out)
}

/// Every element's rows of every list, by page, in the joined lists.
fn placements(written: &[Written]) -> Vec<Placement> {
    let mut offsets: std::collections::BTreeMap<&str, usize> = std::collections::BTreeMap::new();
    let mut out = Vec::new();
    for w in written {
        for (key, spans) in &w.spans {
            let at = offsets.entry(key).or_default();
            for s in spans {
                out.push(Placement {
                    element: s.id.clone(),
                    key: (*key).to_owned(),
                    module: w.module.name.clone(),
                    first: *at + 1,
                    last: *at + s.rows,
                });
                *at += s.rows;
            }
        }
    }
    out
}

/// An integer cell.
fn int(v: usize) -> Result<Number> {
    let v = i64::try_from(v).map_err(|_| SeoulError::Page {
        section: String::new(),
        reason: format!("{v} is past an i64"),
    })?;
    Ok(Number::int(v)?)
}
