#!/usr/bin/env python3
"""The Seoul 2100 plan's Luau writer (brief 42): turns the plan core's tables into the generated modules.

seoul_plan.py (the core) loads this module with runpy beside its other siblings, calls outputs() from its run and
re-exports the names other scripts read from it (normalise, lua_string, DIGITS, MODULE_EXT, PLAN_OUT, SHOW_OUT,
SHOW_ROOT_FIELDS and the SeoulShowPlan names). This module never loads the core: what it needs of the core's protocol,
the section keys in SECTIONS order, is passed in.

API:
    outputs(root, tables, clients, keys, log=print, out_dir=HERE, show_out=SHOW_OUT, types=None)
                              {path: text} for every generated module; keys are the section keys in build order;
                              types each section's luau_types by key (its typed tables)
    normalise(v, path)        the value as it is written: tuples as lists, floats rounded to DIGITS places, -0 as 0,
                              integral floats as ints; None, a non-finite number or another type raises, naming path
    lua_string(s)             s as a Luau string literal
    luau_type(v)              a normalised value's Luau type
    stylua(text, path)        text formatted by StyLua with the repo's stylua.toml
    typed_local(key)          the local a typed table is written through (the core checks luau_types' keys with it)

Outputs, never hand-edited: studio/context/SeoulPlan.luau (ServerStorage.DalbitContext.SeoulPlan: Root and one table
per section), each non-empty section's own module beside it, SeoulPlan<Section>.luau, which SeoulPlan requires as
`<Section> = require("./SeoulPlan<Section>")` (an empty section is an inline {}; a table its script types through
luau_types is written through a local of its exported type: typed_tables), and
studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau (the clients' part: Root's x, y, z, mPerStud and
version, and each section's client table). Every module stays under MODULE_CAP bytes: a section whose module would pass
it moves its largest row lists (top-level lists of flat numeric rows: Parts first) to numbered page modules
(SeoulPlan<Section>1, SeoulPlan<Section>2, ...), each packed under the cap, and the section module joins each list back
in page order, so `require(SeoulPlan)` returns the same table (plan.Production.Parts is one list, every row at its
index); Strings and the other lists stay in the section module. The run logs each module's size, with a WARN line
above the cap. A section or page module an earlier run wrote that this run doesn't need is never deleted (a delete under
a Rojo-watched path crashes the serve): it is written as an empty table that nothing requires. SeoulShowPlan also
exports `type SeoulShowPlan`, the full type of the table it returns, derived from the same data (luau_type): numbers,
strings and booleans as themselves, a dict as a table type of its fields, a list as `{ T }` over the union of its
elements' types (a list of tables as one table type, a field some lack optional), and an empty list as `{ number }` (EMPTY_LIST_TYPE: the flat numeric row a section writes), so a
consumer reads it as `require(...).SeoulShowPlan`. All pass through StyLua with the repo's stylua.toml, and SeoulPlan
and SeoulShowPlan carry the same Root.version, a hash of the whole content of both (every section, paged or not).
The headers name seoul_plan.py as the generator, since it is the script that is run.
"""
import collections
import hashlib
import json
import math
import re
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent

MODULE_EXT = ".luau"
PLAN_MODULE = "SeoulPlan"
PLAN_OUT = HERE / (PLAN_MODULE + MODULE_EXT)
# The most a generated plan module may hold, in bytes after StyLua: DistrictPlan's 657 KB is proven through Rojo and
# Studio, so every SeoulPlan module stays under this. A module above it prints a WARN line.
MODULE_CAP = 700_000
# Pages are packed to this share of the cap by a per-row estimate, then measured after StyLua; a page that still comes
# out above the cap repacks at PAGE_FILL_STEP times the fill, at most PACK_TRIES times.
PAGE_FILL = 0.9
PAGE_FILL_STEP = 0.85
PACK_TRIES = 4
# The estimate's per-row overhead over lua(row): the row's two leading tabs, its ",\n" and StyLua's spaces inside "{ }".
ROW_OVERHEAD = 6
ROW_DEPTH = 2         # a paged row's indent depth in a page module (return { Key = { row } })
REQUIRE_PREFIX = "./"
PAGE_LOCAL = "Page"   # a section module's local for its page n is PAGE_LOCAL .. n
JOIN_FN = "join"
# The clients' module. s3's Kit.ShowVenues entry for the stadium names it in its Plan field.
SHOW_PLAN_MODULE = "SeoulShowPlan"
SHOW_OUT = REPO / "studio" / "services" / "ReplicatedStorage" / "DalbitShared" / (SHOW_PLAN_MODULE + ".luau")
# The type SeoulShowPlan exports (the full type of its table) and the local it returns, typed with it.
SHOW_PLAN_TYPE = SHOW_PLAN_MODULE
SHOW_PLAN_LOCAL = "plan"
STYLUA = "stylua"
STYLUA_CONFIG = REPO / "stylua.toml"

