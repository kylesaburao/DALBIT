//! The rebasing join: a module whose pages each hold whole elements and number their own rows, put back together in
//! page order, so one element's change rewrites only its own page (brief 62 item 7a).
//!
//! # A page
//!
//! A page returns `{ Rows = { <key> = rows, ... }, Strings = { ... }, Links = { <key> = rows, ... } }` ([`page_value`]):
//! its row lists, each reference cell an index into the page's own rows of the list it names and each string cell an
//! index into the page's own Strings; and its links, one `{ row, column, element, index }` row ([`LINK_ROW`] to
//! [`LINK_INDEX`]) per reference to a row of an element on another page: the cell at `column` of row `row` of the
//! key's list holds 0 and names row `index` (from 1) of the element whose id is the page's string `element`.
//!
//! # The module
//!
//! The module that joins them ([`section_page`]) requires its pages, then holds two typed locals, `pages` (the pages
//! in order) and `rebase` (the [`Spec`]: which cells of each list are references, and where an element's Elements row
//! gives its first row of a list), then [`REJOIN_SOURCE`], then returns its table with the calls in place of the lists:
//! - `rejoin("Key")`: the key's rows of every page in page order; each cell a [`Shift`] names moves past the earlier
//!   pages' rows of its list (a 0 stays 0 unless the shift is `always`; a shift with `kindColumn` applies only to a row
//!   whose cell there is `kind`), and each link's cell becomes its element's row in the joined list;
//! - `joinStrings()`: every page's Strings in page order;
//! - `anchor("<element id>", "<list>", <index>)`: an element's row in a joined list, for a table besides the rows.
//!
//! The join's numbers are the same as one page set numbered as a whole, and Strings repeats a string each page uses:
//! every reference names the same row, every string cell the same text. [`REJOIN_SOURCE`] is the Luau join and
//! [`rejoin`], [`join_strings`] and [`anchor`] are the reader's, on the same data.

use std::collections::BTreeMap;

use crate::encode::StringPool;
use crate::error::{Error, ResolveProblem, Result};
use crate::header::Header;
use crate::number::Number;
use crate::page::{Page, Require, TypedLocal};
use crate::pageset::PAGE_LOCAL;
use crate::resolve::REQUIRE_PREFIX;
use crate::types::TypeExpr;
use crate::value::{Expr, Map, Row, Value};

/// The rebasing join's call.
pub const REJOIN_FN: &str = "rejoin";
/// The Strings join's call.
pub const JOIN_STRINGS_FN: &str = "joinStrings";
/// The anchor's call.
pub const ANCHOR_FN: &str = "anchor";
/// The local holding the pages in order.
pub const PAGES_LOCAL: &str = "pages";
/// Its exported type.
pub const PAGES_TYPE: &str = "Pages";
/// The local holding the [`Spec`].
pub const REBASE_LOCAL: &str = "rebase";
/// Its exported type.
pub const REBASE_TYPE: &str = "Rebase";
/// [`REJOIN_SOURCE`]'s type of a [`Spec`].
pub const SPEC_TYPE: &str = "Spec";
/// [`REJOIN_SOURCE`]'s type of a page.
pub const PAGE_TYPE: &str = "Page";
/// A page's row lists.
pub const PAGE_ROWS: &str = "Rows";
/// A page's strings, and the list a string cell's [`Shift`] names.
pub const PAGE_STRINGS: &str = "Strings";
/// A page's links.
pub const PAGE_LINKS: &str = "Links";
/// A link's cells: the row (from 1, among the page's rows of its key), the column (from 1), the page's string naming
/// the element, and the element's row (from 1, among its rows of the column's list).
pub const LINK_ROW: usize = 1;
/// See [`LINK_ROW`].
pub const LINK_COLUMN: usize = 2;
/// See [`LINK_ROW`].
pub const LINK_ELEMENT: usize = 3;
/// See [`LINK_ROW`].
pub const LINK_INDEX: usize = 4;

