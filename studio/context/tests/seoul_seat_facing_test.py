#!/usr/bin/env python3
"""Offline sign check (brief 52 item 2) that every seat in the Seoul plan rows (a Parts row flagged FLAG_SEAT, in every
section of the working tree's SeoulPlan pages) faces the way a sitter expects. No distance, height or angle threshold:
only the sign of a dot product. A seat's back is read from its own piece (the parts sharing its Meta row, one placed
piece): the tallest part of that piece (the nearest of equals), not decor and not a seat, whose top is above the seat's top and
whose footprint does not hold the seat's centre (a ranking, no reach). A seat with a back
passes when its look dotted with the way from the seat to the back is negative. A seat whose role is in ROLES (by Meta group
and component) is checked against that role's intended normal instead of a back: terrace and sky benches pass when their look dotted with
the way from the centre of their placement's parts to the seat is positive, sky stools when their look dotted with the
way to the nearest COUNTER part is positive. FREE lists the backless pieces a sitter may use either way; any other
backless seat fails. The run is then repeated with every seat turned 180 degrees in memory: each seat with a check must
fail it, which proves the checks bite. Prints the seats per section and component and a FAIL line per wrong seat, then
"ALL PASS" or the failures, and exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_seat_facing_test.py
"""
import collections
import json
import math
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_rows  # noqa: E402
from seoul_plan_diff import DUMP_NAME, PLAN_DUMP, ROW_KEYS, SUBPROCESS_TIMEOUT_S  # noqa: E402
from seoul_rows import FIELDS, FLAG_DECOR, FLAG_SEAT, KEY_META, KEY_PART_NAMES, KEY_PARTS  # noqa: E402

PAGE_PREFIX, PAGE_EXT = "SeoulPlan", ".luau"
PART = {name: i for i, name in enumerate(FIELDS[KEY_PARTS])}
META = {name: i for i, name in enumerate(FIELDS[KEY_META])}
NAME = {name: i for i, name in enumerate(FIELDS[KEY_PART_NAMES])}

OUT, COUNTER = "outward", "counter"
COUNTER_NAME = "CounterTop"  # the sky bar's counter top (a PartNames row)
ROLES = {
    ("skyscrapers", "terrace_bench"): OUT,
    ("skyscrapers", "sky_bench"): OUT,
    ("skyscrapers", "sky_stool"): COUNTER,
}
# backless pieces with no facing to keep: the changing rooms' benches, the first aid couch, a backless crew stool
FREE = {("basement", "bench"), ("basement", "couch"), ("basement", "stool")}

failures = 0


def fail(what):
    global failures
    failures += 1
    print("FAIL " + what)


def load_plan():
    """The working tree's SeoulPlan as PLAN_DUMP prints it: {section: tables}."""
    with tempfile.TemporaryDirectory() as folder:
        for name in os.listdir(CONTEXT):
            if name.startswith(PAGE_PREFIX) and name.endswith(PAGE_EXT):
                shutil.copy(os.path.join(CONTEXT, name), folder)
        with open(os.path.join(folder, DUMP_NAME), "w", encoding="utf-8") as f:
            f.write(PLAN_DUMP)
        done = subprocess.run(("luau", DUMP_NAME), cwd=folder, capture_output=True, timeout=SUBPROCESS_TIMEOUT_S)
    if done.returncode != 0:
        raise SystemExit("seoul_seat_facing: luau on the plan: " + done.stderr.decode(errors="replace").strip())
    return json.loads(done.stdout)


def look(p):
    """A part's plan look (Kit.yaw's convention: yaw 0 looks along plan +y)."""
    a = math.radians(p[PART["yaw"]])
    return -math.sin(a), math.cos(a)


def top(p):
    return p[PART["cz"]] + p[PART["sz"]] / 2


def nearest_on(q, x, y):
    """The point of part q's plan footprint nearest (x, y)."""
    a = math.radians(q[PART["yaw"]])
    c, s = math.cos(a), math.sin(a)
    dx, dy = x - q[PART["cx"]], y - q[PART["cy"]]
    hu, hv = q[PART["sx"]] / 2, q[PART["sy"]] / 2
    u = max(-hu, min(hu, dx * c + dy * s))
    v = max(-hv, min(hv, -dx * s + dy * c))
    return q[PART["cx"]] + u * c - v * s, q[PART["cy"]] + u * s + v * c


def look_dot(p, dx, dy):
    """The part's look dotted with the plan vector (dx, dy): only its sign is read."""
    lx, ly = look(p)
    return lx * dx + ly * dy


def to_point(p, x, y):
    return x - p[PART["cx"]], y - p[PART["cy"]]


