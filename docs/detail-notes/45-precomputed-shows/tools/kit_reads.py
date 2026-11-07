#!/usr/bin/env python3
"""The fingerprint of the evaluated Kit values the show compiler reads (studio/club/tests/KitReads.luau gives them).

read_digests turns KitReads.evaluate's rows into {read path: digest}. A value hashes as its canonical text; a function
hashes as its source closure from Kit's text, which holds no comments or layout. A function whose closure can't be
bounded by the text hashes the whole Kit text instead, so an edit anywhere in Kit reads as a change to it.

Only Kit.luau's top level is parsed. A top-level statement starts at a token in column 0 other than a closer (StyLua
keeps Kit that way); statements that don't balance give up, which is the whole-text fallback. function_closure starts
from `function Kit.a.b`'s statement and adds, for each top-level local a statement in the closure names, its
declaration and every other top-level statement that could write it: one of no `Kit.x =`, `function Kit.x` or `local`
form, or one passing it bare to a call. A non-function statement in the closure that names Kit computes from Kit values
this text can't show, so it gives up too. A function body's own Kit reads are traced when the function runs.
"""
import hashlib
import json
import re

KIT_NAME = "Kit"
_TOKEN = re.compile(
    r"--\[(?P<ceq>=*)\[.*?\](?P=ceq)\]|--[^\n]*"
    r"|(?P<long>\[(?P<leq>=*)\[.*?\](?P=leq)\])"
    r'|(?P<string>"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|`(?:\\.|[^`\\])*`)'
    r"|(?P<name>[A-Za-z_][A-Za-z0-9_]*)"
    r"|(?P<number>0[xX][0-9a-fA-F_]+|[0-9][0-9_]*\.?[0-9_]*(?:[eE][+-]?[0-9]+)?|\.[0-9][0-9_]*(?:[eE][+-]?[0-9]+)?)"
    r"|(?P<space>\s+)"
    r"|(?P<symbol>\.\.\.|\.\.|==|~=|<=|>=|->|::|[+\-*/%^.]=|//=|//|\S)",
    re.S,
)
_OPENERS, _CLOSERS = {"(": ")", "{": "}", "[": "]"}, {")", "}", "]"}
_STATEMENT_CONTINUES = {")", "}", "]", "end", "else", "elseif", "until"}
_FUNCTION_PATH = re.compile(r"Kit(\.[A-Za-z_][A-Za-z0-9_]*)+$")


class Unbounded(ValueError):
    """Kit's text can't bound this function's closure."""


def _tokens(text):
    """[(text, column)] of Kit's source with comments and whitespace gone."""
    out, line_start = [], 0
    for match in _TOKEN.finditer(text):
        token = match.group(0)
        if match.lastgroup not in ("space", None) and not token.startswith("--"):
            out.append((token, match.start() - line_start))
        newline = token.rfind("\n")
        if newline >= 0:
            line_start = match.start() + newline + 1
    return out


def statements(text):
    """Kit's top-level statements, each a list of tokens."""
    result, current, depth = [], [], []
    for token, column in _tokens(text):
        if column == 0 and token not in _STATEMENT_CONTINUES:
            if depth:
                raise Unbounded("unbalanced top-level statement before " + token)
            current = []
            result.append(current)
        if not result:
            raise Unbounded("Kit's text starts mid-statement")
        current.append(token)
        if token in _OPENERS:
            depth.append(_OPENERS[token])
        elif token in _CLOSERS:
            if not depth or depth.pop() != token:
                raise Unbounded("unbalanced top-level statement at " + token)
    if depth:
        raise Unbounded("unbalanced end of Kit's text")
    return result


def declared(statement):
    """The top-level local names a statement declares."""
    if statement[0] != "local":
        return []
    if statement[1] == "function":
        return [statement[2]]
    names, index = [], 1
    while index < len(statement):
        names.append(statement[index])
        index += 1
        if index < len(statement) and statement[index] == ":":
            while index < len(statement) and statement[index] not in (",", "="):
                index += 1
        if index >= len(statement) or statement[index] != ",":
            break
        index += 1
    return names


def _named(statement):
    """Identifiers a statement names; a field after `.` or `:` isn't one."""
    names = set()
    for index, token in enumerate(statement):
        if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", token) and (index == 0 or statement[index - 1] not in (".", ":")):
            names.add(token)
    return names


def _is_function(statement):
    return statement[0] == "function" or statement[:2] == ["local", "function"]


def _is_read_only_form(statement):
    """`Kit.x = ...`, `function Kit.x` and `local ...` statements write only what they name on their left."""
    return statement[0] == "local" or statement[:2] == ["function", KIT_NAME] or statement[0] == KIT_NAME


def _passes_bare(statement, name):
    return any(token == name and statement[index - 1] in ("(", ",") and statement[index + 1] in (")", ",")
               for index, token in enumerate(statement) if 0 < index < len(statement) - 1)


def _writers(statement, name):
    return name in _named(statement) and (not _is_read_only_form(statement) or _passes_bare(statement, name))


def function_closure(text, path):
    """The tokens of `function <path>`'s statement and of everything it needs, in Kit's order; Unbounded if it can't."""
    if _FUNCTION_PATH.fullmatch(path) is None:
        raise Unbounded("no function statement form for " + path)
    every = statements(text)
    head = path.split(".")
    root = [index for index, statement in enumerate(every) if statement[0] == "function"
            and statement[1:1 + 2 * len(head) - 1] == [piece for pair in zip(head, ["."] * len(head)) for piece in pair][:-1]
            and statement[2 * len(head)] in ("(", "<")]
    if len(root) != 1:
        raise Unbounded("%d function statements for %s" % (len(root), path))
    for index, statement in enumerate(every):
        if index not in root and path in "".join(statement) and re.search(r"(^|[^.\w])" + re.escape(path) + r"=[^=]", "".join(statement)):
            raise Unbounded("another statement assigns " + path)
    locals_at = {}
    for index, statement in enumerate(every):
        for name in declared(statement):
            locals_at.setdefault(name, []).append(index)
    included, pending = set(root), list(root)
    while pending:
        statement = every[pending.pop()]
        for name in _named(statement):
            if name not in locals_at or name == KIT_NAME:
                continue
            for index in locals_at[name] + [i for i, other in enumerate(every) if _writers(other, name)]:
                if index not in included:
                    included.add(index)
                    pending.append(index)
    for index in included:
        if not _is_function(every[index]) and KIT_NAME in _named(every[index]):
            raise Unbounded("%s needs a statement computed from Kit values: %s" % (path, " ".join(every[index][:6])))
    return [token for index in sorted(included) for token in every[index]]


def function_text(text, whole_text, path):
    """What a read function hashes as: its closure, or all of Kit's text when the closure can't be bounded."""
    try:
        return " ".join(function_closure(text, path))
    except Unbounded as reason:
        print("PHASE kit read %s hashes the whole Kit text: %s" % (path, reason), flush=True)
        return whole_text


def read_digests(rows, text, whole_text):
    """{read path: sha256 of its canonical value and any function source} from KitReads.evaluate's rows."""
    digests = {}
    for row in rows:
        sources = [function_text(text, whole_text, path) for path in row["functions"]]
        digests[row["path"]] = hashlib.sha256("\0".join([row["value"], *sources]).encode()).hexdigest()
    return digests


def overall_digest(digests):
    return hashlib.sha256(json.dumps(digests, sort_keys=True, separators=(",", ":")).encode()).hexdigest()