/// A [`Spec`]'s fields, as [`REJOIN_SOURCE`] reads them.
const SPEC_ROWS: &str = "rows";
/// See [`SPEC_ROWS`].
const SPEC_ELEMENTS: &str = "elements";
/// See [`SPEC_ROWS`].
const SPEC_ID: &str = "id";
/// See [`SPEC_ROWS`].
const SPEC_FIRSTS: &str = "firsts";
/// A [`Shift`]'s fields, as [`REJOIN_SOURCE`] reads them.
const SHIFT_COLUMN: &str = "column";
/// See [`SHIFT_COLUMN`].
const SHIFT_LIST: &str = "list";
/// See [`SHIFT_COLUMN`].
const SHIFT_KIND_COLUMN: &str = "kindColumn";
/// See [`SHIFT_COLUMN`].
const SHIFT_KIND: &str = "kind";
/// See [`SHIFT_COLUMN`].
const SHIFT_ALWAYS: &str = "always";

/// The comment the writer puts before [`REJOIN_SOURCE`].
pub const REJOIN_COMMENT: &str = "\
-- The pages put back together in page order. Each page numbers its own rows and Strings: rejoin moves each reference
-- cell past the earlier pages' rows of the list it names and fills each link (a reference to an element on another
-- page) from that element's Elements row; joinStrings joins Strings; anchor is an element's row in a joined list.
";

/// The rebasing join, exactly as a joining module defines it after its typed locals; the reader takes no other text.
pub const REJOIN_SOURCE: &str = "\
type Shift = { column: number, list: string, kindColumn: number?, kind: number?, always: boolean? }
type Spec = { rows: { [string]: { Shift } }, elements: string, id: number, firsts: { [string]: number } }
type Page = { Rows: { [string]: { { number } } }, Strings: { string }, Links: { [string]: { { number } } } }
type Home = { page: number, row: { number } }

local STRINGS = \"Strings\"
local LINK = table.freeze({ row = 1, column = 2, element = 3, index = 4 })

local function count(page: Page, list: string): number
\tif list == STRINGS then
\t\treturn #page.Strings
\tend
\tlocal rows = page.Rows[list]
\treturn if rows ~= nil then #rows else 0
end

local function base(page: number, list: string): number
\tlocal n = 0
\tfor p = 1, page - 1 do
\t\tn += count(pages[p], list)
\tend
\treturn n
end

local function homes(): { [string]: Home }
\tlocal out: { [string]: Home } = {}
\tfor p, page in pages do
\t\tlocal rows = page.Rows[rebase.elements]
\t\tif rows ~= nil then
\t\t\tfor _, row in rows do
\t\t\t\tout[page.Strings[row[rebase.id]]] = { page = p, row = row }
\t\t\tend
\t\tend
\tend
\treturn out
end

local function at(home: Home?, element: string, list: string, index: number): number
\tlocal column = rebase.firsts[list]
\tif home == nil or column == nil then
\t\terror(`rejoin: no {list} row {index} of element {element} on any page`)
\tend
\treturn base(home.page, list) + home.row[column] + index - 1
end

local function anchor(element: string, list: string, index: number): number
\treturn at(homes()[element], element, list, index)
end

local function listOf(shifts: { Shift }, column: number): string
\tfor _, s in shifts do
\t\tif s.column == column then
\t\t\treturn s.list
\t\tend
\tend
\terror(`rejoin: a link in column {column}, which names no list`)
end

local function shifted(row: { number }, shifts: { Shift }, bases: { number }): { number }
\tlocal out = table.clone(row)
\tfor i, s in shifts do
\t\tlocal cell, kindColumn = out[s.column], s.kindColumn
\t\tif cell ~= nil and (cell ~= 0 or s.always == true) and (kindColumn == nil or out[kindColumn] == s.kind) then
\t\t\tout[s.column] = cell + bases[i]
\t\tend
\tend
\treturn out
end

local function rejoin(key: string): { { number } }
\tlocal out: { { number } } = {}
\tlocal shifts: { Shift } = rebase.rows[key] or {}
\tfor p, page in pages do
\t\tlocal rows = page.Rows[key]
\t\tif rows ~= nil then
\t\t\tlocal first, bases = #out, {}
\t\t\tfor i, s in shifts do
\t\t\t\tbases[i] = base(p, s.list)
\t\t\tend
\t\t\tfor _, row in rows do
\t\t\t\ttable.insert(out, shifted(row, shifts, bases))
\t\t\tend
\t\t\tlocal links = page.Links[key]
\t\t\tif links ~= nil then
\t\t\t\tlocal found = homes()
\t\t\t\tfor _, link in links do
\t\t\t\t\tlocal column, element = link[LINK.column], page.Strings[link[LINK.element]]
\t\t\t\t\tlocal list, index = listOf(shifts, column), link[LINK.index]
\t\t\t\t\tout[first + link[LINK.row]][column] = at(found[element], element, list, index)
\t\t\t\tend
\t\t\tend
\t\tend
\tend
\treturn out
end