def back_of(i, parts, piece):
    """The tallest part of the seat's piece that stands over the seat's top and beside the seat, not under or through
    it (arms and legs are lower than a back); the nearest by plan footprint among equals. A ranking, no reach limit."""
    p = parts[i]
    best, best_key = None, None
    for j in piece:
        q = parts[j]
        if j == i or FLAG_SEAT in q[PART["flags"]] or FLAG_DECOR in q[PART["flags"]] or top(q) <= top(p):
            continue
        d = math.hypot(*to_point(p, *nearest_on(q, p[PART["cx"]], p[PART["cy"]])))
        if d > 0 and (best_key is None or (-top(q), d) < best_key):
            best, best_key = j, (-top(q), d)
    return best


def turned(parts):
    """The parts with every seat's yaw turned half a turn."""
    out = []
    for p in parts:
        q = list(p)
        if FLAG_SEAT in q[PART["flags"]]:
            q[PART["yaw"]] += 180
        out.append(q)
    return out


def check_section(section, tables, flip=False):
    """Checks every seat of a section (each turned half a turn when flip); returns (seats, sign checks made, failed)."""
    dec = seoul_rows.reader({k: tables[k] for k in ROW_KEYS if k in tables}).decoded()
    parts, metas = dec.get(KEY_PARTS, []), dec.get(KEY_META, [])
    if flip:
        parts = turned(parts)
    names = {r[NAME["part"]] - 1: r[NAME["name"]] for r in dec.get(KEY_PART_NAMES, [])}
    pieces, places = collections.defaultdict(list), collections.defaultdict(list)
    for i, p in enumerate(parts):
        pieces[p[PART["meta"]]].append(i)
        if p[PART["meta"]]:
            places[metas[p[PART["meta"]] - 1][META["placement"]]].append(i)
    counters = [i for i, n in names.items() if n == COUNTER_NAME]
    counts = collections.Counter()
    checks = wrong = 0

    def verdict(bad, what):
        nonlocal checks, wrong
        checks += 1
        if bad:
            wrong += 1
            if not flip:
                fail(what)

    for i, p in enumerate(parts):
        if FLAG_SEAT not in p[PART["flags"]]:
            continue
        meta = metas[p[PART["meta"]] - 1] if p[PART["meta"]] else ("", "", "", "")
        role = (meta[META["group"]], meta[META["component"]])
        where = "%s %s seat %d (%s) at (%.1f, %.1f, %.1f)" % (section, role[1], i + 1, meta[META["sourceId"]],
                                                            p[PART["cx"]], p[PART["cy"]], p[PART["cz"]])
        kind = ROLES.get(role)
        b = back_of(i, parts, pieces[p[PART["meta"]]]) if p[PART["meta"]] and kind is None else None
        if b is not None:
            counts[(role[1], "back")] += 1
            to_back = to_point(p, *nearest_on(parts[b], p[PART["cx"]], p[PART["cy"]]))
            verdict(look_dot(p, *to_back) >= 0, "%s looks toward its back" % where)
            continue
        counts[(role[1], kind or "free")] += 1
        if kind == OUT:
            place = places[meta[META["placement"]]]
            cx = sum(parts[j][PART["cx"]] for j in place) / len(place)
            cy = sum(parts[j][PART["cy"]] for j in place) / len(place)
            verdict(look_dot(p, p[PART["cx"]] - cx, p[PART["cy"]] - cy) <= 0, "%s looks in, not out" % where)
        elif kind == COUNTER:
            near = [to_point(p, *nearest_on(parts[j], p[PART["cx"]], p[PART["cy"]])) for j in counters]
            if not near:
                verdict(True, "%s has no %s in its section" % (where, COUNTER_NAME))
                continue
            verdict(look_dot(p, *min(near, key=lambda d: math.hypot(*d))) <= 0, "%s doesn't face its counter" % where)
        elif role not in FREE:
            verdict(True, "%s has no back and no role in ROLES or FREE" % where)
    if not flip:
        for (component, kind), n in sorted(counts.items()):
            print("%s %s: %d %s" % (section, component, n, kind))
    return sum(counts.values()), checks, wrong


def main():
    plan = load_plan()
    seats = 0
    for section, tables in plan.items():
        if isinstance(tables, dict) and KEY_PARTS in tables:
            n, checks, _ = check_section(section, tables)
            _, flipped_checks, flipped_wrong = check_section(section, tables, flip=True)
            if flipped_checks != checks or flipped_wrong != checks:
                fail("%s: only %d of %d sign checks fail with every seat turned 180 degrees"
                     % (section, flipped_wrong, checks))
            else:
                print("%s: all %d sign checks fail with every seat turned 180 degrees" % (section, checks))
            seats += n
    print("%d seats checked" % seats)
    if seats == 0:
        fail("no seat rows found in the plan")
    print("ALL PASS" if failures == 0 else "%d failures" % failures)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
