#!/usr/bin/env python3
"""Seoul 2100 (brief 51 items 62 and 70): the stadium laser rig's Kit values, Kit.ShowVenues.hanmadang.Rig, read from
Kit.luau as Python data, so the production generators place the new emitter sets by Kit's own counts, shares and
switches and never copy one.

Kit builds the venue's Rig as the local RIG_LOCAL, a nest of table constructors whose values are numbers, strings,
booleans, Kit's locals, Kit.<name> tables and Plan.<name> values joined by + - * /. This reads that one constructor:
comments dropped, each table a dict (fields `name = v` or `[expr] = v`) or a list (bare values), each value evaluated.
A local or a Kit.<name> table must be assigned exactly once in Kit.luau; anything else raises ValueError naming it.

API
    read(kit_text, plan) -> dict    the venue's Rig: Sets, Aims, Mirror, Clearance and Anchors as Kit holds them (plan
                                    is Plan.luau's values by name, context_plan's P)
    rig() -> dict                   read() over the repo's Kit.luau and Plan
    read_names(kit_text) -> dict    Kit.LaserRigNames (NAMES_FIELD): the rig's Set, Aim, Cluster, Mirror, On and Anchor names
    names() -> dict                 read_names() over the repo's Kit.luau
    RIG_LOCAL, VENUE_FIELD          the local Kit builds the stadium's Rig in, and the venue field that holds it
Pure Python over the text passed in; rig() alone reads files. Run its test from the repo root:
    python3 studio/context/tests/seoul_production_kitrig_test.py
"""
import ast
import re
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
KIT_LUAU = HERE.parent / "build" / "Kit.luau"
MODULE = "seoul_production_kitrig"
RIG_LOCAL = "STADIUM_RIG"     # Kit's local holding Kit.ShowVenues.hanmadang.Rig
NAMES_FIELD = "LaserRigNames"  # Kit's table of the rig's names
VENUE_FIELD = "Rig"           # the venue's field that names it: `Rig = STADIUM_RIG,` exactly once
FREEZE = "table.freeze("      # Kit's frozen constructor, read as the table it wraps
KIT_ROOT, PLAN_ROOT = "Kit", "Plan"
LUAU_BOOLS = {"true": True, "false": False}
OPEN, CLOSE = "{[(", "}])"
QUOTES = "\"'"
COMMENT = "--"
LONG_COMMENT = "--[["


def _strip_comments(text):
    """text with every `--` line comment removed (strings kept whole); a long comment raises."""
    out, i, n, quote = [], 0, len(text), None
    while i < n:
        c = text[i]
        if quote is not None:
            out.append(c)
            if c == "\\" and i + 1 < n:
                out.append(text[i + 1])
                i += 1
            elif c == quote:
                quote = None
        elif text.startswith(LONG_COMMENT, i):
            raise ValueError("%s: a long comment at character %d, which this reader doesn't parse" % (MODULE, i))
        elif text.startswith(COMMENT, i):
            end = text.find("\n", i)
            i = n if end < 0 else end
            continue
        else:
            if c in QUOTES:
                quote = c
            out.append(c)
        i += 1
    return "".join(out)


def _close(text, start):
    """The index just past the bracket matching the one at start (strings skipped)."""
    depth, quote, i = 0, None, start
    while i < len(text):
        c = text[i]
        if quote is not None:
            if c == "\\":
                i += 1
            elif c == quote:
                quote = None
        elif c in QUOTES:
            quote = c
        elif c in OPEN:
            depth += 1
        elif c in CLOSE:
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    raise ValueError("%s: an unclosed bracket at character %d" % (MODULE, start))


def _split(body):
    """body's top-level comma-separated items, blanks dropped."""
    items, depth, quote, at = [], 0, None, 0
    for i, c in enumerate(body):
        if quote is not None:
            if c == quote and body[i - 1] != "\\":
                quote = None
        elif c in QUOTES:
            quote = c
        elif c in OPEN:
            depth += 1
        elif c in CLOSE:
            depth -= 1
        elif c == "," and depth == 0:
            items.append(body[at:i])
            at = i + 1
    items.append(body[at:])
    return [s.strip() for s in items if s.strip() != ""]


def _assign_at(item):
    """The index of a field's `=` (the first at depth 0 that isn't part of a comparison), or -1 for a bare value."""
    depth = 0
    for i, c in enumerate(item):
        if c in OPEN:
            depth += 1
        elif c in CLOSE:
            depth -= 1
        elif c == "=" and depth == 0 and item[i + 1:i + 2] != "=" and item[i - 1:i] not in ("=", "<", ">", "~"):
            return i
    return -1


