#!/usr/bin/env python3
"""Scratch runs of Seoul tower kit code into a test place (brief 60): one generator's rows, written as pages a served
test checkout's Rojo syncs, then built under a named Model by a pasted Luau snippet. No section, SeoulPlan page or
MOONLIGHT build changes.

Usage (two steps):
    python3 studio/context/seoul_scratch.py <module>:<function> --name <Name> --out <served checkout root> \
        [--parent <Dotted.Path>]
        e.g. python3 studio/context/seoul_scratch.py seoul_tower_needle:scratch --name Needle \
                 --out ~/Documents/MOONLIGHT/k-bbq-roblox-testplace3
    then paste the snippet it prints (between SNIPPET_BEGIN and SNIPPET_END) into execute_luau (datamodel Edit) in
    that test place, once Rojo has synced the pages. The template is studio/context/tests/seoul_scratch_build.luau.

How the Seoul sections reach a place (what this harness copies, and what it leaves alone)
- seoul_plan.py's generate() runs each section script's section(ctx), which writes its geometry through
  seoul_rows.RowWriter (ctx.rows()) and returns writer.tables(): the encoded row set (docs/detail-notes/seoul/rows.md
  "Encoding"): each key (Models, Parts, Meta, PartNames, ...) a list of flat numeric rows, plus one Strings list.
- seoul_plan_luau.section_texts writes each section as SeoulPlan<Section>.luau in studio/context
  (ServerStorage.DalbitContext through default.project.json). A module that would pass MODULE_CAP bytes after StyLua
  moves its largest row lists (pack) to numbered pages SeoulPlan<Section><N>.luau, each `return { <Key> = { rows } }`,
  and the section module joins them back in page order (JOIN_SOURCE), so every row keeps its index.
- In the place, SeoulBuild.deps() gathers the plan and the kit and each section constructor (SeoulTowers.build and the
  rest) hands its row set to SeoulRows.build(model, tables, plan, kit), the one Luau entry that turns rows into
  instances under a model (yielding every plan.Root.chunk writes).

What this tool does
- Loads studio/context/<module>.py with runpy (as the core loads a section) and calls <function>(ctx, writer) with a
  bare plan core ctx (seoul_plan.Ctx over the archive) and a fresh RowWriter (ctx.rows()); the function writes rows
  and returns nothing. No section runs first, so ctx.tables is empty and ctx.section() has nothing to give. The rows
  are not compacted (seoul_plan_compact), so a scratch build has more parts than the same rows would after a real
  plan run.
- Writes them as Scratch<Name>.luau (the index, holding Strings and the short lists, and joining the pages) and, when
  that passes the page budget, pages Scratch<Name><N>.luau, through seoul_plan_luau's own pack, lua, normalise, stylua
  and JOIN_SOURCE, so the format is the section modules'. Every file stays under MODULE_CAP bytes.
- The folder is <--out>/studio/context, ServerStorage.DalbitContext in the place: a folder that exists in every
  checkout and never vanishes. The tool refuses to run when it is missing and never creates or deletes a folder or a
  file. Nothing requires a Scratch module (no section, SeoulPlan or build reads one), and .gitignore keeps
  studio/context/Scratch*.luau out of git.
- It touches only its own files, those matching ^Scratch<Name>\\d*\\.luau$ (Name is letters only, so ScratchNeedle's
  pages never match ScratchNeedleB's). A page an earlier run wrote that this run doesn't need is overwritten with an
  empty table rather than deleted: a range that deletes and adds files in one served folder can leave changes behind
  (docs/ops/rojo.md "Rojo quirks"). Files are written in place, never as a temp file renamed.
- It prints each file written, the Parts row count (the snippet prints the parts it built: the two agree when the
  sync is whole) and the snippet, filled with the module name and the parent path ("" for the default,
  Workspace.<SeoulNames.Root>.<SeoulNames.Models.Towers>).

API
    run_generator(spec) -> tables       spec "module:function"; the encoded row set
    scratch_texts(name, tables, out_dir, cap=MODULE_CAP) -> {path: text}   the index and pages, every text under cap
    stale_texts(name, out_dir, written) -> {path: text}   an empty module for each own file this run doesn't write
    fill_snippet(module, parent) -> text  the build snippet with its MODULE and PARENT lines set
    module_name(name) -> "Scratch" + name, after checking name
Test: python3 studio/context/tests/seoul_scratch_test.py
"""
import argparse
import re
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
LUAU = runpy.run_path(str(HERE / "seoul_plan_luau.py"), run_name="notmain")
SR = runpy.run_path(str(HERE / "seoul_rows.py"), run_name="notmain")

