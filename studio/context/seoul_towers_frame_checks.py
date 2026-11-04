#!/usr/bin/env python3
"""The towers' megaframes' checks (brief 42, s4): seoul_towers_frame.checks(ctx, tables) is `checks` here, as
seoul_towers_frame.py's header describes. Pure Python.

    checks(ctx, tables) -> [(passed, message)]
    _frame_parts(dec, key) -> (parts, model indices) of a tower's Frame chunks in a decoded table set
The suite: python3 studio/context/tests/seoul_towers_frame_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_frame_levels as FL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_frame_aperture import (  # noqa: E402
    aperture_boxes, sky_pod)
from seoul_towers_frame_geom import (  # noqa: E402
    _ends, _outside_by)
from seoul_towers_frame_needle import (  # noqa: E402
    point_heights)
from seoul_towers_frame_values import (  # noqa: E402
    APERTURE_TOL, C_CROWN, C_GIRDLE, C_LEG, C_MEMBER, C_NODE, C_RIDGE, C_SHOE, CHUNK_CAP, CHUNK_MARK, DOMAINS_KEY,
    FACADE_OUT, FRAME_CLEAR, FRAME_KEY, LINES_KEY, MAX_SIZE, MEMBER_KINDS, MEMBER_SAMPLES, NEEDLE, NEEDLE_TOP,
    NODE_TOL, POINT_H, RIDGE, RUN_ID, SIDE, SKY_GATE, SKY_STEM, STEEL, STRIP, TOP_TOL, VENUE_ID, VENUE_KEY, WHITE)


# ---------------------------------------------------------------------------------------------------- checks
def _col(name):
    return SR.COLUMNS[SR.KEY_PARTS].index(name)


def _frame_parts(dec, key):
    """(parts, model indices) of a tower's Frame chunks in a decoded table set (seoul_rows.reader(tables).decoded()),
    each part as {column: value} with its Meta's source id and component."""
    models = {i + 1 for i, m in enumerate(dec[SR.KEY_MODELS]) if m[0].startswith(key + CHUNK_MARK)}
    meta = dec[SR.KEY_META]
    cols = SR.COLUMNS[SR.KEY_PARTS]
    out = []
    for r in dec[SR.KEY_PARTS]:
        if r[_col("model")] in models:
            p = dict(zip(cols, r))
            m = meta[p["meta"] - 1] if p["meta"] > 0 else ("", "", "", "")
            p["source"], p["component"] = m[0], m[2]
            out.append(p)
    return out, models


def _node_points(parts):
    pts = []
    for p in parts:
        if p["shape"] == SR.SHAPE_CYL and p["component"] == C_NODE:
            pts.append(((p["cx"], p["cy"], p["cz"]), p["component"]))
        elif p["component"] == C_SHOE:
            pts.append(((p["cx"], p["cy"], p["cz"] + p["sz"] / 2), C_SHOE))
    return pts


def _on_crown(e, crowns):
    """Whether a point lies on a crown (a vertical cylinder): within its radius, from its foot to its top."""
    return any(math.hypot(e[0] - c["cx"], e[1] - c["cy"]) <= c["sy"] / 2
               and c["cz"] - c["sx"] / 2 - NODE_TOL <= e[2] <= c["cz"] + c["sx"] / 2 for c in crowns)


def _check_nodes(parts):
    """(ends off a node, collars shared by fewer than two members)."""
    nodes = _node_points(parts)
    grid = {}
    for i, (q, _) in enumerate(nodes):
        grid.setdefault(tuple(round(v) for v in q), []).append(i)
    crowns = [p for p in parts if p["component"] == C_CROWN]
    used = [0] * len(nodes)
    off = 0
    for p in parts:
        if p["finish"] != STEEL or p["component"] not in MEMBER_KINDS:
            continue
        for e in _ends([p[c] for c in SR.COLUMNS[SR.KEY_PARTS]]):
            cell = tuple(round(v) for v in e)
            near = [i for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1)
                    for i in grid.get((cell[0] + dx, cell[1] + dy, cell[2] + dz), [])
                    if TR.length(TR.sub(nodes[i][0], e)) <= NODE_TOL]
            if near:
                used[near[0]] += 1
            elif not _on_crown(e, crowns):
                off += 1
    lonely = sum(1 for (q, kind), n in zip(nodes, used) if kind == C_NODE and n < 2)
    return off, lonely


def _inner_points(p):
    """Sample points on the inner side of a member (its two inner long edges) or a collar (its inner end's square)."""
    x, y, z = TR.axes(p["yaw"], p["pitch"], p["roll"])
    c = (p["cx"], p["cy"], p["cz"])
    if p["shape"] == SR.SHAPE_CYL:
        r = min(p["sy"], p["sz"]) / 2
        base = TR.add(c, TR.scale(x, -p["sx"] / 2))
        return [TR.add(base, TR.add(TR.scale(y, a * r), TR.scale(z, b * r))) for a in SIDE for b in SIDE]
    out = []
    for side in SIDE:
        edge = TR.add(c, TR.add(TR.scale(y, -p["sz"] / 2), TR.scale(z, side * p["sy"] / 2)))
        for i in range(MEMBER_SAMPLES):
            out.append(TR.add(edge, TR.scale(x, p["sx"] * (i / (MEMBER_SAMPLES - 1) - 0.5))))
    return out