class _Reader:
    """Kit.luau's text (comments dropped) and Plan's values: evaluates constructors and expressions, each local and
    Kit table once per reader."""

    def __init__(self, kit_text, plan):
        self.text = _strip_comments(kit_text)
        self.plan = plan
        self.done = {}

    def _rhs(self, pattern, label):
        found = [m.end() for m in re.finditer(pattern, self.text, re.M)]
        if len(found) != 1:
            raise ValueError("%s: Kit.luau assigns %s %d times, expected once" % (MODULE, label, len(found)))
        at = found[0]
        while self.text[at] in " \t":
            at += 1
        if self.text.startswith(FREEZE, at) or self.text[at] == "{":
            return self.text[at:_close(self.text, at)]
        end = self.text.find("\n", at)
        return self.text[at:] if end < 0 else self.text[at:end]

    def named(self, kind, name, pattern):
        key = (kind, name)
        if key not in self.done:
            self.done[key] = self.value(self._rhs(pattern, name))
        return self.done[key]

    def local(self, name):
        return self.named("local", name, r"^\s*local %s\s*=" % re.escape(name))

    def kit(self, name):
        return self.named(KIT_ROOT, name, r"^\s*%s\.%s\s*=" % (KIT_ROOT, re.escape(name)))

    def value(self, src):
        src = src.strip()
        if src.startswith(FREEZE):
            src = src[len(FREEZE):_close(src, len(FREEZE) - 1) - 1].strip()
        if src.startswith("{"):
            return self.table(src[1:_close(src, 0) - 1])
        return self.expr(src)

    def table(self, body):
        fields, items = {}, []
        for item in _split(body):
            at = _assign_at(item)
            if at < 0:
                items.append(self.value(item))
                continue
            key = item[:at].strip()
            key = self.value(key[1:-1]) if key.startswith("[") else key
            fields[key] = self.value(item[at + 1:])
        if len(fields) > 0 and len(items) > 0:
            raise ValueError("%s: a table mixes fields and bare values: {%s}" % (MODULE, body.strip()))
        return fields if len(items) == 0 else items

    def expr(self, src):
        try:
            node = ast.parse(src, mode="eval").body
        except SyntaxError as err:
            raise ValueError("%s: %r is not an expression this reader evaluates" % (MODULE, src)) from err
        return self.node(node, src)

    def node(self, node, src):
        if isinstance(node, ast.Constant) and isinstance(node.value, (int, float, str)):
            return node.value
        if isinstance(node, ast.Name):
            return LUAU_BOOLS[node.id] if node.id in LUAU_BOOLS else self.local(node.id)
        if isinstance(node, ast.Attribute):
            if isinstance(node.value, ast.Name) and node.value.id == PLAN_ROOT:
                return self.plan[node.attr]
            if isinstance(node.value, ast.Name) and node.value.id == KIT_ROOT:
                return self.kit(node.attr)
            return self.node(node.value, src)[node.attr]
        if isinstance(node, ast.UnaryOp) and isinstance(node.op, ast.USub):
            return -self.node(node.operand, src)
        if isinstance(node, ast.BinOp):
            a, b = self.node(node.left, src), self.node(node.right, src)
            ops = {ast.Add: lambda: a + b, ast.Sub: lambda: a - b, ast.Mult: lambda: a * b, ast.Div: lambda: a / b}
            if type(node.op) in ops:
                return ops[type(node.op)]()
        raise ValueError("%s: %r holds %s, which this reader doesn't evaluate" % (MODULE, src, type(node).__name__))


def read(kit_text, plan):
    """The module docstring's read."""
    named = re.findall(r"^\s*%s = %s,?\s*(?:--.*)?$" % (VENUE_FIELD, RIG_LOCAL), kit_text, re.M)
    if len(named) != 1:
        raise ValueError("%s: Kit.luau names %s as a venue's %s %d times, expected once"
                         % (MODULE, RIG_LOCAL, VENUE_FIELD, len(named)))
    return _Reader(kit_text, plan).local(RIG_LOCAL)


def rig():
    """The module docstring's rig."""
    plan = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")["P"]
    return read(KIT_LUAU.read_text(), plan)


def read_names(kit_text):
    """The module docstring's read_names (it needs no Plan value)."""
    return _Reader(kit_text, {}).kit(NAMES_FIELD)


def names():
    """The module docstring's names."""
    return read_names(KIT_LUAU.read_text())
