"""The generator's inputs from the rest of the repo, each value read from its one source of truth: plan constants
from plans/render_plan.py (plan_value) and Kit's values and source through studio/gates/kit_source.py (kit_constant,
kit_expression, kit_chunk), the shared loader every generator, test and tool reads Kit with."""
import os
import re
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))
from kit_source import kit_chunk, kit_text  # noqa: E402,F401  (kit_chunk: re-exported for the DJ set's gear_points run)

KIT_LABEL = "Kit (studio/gates/kit_source.py)"   # where a Kit value's error says it looked
NUMBER = r"([0-9.]+)"                             # a plain non-negative number
EXPRESSION = r"([-0-9.*/+() ]+?)"                 # numbers and arithmetic only (kit_expression evaluates it)


def one_match(text, where, name, pattern):
    """The one capture of `pattern` (with {name} filled in) in text; raises unless there is exactly one."""
    hits = re.findall(pattern.format(name=re.escape(name)), text, re.M)
    if len(hits) != 1:
        raise ValueError(f"{where}: expected one {name}, found {len(hits)}")
    return hits[0]


def repo_text(rel_path):
    """A repo file's text (rel_path from the repo root)."""
    with open(os.path.join(REPO, rel_path), encoding="utf-8") as fh:
        return fh.read()


def read_constant(rel_path, name, pattern):
    """One numeric constant from a source file, so the value keeps its one source of truth."""
    return float(one_match(repo_text(rel_path), rel_path, name, pattern))


def plan_value(name):
    return read_constant("plans/render_plan.py", name, r"^{name}\s*=\s*([-0-9.]+)\s*(?:#|$)")


def kit_constant(name):
    """One plain number from Kit: the one line `Name = <number>,` in Kit's source."""
    return float(one_match(kit_text(), KIT_LABEL, name, r"^\s*{name}\s*=\s*" + NUMBER + ","))


def kit_expression(name):
    """One arithmetic constant from Kit (a value written as a sum, such as WalkStride), evaluated."""
    expr = one_match(kit_text(), KIT_LABEL, name, r"^\s*{name}\s*=\s*" + EXPRESSION + r"\s*,")
    return float(eval(expr, {"__builtins__": {}}))   # the pattern admits only numbers and arithmetic
