#!/usr/bin/env python3
"""The Seoul 2100 plan's suite (brief 42): seoul_plan.py's checks pass, and the committed generated modules are what
it writes now. Run from the repo root:
    python3 studio/context/tests/seoul_plan_check.py
It loads seoul_plan.py and calls its generate() once, in this process, which is all `seoul_plan.py --check` does before
it prints its summary (every core and section check; a GATED line doesn't fail it). What generate prints is held, as
that command's caller would hold it: its FAIL lines are printed, then a PASS or FAIL line with the summary, and on a
failure the tail of what went to stderr. A crash while loading or generating is a FAIL with its traceback's tail, and
the checks that read the generated modules don't run (a NOTE line says so); the writer's checks at the end (every
section empty, and a list of rows whose fields differ typed as one row type) need none of them, so they still run if the
load succeeded. The suite is its own process, so the generation is a fresh one. It
compares every committed module the generator writes (SeoulPlan.luau, each SeoulPlan<Section>.luau and its pages, any
unused one, and SeoulShowPlan.luau) with its output (a stale or missing export is a FAIL: re-run seoul_plan.py), checks that every
`require("./X")` in a generated module names a module the generator writes, beside it, checks that SeoulShowPlan's
Root agrees with SeoulPlan's on every field it carries (version included), checks that SeoulShowPlan exports its
type (`export type SeoulShowPlan = `) and returns the local typed with it, checks that each type a section module
exports (a section's luau_types) types the local its return table names for that key, and checks that SeoulPlan holds
Root and then every section of SECTIONS in that order. Then the writer alone (outputs, into a scratch folder) with
every section's table empty, as an absent section script or a present one whose section() returns {} leaves it:
SeoulPlan holds each section as {} and requires nothing, and no section module is written. Prints PASS or FAIL per
check, then "ALL PASS" or the failure count; exits 1 on a failure.
"""
import contextlib
import io
import re
import runpy
import sys
import tempfile
import traceback
from pathlib import Path

HERE = Path(__file__).resolve().parent
GENERATOR = HERE.parent / "seoul_plan.py"
TAIL = 5
ROOT_BLOCK = re.compile(r"^\tRoot = \{\n(.*?)^\t\},$", re.M | re.S)
REQUIRE = re.compile(r'require\("\./([A-Za-z_][A-Za-z0-9_]*)"\)')
EXPORTED_TYPE = re.compile(r"^export type ([A-Za-z_][A-Za-z0-9_]*) = ", re.M)
FIELD = re.compile(r"^\t\t([A-Za-z_][A-Za-z0-9_]*) = (.*),$", re.M)
TOP_KEY = re.compile(r"^\t([A-Za-z_][A-Za-z0-9_]*) = (.*?),?$", re.M)   # SeoulPlan's top-level fields
EMPTY_TABLE = "{}"


def root_fields(text):
    """Root's scalar fields (one line each) in a generated module's text."""
    m = ROOT_BLOCK.search(text)
    return dict(FIELD.findall(m.group(1))) if m else {}


def check_empty_sections(plan, keys, check):
    """The writer with every section's table empty (and an empty Root), into a scratch folder: SeoulPlan holds each
    section as {} and requires nothing, and only SeoulPlan and SeoulShowPlan are written."""
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        show_out = out / (plan["SHOW_PLAN_MODULE"] + plan["MODULE_EXT"])
        texts = plan["LUAU"]["outputs"]({}, {k: {} for k in keys}, {}, keys, lambda *_: None, out, show_out)
    plan_out = out / (plan["PLAN_MODULE"] + plan["MODULE_EXT"])
    top = dict(TOP_KEY.findall(texts[plan_out]))
    empty = [k for k in keys if top.get(k) == EMPTY_TABLE]
    check(empty == keys, f"with every section empty SeoulPlan holds each as {EMPTY_TABLE}: {', '.join(empty)}")
    requires = REQUIRE.findall(texts[plan_out])
    written = sorted(p.name for p in texts)
    check(not requires and set(texts) == {plan_out, show_out},
          f"with every section empty SeoulPlan requires nothing and only it and SeoulShowPlan are written: {written}")