ROOT_KEY = "Root"
VERSION_FIELD = "version"   # Root's field holding the hash both modules share
SHOW_ROOT_FIELDS = ("x", "y", "z", "mPerStud", VERSION_FIELD)
DIGITS = 3            # decimal places in the generated tables
VERSION_LEN = 12      # hex digits of Root.version

IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
RESERVED = frozenset(("and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local",
                      "nil", "not", "or", "repeat", "return", "then", "true", "until", "while", "continue", "export",
                      "type", "typeof"))
ESCAPES = {"\\": "\\\\", '"': '\\"', "\n": "\\n", "\r": "\\r", "\t": "\\t"}
CONTROL = 0x20
# Luau types of the written values (luau_type). An empty list has no element to type: it is the flat numeric row a
# section writes (no `any`).
BOOLEAN_TYPE = "boolean"
NUMBER_TYPE = "number"
STRING_TYPE = "string"
EMPTY_LIST_TYPE = "{ " + NUMBER_TYPE + " }"
OPTIONAL = "?"  # after a row field's type: the field some rows of the list lack


# ---------------------------------------------------------------------------------------------------- values as Luau
def normalise(v, path="plan"):
    """The value as it is written: tuples as lists, floats rounded to DIGITS places, -0 as 0, integral floats as ints.
    None, a non-finite number or another type is an error naming its path."""
    if isinstance(v, bool):
        return v
    if isinstance(v, int):
        return v
    if isinstance(v, float):
        if not math.isfinite(v):
            raise ValueError(f"seoul_plan_luau: {path} is {v}")
        r = round(v, DIGITS)
        return int(r) if r == int(r) else r
    if isinstance(v, str):
        return v
    if isinstance(v, dict):
        out = {}
        for k, x in v.items():
            if not isinstance(k, str):
                raise TypeError(f"seoul_plan_luau: {path} has the key {k!r}, not a string")
            out[k] = normalise(x, f"{path}.{k}")
        return out
    if isinstance(v, (list, tuple)):
        return [normalise(x, f"{path}[{i + 1}]") for i, x in enumerate(v)]
    raise TypeError(f"seoul_plan_luau: {path} is {v!r} ({type(v).__name__}), which SeoulPlan can't hold")


def lua_string(s):
    out = []
    for ch in s:
        if ch in ESCAPES:
            out.append(ESCAPES[ch])
        elif ord(ch) < CONTROL:
            out.append(f"\\{ord(ch)}")
        else:
            out.append(ch)
    return '"' + "".join(out) + '"'


def lua_key(k):
    return k if IDENT.fullmatch(k) and k not in RESERVED else f"[{lua_string(k)}]"


class Expr(str):
    """Luau source the writer emits as is (a section's require, a page join), never as a string literal."""


def lua(v, ind):
    """A normalised value as Luau; StyLua then sets the layout (a dict or a list of tables one entry a line)."""
    if isinstance(v, Expr):
        return str(v)
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return lua_string(v)
    pad = "\t" * (ind + 1)
    if isinstance(v, dict):
        if not v:
            return "{}"
        body = "".join(f"{pad}{lua_key(k)} = {lua(x, ind + 1)},\n" for k, x in v.items())
        return "{\n" + body + "\t" * ind + "}"
    if any(isinstance(x, (dict, list)) for x in v):
        return "{\n" + "".join(f"{pad}{lua(x, ind + 1)},\n" for x in v) + "\t" * ind + "}"
    return "{" + ", ".join(lua(x, ind) for x in v) + "}"