def _clearance(record, parts):
    """The least clearance of the megaframe's members and collars past the facade's outer line, within the loft."""
    worst = math.inf
    for p in parts:
        if p["component"] not in (C_MEMBER, C_GIRDLE, C_LEG, C_NODE) or p["finish"] != STEEL:
            continue
        for q in _inner_points(p):
            if 0 <= q[2] <= record["top"]:
                worst = min(worst, _outside_by(q, ST.envelope(record, q[2])) - FACADE_OUT)
    return worst


def _check_aperture(ctx, parts):
    worst, found = 0.0, 0
    for oid, role, c, s, yaw in aperture_boxes(ctx):
        for p in parts:
            if p["source"] == oid and p["component"] == role:
                found += 1
                d = [p["cx"] - c[0], p["cy"] - c[1], p["cz"] - c[2], p["sx"] - s[0], p["sy"] - s[1], p["sz"] - s[2]]
                turn = (p["yaw"] - yaw + 90) % 180 - 90
                worst = max([worst, abs(turn)] + [abs(v) for v in d])
    return found, worst


def _pod_hits(pod, parts):
    """Frame parts whose plan bounding box overlaps the pod's box by more than NODE_TOL on every axis."""
    hits = 0
    for p in parts:
        pts = SR.corners([p[col] for col in SR.COLUMNS[SR.KEY_PARTS]])
        over = [min(max(q[i] for q in pts), pod[hi]) - max(min(q[i] for q in pts), pod[lo])
                for i, lo, hi in ((0, "x0", "x1"), (1, "y0", "y1"), (2, "z0", "z1"))]
        if all(o > NODE_TOL for o in over):
            hits += 1
    return hits


def checks(ctx, tables):
    out = []
    frames = {f["key"]: f for f in tables.get(FRAME_KEY, [])}
    dec, total = SR.reader(tables).decoded(), 0
    archive = ST.archive_towers(ST.tower_records(ctx))
    for record in archive:
        key, f = record["key"], frames.get(record["key"])
        if f is None:
            out.append((False, "%s frame: no %s entry" % (key, FRAME_KEY)))
            continue
        parts, models = _frame_parts(dec, key)
        total += len(parts)
        members = sum(1 for p in parts if p["finish"] == STEEL and p["component"] in MEMBER_KINDS)
        out.append((members == f["members"] > 0 and len(parts) == f["parts"],
                    "%s frame: %d members (table %d), %d parts (table %d)" % (key, members, f["members"], len(parts),
                                                                             f["parts"])))
        big = sum(1 for p in parts if max(p["sx"], p["sy"], p["sz"]) > MAX_SIZE)
        longest = max(p["sx"] for p in parts if p["component"] in MEMBER_KINDS)
        out.append((big == 0, "%s frame: every part within %d (longest member %.1f; %d over)"
                    % (key, MAX_SIZE, longest, big)))
        off, lonely = _check_nodes(parts)
        out.append((off == 0 and lonely == 0, "%s frame: every member end on a node within %s (%d off), every "
                    "collar shared (%d alone)" % (key, NODE_TOL, off, lonely)))
        clear = _clearance(record, parts)
        out.append((clear >= FRAME_CLEAR - NODE_TOL, "%s frame: least clearance past the facade's outer line %.2f "
                    "(at least %s; offset %.2f)" % (key, clear, FRAME_CLEAR, f["offset"])))
        per = {}
        for p in parts:
            per[p["model"]] = per.get(p["model"], 0) + 1
        out.append((max(per.values()) <= CHUNK_CAP and len(models) == f["chunks"],
                    "%s frame: %d chunks, the largest %d parts (cap %d)" % (key, len(models), max(per.values()),
                                                                          CHUNK_CAP)))
        out += _tower_checks(ctx, record, f, parts)
        out.append((True, "%s frame: %d parts, %d members, %d nodes, %d legs (%d left out for the gallery or an "
                    "opening)" % (key, len(parts), f["members"], f["nodes"], f["legs"], f["legsLeft"])))
    out += _check_show(dec, tables, [r["key"] for r in archive]) if archive else []
    out.append((True, "frames: %d parts over the %d archive towers" % (total, len(archive))))
    return out