local function joinStrings(): { string }
\tlocal out: { string } = {}
\tfor _, page in pages do
\t\ttable.move(page.Strings, 1, #page.Strings, #out + 1, out)
\tend
\treturn out
end
";

/// One reference column of a row list: the cell at `column` (from 1) is a row of `list` ([`PAGE_STRINGS`] for a
/// string), moved past the earlier pages' rows of it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Shift {
    /// The column, from 1.
    pub column: usize,
    /// The list it names.
    pub list: String,
    /// Only on a row whose cell at this column (from 1) is this number (an attribute's value cell, by its kind).
    pub when: Option<(usize, i64)>,
    /// Moved even when 0 (a range's end, which is 0 before a page's first row); else 0 (none) stays 0.
    pub always: bool,
}

/// What the join needs to know of the rows: each list's [`Shift`]s, the elements' list (`elements`, its rows' id
/// column `id`, a Strings index) and, per list, the column of an Elements row that holds the element's first row of it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Spec {
    /// Each list's shifts, in the order written.
    pub rows: Vec<(String, Vec<Shift>)>,
    /// The elements' list.
    pub elements: String,
    /// Its rows' id column, from 1.
    pub id: usize,
    /// Per list, the Elements column (from 1) of an element's first row of it.
    pub firsts: Vec<(String, usize)>,
}

impl Spec {
    /// The shifts of `key` (none when the spec has no entry).
    #[must_use]
    pub fn shifts(&self, key: &str) -> &[Shift] {
        self.rows
            .iter()
            .find(|(k, _)| k == key)
            .map_or(&[], |(_, s)| s.as_slice())
    }

    /// The Elements column of an element's first row of `list`.
    #[must_use]
    pub fn first(&self, list: &str) -> Option<usize> {
        self.firsts.iter().find(|(k, _)| k == list).map(|(_, c)| *c)
    }

    /// The spec as the `rebase` local's value.
    pub fn to_value(&self) -> Result<Value> {
        let mut rows = Map::new();
        for (key, shifts) in &self.rows {
            let mut list = Vec::with_capacity(shifts.len());
            for s in shifts {
                let mut m = Map::new();
                m.insert(SHIFT_COLUMN, int(s.column)?)?;
                m.insert(SHIFT_LIST, Value::str(s.list.clone()))?;
                if let Some((column, kind)) = s.when {
                    m.insert(SHIFT_KIND_COLUMN, int(column)?)?;
                    m.insert(SHIFT_KIND, Value::Number(Number::int(kind)?))?;
                }
                if s.always {
                    m.insert(SHIFT_ALWAYS, Value::Bool(true))?;
                }
                list.push(Value::Map(m));
            }
            rows.insert(key.clone(), Value::List(list))?;
        }
        let mut firsts = Map::new();
        for (list, column) in &self.firsts {
            firsts.insert(list.clone(), int(*column)?)?;
        }
        let mut m = Map::new();
        m.insert(SPEC_ROWS, Value::Map(rows))?;
        m.insert(SPEC_ELEMENTS, Value::str(self.elements.clone()))?;
        m.insert(SPEC_ID, int(self.id)?)?;
        m.insert(SPEC_FIRSTS, Value::Map(firsts))?;
        Ok(Value::Map(m))
    }