def _fields_type(fields):
    return "{ " + ", ".join(f"{lua_key(k)}: {t}" for k, t in fields) + " }"


def _rows_type(rows):
    """One table type for a list of dicts: every key in the order it first appears, typed as its rows type it, OPTIONAL
    after a key some rows lack; None when a key's rows type it two ways."""
    types, present = {}, collections.Counter()
    for row in rows:
        for k, x in row.items():
            types.setdefault(k, set()).add(luau_type(x))
            present[k] += 1
    if any(len(t) > 1 for t in types.values()):
        return None
    return _fields_type((k, next(iter(t)) + ("" if present[k] == len(rows) else OPTIONAL)) for k, t in types.items())


def luau_type(v):
    """A normalised value's Luau type, on one line (StyLua then sets the layout): a dict as `{ key: T }` (a key that
    isn't a plain name as `["key"]: T`), a list as `{ T }` over the union of its elements' distinct types in the order
    they first appear, an empty list as EMPTY_LIST_TYPE. A list of dicts whose types differ is one table type
    (_rows_type) where its keys allow it: a row type's fields stay readable without narrowing a union."""
    if isinstance(v, bool):
        return BOOLEAN_TYPE
    if isinstance(v, (int, float)):
        return NUMBER_TYPE
    if isinstance(v, str):
        return STRING_TYPE
    if isinstance(v, dict):
        if not v:
            return "{}"
        return _fields_type((k, luau_type(x)) for k, x in v.items())
    if not v:
        return EMPTY_LIST_TYPE
    distinct = list(dict.fromkeys(luau_type(x) for x in v))
    if len(distinct) > 1 and all(isinstance(x, dict) and x for x in v):
        merged = _rows_type(v)
        if merged is not None:
            return "{ " + merged + " }"
    return "{ " + " | ".join(distinct) + " }"


def stylua(text, path):
    """text formatted by StyLua with the repo's config, as the code-quality gate checks it."""
    try:
        done = subprocess.run([STYLUA, "--config-path", str(STYLUA_CONFIG), "--stdin-filepath", str(path), "-"],
                              input=text, capture_output=True, text=True, check=False)
    except FileNotFoundError:
        raise RuntimeError(f"seoul_plan_luau: {STYLUA} isn't on PATH (the code-quality gate needs it too)") from None
    if done.returncode != 0:
        raise RuntimeError(f"seoul_plan_luau: {STYLUA} failed on {path.name}: {done.stderr.strip()}")
    return done.stdout


# ---------------------------------------------------------------------------------------------------- headers
PLAN_HEADER = """--!strict
-- Generated by studio/context/seoul_plan.py (brief 42, Seoul 2100): the development's plan. Never hand-edit: change
-- seoul_plan.py or its section script (seoul_<section>.py) and re-run it from the repo root.
-- Units: studs. Plan x east, y north (as ContextPlan); every z is studs above the street, at world height Root.z + z.
-- Root: x, y the DJ platform's centre; z the street's world height (ContextPlan.GROUND_Z); mPerStud the metres a stud;
-- chunk the parts a chunk model holds at most; bounds x0, y0, x1, y1 over every archive object; landmarks {x, y}: the
-- grand entrance (the south axis's facade column), GUST (B), SKY GATE (C) and NEEDLE (A); version a hash of the whole
-- plan (the root's BuildVersion attribute). Then one table per section, from its script: Site, Stadium, Production,
-- Towers, Below, Roof; a section's Lowest is its lowest built z. A non-empty section's table is its own generated
-- module, SeoulPlan<Section> beside this one (each under seoul_plan.py's MODULE_CAP bytes); an empty section is {}
-- here.
-- ModuleScript at ServerStorage.DalbitContext.SeoulPlan. Mirror of studio/context/SeoulPlan.luau in the project folder.
"""

