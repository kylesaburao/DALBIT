#!/usr/bin/env python3
"""The shared tower kit's values (studio/context/seoul_towerkit_values.py) against their sources. Run from the repo
root:
    python3 studio/context/tests/seoul_towerkit_values_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import re
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_rows_finish as RF  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
from kit_source import kit_text  # noqa: E402

KIT_BLOCK = re.compile(r"^Kit\.%s = \{\n(.*?)^\}" % V.KIT_TABLE, re.M | re.S)
KIT_ENTRY = re.compile(r"^\t(\w+) = ", re.M)


def check_sizes():
    """Catches a module value drifting from Kit (a restated literal) or a count read as a float."""
    bad = [n for n in V.KIT_NAMES if getattr(V, n) != SC.kit_number(V.KIT_TABLE, n)]
    bad += [n for n in V.INT_NAMES if not isinstance(getattr(V, n), int)]
    return len(bad) == 0, "every Kit.%s value matches Kit, counts as ints (%d names; off: %s)" % (
        V.KIT_TABLE, len(V.KIT_NAMES), bad)


def check_kit_block():
    """Catches an entry added to Kit.SeoulTowerKit that the module doesn't read, or a name the module lists but Kit
    lacks."""
    block = KIT_BLOCK.search(kit_text())
    if block is None:
        return False, "Kit.%s's constructor not found" % V.KIT_TABLE
    names = set(KIT_ENTRY.findall(block.group(1)))
    return names == set(V.KIT_NAMES), "Kit.%s's entries are the module's KIT_NAMES (Kit only: %s; module only: %s)" % (
        V.KIT_TABLE, sorted(names - set(V.KIT_NAMES)), sorted(set(V.KIT_NAMES) - names))


def check_finishes():
    """Catches a finish key that isn't a key, or names no swatch (a placeholder missing from Kit.SeoulTowers)."""
    f = RF.Finishes()
    bad = []
    for key in V.FINISHES:
        try:
            if not SR.is_finish(key):
                bad.append(key)
            f.swatch(key)
        except ValueError as e:
            bad.append("%s (%s)" % (key, e))
    return len(bad) == 0, "every kit finish resolves (%d; bad: %s)" % (len(V.FINISHES), bad)


def check_names():
    """Catches a repeated piece, pattern or edge name (two pieces counted as one)."""
    groups = (V.PIECES, V.PATTERNS, V.EDGE_KINDS, V.TOWER_KEYS)
    ok = all(len(set(g)) == len(g) for g in groups) and set(V.HANGUL) == set(V.TOWER_KEYS)
    return ok, "piece, pattern, edge-kind and tower names unique; Hangul for each tower"


def check_owners():
    """Catches a shared size restated instead of read from its owner, or a non-positive size."""
    import seoul_roof_dims as RD
    import seoul_stadium_wall_dims as WD
    import seoul_stadium_wall_lines as WL
    pairs = ((V.LATTICE_BAR, WD.LOUVRE_T), (V.ACCENT_LINE_W, WL.LINE_W), (V.ACCENT_LINE_T, WL.LINE_T),
             (V.GLOW_LINE_W, RD.EDGE_LIGHT_W), (V.GLOW_LINE_T, RD.EDGE_LIGHT_T))
    positive = all(getattr(V, n) > 0 for n in V.KIT_NAMES)
    return all(a == b for a, b in pairs) and positive, "shared sizes from their owners; every Kit size positive"


def check_locks():
    """Catches planting left editable (docs/ops/gates.md "Structural lock": inside DalbitSeoul only what gives light
    stays unlocked): a FOLIAGE or LAWN part of any piece must carry its piece's flags, while GLOW and ACCENT need none."""
    planting = [(p, f) for p in V.PIECES for f in (V.FOLIAGE, V.LAWN) if V.required_flags(p, f) != V.PIECE_FLAGS[p]]
    light = [(p, f) for p in V.PIECES for f in (V.GLOW, V.ACCENT) if V.required_flags(p, f) != ""]
    return not planting and not light, "planting locks with its piece, light needs no flag (off: %s)" % (
        planting + light)


def main():
    results = [check_sizes(), check_kit_block(), check_finishes(), check_names(), check_owners(), check_locks()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
