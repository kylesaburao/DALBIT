#!/usr/bin/env python3
"""Maps changed lines of Kit's source to the top-level `Kit.X` blocks they change, for which_suites.py. Pure: it takes
text and line ranges, and touches neither git nor the disk.

Kit's layout: every top-level statement opens at column 0 (`Kit.X = {`, `Kit.X.y = 1`, `function Kit.x(...)`, `local a`,
`do`, `for`, `assert(...)`) and closes at column 0 (`}`, `end`, `)`), so a statement runs from one opener to the line
before the next. A comment between statements belongs to the statement after it.

- A changed line in a `Kit.X...` statement changes block X at the key the line names (without one, the nearest table
  around it or the statement's own key; with none of those, the whole block).
- A changed `local` changes every statement that names it, and a compound statement (`do`, `for`) changes what it writes.
- A change spreads: a statement that reads the changed `Kit.X.key` (any `Kit.X` when the whole block changed) or a changed
  local changes what that statement defines, until nothing new appears. So a block computed from another is listed with
  it. A read of a whole `Kit.X` table isn't followed for a key's change, which keeps one field from reaching every block.
- A comment-only change lists the block it sits in and spreads nowhere.
- A change that reaches no block (`return Kit`, a local nobody names, a statement that names no block) is unattributed,
  which means every suite that takes Kit.

kit_change(text, ranges) -> KitChange; merge(a, b) joins the old side's and the new side's. block_names(text) lists Kit's
blocks. A whole-file change has no line ranges: pass EVERY.
"""
import re
from collections import namedtuple

COLUMN_ZERO_CLOSERS = ("}", "end", ")", "]", "else", "elseif", "until")
COMMENT = "--"
KIT_CHAIN = re.compile(r"\bKit((?:\.[A-Za-z_]\w*)+)")
KIT_HEAD = re.compile(r"^(?:function\s+)?Kit\.([A-Za-z_]\w*)((?:\.[A-Za-z_]\w*)*)")
LOCAL_FUNCTION = re.compile(r"^local\s+function\s+([A-Za-z_]\w*)")
LOCAL_NAMES = re.compile(r"^local\s+([^=]+?)(?:=|$)")
LOCAL_NAME = re.compile(r"[A-Za-z_]\w*")
LOCAL_ANNOTATION = re.compile(r":[^,]*")
WORD = re.compile(r"[A-Za-z_]\w*")
KIT_WRITE = re.compile(r"^\s*(?:function\s+)?Kit\.([A-Za-z_]\w*)((?:\.[A-Za-z_]\w*)*)[^=\n]*?(?:[-+*/]?=[^=]|\()")
PLAIN_ASSIGN = re.compile(r"^\s*([A-Za-z_]\w*)\s*[-+*/]?=[^=]")
LINE_KEY = re.compile(r"^\s*(?:\[\s*[\"'])?([A-Za-z_]\w*)(?:[\"']\s*\])?\s*=[^=]")
TABLE_KEY = re.compile(r"^\s*(?:\[\s*[\"'])?([A-Za-z_]\w*)(?:[\"']\s*\])?\s*=.*\{\s*(?:--.*)?$")
INDENT = re.compile(r"^[ \t]*")
STRING = re.compile(r'"[^"\n]*"|\'[^\'\n]*\'')
TOP_LEVEL_INDENT = 1  # a compound statement's own lines sit one tab in; deeper `x = ...` lines are a nested table's keys

PALETTE_BLOCK = "Palette"
KIND_BLOCK = "block"
KIND_LOCAL = "local"
KIND_COMPOUND = "compound"

Statement = namedtuple("Statement", "start end kind block locals")
KitChange = namedtuple("KitChange", "blocks keys every")
EVERY = KitChange(frozenset(), frozenset(), True)


def code_of(line):
    """The line without its string literals and trailing comment, so a word in a label or a note names nothing."""
    bare = STRING.sub('""', line)
    at = bare.find(COMMENT)
    return bare if at < 0 else bare[:at]


def is_comment_or_blank(line):
    stripped = line.strip()
    return stripped == "" or stripped.startswith(COMMENT)


def _opens_statement(line):
    if line == "" or line[0].isspace() or line.startswith(COMMENT):
        return False
    word = WORD.match(line)
    return (word.group(0) if word is not None else line[0]) not in COLUMN_ZERO_CLOSERS