    /// The spec a resolved `rebase` local holds.
    pub fn from_value(v: &Value) -> Result<Self> {
        let m = map_of(v, REBASE_LOCAL)?;
        let mut rows = Vec::new();
        for (key, shifts) in map_of(field(m, SPEC_ROWS)?, SPEC_ROWS)?.iter() {
            let mut list = Vec::new();
            for s in list_of(shifts, key)? {
                let s = map_of(s, key)?;
                let when = match s.get(SHIFT_KIND_COLUMN) {
                    Some(c) => Some((index(c, SHIFT_KIND_COLUMN)?, whole(field(s, SHIFT_KIND)?, SHIFT_KIND)?)),
                    None => None,
                };
                list.push(Shift {
                    column: index(field(s, SHIFT_COLUMN)?, SHIFT_COLUMN)?,
                    list: text(field(s, SHIFT_LIST)?, SHIFT_LIST)?.to_owned(),
                    when,
                    always: matches!(s.get(SHIFT_ALWAYS), Some(Value::Bool(true))),
                });
            }
            rows.push((key.to_owned(), list));
        }
        let mut firsts = Vec::new();
        for (list, column) in map_of(field(m, SPEC_FIRSTS)?, SPEC_FIRSTS)?.iter() {
            firsts.push((list.to_owned(), index(column, SPEC_FIRSTS)?));
        }
        Ok(Self {
            rows,
            elements: text(field(m, SPEC_ELEMENTS)?, SPEC_ELEMENTS)?.to_owned(),
            id: index(field(m, SPEC_ID)?, SPEC_ID)?,
            firsts,
        })
    }
}

/// A page's value (module doc): its row lists (empty ones left out), its strings and its links.
pub fn page_value(
    rows: Vec<(String, Vec<Row>)>,
    strings: &StringPool,
    links: Vec<(String, Vec<Row>)>,
) -> Result<Value> {
    let lists = |entries: Vec<(String, Vec<Row>)>| -> Result<Value> {
        let kept = entries.into_iter().filter(|(_, r)| !r.is_empty());
        Ok(Value::Map(Map::from_entries(kept.map(|(k, r)| (k, Value::Rows(r))))?))
    };
    let mut m = Map::new();
    m.insert(PAGE_ROWS, lists(rows)?)?;
    m.insert(PAGE_STRINGS, strings.to_value())?;
    m.insert(PAGE_LINKS, lists(links)?)?;
    Ok(Value::Map(m))
}

/// The joining module (module doc): its header, a require of each page (`Page<n>`, by module name in page order), the
/// typed locals, [`REJOIN_SOURCE`], and `ret`, whose row lists are [`Expr::Rejoin`]s.
pub fn section_page(header: Header, pages: &[String], spec: &Spec, ret: Value) -> Result<Page> {
    let mut page = Page::new(header, ret);
    let mut locals = Vec::with_capacity(pages.len());
    for (i, name) in pages.iter().enumerate() {
        let local = format!("{PAGE_LOCAL}{}", i + 1);
        page.requires.push(Require {
            local: local.clone(),
            path: format!("{REQUIRE_PREFIX}{name}"),
        });
        locals.push(Value::Expr(Expr::Local(local)));
    }
    page.typed.push(TypedLocal {
        type_name: PAGES_TYPE.to_owned(),
        ty: TypeExpr::array(TypeExpr::name(PAGE_TYPE)),
        local: PAGES_LOCAL.to_owned(),
        value: Value::List(locals),
    });
    page.typed.push(TypedLocal {
        type_name: REBASE_TYPE.to_owned(),
        ty: TypeExpr::name(SPEC_TYPE),
        local: REBASE_LOCAL.to_owned(),
        value: spec.to_value()?,
    });
    page.rejoin = true;
    Ok(page)
}

/// One page as the join reads it.
struct View<'a> {
    rows: &'a Map,
    strings: Vec<&'a str>,
    links: &'a Map,
}

impl<'a> View<'a> {
    fn of(page: &'a Value, n: usize) -> Result<Self> {
        let what = format!("{PAGES_LOCAL}[{n}]");
        let m = map_of(page, &what)?;
        let strings = list_of(field(m, PAGE_STRINGS)?, PAGE_STRINGS)?
            .iter()
            .map(|s| text(s, PAGE_STRINGS))
            .collect::<Result<_>>()?;
        Ok(Self {
            rows: map_of(field(m, PAGE_ROWS)?, PAGE_ROWS)?,
            strings,
            links: map_of(field(m, PAGE_LINKS)?, PAGE_LINKS)?,
        })
    }

    fn rows_of(&self, key: &str) -> Result<Option<Vec<Row>>> {
        listed(self.rows, key)
    }

    fn links_of(&self, key: &str) -> Result<Option<Vec<Row>>> {
        listed(self.links, key)
    }

    fn count(&self, list: &str) -> usize {
        if list == PAGE_STRINGS {
            return self.strings.len();
        }
        self.rows.get(list).map_or(0, Value::len)
    }