def _check_show(dec, tables, keys):
    """Every frame strip of towers keys is named once and on one ShowLines row; every frame domain's samples run
    1..sampleCount; ids unique. dec: the decoded rows; tables: the section's (design runs: seoul_towers_lines')."""
    domains = [d for d in tables.get(DOMAINS_KEY, []) if d["id"].startswith(tuple(RUN_ID % (k, "") for k in keys))]
    lines = tables.get(LINES_KEY, [])
    ids, count = [d["id"] for d in domains], {d["id"]: d["sampleCount"] for d in domains}
    models, fin, mod = set().union(*(_frame_parts(dec, k)[1] for k in keys)), _col("finish"), _col("model")
    strips = {i + 1 for i, r in enumerate(dec[SR.KEY_PARTS]) if r[fin] == WHITE and r[mod] in models}
    names = {}
    for part, name in dec[SR.KEY_PART_NAMES]:
        if part in strips:
            names.setdefault(part, []).append(name)
    seen = {}
    for row in lines:
        seen.setdefault(row["run"], set()).add(row["sample"])
    on_lines = [row["part"] for row in lines]
    gaps = [rid for rid in ids if seen.get(rid, set()) != set(range(1, count[rid] + 1))]
    unknown = sorted(set(seen) - set(count))
    all_names = [n for v in names.values() for n in v]
    out = [(len(ids) == len(set(ids)) and len(ids) > 0, "show lines: %d domains, ids unique" % len(ids)),
           (sorted(on_lines) == sorted(strips), "show lines: %d ShowLines rows for %d Tower white strips, one each"
            % (len(on_lines), len(strips))),
           (len(gaps) == 0 and len(unknown) == 0, "show lines: every domain's samples 1..sampleCount present (%d "
            "with gaps %s, %d runs without a domain %s)" % (len(gaps), gaps[:3], len(unknown), unknown[:3])),
           (len(names) == len(strips) and all(len(v) == 1 for v in names.values())
            and len(all_names) == len(set(all_names)), "show lines: every strip has one name, %d names unique"
            % len(set(all_names))),
           (tables.get(VENUE_KEY) == VENUE_ID, "show lines: venue %s" % tables.get(VENUE_KEY))]
    return out


def _tower_checks(ctx, record, f, parts):
    out = []
    if record["letter"] == NEEDLE:
        want = point_heights(record)[2]
        high = max(q[2] for p in parts for q in SR.corners([p[c] for c in SR.COLUMNS[SR.KEY_PARTS]]))
        out.append((abs(high - want) <= TOP_TOL and abs(f["top"] - want) <= TOP_TOL,
                    "%s top %.2f (NEEDLE_TOP %s; the point's apex %s over the loft's %.2f)"
                    % (record["key"], high, NEEDLE_TOP, POINT_H, record["top"])))
        glass, gap = _ridge_clearance(record, parts)
        out.append((glass >= 0 and gap > 0, "%s point: the ridges clear the glass by at least %.2f and each other "
                    "by %.2f where they end on the crown" % (record["key"], glass, gap)))
    elif record["letter"] == SKY_GATE:
        found, worst = _check_aperture(ctx, parts)
        out.append((found == len(ST.FRAME_IDS) and worst <= APERTURE_TOL,
                    "%s aperture frame: %d of %d archive boxes, off by at most %.3f (within %s)"
                    % (record["key"], found, len(ST.FRAME_IDS), worst, APERTURE_TOL)))
        pod = sky_pod(ctx, record["key"])
        if pod is None:
            out.append((False, "%s aperture slot: no %s.py, so no pod box to check" % (record["key"], SKY_STEM)))
        else:
            hits = _pod_hits(pod, parts)
            out.append((hits == 0, "%s aperture slot: %d frame parts in the sky pod's box (x %.2f to %.2f, y %.2f "
                        "to %.2f, z %.2f to %.2f)" % (record["key"], hits, pod["x0"], pod["x1"], pod["y0"], pod["y1"],
                                                      pod["z0"], pod["z1"])))
    return out


def _ridge_clearance(record, parts):
    """(the ridges' least clearance outside the point's glass below the crown, the least gap between neighbouring
    ridges with their strips at the crown's foot)."""
    apex_z, crown_z, _ = point_heights(record)
    top = record["top"]
    ring = FL.level_polygon(record, top)
    c = record["centre"]
    ridges = [p for p in parts if p["component"] == C_RIDGE and p["finish"] == STEEL]
    glass = math.inf
    for p in ridges:
        for q in _inner_points(p):
            if top <= q[2] <= crown_z:
                f = (q[2] - top) / (apex_z - top)
                poly = [(c[0] + (v[0] - c[0]) * (1 - f), c[1] + (v[1] - c[1]) * (1 - f)) for v in ring]
                glass = min(glass, _outside_by(q, poly))
    ends = sorted((_ends([p[col] for col in SR.COLUMNS[SR.KEY_PARTS]])[1] for p in ridges),
                  key=lambda e: math.atan2(e[1] - c[1], e[0] - c[0]))
    half = math.hypot(RIDGE[0] / 2 + STRIP / 2, RIDGE[1] / 2 + STRIP / 2)
    gap = min(math.hypot(a[0] - b[0], a[1] - b[1]) - 2 * half for a, b in zip(ends, ends[1:] + ends[:1]))
    return glass, gap