def _classify(raw):
    line = code_of(raw)
    head = KIT_HEAD.match(line)
    if head is not None:
        return KIND_BLOCK, head.group(1), ()
    function = LOCAL_FUNCTION.match(line)
    if function is not None:
        return KIND_LOCAL, None, (function.group(1),)
    local = LOCAL_NAMES.match(line)
    if local is not None:
        return KIND_LOCAL, None, tuple(LOCAL_NAME.findall(LOCAL_ANNOTATION.sub("", local.group(1))))
    return KIND_COMPOUND, None, ()


def parse(text):
    """(lines, statements, owner) where owner[i] is the index of the statement that holds 0-based line i, or of the
    next statement for a comment or blank between statements, or None past the last one."""
    lines = text.split("\n")
    opens = [i for i, line in enumerate(lines) if _opens_statement(line)]
    statements = []
    owner = [None] * len(lines)
    for n, start in enumerate(opens):
        end = (opens[n + 1] if n + 1 < len(opens) else len(lines)) - 1
        kind, block, local_names = _classify(lines[start])
        statements.append(Statement(start, end, kind, block, local_names))
        for i in range(start, end + 1):
            owner[i] = n
    for n, start in enumerate(opens):
        i = start - 1
        while i >= 0 and (lines[i].strip() == "" or lines[i].startswith(COMMENT)):
            owner[i] = n
            i -= 1
    return lines, statements, owner


def block_names(text):
    """Every top-level block Kit's text defines."""
    _, statements, _ = parse(text)
    names = {s.block for s in statements if s.block is not None}
    lines = text.split("\n")
    for s in statements:
        if s.kind == KIND_COMPOUND:
            names.update(_writes(lines, s))
    return names


def _writes(lines, statement):
    """{block: {keys}} a compound statement writes, by its `Kit.X.y =` and `function Kit.x` lines and calls of the
    `Kit.X` kind at the line's start."""
    found = {}
    for i in range(statement.start, statement.end + 1):
        m = KIT_WRITE.match(code_of(lines[i]))
        if m is not None:
            found.setdefault(m.group(1), set()).update(WORD.findall(m.group(2))[-1:])
    return found


def _enclosing_keys(lines, statement, i):
    """The tables around line i, for a reader of Kit's text that names a table rather than the line's key."""
    keys = set()
    depth = len(INDENT.match(lines[i]).group(0))
    for j in range(i - 1, statement.start - 1, -1):
        if not is_comment_or_blank(lines[j]) and len(INDENT.match(lines[j]).group(0)) < depth:
            depth = len(INDENT.match(lines[j]).group(0))
            table = TABLE_KEY.match(code_of(lines[j]))
            if table is not None:
                keys.add(table.group(1))
    head = KIT_HEAD.match(code_of(lines[statement.start]))
    if head is not None:
        keys.update(WORD.findall(head.group(2)))
    return keys


def _changed_key(lines, statement, i):
    """The key line i changes: the one it names, else the deepest in the statement's head, else the nearest table around
    it; None when it can't be attributed to a key, which means the whole block."""
    own = LINE_KEY.match(code_of(lines[i]))
    if own is not None:
        return own.group(1)
    head = KIT_HEAD.match(code_of(lines[statement.start]))
    depth = len(INDENT.match(lines[i]).group(0))
    for j in range(i - 1, statement.start, -1):
        if not is_comment_or_blank(lines[j]) and len(INDENT.match(lines[j]).group(0)) < depth:
            depth = len(INDENT.match(lines[j]).group(0))
            table = TABLE_KEY.match(code_of(lines[j]))
            if table is not None:
                return table.group(1)
    subkeys = WORD.findall(head.group(2)) if head is not None else []
    return subkeys[-1] if subkeys else None