# A section's module, its pages and a module nothing requires; formatted with the section key, the module names and the
# paging line (wrapped to the header's width).
GENERATED_BY = "-- Generated by studio/context/seoul_plan.py (brief 42, Seoul 2100): "
HAND_EDIT = ("Never hand-edit: change seoul_plan.py or its section script (seoul_<section>.py) and re-run it from the "
             "repo root.")
MIRROR = "ModuleScript at ServerStorage.DalbitContext.{name}. Mirror of studio/context/{name}.luau in the project folder."
SECTION_SUMMARY = "SeoulPlan.{key}, the {key} section's plan table (SeoulPlan's header gives its units). "
SECTION_PAGED = ("Its row lists ({lists}) are paged across {first} to {last}, each under MODULE_CAP bytes; join puts each "
                 "list back together in page order, so every row keeps its index. ")
PAGE_SUMMARY = "page {n} of SeoulPlan.{key}'s row lists, which {section} joins back in page order: {ranges}. "
PAGE_RANGE = "{list} rows {first} to {last}"
UNUSED_SUMMARY = ("nothing requires this module now: SeoulPlan.{key} needs no module of this name, so it returns an "
                  "empty table. It stays because deleting a file under a Rojo-watched path crashes the serve. ")
HEADER_WIDTH = 120
COMMENT = "-- "
STRICT_LINE = "--!strict\n"

# The section module's helper when it has pages (every paged list is a list of flat numeric rows).
JOIN_SOURCE = """-- The pages' slices of one row list, in page order, as one list (each row keeps its index).
local function join(slices: { { { number } } }): { { number } }
\tlocal out: { { number } } = {}
\tfor _, slice in slices do
\t\ttable.move(slice, 1, #slice, #out + 1, out)
\tend
\treturn out
end
"""

SHOW_HEADER = """--!strict
-- Generated by studio/context/seoul_plan.py (brief 42, Seoul 2100): the clients' part of the Seoul plan. Never
-- hand-edit: change seoul_plan.py or its section script and re-run it from the repo root.
-- Root: x, y, z, mPerStud and version, the same as SeoulPlan.Root's (plan studs; z the street's world height). Then
-- each section's client table (its fixtures, zones and spots, from its script's client()), in plan studs above the
-- street. The exported type SeoulShowPlan is the full type of the returned table, generated from the same data; an
-- empty list is typed as a row of numbers. A consumer names it as require(...).SeoulShowPlan.
-- ModuleScript at ReplicatedStorage.DalbitShared.SeoulShowPlan. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau in the project folder.
"""


def module_text(header, data, path):
    return stylua(header + "return " + lua(data, 0) + "\n", path)


def typed_local(key):
    """The local a typed table is written through: its key with a lower-case first letter."""
    return key[0].lower() + key[1:]


def typed_tables(table, types):
    """(prelude, table): for each key of types, `export type <key> = <text>` and `local <typed_local(key)>: <key> =` its
    table, which the returned table names in its place (luau-lsp checks the literal against the type)."""
    if not types:
        return "", table
    out, parts = dict(table), []
    for k, text in types.items():
        parts.append(f"export type {k} = {text}\n\nlocal {typed_local(k)}: {k} = {lua(table[k], 0)}\n\n")
        out[k] = Expr(typed_local(k))
    return "".join(parts), out


def typed_module_text(header, data, path, type_name, local):
    """A module that exports type_name (data's full type) and returns data through a local typed with it."""
    body = (f"export type {type_name} = {luau_type(data)}\n\n"
            f"local {local}: {type_name} = {lua(data, 0)}\n\nreturn {local}\n")
    return stylua(header + body, path)


def version_of(plan, show):
    blob = json.dumps([plan, show], sort_keys=True, ensure_ascii=False, separators=(",", ":"))
    return hashlib.sha256(blob.encode("utf-8")).hexdigest()[:VERSION_LEN]


# ---------------------------------------------------------------------------------------------------- the modules
def section_module(key):
    return PLAN_MODULE + key


