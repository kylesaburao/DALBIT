#!/usr/bin/env python3
"""Offline checks of studio/gates/which_suites.py on a small temporary tree, plus one read of the real numerics README and
manifest. Each check names the failure it catches. Prints PASS or FAIL per check, then DONE, and exits nonzero on a failure. Run from the repo root:
    python3 studio/gates/tests/which_suites_test.py
"""
import json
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
local BASE = 5
local DOUBLED = BASE * 2

Kit.Alpha = {
	-- a note on Alpha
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

Kit.Epsilon = {
	Doubled = DOUBLED,
	List = {
		7,
		8,
	},
}

Kit.Zeta = {
	Twice = Kit.Delta.FromAlpha * 2,
}

do
	Kit.Eta = table.freeze({
		InDo = 9,
	})
end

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
READS_DEEP = "studio/a/tests/reads_deep.luau"
READS_DOUBLED = "studio/a/tests/reads_doubled.luau"
READS_EPSILON_BLOCK = "studio/a/tests/reads_epsilon_block.luau"
READS_TWICE = "studio/a/tests/reads_twice.luau"
READS_IN_DO = "studio/a/tests/reads_in_do.luau"
READS_ETA_BLOCK = "studio/a/tests/reads_eta_block.luau"
NAMES_NOTHING = "studio/a/tests/names_nothing.luau"
TRANSITIVE = "studio/b/tests/transitive.luau"
NO_KIT = "studio/c/tests/no_kit.luau"
GLOB_DRIVER = "studio/d/tests/globs.py"
USES_FIXTURE = "studio/g/tests/uses_fixture.luau"
FIXTURE = "studio/g/tests/fixtures/shape.luau"
NAMES_RUST = "studio/h/tests/names_rust.py"
RUST_MANIFEST = ws.RUST_TOOLS_PREFIX + "Cargo.toml"
RUST_SOURCE = ws.RUST_TOOLS_PREFIX + "common/src/lib.rs"
RUST_DIFF = [RUST_MANIFEST, ws.RUST_CHECK, RUST_SOURCE]
FILES = {
    KIT_PATH: KIT,
    "studio/build/Plan.luau": "return {}\n",
    "studio/gates/luau_bundle.py": "# the fixture's runner\n",
    READS_ALPHA: "local Kit = ...\nprint(Kit.Alpha.Value)\n",
    READS_BETA: "local Kit = ...\nprint(Kit.Beta.Other)\n",
    READS_GAMMA: "local Kit = ...\nprint(Kit.Gamma.FromShared)\n",
    READS_DELTA: "local Kit = ...\nprint(Kit.Delta.FromAlpha)\n",
    READS_DEEP: "local Kit = ...\nprint(Kit.Alpha.Nested.Deep)\n",
    READS_DOUBLED: "local Kit = ...\nprint(Kit.Epsilon.Doubled)\n",
    READS_EPSILON_BLOCK: "local Kit = ...\nfor _, v in Kit.Epsilon do print(v) end\n",
    READS_TWICE: "local Kit = ...\nprint(Kit.Zeta.Twice)\n",
    READS_IN_DO: "local Kit = ...\nprint(Kit.Eta.InDo)\n",
    READS_ETA_BLOCK: "local Kit = ...\nfor _, v in Kit.Eta do print(v) end\n",
    NAMES_NOTHING: "local Kit = ...\nprint(Kit)\n",
    TRANSITIVE: 'local Mid = require("../Mid")\nprint(Mid)\n',
    "studio/b/Mid.luau": "return require(script.Parent.Leaf)\n",
    "studio/b/Leaf.luau": "return 1\n",
    NO_KIT: "print(1)\n",
    GLOB_DRIVER: 'import glob\nimport os\nPATHS = glob.glob(os.path.join("studio", "e", "*.luau"))\n',
    "studio/e/Built.luau": "return 2\n",
    "studio/f/Unread.luau": "return 3\n",
    USES_FIXTURE: 'local Shape = require("./fixtures/shape")\nprint(Shape)\n',
    FIXTURE: "return 4\n",
    NAMES_RUST: 'CHECK = "%s"\nTOOLS = "%s"\n' % (ws.RUST_CHECK, ws.RUST_TOOLS_PREFIX),
    RUST_MANIFEST: "[workspace]\n",
    ws.RUST_CHECK: "cargo test\n",
    RUST_SOURCE: "pub fn one() {}\n",
}
SUITES = [
    ("a/tests/reads_alpha.luau", BUNDLE + READS_ALPHA + " kit"),
    ("a/tests/reads_beta.luau", BUNDLE + READS_BETA + " kit"),
    ("a/tests/reads_gamma.luau", BUNDLE + READS_GAMMA + " kit"),
    ("a/tests/reads_delta.luau", BUNDLE + READS_DELTA + " kit"),
    ("a/tests/reads_deep.luau", BUNDLE + READS_DEEP + " kit"),
    ("a/tests/reads_doubled.luau", BUNDLE + READS_DOUBLED + " kit"),
    ("a/tests/reads_epsilon_block.luau", BUNDLE + READS_EPSILON_BLOCK + " kit"),
    ("a/tests/reads_twice.luau", BUNDLE + READS_TWICE + " kit"),
    ("a/tests/reads_in_do.luau", BUNDLE + READS_IN_DO + " kit"),
    ("a/tests/reads_eta_block.luau", BUNDLE + READS_ETA_BLOCK + " kit"),
    ("a/tests/names_nothing.luau", BUNDLE + NAMES_NOTHING + " kit"),
    ("b/tests/transitive.luau", "luau " + TRANSITIVE),
    ("c/tests/no_kit.luau", "luau " + NO_KIT),
    ("d/tests/globs.py", "python3 " + GLOB_DRIVER),
    ("g/tests/uses_fixture.luau", "luau " + USES_FIXTURE),
    ("h/tests/names_rust.py", "python3 " + NAMES_RUST),
]
KIT_TAKERS = {name for name, cmd in SUITES if cmd.endswith(" kit")}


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


def wider_names(result):
    return {p.name for p in result.wider}


def old_new(old_needle, new_needle=None):
    """A KitChange of the fixture's old side at old_needle and its new side at new_needle (None: a deletion there)."""
    new_range = (line_of(new_needle), 1) if new_needle is not None else (line_of(old_needle), 0)
    return kit_map.merge(kit_map.kit_change(KIT, [(line_of(old_needle), 1)]), kit_map.kit_change(KIT, [new_range]))


def check_numerics_commands():
    """The real README's commands against what the reminder prints for a real manifest input."""
    with open(os.path.join(ws.REPO, ws.NUMERICS_MANIFEST), encoding="utf-8") as f:
        an_input = next(iter(json.load(f)[ws.NUMERICS_DEPENDENCIES]))
    with open(os.path.join(ws.REPO, ws.NUMERICS_README), encoding="utf-8") as f:
        blocks = f.read().split("```")[1::2]
    script = "generate_numerics.py"
    documented = [line for block in blocks for line in block.split("\n") if script in line]
    printed = [line.strip() for line in ws.numerics_lines(ws.REPO, {an_input})[1:]]
    check("the numerics reminder prints the README's fenced commands, or a README command change leaves "
          "\"regenerate, then check:\" with nothing after it",
          documented != [] and printed == documented, (printed, documented))


def check_rust_tools(tree):
    """tools/rs/ paths against the fixture, where a suite's text names the check script and the folder."""
    got, result = picks(tree, RUST_DIFF)
    lines = ws.report_lines(result)
    check("a tools/rs-only diff, the check script included, lists no suite and no full-suite reason, or a Rust change "
          "runs the Python suites",
          got == {} and result.full == [] and result.unread == [] and lines[0] == "no suites to run", (got, lines))
    reminders = ws.rust_lines(set(RUST_DIFF))
    check("a tools/rs diff prints one reminder naming the check script, or a Rust change goes unchecked",
          len(reminders) == 1 and reminders[0].startswith("reminder, not run: " + ws.RUST_CHECK + " "), reminders)
    got, result = picks(tree, RUST_DIFF + ["studio/b/Leaf.luau"])
    leaf_got, leaf_result = picks(tree, ["studio/b/Leaf.luau"])
    check("a mixed diff gives the other files' answer, or tools/rs paths change what the rest lists",
          got == leaf_got and ws.report_lines(result) == ws.report_lines(leaf_result), (got, leaf_got))
    _, result = picks(tree, RUST_DIFF + ["studio/f/Unread.luau"])
    lines = ws.report_lines(result)
    check("a mixed diff's full-suite reason names only the unread file, or a tools/rs path is called unread",
          result.unread == ["studio/f/Unread.luau"]
          and lines[1] == ws.FULL_REASON + ws.FULL_UNREAD + "studio/f/Unread.luau",
          lines)
    check("a diff with no tools/rs path prints no Rust reminder", ws.rust_lines({"studio/b/Leaf.luau"}) == [],
          ws.rust_lines({"studio/b/Leaf.luau"}))


def main():
    check_numerics_commands()
    with tempfile.TemporaryDirectory() as root:
        for path, text in FILES.items():
            full = os.path.join(root, path)
            os.makedirs(os.path.dirname(full), exist_ok=True)
            with open(full, "w", encoding="utf-8") as f:
                f.write(text)
        tree = ws.Tree(root, list(FILES))

        change = kit_map.kit_change(KIT, [(line_of("Other = 3"), 1)])
        got, result = picks(tree, [KIT_PATH], change)
        check("a Kit hunk lists a reader by field, or a change to one block runs every Kit reader",
              got.get("a/tests/reads_beta.luau") == ws.TIER_KIT, got)
        check("a Kit hunk leaves out a suite that doesn't name the block, or the helper suggests everything",
              "a/tests/reads_alpha.luau" not in got and "a/tests/reads_gamma.luau" not in got, got)
        check("a suite that takes no Kit isn't listed for a Kit hunk", "c/tests/no_kit.luau" not in got, got)
        check("a Kit reader naming no block is on the wider line for a key's hunk, or a suite passing Kit whole is lost",
              "a/tests/names_nothing.luau" not in got and "a/tests/names_nothing.luau" in wider_names(result), result.wider)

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
        got, result = picks(tree, [KIT_PATH], change)
        check("a changed key doesn't spread to a block reading another key, or one field reaches every block",
              "a/tests/reads_delta.luau" not in wider_names(result), result.wider)

        check("a key edit lists a reader naming it and leaves out a block reader that doesn't, or a one-field edit "
              "suggests the whole block",
              "a/tests/reads_deep.luau" in got and "a/tests/reads_alpha.luau" not in got
              and "a/tests/reads_alpha.luau" in wider_names(result), got)
        lines = ws.report_lines(result)
        check("a key edit's second line is the wider set with its own command, or the block's readers can't be reached",
              lines[0].endswith(ws.ONLY + " a/tests/reads_deep.luau")
              and lines[1].startswith("wider, if the field is read generically: %d suites: " % len(result.wider))
              and ws.ONLY + " a/tests/reads_alpha.luau" in lines[1], lines[:2])

        change = kit_map.kit_change(KIT, [(line_of("Value = 1"), 1)])
        got, result = picks(tree, [KIT_PATH], change)
        check("derivation through a Kit line lists the derived keys' readers, transitively, or a computed field's "
              "reader is left out",
              "a/tests/reads_delta.luau" in got and "a/tests/reads_twice.luau" in got
              and "a/tests/reads_beta.luau" not in got, got)

        change = kit_map.kit_change(KIT, [(line_of("local BASE"), 1)])
        got, result = picks(tree, [KIT_PATH], change)
        check("derivation through a top-level local lists the key it reaches, or a value set by a local loses its reader",
              "a/tests/reads_doubled.luau" in got and "a/tests/reads_epsilon_block.luau" not in got
              and "a/tests/reads_beta.luau" not in got, got)

        got, result = picks(tree, [KIT_PATH], kit_map.kit_change(KIT, [(line_of("InDo = 9"), 1)]))
        check("a key in a table a `do` writes to Kit is attributed, or a Kit table inside `do` never narrows",
              "a/tests/reads_in_do.luau" in got and "a/tests/reads_eta_block.luau" not in got
              and "a/tests/reads_eta_block.luau" in wider_names(result), got)

        block_set, _ = picks(tree, [KIT_PATH], kit_map.KitChange(frozenset({"Epsilon"}), frozenset(), False,
                                                                frozenset(), False, frozenset()))
        got, result = picks(tree, [KIT_PATH], old_new("\t\t7,", "\t\t8,"))
        check("an array element falls back to the block set with no wider line, or a read of the list is missed",
              got == block_set and "a/tests/reads_epsilon_block.luau" in got and result.wider == [], got)
        got, result = picks(tree, [KIT_PATH], kit_map.kit_change(KIT, [(line_of("return x"), 1)]))
        check("a function body falls back to the block set, or the function's callers are missed",
              not kit_map.narrows(kit_map.kit_change(KIT, [(line_of("return x"), 1)])) and result.wider == [], got)
        check("a renamed block falls back to the block set, or its old name's readers are missed",
              not kit_map.narrows(old_new("Kit.Beta = {", "Kit.Gamma = {")), old_new("Kit.Beta = {", "Kit.Gamma = {"))

        got, result = picks(tree, [KIT_PATH], kit_map.kit_change(KIT, [(line_of("a note on Alpha"), 1)]))
        check("a comment-only hunk lists its block as before, or a comment edit changes what's suggested",
              "a/tests/reads_alpha.luau" in got and "a/tests/reads_beta.luau" not in got and result.wider == [], got)
        mixed = kit_map.kit_change(KIT, [(line_of("a note on Alpha"), 1), (line_of("Other = 3"), 1)])
        got, _ = picks(tree, [KIT_PATH], mixed)
        check("a comment-only hunk beside a key's hunk still lists its block, or that hunk loses its treatment",
              kit_map.narrows(mixed) and "a/tests/reads_alpha.luau" in got and "a/tests/reads_beta.luau" in got
              and "a/tests/reads_gamma.luau" not in got, got)

        deleted = old_new("Other = 3")
        check("a deleted key's empty new side leaves the deletion attributed, or the line beside it forces a fallback",
              kit_map.narrows(deleted) and deleted.fields == {"Other"}, deleted)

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
        check("a full-suite answer says to run only the full run and lists no suite, or a list runs before it",
              lines[2] == ws.FULL_ONLY and not any(ws.ONLY in line or line.startswith("  ") for line in lines),
              lines)

        got, result = picks(tree, [USES_FIXTURE, FIXTURE])
        check("a fixture is read by the suite that requires it when the suite's own test file changed too, or a "
              "fixture edit falls back to the full suite",
              result.unread == [] and got == {"g/tests/uses_fixture.luau": ws.TIER_DIRECT}, (got, result.unread))
        got, result = picks(tree, [FIXTURE])
        check("a fixture alone lists the suite that requires it",
              result.unread == [] and got == {"g/tests/uses_fixture.luau": ws.TIER_CLOSURE}, (got, result.unread))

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
        check_rust_tools(tree)
    print("DONE %d checks, %d failed" % (len(results), results.count(False)))
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
