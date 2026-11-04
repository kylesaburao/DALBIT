#!/usr/bin/env python3
"""The Seoul 2100 plan's suite (brief 42): seoul_plan.py's checks pass, and the committed generated modules are what
it writes now. Run from the repo root:
    python3 studio/context/tests/seoul_plan_check.py
It runs `seoul_plan.py --check` (every core and section check; a GATED line doesn't fail it), compares every committed
module the generator writes (SeoulPlan.luau, each SeoulPlan<Section>.luau and its pages, any unused one, and
SeoulShowPlan.luau) with its output (a stale or missing export is a FAIL: re-run seoul_plan.py), checks that every
`require("./X")` in a generated module names a module the generator writes, beside it, checks that SeoulShowPlan's
Root agrees with SeoulPlan's on every field it carries (version included), checks that SeoulShowPlan exports its
type (`export type SeoulShowPlan = `) and returns the local typed with it, checks that each type a section module
exports (a section's luau_types) types the local its return table names for that key, and checks that SeoulPlan holds
Root and then every section of SECTIONS in that order. Then the writer alone (outputs, into a scratch folder) with
every section's table empty, as an absent section script or a present one whose section() returns {} leaves it:
SeoulPlan holds each section as {} and requires nothing, and no section module is written. Prints PASS or FAIL per
check, then "ALL PASS" or the failure count; exits 1 on a failure.
"""
import re
import runpy
import subprocess
import sys
import tempfile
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


def main():
    failures = []

    def check(ok, what):
        print(("PASS " if ok else "FAIL ") + what)
        if not ok:
            failures.append(what)

    done = subprocess.run([sys.executable, str(GENERATOR), "--check"], capture_output=True, text=True, check=False)
    lines = done.stdout.splitlines()
    for line in lines:
        if line.startswith("FAIL"):
            print(line)
    check(done.returncode == 0, "seoul_plan.py --check: " + (lines[-1] if lines else done.stderr.strip()[-200:]))
    if done.returncode != 0 and done.stderr:
        print("\n".join(done.stderr.splitlines()[-TAIL:]))

    plan = runpy.run_path(str(GENERATOR), run_name="notmain")
    _, texts = plan["generate"](lambda *_: None)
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
    check_empty_sections(plan, keys, check)

    print("ALL PASS" if not failures else f"{len(failures)} FAILED")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