PREFIX = "Scratch"                      # every scratch module's name starts with it (.gitignore matches it)
NAME_RE = re.compile(r"[A-Z][A-Za-z]*")  # letters only, so one name's page numbers never read as another's name
SPEC_SEP = ":"
CONTEXT_REL = Path("studio") / "context"  # the served folder, from a checkout's root
SNIPPET = HERE / "tests" / "seoul_scratch_build.luau"
SNIPPET_BEGIN, SNIPPET_END = "SNIPPET_BEGIN", "SNIPPET_END"
SNIPPET_MODULE = re.compile(r'^local MODULE = ".*"$', re.M)
SNIPPET_PARENT = re.compile(r'^local PARENT = ".*"$', re.M)
MIRROR = "ModuleScript at ServerStorage.DalbitContext.{name}, scratch: nothing requires it and git ignores it."
INDEX_SUMMARY = ("scratch rows from {spec} for the test-place build snippet "
                 "(studio/context/tests/seoul_scratch_build.luau). ")
INDEX_PAGED = "Its row lists ({lists}) are paged across {first} to {last}; join puts each back in page order. "
PAGE_SUMMARY = "page {n} of {index}'s row lists, which {index} joins back in page order: {ranges}. "
PAGE_RANGE = "{list} rows {first} to {last}"
STALE_SUMMARY = "nothing requires this page now: the last scratch run of {index} needed no page of this name. "
GENERATED_BY = "-- Generated by studio/context/seoul_scratch.py: "
RERUN = "Never hand-edit: re-run the tool."

L = LUAU  # the section writer's helpers, reused so the format is the sections'


def module_name(name):
    """PREFIX + name, after checking name is a plain letters-only identifier."""
    if NAME_RE.fullmatch(name) is None:
        raise ValueError(f"seoul_scratch: --name {name!r} must be letters only, starting upper case (e.g. Needle)")
    return PREFIX + name


def own_file(name):
    """The pattern of a scratch run's own files: the index and its numbered pages."""
    return re.compile(rf"^{re.escape(module_name(name))}\d*{re.escape(L['MODULE_EXT'])}$")


def header(summary, module):
    lines = L["wrapped"](GENERATED_BY, summary + RERUN) + L["wrapped"](L["COMMENT"], MIRROR.format(name=module))
    return L["STRICT_LINE"] + "\n".join(lines) + "\n"


