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

Fields, for the narrower run command: a changed line is attributed when it names its own key (`key =`, every one on the
line; `Kit.X.key =` as a statement or a compound's write, and any `key =` inside a table a compound writes to Kit) or is a
top-level `local`. A line that only closes (`}`, `end`) counts for nothing either way. It isn't attributed when it's an
array element or any other value with no key on the line, sits in a function body or a compound's other lines (its own
locals and loops), or opens a whole block (`Kit.X =`, so an added or renamed block), or when the change is to Kit.Palette,
whose swatches Kit names in strings. Derivation follows the keys and locals: a Kit line
that reads `.key` or `["key"]` or names the local adds the keys that line assigns (its own, else the nearest around it, else
the statement's; a function's body assigns the function's key) and the top-level local it defines, until nothing new
appears. A comment-only hunk stays with its block. narrows(change) says the whole change was attributed.

kit_change(text, ranges) -> KitChange; merge(a, b) joins the old side's and the new side's, from NO_CHANGE.
palette_change(text, swatches) -> KitChange. block_names(text) lists Kit's blocks. A whole-file change has no line ranges:
pass EVERY.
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
INLINE_KEY = re.compile(r"[{,]\s*([A-Za-z_]\w*)\s*=[^=]")
MEMBER_READ = re.compile(r"\.([A-Za-z_]\w*)")
QUOTED_READ = re.compile(r"""\[\s*["']([A-Za-z_]\w*)["']\s*\]""")
WRITE_TARGET = re.compile(r"^\s*(?:function\s+)?Kit(?:\.[A-Za-z_]\w*)+")
FUNCTION_WORD = re.compile(r"\bfunction\b")
FUNCTION_STATEMENT = re.compile(r"^\s*(?:local\s+)?function\b")
CLOSER_ONLY = re.compile(r"^\s*(?:[})\]]|end\b)[\s})\],;]*$")
TOP_LEVEL_INDENT = 1  # a compound statement's own lines sit one tab in; deeper `x = ...` lines are a nested table's keys

PALETTE_BLOCK = "Palette"
KIND_BLOCK = "block"
KIND_LOCAL = "local"
KIND_COMPOUND = "compound"

Statement = namedtuple("Statement", "start end kind block locals")
# fields: the changed and derived keys; attributed: no changed line lacked a key; comment_blocks: comment-only hunks' blocks.
KitChange = namedtuple("KitChange", "blocks keys every fields attributed comment_blocks")
EVERY = KitChange(frozenset(), frozenset(), True, frozenset(), False, frozenset())
NO_CHANGE = KitChange(frozenset(), frozenset(), False, frozenset(), True, frozenset())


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


def _indent(line):
    return len(INDENT.match(line).group(0))


def _head_key(lines, statement):
    """The key a `Kit.X.key` statement's head names, or X when it names no deeper one; empty for any other statement."""
    head = KIT_HEAD.match(code_of(lines[statement.start]))
    if head is None:
        return set()
    return set((WORD.findall(head.group(2)) or [head.group(1)])[-1:])


def _line_keys(code):
    """Every `key =` a line of code names: the one it opens with and those inside its braces."""
    own = LINE_KEY.match(code)
    return ({own.group(1)} if own is not None else set()) | set(INLINE_KEY.findall(code))


def _enclosing_lines(lines, statement, i):
    """The lines around line i, nearest first, by indent, down to the statement's first line."""
    depth = _indent(lines[i])
    for j in range(i - 1, statement.start - 1, -1):
        if not is_comment_or_blank(lines[j]) and _indent(lines[j]) < depth:
            depth = _indent(lines[j])
            yield j


def _outermost_function(lines, statement, i):
    """The line of the outermost function whose body holds line i, or None."""
    found = None
    for j in _enclosing_lines(lines, statement, i):
        if FUNCTION_WORD.search(code_of(lines[j])) is not None:
            found = j
    return found


def _write_key(code):
    """The key a `Kit.X.key =` assignment writes, or X with no deeper one; None for anything else, a call included."""
    write = KIT_WRITE.match(code)
    if write is None or write.group(0).endswith("("):
        return None
    return (WORD.findall(write.group(2)) or [write.group(1)])[-1]


def _in_kit_write(lines, statement, i):
    """Whether line i sits inside a `Kit.X... =` assignment nested in a compound statement (a `do` holding a Kit table)."""
    return any(_write_key(code_of(lines[j])) is not None for j in _enclosing_lines(lines, statement, i))


def _value_keys(lines, statement, i):
    """The keys a value on line i goes to: the line's own, else the nearest around it, else the statement's. A function's
    body goes to the function's key."""
    at = _outermost_function(lines, statement, i)
    i = at if at is not None else i
    keys = _line_keys(code_of(lines[i])) | {key for key in [_write_key(code_of(lines[i]))] if key is not None}
    if i == statement.start:
        keys |= _head_key(lines, statement)
    if keys:
        return keys
    for j in _enclosing_lines(lines, statement, i):
        code = code_of(lines[j])
        around = LINE_KEY.match(code)
        if around is not None:
            return {around.group(1)}
        if _write_key(code) is not None:
            return {_write_key(code)}
    return _head_key(lines, statement)


def _compound_defines(lines, statement, i, top_locals):
    """What a compound statement defines through line i, as (block, key or None) pairs and local names: the write on line i
    when it has one, else everything it writes and the top-level locals it assigns."""
    direct = KIT_WRITE.match(code_of(lines[i]))
    if direct is not None:
        segments = WORD.findall(direct.group(2))
        return [(direct.group(1), segments[-1] if segments else None)]
    items = [(block, key) for block, keys in _writes(lines, statement).items() for key in keys or {None}]
    for j in range(statement.start, statement.end + 1):
        plain = PLAIN_ASSIGN.match(code_of(lines[j]))
        if plain is not None and plain.group(1) in top_locals and _indent(lines[j]) == TOP_LEVEL_INDENT:
            items.append(plain.group(1))
    return items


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
        items = _compound_defines(self.lines, statement, i, self.top_locals)
        for item in items:
            self.add(item)
        return len(items) > 0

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


def _line_seed(lines, statement, i):
    """(keys, locals) changed line i names, or None when it can't be attributed to a key."""
    code = code_of(lines[i])
    if _outermost_function(lines, statement, i) is not None or FUNCTION_STATEMENT.match(code) is not None:
        return None
    if statement.kind == KIND_COMPOUND:
        write = KIT_WRITE.match(code)
        if write is not None:
            segments = WORD.findall(write.group(2)) if _write_key(code) is not None else []
            return (_line_keys(code) | set(segments[-1:]), set()) if segments else None
        if LINE_KEY.match(code) is None or not _in_kit_write(lines, statement, i):
            return None
        return _line_keys(code), set()
    if i == statement.start:
        if statement.kind == KIND_BLOCK and "." not in KIT_HEAD.match(code).group(2):
            return None  # a whole block: added, renamed, or a value with no key of its own
        head = _head_key(lines, statement) if statement.kind == KIND_BLOCK else set()
        return _line_keys(code) | head, set(statement.locals)
    if LINE_KEY.match(code) is None:
        return None
    return _line_keys(code), set(statement.locals)


def _attribute(lines, statements, owner, ranges):
    """(keys, locals, comment blocks, attributed) of a side's changed lines. A count of 0 changes no line on this side."""
    keys, local_names, comment_blocks = set(), set(), set()
    attributed = True
    for first, count in ranges:
        rows = range(max(first - 1, 0), max(first - 1, 0) + count)
        known = [i for i in rows if i < len(lines) and owner[i] is not None]
        attributed = attributed and len(known) == len(rows)
        code_rows = [i for i in known if not is_comment_or_blank(lines[i])]
        if not code_rows:
            comment_blocks.update(statements[owner[i]].block for i in known if statements[owner[i]].block is not None)
        for i in code_rows:
            if CLOSER_ONLY.match(code_of(lines[i])) is not None:
                continue
            seed = _line_seed(lines, statements[owner[i]], i)
            if seed is None:
                attributed = False
            else:
                keys |= seed[0]
                local_names |= seed[1]
    return keys, local_names, comment_blocks, attributed


def _read_index(lines, owner, top_locals):
    """({field: lines reading it}, {top-level local: lines naming it}), a write's own target not counting as a read."""
    members, named = {}, {}
    for i, line in enumerate(lines):
        if owner[i] is None or is_comment_or_blank(line):
            continue
        code = WRITE_TARGET.sub("", code_of(line), count=1)
        for name in set(MEMBER_READ.findall(code)) | set(QUOTED_READ.findall(line)):
            members.setdefault(name, []).append(i)
        for word in set(WORD.findall(code)) & top_locals:
            named.setdefault(word, []).append(i)
    return members, named


def _derive(lines, statements, owner, keys, local_names):
    """keys and every key assigned from them or from local_names on Kit's other lines, transitively."""
    top_locals = {name for s in statements for name in s.locals}
    members, named = _read_index(lines, owner, top_locals)
    fields, seen_locals = set(keys), set(local_names)
    pending = [(members, name) for name in keys] + [(named, name) for name in local_names]
    while pending:
        index, name = pending.pop()
        for i in index.get(name, []):
            statement = statements[owner[i]]
            if statement.kind == KIND_COMPOUND and not _in_kit_write(lines, statement, i):
                items = _compound_defines(lines, statement, i, top_locals)
                new_keys = {item[1] if item[1] is not None else item[0] for item in items if not isinstance(item, str)}
                new_locals = {item for item in items if isinstance(item, str)}
            else:
                new_keys, new_locals = _value_keys(lines, statement, i), set(statement.locals)
            pending.extend((members, key) for key in new_keys - fields)
            pending.extend((named, local) for local in new_locals - seen_locals)
            fields |= new_keys
            seen_locals |= new_locals
    return fields


def narrows(change):
    """Whether the run command can name fields: every changed line was attributed and a key came of it."""
    return change.attributed and not change.every and len(change.fields) > 0


def kit_change(text, ranges):
    """KitChange for changed lines in text. ranges is [(1-based first line, count)]; a count of 0 means a deletion after
    that line, which counts as the line itself on this side for blocks and changes no line for fields."""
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
    keys, local_names, comment_blocks, attributed = _attribute(lines, statements, owner, ranges)
    fields = _derive(lines, statements, owner, keys, local_names)
    return KitChange(frozenset(spread.blocks), frozenset(spread.keys), unattributed or reached_nothing, frozenset(fields),
                     attributed, frozenset(comment_blocks))


def palette_change(text, swatches):
    """The KitChange of Kit.Palette's named swatches, spread through Kit's text. Never attributed to fields: Kit names
    swatches in strings, which derivation can't follow."""
    lines, statements, owner = parse(text)
    spread = _Spread(lines, statements, owner)
    spread.blocks.add(PALETTE_BLOCK)
    for swatch in swatches:
        spread.add((PALETTE_BLOCK, swatch))
    spread.run()
    return KitChange(frozenset(spread.blocks), frozenset(spread.keys), len(swatches) == 0, frozenset(), False, frozenset())


def merge(a, b):
    return KitChange(a.blocks | b.blocks, a.keys | b.keys, a.every or b.every, a.fields | b.fields,
                     a.attributed and b.attributed, a.comment_blocks | b.comment_blocks)
