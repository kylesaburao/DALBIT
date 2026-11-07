#!/usr/bin/env python3
"""Offline check (brief 52 item 2) that every seat in the Seoul plan rows (a Parts row flagged FLAG_SEAT, in every
section of the working tree's SeoulPlan pages) faces the way a sitter expects. Part names don't mark backs in the rows
(the Below's rows carry no PartNames, and a sky lounge's back and base share one name), so a seat's back is read from
its own piece: the tallest part of the same Meta row (one placed piece), not decor and not a seat, whose top rises
BACK_RISE over the seat's top and whose plan footprint comes within BACK_REACH of the seat's centre. A room's interior
volume or a neighbouring piece is never a back. A seat with a back looks away from it (its unit look dotted with the
way to the back's nearest footprint point at most AWAY). A backless seat is checked against its role's intended normal
(ROLES, by Meta group and component): terrace and sky benches look outward from the centre of their placement's parts,
sky stools toward the nearest COUNTER part. FREE lists the backless pieces a sitter may use either way; any other
backless seat fails. Prints the seats per section and component and a FAIL line per wrong seat, then "ALL PASS" or the
failures, and exits nonzero on a failure. Run from the repo root:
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

BACK_RISE = 0.5  # studs a back's top stands over its seat's top: a stool's column or a bench leg stays under it
BACK_REACH = 3.0  # studs: a back's footprint within this of its seat's centre (a sofa's back runs its whole length)
AWAY = -0.5  # the most a seat's unit look may point at its back (cos 120 degrees)
TOWARD = 0.5  # the least a stool's look points at its counter (cos 60 degrees)
OUTWARD = 0.0  # the least a bench's look points away from its placement's centre: it looks out, not in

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


def unit_dot(p, dx, dy):
    r = math.hypot(dx, dy)
    lx, ly = look(p)
    return (lx * dx + ly * dy) / r if r > 0 else 0.0


def to_point(p, x, y):
    return x - p[PART["cx"]], y - p[PART["cy"]]


def back_of(i, parts, piece):
    p = parts[i]
    best = None
    for j in piece:
        q = parts[j]
        if j == i or FLAG_SEAT in q[PART["flags"]] or FLAG_DECOR in q[PART["flags"]] or top(q) < top(p) + BACK_RISE:
            continue
        if math.hypot(*to_point(p, *nearest_on(q, p[PART["cx"]], p[PART["cy"]]))) > BACK_REACH:
            continue
        if best is None or top(q) > top(parts[best]):
            best = j
    return best


def check_section(section, tables):
    dec = seoul_rows.reader({k: tables[k] for k in ROW_KEYS if k in tables}).decoded()
    parts, metas = dec.get(KEY_PARTS, []), dec.get(KEY_META, [])
    names = {r[NAME["part"]] - 1: r[NAME["name"]] for r in dec.get(KEY_PART_NAMES, [])}
    pieces, places = collections.defaultdict(list), collections.defaultdict(list)
    for i, p in enumerate(parts):
        pieces[p[PART["meta"]]].append(i)
        if p[PART["meta"]]:
            places[metas[p[PART["meta"]] - 1][META["placement"]]].append(i)
    counters = [i for i, n in names.items() if n == COUNTER_NAME]
    counts = collections.Counter()
    for i, p in enumerate(parts):
        if FLAG_SEAT not in p[PART["flags"]]:
            continue
        meta = metas[p[PART["meta"]] - 1] if p[PART["meta"]] else ("", "", "", "")
        role = (meta[META["group"]], meta[META["component"]])
        where = "%s %s seat %d (%s) at (%.1f, %.1f, %.1f)" % (section, role[1], i + 1, meta[META["sourceId"]],
                                                            p[PART["cx"]], p[PART["cy"]], p[PART["cz"]])
        b = back_of(i, parts, pieces[p[PART["meta"]]]) if p[PART["meta"]] else None
        if b is not None:
            counts[(role[1], "back")] += 1
            dot = unit_dot(p, *to_point(p, *nearest_on(parts[b], p[PART["cx"]], p[PART["cy"]])))
            if dot > AWAY:
                fail("%s looks toward its back (%.2f)" % (where, dot))
            continue
        kind = ROLES.get(role)
        counts[(role[1], kind or "free")] += 1
        if kind == OUT:
            place = places[meta[META["placement"]]]
            cx = sum(parts[j][PART["cx"]] for j in place) / len(place)
            cy = sum(parts[j][PART["cy"]] for j in place) / len(place)
            dot = unit_dot(p, p[PART["cx"]] - cx, p[PART["cy"]] - cy)
            if dot <= OUTWARD:
                fail("%s looks in, not out (%.2f)" % (where, dot))
        elif kind == COUNTER:
            near = [to_point(p, *nearest_on(parts[j], p[PART["cx"]], p[PART["cy"]])) for j in counters]
            if not near:
                fail("%s has no %s in its section" % (where, COUNTER_NAME))
                continue
            dot = unit_dot(p, *min(near, key=lambda d: math.hypot(*d)))
            if dot < TOWARD:
                fail("%s doesn't face its counter (%.2f)" % (where, dot))
        elif role not in FREE:
            fail("%s has no back and no role in ROLES or FREE" % where)
    for (component, kind), n in sorted(counts.items()):
        print("%s %s: %d %s" % (section, component, n, kind))
    return sum(counts.values())


def main():
    plan = load_plan()
    seats = 0
    for section, tables in plan.items():
        if isinstance(tables, dict) and KEY_PARTS in tables:
            seats += check_section(section, tables)
    print("%d seats checked" % seats)
    if seats == 0:
        fail("no seat rows found in the plan")
    print("ALL PASS" if failures == 0 else "%d failures" % failures)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
