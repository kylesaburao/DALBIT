//! Packing a module's moved row lists into pages under the cap, whole elements only ([`crate::pageset`]'s doc): each
//! list's row lines are rendered once, and a page's size is its header's bytes plus its parts' rendered bytes, so the
//! packing measures exactly and writes each page once.

use crate::error::{Error, Result};
use crate::layout::write_row_line;
use crate::pageset::{ElementSpan, HeaderFor, ModuleSpec, PageRange, Paging};
use crate::text::{is_bare, push_key};
use crate::value::{Row, Value};

/// A pageable list with its row lines rendered once (`\t\t{ ... },\n`, a page's depth).
pub(crate) struct Rendered<'s> {
    /// The key.
    pub(crate) key: &'s str,
    /// The key's index in the table.
    pub(crate) order: usize,
    /// The row lines, back to back.
    pub(crate) text: String,
    /// Each row's end in `text`.
    pub(crate) ends: Vec<usize>,
    /// The element spans.
    pub(crate) spans: &'s [ElementSpan],
}

impl Rendered<'_> {
    /// Where row `i` starts in `text` (the end of row `i - 1`).
    fn start(&self, i: usize) -> usize {
        match i {
            0 => 0,
            i => self.ends[i - 1],
        }
    }

    /// The bytes of rows `a..b`.
    fn bytes(&self, a: usize, b: usize) -> usize {
        self.start(b) - self.start(a)
    }

    /// The bytes of this list's part of a page holding rows `a..b`: `\tKey = {\n`, the rows, `\t},\n`.
    fn part_bytes(&self, a: usize, b: usize) -> usize {
        PART_OPEN.len() + self.key.len() + PART_ASSIGN.len() + self.bytes(a, b) + PART_CLOSE.len()
    }
}

/// The depth of a page's rows (`return { Key = { row } }`, `seoul_plan_luau.ROW_DEPTH`).
const ROW_DEPTH: usize = 2;
/// A page's text around its parts.
const PAGE_OPEN: &str = "return {\n";
/// A page's last line.
const PAGE_CLOSE: &str = "}\n";
/// A part's first line: this, the key, then [`PART_ASSIGN`].
const PART_OPEN: &str = "\t";
/// After a part's key.
const PART_ASSIGN: &str = " = {\n";
/// A part's last line.
const PART_CLOSE: &str = "\t},\n";

/// The pageable lists, checked and rendered, in table order.
pub(crate) fn render_lists(spec: &ModuleSpec) -> Result<Vec<Rendered<'_>>> {
    let mut out = Vec::with_capacity(spec.elements.len());
    for (key, spans) in &spec.elements {
        if spec.typed.iter().any(|t| &t.key == key) {
            return Err(Error::Name {
                name: key.clone(),
                reason: "is both a typed key and a pageable list",
            });
        }
        let order = spec
            .table
            .keys()
            .position(|k| k == key)
            .ok_or_else(|| Error::NotRows { key: key.clone() })?;
        let rows: &[Row] = match spec.table.get(key) {
            Some(Value::Rows(r)) => r,
            Some(v) if v.is_empty_table() => &[],
            _ => return Err(Error::NotRows { key: key.clone() }),
        };
        if let Some(empty) = spans.iter().find(|s| s.rows == 0) {
            return Err(Error::EmptyElement {
                element: empty.id.clone(),
                key: key.clone(),
            });
        }
        let spanned: usize = spans.iter().map(|s| s.rows).sum();
        if spanned != rows.len() {
            return Err(Error::Spans {
                key: key.clone(),
                rows: rows.len(),
                spanned,
            });
        }
        if !is_bare(key) {
            return Err(Error::Name {
                name: key.clone(),
                reason: "can't be a paged key (not a bare name)",
            });
        }
        let mut text = String::new();
        let mut ends = Vec::with_capacity(rows.len());
        for row in rows {
            write_row_line(&mut text, row, ROW_DEPTH)?;
            ends.push(text.len());
        }
        out.push(Rendered {
            key,
            order,
            text,
            ends,
            spans,
        });
    }
    Ok(out)
}

/// One moved list's rows on a page: the list (its index among the moved lists) and the row range `a..b`.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Part {
    /// The list's index among the moved lists.
    pub(crate) list: usize,
    /// The first row.
    pub(crate) a: usize,
    /// One past the last row.
    pub(crate) b: usize,
}