def run_generator(check):
    """Loads seoul_plan.py and runs generate() with its output held, and reports both as `seoul_plan.py --check` would:
    its FAIL lines, the PASS or FAIL line with its summary, and on a failure the tail of its stderr. Returns (the
    plan's namespace, or None if it wouldn't load; the generated texts, or None if it crashed)."""
    out, err = io.StringIO(), io.StringIO()
    plan, ok, texts, crash = None, False, None, None
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        try:
            plan = runpy.run_path(str(GENERATOR), run_name="notmain")
            ok, texts = plan["generate"]()
        except (Exception, SystemExit) as e:    # a SystemExit too: the command would have ended there, with no summary
            crash = f"{type(e).__name__}: {e}".splitlines()[0]
            traceback.print_exc()
    for line in out.getvalue().splitlines():
        if line.startswith("FAIL"):
            print(line)
    summary = f"crashed: {crash}" if crash is not None else "ALL PASS" if ok else "FAILED"
    check(ok, "seoul_plan.py --check: " + summary)
    if not ok and err.getvalue():
        print("\n".join(err.getvalue().splitlines()[-TAIL:]))
    return plan, texts


def check_generated(plan, texts, check):
    """Every check that reads the generated modules: current against the committed files, and their shape."""
    for path, text in texts.items():
        name = path.relative_to(plan["REPO"])
        committed = path.read_text(encoding="utf-8") if path.exists() else None
        check(committed == text, f"{name} is current" + ("" if committed == text else " (stale: run seoul_plan.py)"))

    written = set(texts)
    required = [(path, path.parent / (name + plan["MODULE_EXT"])) for path, text in texts.items()
                for name in REQUIRE.findall(text)]
    missing = [f"{a.name} -> {b.name}" for a, b in required if b not in written or not b.exists()]
    check(len(required) > 0 and not missing, f"{len(required)} requires in the generated modules name modules it writes"
          + (f" (missing: {', '.join(missing)})" if missing else ""))

    plan_root = root_fields(texts[plan["PLAN_OUT"]])
    show_root = root_fields(texts[plan["SHOW_OUT"]])
    fields = plan["SHOW_ROOT_FIELDS"]
    agree = all(k in show_root and show_root[k] == plan_root.get(k) for k in fields) and set(show_root) == set(fields)
    check(agree, f"SeoulShowPlan.Root agrees with SeoulPlan.Root on {', '.join(fields)}")

    show = texts[plan["SHOW_OUT"]]
    type_name, local = plan["SHOW_PLAN_TYPE"], plan["SHOW_PLAN_LOCAL"]
    exported = re.search(rf"^export type {type_name} = \S", show, re.M) is not None
    returned = (re.search(rf"^local {local}: {type_name} = \{{$", show, re.M) is not None
                and show.rstrip().endswith(f"return {local}"))
    check(exported and returned, f"{plan['SHOW_PLAN_MODULE']} exports type {type_name} and returns {local}: {type_name}")

    typed_local = plan["LUAU"]["typed_local"]
    typed = [(path, key) for path, text in texts.items() if path != plan["SHOW_OUT"]
             for key in EXPORTED_TYPE.findall(text)]
    untyped = [f"{path.name} {key}" for path, key in typed
               if not (re.search(rf"^local {typed_local(key)}: {key} = ", texts[path], re.M)
                       and re.search(rf"^\t{key} = {typed_local(key)},$", texts[path], re.M))]
    check(not untyped, f"{len(typed)} typed tables in the section modules are written through their typed local"
          + (f" (not: {', '.join(untyped)})" if untyped else ""))

    keys = [k for k, _ in plan["SECTIONS"]]
    top = [k for k, _ in TOP_KEY.findall(texts[plan["PLAN_OUT"]])]
    root_key = plan["LUAU"]["ROOT_KEY"]
    check(top == [root_key] + keys, f"SeoulPlan holds {root_key}, then the {len(keys)} sections in "
          f"order: {', '.join(top)}")


def check_row_types(plan, check):
    """The writer's type for a list of tables whose fields differ: one table type, a field some rows lack optional (a
    union of row types can't be read without narrowing it)."""
    got = plan["LUAU"]["luau_type"]([{"Id": "a", "At": {"z": 1}}, {"Id": "b", "At": {"z": 2}, "Set": "c"}])
    want = "{ { Id: string, At: { z: number }, Set: string? } }"
    check(got == want, f"a list of rows with an extra field is one row type, the field optional: {got}")


def main():
    failures = []

    def check(ok, what):
        print(("PASS " if ok else "FAIL ") + what)
        if not ok:
            failures.append(what)

    plan, texts = run_generator(check)
    if texts is not None:
        check_generated(plan, texts, check)
    else:
        print("NOTE generate() returned no modules: the checks that read them did not run")
    if plan is not None:
        check_empty_sections(plan, [k for k, _ in plan["SECTIONS"]], check)
        check_row_types(plan, check)

    print("ALL PASS" if not failures else f"{len(failures)} FAILED")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
