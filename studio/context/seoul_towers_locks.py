#!/usr/bin/env python3
"""The Towers section's structural lock (docs/ops/gates.md "Structural lock"): everything the section writes into
Workspace.DalbitSeoul is locked (seoul_rows.FLAG_STRUCTURAL), lights and planting included, because the section is
generated: a hand edit is lost at the next regeneration, and an unlocked part outlines the whole model on hover.
Python 3, stdlib only.

The table
- KIND_FLAGS: the flags a part of each kind carries at least. A part's kind is its Meta component (the role its
  writer gives it: terrace_tree, lobby_cove, slot), or KIND_BARE for a part written without Meta; every kind is LOCKED,
  so the table's default (DEFAULT_FLAGS) covers any kind a writer names and a new writer can't skip it.
- Writer, the section's checked writer (seoul_towers.section wraps ctx.rows() in it and hands each writer its own
  view, for_writer(stem)): box, wedge, cyl, ball and member refuse a part without its required flags before the
  wrapped writer writes it, with a ValueError naming the writer, the part's kind, its finish, its flags and the
  missing flags (the "local check" of docs/ops/rules.md "Construction architecture": at the write, never a pass over
  the rows after). meta records each Meta index's component, shared across the views; every other attribute is the
  wrapped seoul_rows.RowWriter's, so the towers' modules and the kit use it as one.

API
    required_flags(kind) -> str: the flags a part of `kind` carries at least (KIND_FLAGS, DEFAULT_FLAGS for any other)
    Writer(rows, writer=WRITER_SECTION): rows a seoul_rows.RowWriter; .for_writer(stem) -> Writer: a view over the same
        rows naming stem in its refusals; .box/.wedge/.cyl/.ball/.member as the writer's, checked; .meta as the
        writer's, recording the component

The suite: python3 studio/context/tests/seoul_towers_locks_test.py
"""
import os
import sys
from types import MappingProxyType

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from seoul_rows import FLAG_STRUCTURAL  # noqa: E402

LOCKED = FLAG_STRUCTURAL
KIND_BARE = "(no meta)"                  # the kind of a part written without Meta
DEFAULT_FLAGS = LOCKED                   # every kind: DalbitSeoul locks whole
KIND_FLAGS = MappingProxyType({KIND_BARE: LOCKED})
WRITER_SECTION = "seoul_towers"          # the section's own rows: the rafts and the galleries
FLAGS_ARG, FINISH_ARG, META_ARG = "flags", "finish", "meta"   # RowWriter's keyword arguments
_SHAPES = ("box", "wedge", "cyl", "ball", "member")           # the RowWriter calls that write a part


def required_flags(kind):
    """The flags a part of `kind` carries at least (module docstring)."""
    return KIND_FLAGS.get(kind, DEFAULT_FLAGS)


class Writer:
    """The section's checked writer (module docstring)."""

    def __init__(self, rows, writer=WRITER_SECTION, roles=None):
        self._rows, self._writer = rows, writer
        self._roles = {} if roles is None else roles   # Meta index -> component, shared by every view

    def for_writer(self, stem):
        """A view over the same rows that names stem in its refusals."""
        return Writer(self._rows, stem, self._roles)

    def __getattr__(self, name):
        if name in _SHAPES:
            write = getattr(self._rows, name)
            return lambda *args, **kw: self._checked(name, write, args, kw)
        return getattr(self._rows, name)

    def meta(self, source_id, group, component, placement):
        index = self._rows.meta(source_id, group, component, placement)
        self._roles[index] = component
        return index

    def _checked(self, shape, write, args, kw):
        flags = kw.get(FLAGS_ARG, "")
        kind = self._roles.get(kw.get(META_ARG, 0), KIND_BARE)
        missing = "".join(f for f in required_flags(kind) if f not in flags)
        if missing != "":
            raise ValueError("seoul_towers_locks: %s writes a %s part %r in %s with flags %r, without %r (everything "
                             "in DalbitSeoul is locked: docs/ops/gates.md \"Structural lock\")"
                             % (self._writer, shape, kind, kw.get(FINISH_ARG), flags, missing))
        return write(*args, **kw)