/// A packed page.
pub(crate) struct Packed {
    /// Its module name.
    pub(crate) name: String,
    /// Its rows, by list, in table order.
    pub(crate) parts: Vec<Part>,
    /// Its text.
    pub(crate) text: String,
}

/// The pages, and each moved list's elements' page indexes.
pub(crate) struct Packing {
    /// The pages.
    pub(crate) pages: Vec<Packed>,
    /// Per moved list, per element, the index of its page.
    pub(crate) homes: Vec<Vec<usize>>,
}

/// The moved lists' rows packed into pages, whole elements only (module doc).
pub(crate) fn pack(moved: &[&Rendered<'_>], paging: &Paging<'_>) -> Result<Packing> {
    let mut pages: Vec<Packed> = Vec::new();
    let mut parts: Vec<Part> = Vec::new();
    let mut homes: Vec<Vec<usize>> = Vec::with_capacity(moved.len());
    for (m, list) in moved.iter().enumerate() {
        let mut home = Vec::with_capacity(list.spans.len());
        let mut a = 0;
        for span in list.spans {
            let b = a + span.rows;
            let mut trial = parts_with(&parts, m, a, b);
            let mut size = page_size(&trial, moved, pages.len() + 1, paging)?;
            if size > paging.cap && !parts.is_empty() {
                pages.push(close_page(std::mem::take(&mut parts), moved, pages.len() + 1, paging)?);
                trial = parts_with(&parts, m, a, b);
                size = page_size(&trial, moved, pages.len() + 1, paging)?;
            }
            if size > paging.cap {
                let key = list.key.to_owned();
                return Err(Error::ElementTooLarge {
                    element: span.id.clone(),
                    key,
                    bytes: size,
                    cap: paging.cap,
                });
            }
            parts = trial;
            home.push(pages.len());
            a = b;
        }
        homes.push(home);
    }
    if !parts.is_empty() {
        pages.push(close_page(parts, moved, pages.len() + 1, paging)?);
    }
    Ok(Packing { pages, homes })
}

/// `parts` with rows `a..b` of moved list `list` added (to its last part when that is the same list).
fn parts_with(parts: &[Part], list: usize, a: usize, b: usize) -> Vec<Part> {
    let mut out = parts.to_vec();
    match out.last_mut() {
        Some(last) if last.list == list => last.b = b,
        _ => out.push(Part { list, a, b }),
    }
    out
}

/// Page `n`'s header.
fn page_header(parts: &[Part], moved: &[&Rendered<'_>], n: usize, paging: &Paging<'_>) -> Result<(String, String)> {
    let ranges: Vec<PageRange> = parts
        .iter()
        .map(|p| PageRange {
            key: moved[p.list].key.to_owned(),
            first: p.a + 1,
            last: p.b,
        })
        .collect();
    let name = (paging.page_name)(n);
    let header = (paging.header)(&name, HeaderFor::Page { n, ranges: &ranges })?;
    header.check()?;
    let mut text = String::new();
    header.write(&mut text);
    Ok((name, text))
}

/// Page `n`'s size in bytes, from its header and its parts' rendered rows.
fn page_size(parts: &[Part], moved: &[&Rendered<'_>], n: usize, paging: &Paging<'_>) -> Result<usize> {
    let (_, header) = page_header(parts, moved, n, paging)?;
    let body: usize = parts.iter().map(|p| moved[p.list].part_bytes(p.a, p.b)).sum();
    Ok(header.len() + PAGE_OPEN.len() + body + PAGE_CLOSE.len())
}

/// Page `n`, written: its header, then `return { Key = { rows }, ... }`.
fn close_page(parts: Vec<Part>, moved: &[&Rendered<'_>], n: usize, paging: &Paging<'_>) -> Result<Packed> {
    let (name, mut text) = page_header(&parts, moved, n, paging)?;
    text.push_str(PAGE_OPEN);
    for p in &parts {
        let list = moved[p.list];
        text.push_str(PART_OPEN);
        push_key(&mut text, list.key);
        text.push_str(PART_ASSIGN);
        text.push_str(&list.text[list.start(p.a)..list.start(p.b)]);
        text.push_str(PART_CLOSE);
    }
    text.push_str(PAGE_CLOSE);
    Ok(Packed { name, parts, text })
}
