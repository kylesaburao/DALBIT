#!/usr/bin/env python3
"""Driver for studio/context/tests/district_counts.luau: the ground district's counts per region model on
build_mock_test's mock, and per child of each region asked for (a region model's name or a DistrictPlan.SHOPS kind).
Bundles build_mock_test.py's sources (its bundle() owns the list) with the test, every studio/context module (a
ModuleScript each) and the names of its client templates (a Script each, as Rojo names them), runs the chunk with luau
and exits with its status. Run from the repo root:
    python3 studio/context/tests/district_counts.py [region or kind ...]
"""
import glob
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
CONTEXT = os.path.join(REPO, "studio", "context")
sys.path.insert(0, os.path.join(REPO, "studio", "gates", "tests"))
import build_mock_test as bmt  # noqa: E402

TEMPLATE = ".client.luau"


def main(regions):
    sources, templates = [], []
    for path in sorted(glob.glob(os.path.join(CONTEXT, "*.luau"))):
        base = os.path.basename(path)
        if base.endswith(TEMPLATE):
            templates.append(bmt.long_string(base[: -len(TEMPLATE)]))
            continue
        with open(path, encoding="utf-8") as f:
            sources.append("%s = %s," % (base[: -len(".luau")], bmt.long_string(f.read())))
    args = "return { sources = {\n%s\n}, templates = { %s }, regions = { %s }, %s }" % (
        "\n".join(sources), ", ".join(templates), ", ".join(bmt.long_string(r) for r in regions),
        bmt.street_sound_names_arg(REPO))
    with open(os.path.join(HERE, "district_counts.luau"), encoding="utf-8") as f:
        harness = f.read()
    # -O2: the district is about a hundred thousand parts
    return bmt.run(bmt.bundle({"harness": harness, "gate": args}), ["-O2"])


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:] or ["boutique"]))
