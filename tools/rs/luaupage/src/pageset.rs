//! A module's table cut into pages under a byte cap, at element boundaries (`seoul_plan_luau`'s paging, with
//! arch-fable's proposal 4: a page never cuts an element).
//!
//! The module is written whole when that fits the cap. Otherwise its largest pageable row lists move out, one at a
//! time, until the module fits: the moved lists' rows fill numbered pages in table order, element by element, each
//! page holding every whole element that still fits under the cap; the module requires its pages and joins each moved
//! list back in page order (`Key = join({ Page1.Key, Page2.Key })`), so every row keeps its index. Sizes are the final
//! text's bytes, headers included, so there is no estimate and no repacking. An element that can't fit a page alone,
//! or a module that stays above the cap with every pageable list moved, is an error.
//!
//! The caller gives every name and text: the module's name, each page's name, the cap and each module's header (from
//! [`HeaderFor`], which tells which module and, for a page, its row ranges). [`PageSet::placements`] says where every
//! element's rows went, for the element manifest.

use crate::error::{Error, Result};
use crate::header::Header;
use crate::layout;
use crate::pack::{Packed, Packing, Rendered, pack, render_lists};
use crate::page::{Page, Require, TypedLocal};
use crate::resolve::REQUIRE_PREFIX;
use crate::types::TypeExpr;
use crate::value::{Expr, Map, Slice, Value};

/// A page's local in the module that requires it is this and its number (`seoul_plan_luau.PAGE_LOCAL`).
pub const PAGE_LOCAL: &str = "Page";

/// One element's rows in a row list: its id and how many rows it holds, in list order.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ElementSpan {
    /// The element's id.
    pub id: String,
    /// Its rows.
    pub rows: usize,
}

/// A key of the module's table written through a typed local: `export type <key> = <ty>`, then `local <key with a
/// lower-case first letter>: <key> = <value>`, which the table names in its place (`seoul_plan_luau.typed_tables`).
#[derive(Clone, Debug, PartialEq)]
pub struct TypedKey {
    /// The key (and the type's name).
    pub key: String,
    /// The type.
    pub ty: TypeExpr,
}

/// A module to write: its table, its typed keys, and its pageable row lists with their element spans.
#[derive(Clone, Debug)]
pub struct ModuleSpec {
    /// The module's name.
    pub name: String,
    /// Its table.
    pub table: Map,
    /// The keys written through typed locals (never pageable).
    pub typed: Vec<TypedKey>,
    /// The pageable keys, each a [`Value::Rows`] of the table, with the spans of the elements its rows belong to.
    pub elements: Vec<(String, Vec<ElementSpan>)>,
}

/// Which module a header is for.
#[derive(Clone, Copy, Debug)]
pub enum HeaderFor<'a> {
    /// The module, whole.
    Whole,
    /// The module, with its moved lists in `pages` pages.
    Paged {
        /// The number of pages.
        pages: usize,
        /// The moved keys, in table order.
        moved: &'a [String],
    },
    /// Page `n` (from 1), holding these rows of the moved lists.
    Page {
        /// The page's number.
        n: usize,
        /// Its rows of each list.
        ranges: &'a [PageRange],
    },
}

/// A page's rows of one moved list: `first` to `last` of the joined list, from 1.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PageRange {
    /// The list's key.
    pub key: String,
    /// The first row.
    pub first: usize,
    /// The last row.
    pub last: usize,
}

/// The paging rule: the cap and the caller's names and headers.
pub struct Paging<'a> {
    /// The most bytes a module may hold.
    pub cap: usize,
    /// Page `n`'s module name.
    pub page_name: &'a dyn Fn(usize) -> String,
    /// A module's header, from the module's name and which it is.
    pub header: &'a dyn Fn(&str, HeaderFor<'_>) -> Result<Header>,
}

/// One written module.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ModuleText {
    /// Its name.
    pub name: String,
    /// Its text.
    pub text: String,
}

/// Where one element's rows went.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Placement {
    /// The element's id.
    pub element: String,
    /// The row list's key.
    pub key: String,
    /// The module holding its rows.
    pub module: String,
    /// Its first row in the joined list, from 1.
    pub first: usize,
    /// Its last row.
    pub last: usize,
}

/// A module written as one or more modules.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PageSet {
    /// The module, then its pages in order.
    pub modules: Vec<ModuleText>,
    /// Every element of every pageable list, in table order.
    pub placements: Vec<Placement>,
}

