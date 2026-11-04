#!/usr/bin/env python3
"""The one Luau value reader of the technical levels below the Seoul 2100 stadium (brief 42, s5): Plan's and Kit's
number values evaluated from their own expressions, and Luau tables' fields and strings, so no module retypes a house
value. seoul_below_kit re-exports every name here (its house() and VALUES are built on it); the fit-out modules reach
it through the kit. Python 3, stdlib only.

API
    read_text(path); strip_comments(text); luau_block(text, header) -> "{...}"; luau_fields(table) -> {key: source}
    luau_string(src) -> str
    LuauValues(): .plan(name), .detail(name), .kit_number(table, name), .table(name), .number(expr),
        .finish_palette(name) -> "P:<entry>"
"""
import ast
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))
sys.path.insert(0, HERE)
from kit_source import kit_text  # noqa: E402
from seoul_rows import FINISH_PALETTE  # noqa: E402

PLAN_PATH = os.path.join(REPO, "studio", "build", "Plan.luau")
_ARITH = (ast.Expression, ast.BinOp, ast.UnaryOp, ast.Constant, ast.Add, ast.Sub, ast.Mult, ast.Div, ast.USub,
          ast.UAdd)


def read_text(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def strip_comments(text):
    return re.sub(r"--[^\n]*", "", text)


def luau_block(text, header):
    """The first table after the regex `header` in Luau text, braces included, by depth."""
    m = re.search(header, text, re.M)
    if m is None:
        raise ValueError("seoul_below_kit: no %r in the Luau text" % header)
    start = text.index("{", m.end() - 1)
    depth = 0
    for i in range(start, len(text)):
        depth += {"{": 1, "}": -1}.get(text[i], 0)
        if depth == 0:
            return text[start:i + 1]
    raise ValueError("seoul_below_kit: unclosed table after %r" % header)


def luau_fields(table):
    """A Luau table's top-level `key = value` fields, each value as its source text."""
    parts, cur, depth = [], [], 0
    for ch in table[1:-1]:
        depth += {"{": 1, "(": 1, "}": -1, ")": -1}.get(ch, 0)
        if ch == "," and depth == 0:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    parts.append("".join(cur))
    out = {}
    for part in parts:
        m = re.match(r"\s*([A-Za-z_]\w*)\s*=\s*(.+?)\s*$", part, re.S)
        if m is not None:
            out[m.group(1)] = m.group(2)
    return out


def luau_string(src):
    m = re.fullmatch(r"\s*\"([^\"]*)\"\s*", src)
    if m is None:
        raise ValueError("seoul_below_kit: %r isn't a string literal" % (src,))
    return m.group(1)


class LuauValues:
    """Plan's and Kit's values, each evaluated from its own expression (numbers, Plan.X, Kit.<Table>.X and d.X
    references, + - * /), so no value is retyped. A Kit.<Table> entry is its table's field, else a top-level
    `Kit.<Table>.X = ...` line; Kit.Detail's also `d.X = ...` lines in its do-blocks (the last wins, as Kit runs)."""

    def __init__(self):
        self.kit = strip_comments(kit_text())
        self._plan = luau_fields(luau_block(strip_comments(read_text(PLAN_PATH)), r"^return\s*\{|^local Plan\s*=\s*\{"))
        self._tables = {}

    def table(self, name):
        """Kit.<name>'s top-level fields (source text)."""
        if name not in self._tables:
            self._tables[name] = luau_fields(luau_block(self.kit, r"^Kit\.%s\s*=\s*\{" % name))
        return self._tables[name]

    def _expr(self, table, name):
        local = r"\s+d" if table == "Detail" else "Kit\\." + table  # Kit.Detail's do-blocks name it d
        found = re.findall(r"^(?:Kit\.%s|%s)\.%s\s*=\s*(.+)$" % (table, local, name), self.kit, re.M)
        if len(found) > 0:
            return found[-1]
        fields = self.table(table)
        if name not in fields:
            raise ValueError("seoul_below_kit: no Kit.%s.%s in Kit's text" % (table, name))
        return fields[name]

    def plan(self, name):
        if name not in self._plan:
            raise ValueError("seoul_below_kit: no Plan.%s in Plan.luau" % name)
        return self.number(self._plan[name])

    def detail(self, name):
        return self.kit_number("Detail", name)

    def kit_number(self, table, name):
        return self.number(self._expr(table, name))

    def number(self, expr):
        src = expr.strip().rstrip(",")
        src = re.sub(r"\bPlan\.(\w+)", lambda m: repr(self.plan(m.group(1))), src)
        src = re.sub(r"\bKit\.(\w+)\.(\w+)", lambda m: repr(self.kit_number(m.group(1), m.group(2))), src)
        src = re.sub(r"(?<![\w.])d\.(\w+)", lambda m: repr(self.detail(m.group(1))), src)
        tree = ast.parse(src, mode="eval")
        if not all(isinstance(n, _ARITH) for n in ast.walk(tree)):
            raise ValueError("seoul_below_kit: %r isn't a number expression" % (expr,))
        return float(eval(compile(tree, "seoul_below_kit", "eval")))  # numbers and + - * / only (checked above)

    def finish_palette(self, name):
        """A Kit.Finish entry that is a Kit.Palette entry, as its row finish key."""
        m = re.search(r"^Kit\.Finish\.%s\s*=\s*Kit\.Palette\.(\w+)\s*$" % name, self.kit, re.M)
        if m is None:
            raise ValueError("seoul_below_kit: Kit.Finish.%s isn't a Kit.Palette entry" % name)
        return FINISH_PALETTE + m.group(1)
