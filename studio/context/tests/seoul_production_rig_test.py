#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_rig.py on a mock rig (3 footings and columns, a collecting beam on
two of them, 1 radial truss, a primary hanger, the 3 rings, a few cross members and a PA hang, in plan studs), run
with and without the lit key (Tower white): one own part per archive member and one Meta per member, ring piece ends
meeting, each column built to its Top (a head block up to the beam's top flange where the beam stands on it, the cap
plate on that top unless its row's Cap is False: none on column 3, its envelope then to its Top), four Tower white
corner strips per column up to it and one under every ring piece (split round a mount hung across it, LIT_CLEAR
each side), neighbouring bands sharing their inner corners and Segments pieces per ring, chunks at or under
CHUNK_MAX and splitting under a small limit, the flags, a tilted member's ends and the base stiffeners' tall faces,
and the clearance envelopes (every footing, column, collecting beam and truss part inside one of its member's
envelopes, each envelope's faces reached), and the laser posts (post_rows: one box per post from its
foot to its Top in the structural finish, Meta role LASER_POST, in chunk CHUNK_LASER_POSTS; a top under its foot
refused).
Parts are read back through RowWriter.part and corners. Prints a FAIL line per failed check and one DONE line (with
the truss's lowest chord z), and exits nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_rig_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_rows as sr  # noqa: E402
import seoul_production_rig as rig  # noqa: E402

TOL = 1e-6
failures = []
P = sr.FINISH_PALETTE

FINISH = {rig.MATERIAL_CONCRETE: P + "Concrete", rig.MATERIAL_STEEL_LIGHT: P + "Stainless",
          rig.MATERIAL_STRUCTURAL: P + "Fin"}
LIT = sr.FINISH_KIT + "SeoulTowers.TowerWhite"  # s4's Kit.SeoulTowers.Finish.TowerWhite
COLUMN_STRIPS = 4  # Tower white strips per column, one per corner


def check(label, ok, detail=""):
    if not ok:
        failures.append(label)
        print("FAIL %s%s" % (label, ": " + detail if detail else ""))


def beam(i, a, b, w, h):
    return {"Id": i, "A": list(a), "B": list(b), "W": w, "H": h}


def box(i, c, s, yaw):
    return {"Id": i, "C": list(c), "S": list(s), "Yaw": yaw}


def mock_rig():
    """A small rig in the archive's proportions (studs: the archive's metres / 0.3), the truss along plan -x."""
    top, chord_lo, chord_hi = 121.7, 117.7, 129.7
    # columns 1 and 2 carry the collecting beam (a head block each), column 3 none and no cap plate (Cap False)
    columns = [box("rigging.portal_column.%03d" % k, (272, y, 58.3), (10.7, 10.7, 126.7), 0)
               for k, y in ((1, 0), (2, 100), (3, 200))]
    beams = [beam("rigging.portal_collecting_beam.001", (272, 0, top), (272, 100, top), 8.3, 9.3)]
    ends = [(b["Id"], tuple(b["A"]), tuple(b["B"]), b["W"], b["H"]) for b in beams]
    for k, c in enumerate(columns):
        c[rig.COLUMN_TOP] = rig.column_top((c["Id"], tuple(c["C"]), tuple(c["S"]), c["Yaw"]), ends)
        c[rig.COLUMN_CAP] = k < len(columns) - 1
    truss = {"Azimuth": 0,
             "Chords": [beam("rigging.radial_truss_chord.001", (270, 50, chord_lo), (93, 50, chord_lo), 2.8, 3.2),
                        beam("rigging.radial_truss_chord.002", (270, 50, chord_hi), (93, 50, chord_hi), 2.8, 3.2)],
             "Verticals": [beam("rigging.radial_truss_vertical.%03d" % (k + 1), (270 - 59 * k, 50, chord_lo),
                                (270 - 59 * k, 50, chord_hi), 0.8, 0.8) for k in range(4)],
             "Diagonals": [beam("rigging.radial_truss_diagonal.%03d" % (k + 1), (270 - 59 * k, 50, chord_lo),
                                (211 - 59 * k, 50, chord_hi), 0.6, 0.6) for k in range(3)]}
    rings = [{"Id": "rigging.%s_annulus.001" % role, "Role": role, "Material": mat, "Centre": [0, 0, 0],
              "InnerR": ri, "OuterR": ro, "ZMin": z0, "ZMax": z1, "Segments": n}
             for role, mat, ri, ro, z0, z1, n in (
                 ("production", rig.MATERIAL_STRUCTURAL, 87.5, 93.3, 105.0, 109.3, 48),
                 ("secondary", rig.MATERIAL_STEEL_LIGHT, 65.3, 68.0, 105.7, 107.8, 40),
                 ("tertiary", rig.MATERIAL_STEEL_LIGHT, 50.3, 52.3, 106.7, 108.5, 32))]
    cross = [beam("rigging.cross_member.%03d" % (k + 1), (67.3 * math.cos(t), 67.3 * math.sin(t), 107.3),
                  (90.3 * math.cos(t), 90.3 * math.sin(t), 107.3), 0.6, 0.7)
             for k, t in enumerate((0.0, 1.0, 2.0))]
    return {
        "Footings": [box("rigging.portal_footing.%03d" % k, (c["C"][0], c["C"][1], -19), (29.3, 29.3, 28.7), 0)
                     for k, c in enumerate(columns, 1)],
        "Columns": columns,
        "Beams": beams,
        "Trusses": [truss],
        "Hangers": [beam("rigging.primary_hanger.001", (93, 50, chord_lo), (93, 50, 109.0), 1.2, 1.2)],
        "Rings": rings,
        "CrossMembers": cross,
        "Pa": [{"Carrier": beam("rigging.central_pa_carrier.001", (66.7, 0, 106.3), (72.3, 0, 106.3), 1.0, 1.1),
                "Hanger": beam("rigging.central_pa_hanger.001", (72.3, 0, 106.3), (72.3, 0, 88.0), 0.4, 0.4),
                "Modules": []}],
    }


def archive_ids(r):
    ids = [row["Id"] for key in ("Footings", "Columns", "Beams", "Hangers", "Rings", "CrossMembers") for row in r[key]]
    for t in r["Trusses"]:
        ids += [row["Id"] for key in ("Chords", "Verticals", "Diagonals") for row in t[key]]
    for hang in r["Pa"]:
        ids += [hang["Carrier"]["Id"], hang["Hanger"]["Id"]]
    return ids


# A Parts row's columns, by name (rows.md); parts are read back through RowWriter.part(i).
COL = {c: i for i, c in enumerate(sr.COLUMNS[sr.KEY_PARTS])}


class Recorder(sr.RowWriter):
    """The writer, noting each Meta row's source id and each model's (name, parent, stream) as they are written."""

    def __init__(self):
        super().__init__()
        self.sources, self.models = {}, {}

    def meta(self, source_id, group, component, placement):
        index = super().meta(source_id, group, component, placement)
        self.sources[index] = source_id
        return index

    def model(self, name, parent=0, stream=sr.STREAM_ATOMIC, **kw):
        index = super().model(name, parent, stream, **kw)
        self.models[index] = (name, parent, stream)
        return index

    def parts(self):
        return [self.part(i) for i in range(1, self.count() + 1)]

    def source(self, part):
        return self.sources.get(self.part(part)[COL["meta"]])


def run(lit, clear=()):
    finish = dict(FINISH)
    if lit:
        finish[rig.FINISH_LIT] = LIT
    tables = {"Rig": mock_rig(), "Finish": finish}
    rs = Recorder()
    report = rig.rows(rs, tables)
    rig.underside_rows(rs, tables, report, list(clear))
    return rs, tables, report


MOUNT_S = 1.0  # a mock mount's side, studs: a cube hung under a ring piece's middle, its top on the underside


def check_underside_breaks():
    """A mount hung across a piece's underside line splits it in two, each run LIT_CLEAR clear of the mount; a mount
    as long as the piece takes its whole line; the other pieces keep one run each."""
    ring = mock_rig()["Rings"][2]
    pieces = rig.ring_pieces(ring)
    a, b = pieces[0]
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, ring["ZMin"] - MOUNT_S / 2)
    yaw = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    ref = sr.RowWriter()
    mount = ref.corners(ref.box(mid[0], mid[1], mid[2], MOUNT_S, MOUNT_S, MOUNT_S, yaw, finish=P + "Fin", model=0))
    _, runs = rig.underside_segments(ring, pieces, 0, [mount])
    check("a mount splits the line in two", len(runs) == 2, str(len(runs)))
    for c, length in runs:
        gap = math.dist(c[:2], mid[:2]) - length / 2 - MOUNT_S / 2
        check("each run clear of the mount by LIT_CLEAR", abs(gap - rig.LIT_CLEAR) <= TOL, "%.4f" % gap)
    check("the other pieces keep one run", all(len(rig.underside_segments(ring, pieces, k, [mount])[1]) == 1
                                               for k in range(1, len(pieces))))
    long_mount = ref.corners(ref.box(mid[0], mid[1], mid[2], math.dist(a, b), MOUNT_S, MOUNT_S, yaw,
                                     finish=P + "Fin", model=0))
    check("a mount the piece's length takes its whole line",
          rig.underside_segments(ring, pieces, 0, [long_mount])[1] == [])
    rs, tables, _ = run(lit=True, clear=[mount])
    fin = sr.FIELDS[sr.KEY_PARTS].index("finish")
    lines = [i for i in range(1, rs.count() + 1) if rs.part(i)[fin] == LIT and rs.source(i) == ring["Id"]]
    check("underside_rows writes the split line", len(lines) == ring["Segments"] + 1, str(len(lines)))
    check("underside lines are RING_LINE_W square",
          all(abs(rs.part(i)[COL[c]] - rig.RING_LINE_W) <= TOL for i in lines for c in ("sy", "sz")))


def check_free_runs():
    """free_runs: the stretches left between cuts, in order, the short ones dropped."""
    check("free_runs: no cut leaves the whole", rig.free_runs(-5, 5, [], 1) == [(-5, 5)])
    check("free_runs: cuts in any order", rig.free_runs(-5, 5, [(2, 3), (-3, -2)], 1) == [(-5, -3), (-2, 2), (3, 5)])
    check("free_runs: a short remnant dropped", rig.free_runs(-5, 5, [(-4.5, 0)], 1) == [(0, 5)])
    check("free_runs: overlapping cuts", rig.free_runs(-5, 5, [(-1, 1), (0, 2)], 1) == [(-5, -1), (2, 5)])
    check("free_runs: a cut past the end", rig.free_runs(-5, 5, [(4, 7)], 1) == [(-5, 4)])
    check("free_runs: all taken", rig.free_runs(-5, 5, [(-6, 6)], 1) == [])


def check_line_widths():
    """The underside lines take RING_LINE_W; the column strips and COLUMN_PROUD stay on LIT_W."""
    check("RING_LINE_W is three LIT_W", rig.RING_LINE_W == 3 * rig.LIT_W)
    check("LIT_W stays the column strips' width, under RING_LINE_W", rig.LIT_W < rig.RING_LINE_W)
    check("COLUMN_PROUD doesn't read the ring lines' width",
          rig.COLUMN_PROUD == max(rig.SPLICE_T + rig.SPLICE_BOLT_L, rig.LIT_W / 2, rig.CAP_OVERHANG))
    column = box("rigging.portal_column.001", (0, 0, 50), (10, 10, 100), 0)
    specs = rig.column_parts((column["Id"], tuple(column["C"]), tuple(column["S"]), 0), 100.0, P + "Fin", LIT, True)
    lit = [s[3] for s in specs if s[0] == rig.SPEC_PART and s[6] == LIT]
    check("column strips are LIT_W square", len(lit) == COLUMN_STRIPS and all(s[:2] == (rig.LIT_W, rig.LIT_W)
                                                                               for s in lit), repr(lit[:1]))


def check_members(rs, tables, report, tag):
    parts = rs.parts()
    ids = archive_ids(tables["Rig"])
    rings = {r["Id"]: r for r in tables["Rig"]["Rings"]}
    check(tag + " ids unique in the mock", len(set(ids)) == len(ids))
    plain = [i for i in ids if i not in rings]
    check(tag + " one own part per member", sorted(report["members"]) == sorted(plain),
          "%d of %d" % (len(report["members"]), len(plain)))
    for i, p in report["members"].items():
        check(tag + " member part carries its id " + i, rs.source(p) == i)
    check(tag + " one Meta per member", sorted(rs.sources.values()) == sorted(ids),
          "%d Meta rows, %d members" % (len(rs.sources), len(ids)))
    check(tag + " every part has a Meta", all(p[COL["meta"]] in rs.sources for p in parts))
    for rid, ring in rings.items():
        bands = report["rings"].get(rid, [])
        check(tag + " ring pieces = Segments " + rid, len(bands) == ring["Segments"], "%d" % len(bands))
        check(tag + " ring bands carry its id " + rid, all(rs.source(p) == rid for p in bands))
        want = tables["Finish"][ring["Material"]]
        check(tag + " ring bands wear its own material's finish " + rid,
              all(rs.part(p)[sr.FIELDS[sr.KEY_PARTS].index("finish")] == want for p in bands))


def check_rings(tables, report, tag):
    for ring in tables["Rig"]["Rings"]:
        pieces = report["pieces"][ring["Id"]]
        check(tag + " piece list = Segments " + ring["Id"], len(pieces) == ring["Segments"])
        worst = max(math.dist(pieces[k][1], pieces[(k + 1) % len(pieces)][0]) for k in range(len(pieces)))
        check(tag + " ring ends meet " + ring["Id"], worst <= rig.RING_JOIN_TOL, "worst %.3g" % worst)
        mid = (ring["InnerR"] + ring["OuterR"]) / 2
        far = max(abs(math.hypot(a[0] - ring["Centre"][0], a[1] - ring["Centre"][1]) - mid) for a, _ in pieces)
        check(tag + " ring corners on the mid radius " + ring["Id"], far <= TOL)


def check_bands_meet(rs, tables, report):
    """Neighbouring bands share their inner edge's two corners (top and bottom) at each polygon corner."""
    for ring in tables["Rig"]["Rings"]:
        bands = report["rings"][ring["Id"]]
        for k, p in enumerate(bands):
            here, there = rs.corners(p), rs.corners(bands[(k + 1) % len(bands)])
            shared = sum(1 for q in here if min(math.dist(q, r) for r in there) <= TOL)
            if shared != 2:
                check("bands meet at their inner corners " + ring["Id"], False, "piece %d shares %d" % (k + 1, shared))
                break


def check_chunks_and_flags(rs, report, tag):
    parts = rs.parts()
    counts = {}
    for p in parts:
        counts[p[COL["model"]]] = counts.get(p[COL["model"]], 0) + 1
    for model, name, n in report["chunks"]:
        check(tag + " chunk tally " + name, counts.get(model, 0) == n, "%d vs %d" % (counts.get(model, 0), n))
        check(tag + " chunk at most CHUNK_MAX " + name, n <= rig.CHUNK_MAX, str(n))
    models = rs.models
    frame = [i for i, m in models.items() if m[0] == rig.PLACEMENT and m[1] == 0]
    check(tag + " one Frame model", len(frame) == 1)
    check(tag + " chunks atomic under Frame",
          all(models[m][1] == frame[0] and models[m][2] == sr.STREAM_ATOMIC for m, _, _ in report["chunks"]))
    chunked = {m for m, _, _ in report["chunks"]}
    check(tag + " no part outside a chunk", all(p[COL["model"]] in chunked for p in parts))
    for p in parts:
        f = p[COL["flags"]]
        ok = f in (rig.FLAGS_STEEL, rig.FLAGS_LIT)   # both locked: everything in DalbitSeoul is
        if not ok:
            check(tag + " flags steel or lit", False, repr(f))
            break
    lit = [p for p in parts if sr.FLAG_DECOR in p[COL["flags"]]]
    return len(lit), parts


def check_geometry(rs, tables, report):
    """A tilted member's end faces sit at its ends; each base stiffener's tall face is against its column."""
    diag = tables["Rig"]["Trusses"][0]["Diagonals"][0]
    corners = rs.corners(report["members"][diag["Id"]])
    for end in (diag["A"], diag["B"]):
        near = sorted(corners, key=lambda q: math.dist(q, end))[:4]
        centre = tuple(sum(q[i] for q in near) / 4 for i in range(3))
        check("member end face at its end", math.dist(centre, end) <= TOL, "%s vs %s" % (centre, end))
    column = tables["Rig"]["Columns"][0]
    first = report["members"][column["Id"]]
    parts = rs.parts()
    wedges = [i + 1 for i, p in enumerate(parts)
              if p[COL["shape"]] == sr.SHAPE_WEDGE and p[COL["meta"]] == parts[first - 1][COL["meta"]]]
    check("eight stiffeners", len(wedges) == 8, str(len(wedges)))
    half = column["S"][0] / 2
    for w in wedges:
        cs = rs.corners(w)
        top = max(q[2] for q in cs)
        tall = [q for q in cs if abs(q[2] - top) <= TOL]
        reach = [max(abs(q[0] - column["C"][0]), abs(q[1] - column["C"][1])) for q in tall]
        check("stiffener tall face on the column", all(abs(r - half) <= TOL for r in reach), repr(reach))


def check_tower_white(rs, tables):
    """COLUMN_STRIPS Tower white strips on each column, full height, and one under every ring piece, each flagged
    decor and no shadow."""
    fin = sr.FIELDS[sr.KEY_PARTS].index("finish")
    white = [i for i in range(1, rs.count() + 1) if rs.part(i)[fin] == LIT]
    by_source = {}
    for i in white:
        by_source.setdefault(rs.source(i), []).append(i)
    for column in tables["Rig"]["Columns"]:
        mine = by_source.get(column["Id"], [])
        check("Tower white on every corner " + column["Id"], len(mine) == COLUMN_STRIPS, str(len(mine)))
        top = column[rig.COLUMN_TOP]
        check("Tower white to the column's built top " + column["Id"],
              all(abs(max(q[2] for q in rs.corners(i)) - top) <= TOL for i in mine))
    for ring in tables["Rig"]["Rings"]:
        mine = by_source.get(ring["Id"], [])
        check("Tower white under every ring piece " + ring["Id"], len(mine) == ring["Segments"], str(len(mine)))
    check("Tower white flags decor, no shadow and locked",
          all(rs.part(i)[COL["flags"]] == sr.FLAG_DECOR + sr.FLAG_NO_SHADOW + sr.FLAG_STRUCTURAL for i in white))


def check_heads(rs, tables, report):
    """A column a collecting beam's end stands on is built up to the beam's top flange by a head block in its own
    section from its shaft top, its cap plate on that top; a column with none keeps its cap on its own top."""
    r = tables["Rig"]
    beam = r["Beams"][0]
    flange_top = beam["A"][2] + beam["H"] / 2 + rig.FLANGE_T / 2
    for column in r["Columns"]:
        shaft_top = column["C"][2] + column["S"][2] / 2
        carries = any(math.hypot(e[0] - column["C"][0], e[1] - column["C"][1]) <= TOL for e in (beam["A"], beam["B"]))
        want = flange_top if carries else shaft_top
        check("built top " + column["Id"], abs(column[rig.COLUMN_TOP] - want) <= TOL,
              "%.3f vs %.3f" % (column[rig.COLUMN_TOP], want))
        meta = rs.part(report["members"][column["Id"]])[COL["meta"]]
        mine = [rs.corners(i) for i in range(1, rs.count() + 1) if rs.part(i)[COL["meta"]] == meta]
        heads = [cs for cs in mine if abs(min(q[2] for q in cs) - shaft_top) <= TOL
                 and abs(max(q[2] for q in cs) - want) <= TOL]
        check("a head block when it carries the beam " + column["Id"], len(heads) == (1 if carries else 0),
              str(len(heads)))
        caps = [cs for cs in mine if abs(min(q[2] for q in cs) - want) <= TOL
                and abs(max(q[2] for q in cs) - want - rig.CAP_T) <= TOL]
        want_caps = 1 if column[rig.COLUMN_CAP] else 0
        check("the cap plate on the built top (Cap %s) %s" % (column[rig.COLUMN_CAP], column["Id"]),
              len(caps) == want_caps, str(len(caps)))


def check_split():
    """With a small chunk limit, a group goes on in numbered chunks, each within the limit."""
    keep = rig.CHUNK_MAX
    rig.CHUNK_MAX = SPLIT_MAX
    try:
        rs, _, report = run(lit=True)
    finally:
        rig.CHUNK_MAX = keep
    names = [name for _, name, _ in report["chunks"]]
    check("split chunks named apart", len(set(names)) == len(names), repr(names))
    check("split chunks within the limit", all(n <= SPLIT_MAX for _, _, n in report["chunks"]))
    check("a group split into numbered chunks", rig.CHUNK_COLUMNS + rig.CHUNK_SEP + "2" in names, repr(names))


SPLIT_MAX = 100  # under one mock column pair's parts, over one column's


def faces_touched(e, corners):
    """How many of the envelope's six faces some corner reaches within TOL."""
    t = math.radians(e["Yaw"])
    local = []
    for q in corners:
        dx, dy = q[0] - e["C"][0], q[1] - e["C"][1]
        local.append((dx * math.cos(t) + dy * math.sin(t), -dx * math.sin(t) + dy * math.cos(t), q[2] - e["C"][2]))
    return sum(1 for i in range(3) for sgn in (-1, 1) if any(abs(sgn * p[i] - e["S"][i] / 2) <= TOL for p in local))


def check_envelopes(rs, tables, tag):
    """Every part written for a footing, column, collecting beam or truss member lies inside one of its member's
    envelopes, and every envelope's six faces are reached by its parts (no margin past the detail's)."""
    r = tables["Rig"]
    boxes = rig.envelopes(r)
    roles = [e["Role"] for e in boxes]
    want = {rig.ENVELOPE_FOOTING: len(r["Footings"]), rig.ENVELOPE_COLUMN: len(r["Columns"]),
            rig.ENVELOPE_COLUMN_FOOT: len(r["Columns"]), rig.ENVELOPE_BEAM: len(r["Beams"]),
            rig.ENVELOPE_TRUSS: len(r["Trusses"])}
    check(tag + " an envelope per footing, column, foot, beam and truss",
          all(roles.count(k) == n for k, n in want.items()) and len(roles) == sum(want.values()), repr(roles))
    members = rig.member_envelopes(r, boxes)
    inside, outside, reached = 0, [], {id(e): [] for e in boxes}
    for i in range(1, rs.count() + 1):
        mine = members.get(rs.source(i))
        if mine is None:
            continue
        corners = rs.corners(i)
        home = [e for e in mine if all(rig.envelope_contains(e, q, TOL) for q in corners)]
        if len(home) == 0:
            outside.append("%s part %d" % (rs.source(i), i))
        else:
            inside += 1
            for e in home:
                reached[id(e)] += corners
    check(tag + " every rig part inside its member's envelope", len(outside) == 0 and inside > 0,
          "%d inside, outside: %s" % (inside, ", ".join(outside[:5])))
    loose = ["%s %s %d" % (e["Role"], e["Id"], faces_touched(e, reached[id(e)])) for e in boxes
             if faces_touched(e, reached[id(e)]) != 6]
    check(tag + " every envelope's faces reached by its parts", len(loose) == 0, ", ".join(loose[:5]))
    check(tag + " envelopes leave the Rig table as it was", tables["Rig"] == mock_rig())


def check_posts():
    rs, tables, report = run(lit=False)
    posts = [dict(Id="house.production.%s.%03d" % (rig.LASER_POST, k), Position=(10.0 * k, 5.0, 2.0), Yaw=30.0 * k,
                  Top=12.0, Side=2.0) for k in (1, 2)]
    written = rig.post_rows(report, tables, posts)
    check("posts: one part per post", len(written) == len(posts), repr(written))
    fin = sr.FIELDS[sr.KEY_PARTS].index("finish")
    for post, i in zip(posts, written):
        z = [c[2] for c in rs.corners(i)]
        check("posts: %s from its foot to its Top" % post["Id"],
              abs(min(z) - post["Position"][2]) < TOL and abs(max(z) - post["Top"]) < TOL, repr((min(z), max(z))))
        check("posts: %s carries its id" % post["Id"], rs.source(i) == post["Id"])
        check("posts: %s in the structural finish" % post["Id"],
              rs.part(i)[fin] == tables["Finish"][rig.MATERIAL_STRUCTURAL])
    meta = rs.decoded()[sr.KEY_META]
    roles = {meta[rs.part(i)[COL["meta"]] - 1][2] for i in written}
    check("posts: Meta role LASER_POST", roles == {rig.LASER_POST}, repr(roles))
    chunk = {rs.models[rs.part(i)[COL["model"]]][0] for i in written}
    check("posts: in chunk CHUNK_LASER_POSTS", chunk == {rig.CHUNK_LASER_POSTS}, repr(chunk))
    check("posts: the chunk is listed", any(name == rig.CHUNK_LASER_POSTS for _, name, _ in report["chunks"]))
    low = [dict(posts[0], Top=posts[0]["Position"][2])]
    try:
        rig.post_rows(report, tables, low)
        refused = False
    except ValueError:
        refused = True
    check("posts: a top not over its foot is refused", refused)


def main():
    check_posts()
    check_free_runs()
    check_line_widths()
    rs, tables, report = run(lit=True)
    check_members(rs, tables, report, "lit")
    check_rings(tables, report, "lit")
    lit_count, parts = check_chunks_and_flags(rs, report, "lit")
    check("lit strips with the lit key", lit_count > 0)
    check_tower_white(rs, tables)
    check_geometry(rs, tables, report)
    check_heads(rs, tables, report)
    check_bands_meet(rs, tables, report)
    check_split()
    check_underside_breaks()
    check_envelopes(rs, tables, "lit")
    rs0, tables0, report0 = run(lit=False)
    check_members(rs0, tables0, report0, "unlit")
    dark_count, _ = check_chunks_and_flags(rs0, report0, "unlit")
    check_envelopes(rs0, tables0, "unlit")
    check("no lit strips without the lit key", dark_count == 0, str(dark_count))
    chords = tables["Rig"]["Trusses"][0]["Chords"]
    want = min(min(c["A"][2], c["B"][2]) for c in chords)
    check("lowest chord z", abs(report["lowestChordZ"] - want) <= TOL, str(report["lowestChordZ"]))
    print("DONE seoul_production_rig: %d failed; %d parts in %d chunks; truss lowest chord z %.3f (underside %.3f)" % (
        len(failures), len(parts), len(report["chunks"]), report["lowestChordZ"], report["lowestChordUnder"]))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