class _Spread:
    """The worklist of what changed: (block, key or None for the whole block) and top-level local names."""

    def __init__(self, lines, statements, owner):
        self.lines = lines
        self.statements = statements
        self.owner = owner
        self.blocks = set()
        self.keys = set()
        self.seen = set()
        self.pending = []
        self.chains = {}  # block -> [(line index, its segments after the block)]
        self.words = {}  # word -> [line indexes]
        self.top_locals = {name for s in statements for name in s.locals}
        for i, line in enumerate(lines):
            if owner[i] is None or is_comment_or_blank(line):
                continue
            code = code_of(line)
            for m in KIT_CHAIN.finditer(code):
                segments = m.group(1)[1:].split(".")
                self.chains.setdefault(segments[0], []).append((i, tuple(segments[1:])))
            for word in set(WORD.findall(code)):
                if word in self.top_locals:
                    self.words.setdefault(word, []).append(i)

    def add(self, item):
        if item not in self.seen:
            self.seen.add(item)
            self.pending.append(item)

    def seed_line(self, i):
        """The change a changed line i makes. False when it reaches no block or local."""
        statement = self.statements[self.owner[i]]
        return self.define(statement, i)

    def define(self, statement, i):
        """Adds what statement defines through line i. False when it defines nothing."""
        if statement.kind == KIND_BLOCK:
            self.add((statement.block, _changed_key(self.lines, statement, i)))
            return True
        if statement.kind == KIND_LOCAL:
            for name in statement.locals:
                self.add(name)
            return len(statement.locals) > 0
        return self._define_compound(statement, i)

    def _define_compound(self, statement, i):
        """A compound statement defines the write on line i when it has one, else everything it writes, and the
        top-level locals it assigns."""
        direct = KIT_WRITE.match(code_of(self.lines[i]))
        if direct is not None:
            segments = WORD.findall(direct.group(2))
            self.add((direct.group(1), segments[-1] if segments else None))
            return True
        writes = _writes(self.lines, statement)
        for block, keys in writes.items():
            for key in keys or {None}:
                self.add((block, key))
        assigned = False
        for j in range(statement.start, statement.end + 1):
            plain = PLAIN_ASSIGN.match(code_of(self.lines[j]))
            depth = len(INDENT.match(self.lines[j]).group(0))
            if plain is not None and plain.group(1) in self.top_locals and depth == TOP_LEVEL_INDENT:
                self.add(plain.group(1))
                assigned = True
        return len(writes) > 0 or assigned

    def _lines_reading(self, item):
        if isinstance(item, str):
            return self.words.get(item, [])
        block, key = item
        return [i for i, segments in self.chains.get(block, []) if key is None or key in segments]

    def run(self):
        while self.pending:
            item = self.pending.pop()
            if not isinstance(item, str):
                self.blocks.add(item[0])
                if item[1] is not None:
                    self.keys.add(item[1])
            for i in self._lines_reading(item):
                self.define(self.statements[self.owner[i]], i)


def _seed_comment(spread, i):
    """A comment-only line lists the block it sits in or sits above; it spreads nowhere."""
    n = spread.owner[i]
    if n is not None and spread.statements[n].block is not None:
        spread.blocks.add(spread.statements[n].block)


def _seed_reads(spread, i):
    """A compound statement that writes nothing (an assert, say) lists the blocks it reads, or None if it names none."""
    statement = spread.statements[spread.owner[i]]
    named = set()
    for j in range(statement.start, statement.end + 1):
        for m in KIT_CHAIN.finditer(code_of(spread.lines[j])):
            named.add(m.group(1)[1:].split(".")[0])
    spread.blocks.update(named)
    return len(named) > 0


def kit_change(text, ranges):
    """KitChange for changed lines in text. ranges is [(1-based first line, count)]; a count of 0 means a deletion after
    that line, which counts as the line itself on this side."""
    lines, statements, owner = parse(text)
    spread = _Spread(lines, statements, owner)
    unattributed = False
    for first, count in ranges:
        for i in range(max(first - 1, 0), max(first - 1, 0) + max(count, 1)):
            if i >= len(lines) or owner[i] is None:
                unattributed = unattributed or count > 0
                continue
            if is_comment_or_blank(lines[i]):
                _seed_comment(spread, i)
            elif not spread.seed_line(i) and not _seed_reads(spread, i):
                unattributed = True
            else:
                spread.keys.update(_enclosing_keys(lines, statements[owner[i]], i))
    spread.run()
    reached_nothing = any(isinstance(item, str) for item in spread.seen) and len(spread.blocks) == 0
    return KitChange(frozenset(spread.blocks), frozenset(spread.keys), unattributed or reached_nothing)


def palette_change(text, swatches):
    """The KitChange of Kit.Palette's named swatches, spread through Kit's text."""
    lines, statements, owner = parse(text)
    spread = _Spread(lines, statements, owner)
    spread.blocks.add(PALETTE_BLOCK)
    for swatch in swatches:
        spread.add((PALETTE_BLOCK, swatch))
    spread.run()
    return KitChange(frozenset(spread.blocks), frozenset(spread.keys), len(swatches) == 0)


def merge(a, b):
    return KitChange(a.blocks | b.blocks, a.keys | b.keys, a.every or b.every)