    fn string(&self, cell: Number) -> Result<&'a str> {
        let i = whole(&Value::Number(cell), PAGE_STRINGS)?;
        usize::try_from(i)
            .ok()
            .and_then(|i| i.checked_sub(1))
            .and_then(|i| self.strings.get(i).copied())
            .ok_or_else(|| problem(format!("no string {i} on the page")))
    }
}

/// The pages of a resolved `pages` local.
fn views(pages: &Value) -> Result<Vec<View<'_>>> {
    list_of(pages, PAGES_LOCAL)?
        .iter()
        .enumerate()
        .map(|(i, p)| View::of(p, i + 1))
        .collect()
}

/// The rows of `list` on the pages before page `page` (from 0).
fn base(views: &[View<'_>], page: usize, list: &str) -> Result<i64> {
    let mut n = 0;
    for v in &views[..page] {
        n += v.count(list);
    }
    i64::try_from(n).map_err(|_| problem(format!("{n} rows are past an i64")))
}

/// Each element's page (from 0) and Elements row, by its id.
fn homes<'a>(views: &[View<'a>], spec: &Spec) -> Result<BTreeMap<&'a str, (usize, Row)>> {
    let mut out = BTreeMap::new();
    for (p, v) in views.iter().enumerate() {
        for row in v.rows_of(&spec.elements)?.unwrap_or_default() {
            let id = row
                .get(spec.id - 1)
                .copied()
                .ok_or_else(|| problem(format!("an {} row has no id cell", spec.elements)))?;
            out.insert(v.string(id)?, (p, row));
        }
    }
    Ok(out)
}

/// Row `index` of `element`'s rows of `list` in the joined list.
fn at(
    views: &[View<'_>],
    spec: &Spec,
    home: Option<&(usize, Row)>,
    element: &str,
    list: &str,
    index: i64,
) -> Result<Number> {
    let missing = || problem(format!("no {list} row {index} of element {element} on any page"));
    let (page, row) = home.ok_or_else(missing)?;
    let column = spec.first(list).ok_or_else(missing)?;
    let first = row.get(column - 1).copied().ok_or_else(missing)?;
    let first = whole(&Value::Number(first), list)?;
    Number::int(base(views, *page, list)? + first + index - 1)
}

/// `rejoin(key)` over the resolved `pages` and `rebase` locals (module doc).
pub fn rejoin(pages: &Value, spec: &Spec, key: &str) -> Result<Vec<Row>> {
    let views = views(pages)?;
    let shifts = spec.shifts(key);
    let mut out: Vec<Row> = Vec::new();
    let mut found = None;
    for (p, v) in views.iter().enumerate() {
        let Some(rows) = v.rows_of(key)? else {
            continue;
        };
        let first = out.len();
        let bases = shifts
            .iter()
            .map(|s| base(&views, p, &s.list))
            .collect::<Result<Vec<_>>>()?;
        for row in rows {
            out.push(shifted(row, shifts, &bases)?);
        }
        let Some(links) = v.links_of(key)? else {
            continue;
        };
        if found.is_none() {
            found = Some(homes(&views, spec)?);
        }
        let homes = found.as_ref().ok_or_else(|| problem("no homes".to_owned()))?;
        for link in links {
            let cell = |i: usize| -> Result<i64> {
                let n = link
                    .get(i - 1)
                    .copied()
                    .ok_or_else(|| problem(format!("a {key} link is short")))?;
                whole(&Value::Number(n), PAGE_LINKS)
            };
            let column = usize::try_from(cell(LINK_COLUMN)?).map_err(|_| problem(format!("a {key} link's column")))?;
            let row = usize::try_from(cell(LINK_ROW)?).map_err(|_| problem(format!("a {key} link's row")))?;
            let element = link
                .get(LINK_ELEMENT - 1)
                .copied()
                .ok_or_else(|| problem(format!("a {key} link is short")))?;
            let element = v.string(element)?;
            let list = &shifts
                .iter()
                .find(|s| s.column == column)
                .ok_or_else(|| problem(format!("a {key} link in column {column}, which names no list")))?
                .list;
            let value = at(&views, spec, homes.get(element), element, list, cell(LINK_INDEX)?)?;
            let target = out
                .get_mut(first + row - 1)
                .and_then(|r| r.get_mut(column - 1))
                .ok_or_else(|| problem(format!("a {key} link names no cell (row {row}, column {column})")))?;
            *target = value;
        }
    }
    Ok(out)
}

/// `joinStrings()` over the resolved `pages` local.
pub fn join_strings(pages: &Value) -> Result<Vec<Value>> {
    Ok(views(pages)?
        .iter()
        .flat_map(|v| v.strings.iter().map(|s| Value::str(*s)))
        .collect())
}

/// `anchor(element, list, index)` over the resolved `pages` and `rebase` locals.
pub fn anchor(pages: &Value, spec: &Spec, a: &crate::value::Anchor) -> Result<Number> {
    let views = views(pages)?;
    let homes = homes(&views, spec)?;
    at(
        &views,
        spec,
        homes.get(a.element.as_str()),
        &a.element,
        &a.list,
        a.index,
    )
}

/// A row with each shift's cell moved by its base.
fn shifted(row: Row, shifts: &[Shift], bases: &[i64]) -> Result<Row> {
    let mut out = row;
    for (s, base) in shifts.iter().zip(bases) {
        let Some(cell) = out.get(s.column - 1).copied() else {
            continue;
        };
        let v = cell.value();
        let applies = match s.when {
            Some((column, kind)) => match out.get(column - 1) {
                Some(k) => whole(&Value::Number(*k), SHIFT_KIND)? == kind,
                None => false,
            },
            None => true,
        };
        if (v != 0.0 || s.always) && applies {
            let moved = whole(&Value::Number(cell), &s.list)? + base;
            out[s.column - 1] = Number::int(moved)?;
        }
    }
    Ok(out)
}

/// A rejoin error.
fn problem(why: String) -> Error {
    Error::Resolve {
        module: REJOIN_FN.to_owned(),
        problem: ResolveProblem::Rejoin(why),
    }
}

/// A count or column as an integer cell.
fn int(n: usize) -> Result<Value> {
    let n = i64::try_from(n).map_err(|_| problem(format!("{n} is past an i64")))?;
    Ok(Value::Number(Number::int(n)?))
}

/// A map's field.
fn field<'m>(m: &'m Map, key: &str) -> Result<&'m Value> {
    m.get(key).ok_or_else(|| problem(format!("no field {key}")))
}