def run_generator(spec):
    """The encoded row set spec's function writes: spec "module:function", the module studio/context/<module>.py."""
    stem, sep, fn_name = spec.partition(SPEC_SEP)
    if sep == "" or stem == "" or fn_name == "":
        raise ValueError(f"seoul_scratch: generator {spec!r} isn't <module>{SPEC_SEP}<function>")
    path = HERE / (stem + ".py")
    if not path.exists():
        raise FileNotFoundError(f"seoul_scratch: {path} doesn't exist")
    fn = runpy.run_path(str(path), run_name="notmain").get(fn_name)
    if not callable(fn):
        raise AttributeError(f"seoul_scratch: {stem}.py has no function {fn_name}")
    plan = runpy.run_path(str(HERE / "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    writer = ctx.rows()
    if fn(ctx, writer) is not None:
        raise TypeError(f"seoul_scratch: {spec} returned a value; it should write rows and return None")
    if writer.count() == 0:
        raise ValueError(f"seoul_scratch: {spec} wrote no parts")
    return writer.tables()


def _paged(module, spec, table, out_dir, budget):
    """{path: text}: the index (requiring its pages and joining each moved list), then the pages."""
    moved, pages = L["pack"](table, budget)
    out = {}
    for n, (page, ranges) in enumerate(zip(pages, L["page_ranges"](pages)), 1):
        pname = module + str(n)
        listed = "; ".join(PAGE_RANGE.format(list=k, first=f"{a:,}", last=f"{b:,}") for k, a, b in ranges)
        path = L["module_path"](out_dir, pname)
        out[path] = L["module_text"](header(PAGE_SUMMARY.format(n=n, index=module, ranges=listed), pname), page, path)
    joined = dict(table)
    for k in moved:
        slices = ", ".join(f"{L['PAGE_LOCAL']}{n}.{k}" for n, page in enumerate(pages, 1) if k in page)
        joined[k] = L["Expr"](f"{L['JOIN_FN']}({{ {slices} }})")
    requires = "".join(f"local {L['PAGE_LOCAL']}{n} = {L['require_expr'](module + str(n))}\n"
                       for n in range(1, len(pages) + 1))
    summary = (INDEX_SUMMARY.format(spec=spec)
               + INDEX_PAGED.format(lists=", ".join(moved), first=module + "1", last=module + str(len(pages))))
    path = L["module_path"](out_dir, module)
    body = requires + "\n" + L["JOIN_SOURCE"] + "\nreturn " + L["lua"](joined, 0) + "\n"
    return {path: L["stylua"](header(summary, module) + body, path), **out}


def scratch_texts(name, tables, out_dir, cap=None, spec=""):
    """{path: text}: Scratch<name> alone when it fits cap bytes (MODULE_CAP by default), else the index and its pages,
    repacked at a smaller fill while one comes out above cap (seoul_plan_luau's rule). Raises if one still does."""
    cap = L["MODULE_CAP"] if cap is None else cap
    module = module_name(name)
    table = L["normalise"](tables, module)
    path = L["module_path"](out_dir, module)
    whole = L["module_text"](header(INDEX_SUMMARY.format(spec=spec), module), table, path)
    if L["byte_size"](whole) <= cap:
        return {path: whole}
    fill = L["PAGE_FILL"]
    for _ in range(L["PACK_TRIES"]):
        texts = _paged(module, spec, table, out_dir, cap * fill)
        over = [p.name for p, t in texts.items() if L["byte_size"](t) > cap]
        if not over:
            return texts
        fill *= L["PAGE_FILL_STEP"]
    raise ValueError(f"seoul_scratch: {', '.join(over)} stay above {cap} bytes after {L['PACK_TRIES']} packs")


def stale_texts(name, out_dir, written):
    """{path: text}: an empty module for each of this name's own files in out_dir that written doesn't hold."""
    pattern, module = own_file(name), module_name(name)
    out = {}
    for path in sorted(out_dir.iterdir()):
        if pattern.match(path.name) is not None and path not in written:
            out[path] = L["module_text"](header(STALE_SUMMARY.format(index=module), path.stem), {}, path)
    return out


def fill_snippet(module, parent):
    """The build snippet's text with its MODULE and PARENT lines set (each must appear once in the template)."""
    text = SNIPPET.read_text(encoding="utf-8")
    for pattern, value, what in ((SNIPPET_MODULE, module, "MODULE"), (SNIPPET_PARENT, parent, "PARENT")):
        if len(pattern.findall(text)) != 1:
            raise ValueError(f"seoul_scratch: {SNIPPET.name} must hold one `local {what} = \"...\"` line")
        line = f"local {what} = {L['lua_string'](value)}"
        text = pattern.sub(lambda _: line, text)
    return text


def write_run(name, tables, out_root, spec="", cap=None):
    """Writes the run's files into out_root/studio/context (which must exist): returns the paths written."""
    out_dir = Path(out_root).expanduser() / CONTEXT_REL
    if not out_dir.is_dir():
        raise FileNotFoundError(f"seoul_scratch: {out_dir} doesn't exist; --out names a checkout's root")
    texts = scratch_texts(name, tables, out_dir, cap, spec)
    texts.update(stale_texts(name, out_dir, texts))
    for path, text in texts.items():
        path.write_text(text, encoding="utf-8")
    return list(texts)


def main(argv):
    ap = argparse.ArgumentParser(description="Write one generator's rows as scratch pages for a test place.")
    ap.add_argument("generator", help="<module>:<function> in studio/context, called as fn(ctx, writer)")
    ap.add_argument("--name", required=True, help="letters only; the pages and the Model are Scratch<Name>")
    ap.add_argument("--out", required=True, help="the served test checkout's root")
    ap.add_argument("--parent", default="", help="the Model's parent as a dotted path from game "
                                                 "(default: the Seoul root's Towers model, by SeoulNames)")
    args = ap.parse_args(argv)
    module = module_name(args.name)
    tables = run_generator(args.generator)
    for path in write_run(args.name, tables, args.out, args.generator):
        print(f"wrote {path}")
    print(f"{module}: {len(tables[SR['KEY_PARTS']])} Parts rows")
    print(SNIPPET_BEGIN)
    print(fill_snippet(module, args.parent), end="")
    print(SNIPPET_END)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