def page_module(key, n):
    return PLAN_MODULE + key + str(n)


def module_path(out_dir, name):
    return out_dir / (name + MODULE_EXT)


def require_expr(name):
    return Expr(f'require("{REQUIRE_PREFIX}{name}")')


def byte_size(text):
    return len(text.encode("utf-8"))


def wrapped(first, text):
    """text as comment lines of at most HEADER_WIDTH, the first starting with first."""
    lines, line = [], first.rstrip()
    for w in text.split():
        if len(line) + 1 + len(w) > HEADER_WIDTH:
            lines.append(line)
            line = COMMENT + w
        else:
            line += " " + w
    return lines + [line]


def generated_header(summary, name):
    """--!strict and the comment block: summary and the hand-edit line, then the mirror line, wrapped to HEADER_WIDTH."""
    lines = wrapped(GENERATED_BY, summary + HAND_EDIT) + wrapped(COMMENT, MIRROR.format(name=name))
    return STRICT_LINE + "\n".join(lines) + "\n"


def is_row(v):
    return isinstance(v, list) and all(isinstance(x, (int, float)) and not isinstance(x, bool) for x in v)


def row_lists(table):
    """A section's pageable keys: its top-level non-empty lists whose every entry is a flat numeric row."""
    return [k for k, v in table.items() if isinstance(v, list) and v and all(is_row(r) for r in v)]


def pack(table, budget):
    """(moved keys in the table's order, pages): the largest row lists move out until the rest's estimate fits budget
    bytes; their rows fill pages ({key: rows}) in order, each up to budget bytes by estimate."""
    sizes = {k: len(lua(v, 1)) for k, v in table.items()}
    rest = sum(sizes.values())
    moved = set()
    for k in sorted(row_lists(table), key=lambda k: -sizes[k]):
        if rest <= budget:
            break
        moved.add(k)
        rest -= sizes[k]
    pages, page, used = [], {}, 0
    for k in (k for k in table if k in moved):
        for row in table[k]:
            size = len(lua(row, ROW_DEPTH)) + ROW_OVERHEAD
            if page and used + size > budget:
                pages.append(page)
                page, used = {}, 0
            page.setdefault(k, []).append(row)
            used += size
    if page:
        pages.append(page)
    return [k for k in table if k in moved], pages


def page_ranges(pages):
    """Per page, its lists' 1-based row ranges in the joined list: [[(key, first, last)]]."""
    seen, out = collections.Counter(), []
    for page in pages:
        out.append([(k, seen[k] + 1, seen[k] + len(rows)) for k, rows in page.items()])
        for k, rows in page.items():
            seen[k] += len(rows)
    return out


def paged_texts(key, table, out_dir, fill, types=None):
    """{path: text}: the section module, which requires its pages and joins each moved list (and writes its typed
    tables, typed_tables), then the pages."""
    moved, pages = pack(table, MODULE_CAP * fill)
    paged_typed = sorted(set(moved) & set(types or ()))
    if paged_typed:
        raise ValueError(f"seoul_plan: {key}'s typed tables {paged_typed} are paged row lists")
    name = section_module(key)
    out = {}
    for n, (page, ranges) in enumerate(zip(pages, page_ranges(pages)), 1):
        pname = page_module(key, n)
        listed = "; ".join(PAGE_RANGE.format(list=k, first=f"{a:,}", last=f"{b:,}") for k, a, b in ranges)
        summary = PAGE_SUMMARY.format(n=n, key=key, section=name, ranges=listed)
        out[module_path(out_dir, pname)] = module_text(generated_header(summary, pname), page,
                                                       module_path(out_dir, pname))
    joined = dict(table)
    for k in moved:
        slices = ", ".join(f"{PAGE_LOCAL}{n}.{k}" for n, page in enumerate(pages, 1) if k in page)
        joined[k] = Expr(f"{JOIN_FN}({{ {slices} }})")
    requires = "".join(f"local {PAGE_LOCAL}{n} = {require_expr(page_module(key, n))}\n"
                       for n in range(1, len(pages) + 1))
    summary = (SECTION_SUMMARY.format(key=key)
               + SECTION_PAGED.format(lists=", ".join(moved), first=page_module(key, 1),
                                      last=page_module(key, len(pages))))
    path = module_path(out_dir, name)
    prelude, joined = typed_tables(joined, types)
    body = requires + "\n" + JOIN_SOURCE + "\n" + prelude + "return " + lua(joined, 0) + "\n"
    return {path: stylua(generated_header(summary, name) + body, path), **out}


