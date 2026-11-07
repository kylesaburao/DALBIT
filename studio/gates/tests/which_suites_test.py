#!/usr/bin/env python3
"""Offline checks of studio/gates/which_suites.py on a small temporary tree, never the repo. Each check names the failure
it catches. Prints PASS or FAIL per check, then DONE, and exits nonzero on a failure. Run from the repo root:
    python3 studio/gates/tests/which_suites_test.py
"""
import os
import sys
import tempfile

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import which_suites as ws  # noqa: E402
import which_suites_kit as kit_map  # noqa: E402

KIT_PATH = "studio/build/Kit.luau"
KIT = """-- the fixture's Kit
local Plan = require(script.Parent.Plan)
local Kit = {}
local SHARED = 4

Kit.Alpha = {
	Value = 1,
	Nested = {
		Deep = 2,
	},
}

Kit.Beta = {
	Other = 3,
}

Kit.Gamma = {
	FromShared = SHARED,
}

Kit.Delta = {
	FromAlpha = Kit.Alpha.Value,
}

function Kit.helper(x)
	return x
end

return Kit
"""
BUNDLE = "python3 studio/gates/luau_bundle.py "
READS_ALPHA = "studio/a/tests/reads_alpha.luau"
READS_BETA = "studio/a/tests/reads_beta.luau"
READS_GAMMA = "studio/a/tests/reads_gamma.luau"
READS_DELTA = "studio/a/tests/reads_delta.luau"
NAMES_NOTHING = "studio/a/tests/names_nothing.luau"
TRANSITIVE = "studio/b/tests/transitive.luau"
NO_KIT = "studio/c/tests/no_kit.luau"
GLOB_DRIVER = "studio/d/tests/globs.py"
FILES = {
    KIT_PATH: KIT,
    "studio/build/Plan.luau": "return {}\n",
    "studio/gates/luau_bundle.py": "# the fixture's runner\n",
    READS_ALPHA: "local Kit = ...\nprint(Kit.Alpha.Value)\n",
    READS_BETA: "local Kit = ...\nprint(Kit.Beta.Other)\n",
    READS_GAMMA: "local Kit = ...\nprint(Kit.Gamma.FromShared)\n",
    READS_DELTA: "local Kit = ...\nprint(Kit.Delta.FromAlpha)\n",
    NAMES_NOTHING: "local Kit = ...\nprint(Kit)\n",
    TRANSITIVE: 'local Mid = require("../Mid")\nprint(Mid)\n',
    "studio/b/Mid.luau": "return require(script.Parent.Leaf)\n",
    "studio/b/Leaf.luau": "return 1\n",
    NO_KIT: "print(1)\n",
    GLOB_DRIVER: 'import glob\nimport os\nPATHS = glob.glob(os.path.join("studio", "e", "*.luau"))\n',
    "studio/e/Built.luau": "return 2\n",
    "studio/f/Unread.luau": "return 3\n",
}
SUITES = [
    ("a/tests/reads_alpha.luau", BUNDLE + READS_ALPHA + " kit"),
    ("a/tests/reads_beta.luau", BUNDLE + READS_BETA + " kit"),
    ("a/tests/reads_gamma.luau", BUNDLE + READS_GAMMA + " kit"),
    ("a/tests/reads_delta.luau", BUNDLE + READS_DELTA + " kit"),
    ("a/tests/names_nothing.luau", BUNDLE + NAMES_NOTHING + " kit"),
    ("b/tests/transitive.luau", "luau " + TRANSITIVE),
    ("c/tests/no_kit.luau", "luau " + NO_KIT),
    ("d/tests/globs.py", "python3 " + GLOB_DRIVER),
]
KIT_TAKERS = {name for name, _ in SUITES[:5]}


def line_of(needle):
    """The fixture Kit's 1-based line that holds needle."""
    return next(i + 1 for i, line in enumerate(KIT.split("\n")) if needle in line)


results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)))


def picks(tree, changed, change=None):
    result = ws.analyze(tree, SUITES, changed, change)
    return {p.name: p.tier for p in result.picks}, result