impl PageSet {
    /// `spec` written under `paging` (module doc).
    pub fn split(spec: &ModuleSpec, paging: &Paging<'_>) -> Result<Self> {
        let lists = render_lists(spec)?;
        let whole = render_module(spec, &[], &[], paging, HeaderFor::Whole)?;
        if whole.len() <= paging.cap {
            let placements = lists.iter().flat_map(|l| place_whole(l, &spec.name)).collect();
            return Ok(Self {
                modules: vec![ModuleText {
                    name: spec.name.clone(),
                    text: whole,
                }],
                placements,
            });
        }
        let mut by_size: Vec<&Rendered<'_>> = lists.iter().filter(|l| !l.ends.is_empty()).collect();
        by_size.sort_by(|a, b| b.text.len().cmp(&a.text.len()).then(a.order.cmp(&b.order)));
        let mut size = whole.len();
        for count in 1..=by_size.len() {
            let mut moved: Vec<&Rendered<'_>> = by_size.iter().take(count).copied().collect();
            moved.sort_by_key(|l| l.order);
            let packing = pack(&moved, paging)?;
            let keys: Vec<String> = moved.iter().map(|l| l.key.to_owned()).collect();
            let header = HeaderFor::Paged {
                pages: packing.pages.len(),
                moved: &keys,
            };
            let text = render_module(spec, &moved, &packing.pages, paging, header)?;
            size = text.len();
            if size <= paging.cap {
                let mut placements = Vec::new();
                for l in &lists {
                    match moved.iter().position(|m| m.order == l.order) {
                        Some(m) => placements.extend(place_paged(l, &packing, m)),
                        None => placements.extend(place_whole(l, &spec.name)),
                    }
                }
                let mut modules = vec![ModuleText {
                    name: spec.name.clone(),
                    text,
                }];
                modules.extend(packing.pages.into_iter().map(|p| ModuleText {
                    name: p.name,
                    text: p.text,
                }));
                return Ok(Self { modules, placements });
            }
        }
        Err(Error::ModuleTooLarge {
            module: spec.name.clone(),
            bytes: size,
            cap: paging.cap,
        })
    }
}

/// The module's text: requires and the join when it has pages, its typed locals, and its table with each moved list
/// joined from its pages and each typed key named by its local.
fn render_module(
    spec: &ModuleSpec,
    moved: &[&Rendered<'_>],
    pages: &[Packed],
    paging: &Paging<'_>,
    which: HeaderFor<'_>,
) -> Result<String> {
    let mut page = Page::new((paging.header)(&spec.name, which)?, Value::Nil);
    for (i, p) in pages.iter().enumerate() {
        let local = format!("{PAGE_LOCAL}{}", i + 1);
        page.requires.push(Require {
            local,
            path: format!("{REQUIRE_PREFIX}{}", p.name),
        });
    }
    page.join = !pages.is_empty();
    for t in &spec.typed {
        let value = spec.table.get(&t.key).cloned().ok_or_else(|| Error::Name {
            name: t.key.clone(),
            reason: "is a typed key the table doesn't have",
        })?;
        page.typed.push(TypedLocal {
            type_name: t.key.clone(),
            ty: t.ty.clone(),
            local: typed_local(&t.key),
            value,
        });
    }
    let mut out = String::new();
    page.write_head(&mut out)?;
    out.push_str("return ");
    if spec.table.is_empty() {
        out.push_str("{}");
    } else {
        let swap = |key: &str| -> Option<Value> {
            if let Some(t) = spec.typed.iter().find(|t| t.key == key) {
                return Some(Value::Expr(Expr::Local(typed_local(&t.key))));
            }
            let m = moved.iter().position(|l| l.key == key)?;
            let slices: Vec<Slice> = pages
                .iter()
                .enumerate()
                .filter(|(_, p)| p.parts.iter().any(|part| part.list == m))
                .map(|(i, _)| Slice {
                    local: format!("{PAGE_LOCAL}{}", i + 1),
                    key: key.to_owned(),
                })
                .collect();
            (!slices.is_empty()).then_some(Value::Expr(Expr::Join(slices)))
        };
        layout::write_map_with(&mut out, &spec.table, 0, &swap)?;
    }
    out.push('\n');
    Ok(out)
}

/// The local a typed key is written through: the key with a lower-case first letter (`seoul_plan_luau.typed_local`).
#[must_use]
pub fn typed_local(key: &str) -> String {
    let mut chars = key.chars();
    chars
        .next()
        .map(|c| c.to_lowercase().chain(chars).collect())
        .unwrap_or_default()
}

/// A list's elements, all in the module itself.
fn place_whole(list: &Rendered<'_>, module: &str) -> Vec<Placement> {
    place(list, |_| module.to_owned())
}

/// Moved list `m`'s elements, each in the page holding it.
fn place_paged(list: &Rendered<'_>, packing: &Packing, m: usize) -> Vec<Placement> {
    place(list, |i| packing.pages[packing.homes[m][i]].name.clone())
}

/// A list's elements in order, element `i` in `module(i)`.
fn place(list: &Rendered<'_>, module: impl Fn(usize) -> String) -> Vec<Placement> {
    let mut a = 0;
    let mut out = Vec::with_capacity(list.spans.len());
    for (i, s) in list.spans.iter().enumerate() {
        let (key, module) = (list.key.to_owned(), module(i));
        out.push(Placement {
            element: s.id.clone(),
            key,
            module,
            first: a + 1,
            last: a + s.rows,
        });
        a += s.rows;
    }
    out
}