def section_texts(key, table, out_dir, types=None):
    """{path: text} for a non-empty section: its module alone when that fits MODULE_CAP, else the module and its pages,
    repacked at a smaller fill while a page comes out above the cap (PACK_TRIES at most). types: its luau_types, the
    tables written through a typed local (typed_tables)."""
    name = section_module(key)
    path = module_path(out_dir, name)
    prelude, typed = typed_tables(table, types)
    whole = stylua(generated_header(SECTION_SUMMARY.format(key=key), name) + prelude + "return " + lua(typed, 0) + "\n",
                   path)
    if byte_size(whole) <= MODULE_CAP:
        return {path: whole}
    fill = PAGE_FILL
    for _ in range(PACK_TRIES):
        texts = paged_texts(key, table, out_dir, fill, types)
        if all(byte_size(t) <= MODULE_CAP for t in texts.values()):
            break
        fill *= PAGE_FILL_STEP
    return texts


def unused_texts(out_dir, written, keys):
    """{path: text} for every earlier-written section or page module in out_dir (of a section in keys) that this run
    doesn't write: an empty table, since a file under a Rojo-watched path is never deleted."""
    names = "|".join(re.escape(k) for k in keys)
    pattern = re.compile(rf"^{re.escape(PLAN_MODULE)}({names})\d*{re.escape(MODULE_EXT)}$")
    out = {}
    for path in sorted(out_dir.glob(PLAN_MODULE + "*" + MODULE_EXT)):
        m = pattern.match(path.name)
        if m is not None and path not in written:
            out[path] = module_text(generated_header(UNUSED_SUMMARY.format(key=m.group(1)), path.stem), {}, path)
    return out


def outputs(root, tables, clients, keys, log=print, out_dir=HERE, show_out=SHOW_OUT, types=None):
    """{path: text} for every generated module, sharing one version (a hash of the whole plan and show content):
    SeoulPlan (Root, one require per non-empty section), each section's module and pages (types: each section's
    luau_types by key), any unused module, and SeoulShowPlan. keys are the section keys in build order (the core's
    SECTIONS). Logs each module's size, with a WARN above MODULE_CAP."""
    plan = normalise({ROOT_KEY: root, **{k: tables[k] for k in keys}})
    show = normalise({ROOT_KEY: {k: root[k] for k in SHOW_ROOT_FIELDS if k in root},
                      **{k: clients[k] for k in keys if k in clients}})
    version = version_of(plan, show)
    plan[ROOT_KEY][VERSION_FIELD] = version
    show[ROOT_KEY][VERSION_FIELD] = version
    top, sections = {ROOT_KEY: plan[ROOT_KEY]}, {}
    for key in keys:
        if plan[key]:
            top[key] = require_expr(section_module(key))
            sections.update(section_texts(key, plan[key], out_dir, (types or {}).get(key)))
        else:
            top[key] = {}
    plan_out = module_path(out_dir, PLAN_MODULE)
    texts = {plan_out: module_text(PLAN_HEADER, top, plan_out), **sections}
    texts.update(unused_texts(out_dir, texts, keys))
    texts[show_out] = typed_module_text(SHOW_HEADER, show, show_out, SHOW_PLAN_TYPE, SHOW_PLAN_LOCAL)
    for path, text in texts.items():
        size = byte_size(text)
        word = "WARN" if size > MODULE_CAP else "SIZE"
        above = f", above MODULE_CAP {MODULE_CAP:,}" if size > MODULE_CAP else ""
        log(f"{word} {path.name} {size:,} bytes{above}")
    return texts
