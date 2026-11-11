#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_scratch.py (brief 60's scratch pages): a row set written at a small forced
page budget splits across several pages with a list spanning a page boundary, and the index, required by the luau CLI
through its real join, gives back every key's rows and the Strings in order (the failure it catches: a row dropped,
repeated or reordered across a page split); every file stays under the budget; a stale page of the same name becomes
an empty table while another name's file is untouched; a missing --out folder is refused; a name with a digit is
refused; and the snippet is filled on its two lines alone. Prints PASS or FAIL per check and a final line, and exits
nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_scratch_test.py
"""
import os
import runpy
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
CONTEXT = HERE.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402

TOOL = runpy.run_path(str(CONTEXT / "seoul_scratch.py"), run_name="notmain")
L = TOOL["LUAU"]
NAME, OTHER = "Probe", "ProbeB"
MODELS, PARTS_PER_MODEL = 4, 60
CAP = 6_000                # small enough to page Parts several times, big enough for the index's own lists
FINISH = SR.FINISH_PALETTE + "Concrete"
CELL_SEP, FIELD_SEP = ",", "\t"
results = []


def check(ok, msg):
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} {msg}")


def sample():
    """An encoded row set with several keys: models with tags, parts with fractional sizes, names and attributes."""
    w = SR.RowWriter()
    for m in range(1, MODELS + 1):
        model = w.model(f"Bay{m}", tags=[f"Tag{m}"])
        for i in range(PARTS_PER_MODEL):
            p = w.box(m * 10.125 + i, i * 0.333, m + 0.5, 1 + i % 7, 2.25, 3 + m, yaw=i * 1.5, finish=FINISH,
                      model=model)
            if i % 10 == 0:
                w.name(p, f"Part{m}_{i}")
                w.attr(p, f"Attr{i}", i * 0.25)
    return w.tables()


DRIVER = """local t = require("./{module}")
local keys = {{}}
for k in t do
\ttable.insert(keys, k)
end
table.sort(keys)
for _, k in keys do
\tfor i, row in t[k] do
\t\tif type(row) == "table" then
\t\t\tlocal cells = {{}}
\t\t\tfor _, v in row do
\t\t\t\ttable.insert(cells, tostring(v))
\t\t\tend
\t\t\tprint(k .. "\\t" .. i .. "\\t" .. table.concat(cells, ","))
\t\telse
\t\t\tprint(k .. "\\t" .. i .. "\\t" .. tostring(row))
\t\tend
\tend
end
"""


def read_back(out_dir, module):
    """{key: [row or string]} as the luau CLI sees the index: rows as float lists, strings as is."""
    driver = out_dir / "driver.luau"
    driver.write_text(DRIVER.format(module=module), encoding="utf-8")
    done = subprocess.run(["luau", str(driver)], capture_output=True, text=True, check=False)
    if done.returncode != 0:
        raise RuntimeError(done.stderr.strip())
    back = {}
    for line in done.stdout.splitlines():
        key, index, cells = line.split(FIELD_SEP, 2)
        rows = back.setdefault(key, [])
        if int(index) != len(rows) + 1:
            raise RuntimeError(f"{key} row {index} out of order")
        rows.append(cells if key == SR.KEY_STRINGS else [float(c) for c in cells.split(CELL_SEP)])
    return back


def expected(tables):
    norm = L["normalise"](tables)
    return {k: (v if k == SR.KEY_STRINGS else [[float(c) for c in row] for row in v]) for k, v in norm.items()}


def main():
    tables = sample()
    module = TOOL["module_name"](NAME)
    with tempfile.TemporaryDirectory() as tmp:
        out_dir = Path(tmp) / TOOL["CONTEXT_REL"]
        out_dir.mkdir(parents=True)
        stale = out_dir / f"{module}99.luau"
        other = out_dir / f"{TOOL['module_name'](OTHER)}1.luau"
        stale.write_text("return { Parts = {} }\n", encoding="utf-8")
        other.write_text("return { Parts = {} }\n", encoding="utf-8")
        other_before = other.read_text(encoding="utf-8")
        written = TOOL["write_run"](NAME, tables, tmp, cap=CAP)
        pages = sorted(p for p in written if p.stem != module and p != stale)
        check(len(pages) > 1, f"the sample pages at {CAP} bytes ({len(pages)} pages)")
        holders = [p for p in pages if f"{SR.KEY_PARTS} = " in p.read_text(encoding="utf-8")]
        check(len(holders) > 1, f"Parts spans a page boundary ({len(holders)} pages hold Parts rows)")
        sizes = [L["byte_size"](p.read_text(encoding="utf-8")) for p in written]
        check(max(sizes) <= CAP, f"every file is at most {CAP} bytes (largest {max(sizes)})")
        back, want = read_back(out_dir, module), expected(tables)
        check(set(back) == set(want), f"the index returns every key ({sorted(want)})")
        for key in sorted(want):
            check(back.get(key) == want[key], f"{key}: {len(want[key])} rows back in order through the join")
        check("return {}" in stale.read_text(encoding="utf-8"), "a stale page of the name is an empty table")
        check(other.read_text(encoding="utf-8") == other_before, "another name's page is untouched")
        try:
            TOOL["write_run"](NAME, tables, os.path.join(tmp, "missing"), cap=CAP)
            check(False, "a missing --out folder is refused")
        except FileNotFoundError:
            check(True, "a missing --out folder is refused")
    try:
        TOOL["module_name"]("Needle2")
        check(False, "a name with a digit is refused")
    except ValueError:
        check(True, "a name with a digit is refused")
    template = TOOL["SNIPPET"].read_text(encoding="utf-8").splitlines()
    filled = TOOL["fill_snippet"](module, "Workspace.Probe").splitlines()
    changed = [(a, b) for a, b in zip(template, filled) if a != b]
    check(len(template) == len(filled) and len(changed) == 2
          and filled[template.index(changed[0][0])] == f'local MODULE = "{module}"'
          and filled[template.index(changed[1][0])] == 'local PARENT = "Workspace.Probe"',
          "the snippet changes on its MODULE and PARENT lines alone")
    ok = all(results)
    print(f"{'ALL PASS' if ok else 'FAILED'} ({sum(results)}/{len(results)})")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