/// A value as a map (an empty table is an empty map).
fn map_of<'v>(v: &'v Value, what: &str) -> Result<&'v Map> {
    static EMPTY: std::sync::OnceLock<Map> = std::sync::OnceLock::new();
    match v {
        Value::Map(m) => Ok(m),
        _ if v.is_empty_table() => Ok(EMPTY.get_or_init(Map::new)),
        _ => Err(problem(format!("{what} isn't a table of keys"))),
    }
}

/// A value as a list (an empty table is an empty list).
fn list_of<'v>(v: &'v Value, what: &str) -> Result<&'v [Value]> {
    match v {
        Value::List(items) => Ok(items),
        _ if v.is_empty_table() => Ok(&[]),
        _ => Err(problem(format!("{what} isn't a list"))),
    }
}

/// A map's list of rows at `key`, when it has one.
fn listed(m: &Map, key: &str) -> Result<Option<Vec<Row>>> {
    match m.get(key) {
        None => Ok(None),
        Some(v) => v
            .to_rows()
            .map(Some)
            .ok_or_else(|| problem(format!("{key} isn't a list of rows"))),
    }
}

/// A value as a string.
fn text<'v>(v: &'v Value, what: &str) -> Result<&'v str> {
    match v {
        Value::Str(s) => Ok(s),
        _ => Err(problem(format!("{what} isn't a string"))),
    }
}

/// A value as a whole number.
fn whole(v: &Value, what: &str) -> Result<i64> {
    match v {
        Value::Number(n) if n.value().fract() == 0.0 && n.value().abs() < MAX_WHOLE => {
            // Checked whole and in range above.
            #[allow(clippy::cast_possible_truncation)]
            Ok(n.value() as i64)
        }
        _ => Err(problem(format!("{what} isn't a whole number"))),
    }
}

/// A value as a column or index from 1.
fn index(v: &Value, what: &str) -> Result<usize> {
    usize::try_from(whole(v, what)?)
        .ok()
        .filter(|i| *i >= 1)
        .ok_or_else(|| problem(format!("{what} isn't a column from 1")))
}

/// The largest whole number an f64 holds exactly.
const MAX_WHOLE: f64 = 9_007_199_254_740_992.0;