def main():
    with tempfile.TemporaryDirectory() as root:
        for path, text in FILES.items():
            full = os.path.join(root, path)
            os.makedirs(os.path.dirname(full), exist_ok=True)
            with open(full, "w", encoding="utf-8") as f:
                f.write(text)
        tree = ws.Tree(root, list(FILES))

        change = kit_map.kit_change(KIT, [(line_of("Other = 3"), 1)])
        got, _ = picks(tree, [KIT_PATH], change)
        check("a Kit hunk lists a reader by field, or a change to one block runs every Kit reader",
              got.get("a/tests/reads_beta.luau") == ws.TIER_KIT, got)
        check("a Kit hunk leaves out a suite that doesn't name the block, or the helper suggests everything",
              "a/tests/reads_alpha.luau" not in got and "a/tests/reads_gamma.luau" not in got, got)
        check("a suite that takes no Kit isn't listed for a Kit hunk", "c/tests/no_kit.luau" not in got, got)
        check("a Kit reader naming no block is listed for every hunk, or a suite passing Kit whole is left out",
              "a/tests/names_nothing.luau" in got, got)

        change = kit_map.kit_change(KIT, [(line_of("return Kit"), 1)])
        got, _ = picks(tree, [KIT_PATH], change)
        check("an unattributable hunk lists every suite that takes Kit, or it silently lists too few",
              change.every and KIT_TAKERS <= set(got) and "c/tests/no_kit.luau" not in got, got)

        got, _ = picks(tree, [KIT_PATH], None)
        check("a Kit file with no line ranges (--files) lists every suite that takes Kit", KIT_TAKERS <= set(got), got)

        change = kit_map.kit_change(KIT, [(line_of("local SHARED"), 1)])
        got, _ = picks(tree, [KIT_PATH], change)
        check("a local's edit reaches the block that names it, or that block's readers are left out",
              "a/tests/reads_gamma.luau" in got and "a/tests/reads_beta.luau" not in got, got)

        change = kit_map.kit_change(KIT, [(line_of("Value = 1"), 1)])
        got, _ = picks(tree, [KIT_PATH], change)
        check("a block computed from a changed key is listed, or its readers miss the changed value",
              "a/tests/reads_delta.luau" in got and "a/tests/reads_alpha.luau" in got, got)

        change = kit_map.kit_change(KIT, [(line_of("Deep = 2"), 1)])
        got, _ = picks(tree, [KIT_PATH], change)
        check("a changed key doesn't spread to a block reading another key, or one field reaches every block",
              "a/tests/reads_alpha.luau" in got and "a/tests/reads_delta.luau" not in got, got)

        got, _ = picks(tree, ["studio/b/Leaf.luau"])
        check("a transitive require is found (a relative one, then script.Parent), or a shared module's reader is left out",
              got == {"b/tests/transitive.luau": ws.TIER_CLOSURE}, got)

        got, _ = picks(tree, [TRANSITIVE])
        check("a suite's own test file is direct", got.get("b/tests/transitive.luau") == ws.TIER_DIRECT, got)

        got, _ = picks(tree, ["studio/e/Built.luau"])
        check("a read by a name it can't resolve counts against the named folder, or a globbing suite is left out",
              got == {"d/tests/globs.py": ws.TIER_FOLDER}, got)

        _, result = picks(tree, ["studio/gates/luau_bundle.py"])
        lines = ws.report_lines(result)
        check("shared test infrastructure says run the full suite, with the plain run line first",
              lines[0] == ws.RUN_LINE and "run the full suite" in lines[1], lines)

        _, result = picks(tree, ["studio/f/Unread.luau"])
        lines = ws.report_lines(result)
        check("a code file no suite reads says run the full suite, or a change nothing covers looks safe",
              lines[0] == ws.RUN_LINE and "run the full suite" in lines[1] and "studio/f/Unread.luau" in lines[1], lines)

        _, result = picks(tree, ["docs/notes.md"])
        check("a doc no suite reads says nothing, or every doc edit asks for the full suite",
              result.unread == [] and ws.report_lines(result)[0] != ws.RUN_LINE, ws.report_lines(result))

        _, result = picks(tree, ["studio/b/Leaf.luau"])
        check("the first line is a ready-to-paste --only line for the picked suites",
              ws.report_lines(result)[0] == ws.RUN_LINE + " --only b/tests/transitive.luau", ws.report_lines(result))
        wrapped = ("x/b/tests/transitive.luau", "luau " + NO_KIT)
        result = ws.analyze(tree, SUITES + [wrapped], ["studio/b/Leaf.luau"])
        check("a --only name inside another suite's name is reported, or the run picks up an extra silently",
              result.extras == ["x/b/tests/transitive.luau"], result.extras)
    print("DONE %d checks, %d failed" % (len(results), results.count(False)))
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
