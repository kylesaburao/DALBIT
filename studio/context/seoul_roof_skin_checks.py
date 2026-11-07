"""The stadium roof's skin module's checks (brief 42, answers 120, 122, 128, 130, 138; b1's section `Roof`):
seoul_roof_skin.checks runs them on the Roof section's tables, against seoul_roof_skin.layout's plan.
The suite: python3 studio/context/tests/seoul_roof_skin_test.py

API
    checks(ctx, tables, shell, dims) -> [(passed, message)]: the lines seoul_roof_skin's docstring lists (the parts
        match the layout, on S, the outline covered, no coplanar overlap or interpenetration, the raised tiles' count
        and spread, no two plates the joints gate reads as meeting unjoined, every strip laid, the chunks, the part
        count). Plates off S, part-in-part overlaps and wide head joints pass up to dims' accepted figures (brief 46
        item 26), each within its reach of a mouth spring.
    skin_rows(tables) -> the skin's decoded Parts rows, their kinds (their Meta's component) and parts per chunk.
    clashes(parts, start=0) -> [(i, j)]: the plates (SkinParts, in build order) the joints gate (Kit.Joint.audit, its
        bars, their families in record order and how two meet) reads as meeting but which don't join; layout halves
        one of each pair.
    off_s(shell, dims, parts) -> [i]: the Parts rows with a corner off S's band past ON_S_TOL.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Sequence

import seoul_roof_geom as geom
import seoul_rows as rows
import seoul_stadium_checks as sc
from seoul_below_luau import LuauValues
from seoul_roof_skin import (JOINT_ASPECT, KINDS, K_RAISED, NO_INDEX, SAG_MAX, SKIN_MODEL, STRUCTURAL_KINDS, Layout,
                             SkinPart, Vec, _add, _cross, _dot, _unit, chunk_cap, layout)

Point2 = geom.Point2

# --- the checks' values ----------------------------------------------------------------------------------------------
Check = tuple[bool, str]
INFO = True               # an information line always passes
COVER_STEP = 1.0          # the coverage check's sample spacing, studs
COVER_EDGE_TOL = 0.5      # samples this close to the outline are not counted: the tower edges and edge beams (the
                          # narrowest dims.TOWER_EDGE_W) close the roof under the skin's last half stud
COVER_HASH = 4.0          # the coverage check's footprint hash, studs
COVER_JOINT_TOL = 0.05    # a sample this close to a part counts as under it: a head joint's hairline (its widest
                          # opening, reported, at most twice this) is a seam, not an opening
ON_S_TOL = SAG_MAX        # a part's corners may sit this far off the skin's band (S strays half of it from a plate)
SPREAD_BAND = 48.0        # the raised tiles' spread is judged in radial bands this wide, per lobe
SPREAD_MIN_CELLS = 140    # a band with fewer whole cells than this (twenty times TILE_MOD) is too small to judge
SPREAD_TOL = 0.35         # a band's raised share stays within this fraction of one in TILE_MOD
COUNT_TOL = 0.1           # and the whole skin's within this fraction
HOLES_LISTED = 5          # offenders named per failing line
JOINT_SECTION = sc.kit_detail("JOINT_SECTION")   # the joints gate's family: sections matching within this share
JOINT_TOL = sc.kit_detail("JOINT_TOL")
CLASH_TOL = JOINT_TOL / 2   # the overlap the gate allows (JOINT_TOL), half kept for the written rows' rounding
JOINT_REACH = LuauValues().detail("JOINT_REACH")   # a bar's end pairs with its family's bars this near (Plan.INT_WALL)
UP_CORNER = 2             # a box's or wedge's corner whose step from corner 0 is its plate's up (seoul_rows.corners'
                          # order: a box's local +Y, a wedge's local +X, both its plate's normal)


class _Rows(NamedTuple):
    """The skin's rows in the Roof section's tables: the decoded Parts rows, their kinds (their Meta's component) and
    parts per chunk model."""
    parts: list[list[Any]]
    kinds: list[str]
    chunks: dict[str, int]


def skin_rows(tables: dict[str, Any]) -> _Rows:
    rd = rows.reader(tables)
    dec = rd.decoded()
    mf, pf = rows.FIELDS[rows.KEY_MODELS], rows.FIELDS[rows.KEY_PARTS]
    models = dec[rows.KEY_MODELS]
    name, parent, model, meta = mf.index("name"), mf.index("parent"), pf.index("model"), pf.index("meta")
    skin = {m + 1 for m, row in enumerate(models) if row[name] == SKIN_MODEL and row[parent] == 0}
    chunks = {m + 1: row[name] for m, row in enumerate(models) if row[parent] in skin}
    parts = [row for row in dec[rows.KEY_PARTS] if row[model] in chunks]
    per = {label: 0 for label in chunks.values()}
    for row in parts:
        per[chunks[row[model]]] += 1
    return _Rows(parts, [rd.meta(row[meta])["component"] for row in parts], per)


def _matches(lay: Layout, got: _Rows) -> list[Check]:
    want = [p.kind for p in lay.parts]
    counts = {k: (want.count(k), got.kinds.count(k)) for k in KINDS}
    ok = want == got.kinds
    return [(ok, "roof skin: the tables hold the layout's parts in order (%s)"
             % ", ".join("%s %d of %d" % (k, g, w_) for k, (w_, g) in counts.items()))]


def _springs(shell: geom.Shell) -> list[Point2]:
    return shell.mouth_springs()


def _where(shell: geom.Shell, pts: Sequence[Point2]) -> str:
    """How far the points lie from the nearest mouth spring (least, median, most) and from the root (least)."""
    if len(pts) == 0:
        return ""
    springs = _springs(shell)
    ds = sorted(min(math.dist(p, q) for q in springs) for p in pts)
    r = min(math.dist(p, shell.root) for p in pts)
    return "; %.1f, %.1f and %.1f studs from the nearest mouth spring, at least %.1f from the root" % (
        ds[0], ds[len(ds) // 2], ds[-1], r)


def _centre(row: Sequence[Any]) -> Point2:
    f = rows.FIELDS[rows.KEY_PARTS]
    return (row[f.index("cx")], row[f.index("cy")])


def _offsets(shell: geom.Shell, row: Sequence[Any]) -> list[float]:
    """Each corner's height over S, square to the part's own plate."""
    cs = rows.corners(row)
    nz = abs(_unit(_add(cs[UP_CORNER], cs[0], -1.0))[2])
    return [(p[2] - shell.height(p[0], p[1])) * nz for p in cs]


def off_s(shell: geom.Shell, d: Any, parts: Sequence[Sequence[Any]]) -> list[int]:
    """The parts (indices into Parts rows) with a corner off the band between the boards' line and skin_up, past
    ON_S_TOL (the crown, level at the root, left out)."""
    lo, hi = d.DECK_T - ON_S_TOL, d.skin_up() + ON_S_TOL
    shape = rows.FIELDS[rows.KEY_PARTS].index("shape")
    return [i for i, row in enumerate(parts) if row[shape] != rows.SHAPE_CYL
            and (min(_offsets(shell, row)) < lo or max(_offsets(shell, row)) > hi)]


def _on_s(shell: geom.Shell, d: Any, got: _Rows) -> list[Check]:
    """Every corner's height over S, square to the part's own plate, between the boards' line and the skin's top."""
    shape = rows.FIELDS[rows.KEY_PARTS].index("shape")
    offs = [o for row in got.parts if row[shape] != rows.SHAPE_CYL for o in _offsets(shell, row)]
    worst = (min(offs, default=math.inf), max(offs, default=-math.inf))
    bad = [_centre(got.parts[i]) for i in off_s(shell, d, got.parts)]
    fig = d.ACCEPT_SKIN_OFF_S
    return [(d.accepted([shell.spring_distance(p) for p in bad], fig),
             "roof skin on S: every part between %.2f and %.2f over S (the boards' line and skin_up, %g tolerance): %d off "
             "(at most %d, within %g of a mouth spring: brief 46 item 26), the least %.3f, the most %.3f%s"
             % (d.DECK_T, d.skin_up(), ON_S_TOL, len(bad), fig.limit, fig.reach, worst[0], worst[1], _where(shell, bad)))]


class _Cover:
    """The skin's plan footprints (each part's corners' hull; the crown its disc) hashed COVER_HASH apart; a point within
    COVER_JOINT_TOL of a hull is under it."""

    def __init__(self, got: _Rows):
        self.cells: dict[tuple[int, int], list[list[Point2]]] = {}
        self.discs: list[tuple[Point2, float]] = []
        shape, cx, cy, sy = (rows.FIELDS[rows.KEY_PARTS].index(f) for f in ("shape", "cx", "cy", "sy"))
        for row in got.parts:
            if row[shape] == rows.SHAPE_CYL:
                self.discs.append(((row[cx], row[cy]), row[sy] / 2))
                continue
            hull = sc.hull([(p[0], p[1]) for p in rows.corners(row)])
            xs, ys = [p[0] for p in hull], [p[1] for p in hull]
            for i in range(math.floor(min(xs) / COVER_HASH), math.floor(max(xs) / COVER_HASH) + 1):
                for j in range(math.floor(min(ys) / COVER_HASH), math.floor(max(ys) / COVER_HASH) + 1):
                    self.cells.setdefault((i, j), []).append(hull)

    def covered(self, p: Point2) -> bool:
        if any(math.dist(p, c) <= r for c, r in self.discs):
            return True
        for hull in self.cells.get((math.floor(p[0] / COVER_HASH), math.floor(p[1] / COVER_HASH)), []):
            n = len(hull)
            if all((hull[(k + 1) % n][0] - hull[k][0]) * (p[1] - hull[k][1])
                   - (hull[(k + 1) % n][1] - hull[k][1]) * (p[0] - hull[k][0])
                   >= -COVER_JOINT_TOL * math.dist(hull[k], hull[(k + 1) % n]) for k in range(n)):
                return True
        return False


def _coverage(shell: geom.Shell, d: Any, got: _Rows, lay: Layout) -> list[Check]:
    """Samples COVER_STEP apart over the outline (more than COVER_EDGE_TOL inside it), each under a part (within
    COVER_JOINT_TOL), and the head joints' opening at most twice that, or at most dims' accepted figure within its reach
    of a mouth spring (brief 46 item 26)."""
    cover = _Cover(got)
    outline = shell.outline(d.EDGE_SAMPLES)
    x0, x1 = min(p[0] for p in outline), max(p[0] for p in outline)
    y0, y1 = min(p[1] for p in outline), max(p[1] for p in outline)
    holes: list[Point2] = []
    n = 0
    for i in range(math.ceil((x1 - x0) / COVER_STEP)):
        for j in range(math.ceil((y1 - y0) / COVER_STEP)):
            p = (x0 + (i + 0.5) * COVER_STEP, y0 + (j + 0.5) * COVER_STEP)
            r = math.dist(p, shell.root)
            if r > shell.edge_radius(shell.bearing(p)) - COVER_EDGE_TOL:
                continue
            n += 1
            if not cover.covered(p):
                holes.append(p)
    where = ", ".join("(%.1f, %.1f)" % p for p in holes[:HOLES_LISTED])
    hairline = 2 * COVER_JOINT_TOL
    wide = [shell.spring_distance(p) for g, p in lay.joints if g > hairline]
    joints_ok = lay.joint_max <= d.ACCEPT_JOINT_MAX and all(r <= d.ACCEPT_JOINT_REACH for r in wide)
    return [(len(holes) == 0, "roof skin closes the outline: %d of %d samples %g apart uncovered (more than %g inside "
             "the outline, %g from a part)%s" % (len(holes), n, COVER_STEP, COVER_EDGE_TOL, COVER_JOINT_TOL,
                                                "" if where == "" else ": " + where)),
            (joints_ok, "roof skin head joints: the widest opens %.3f studs (at most %g; %d wider, at most %g within %g "
             "of a mouth spring: brief 46 item 26; the farthest %.1f)" % (lay.joint_max, hairline, len(wide),
                                                                          d.ACCEPT_JOINT_MAX, d.ACCEPT_JOINT_REACH,
                                                                          max(wide, default=0.0)))]


def _faces(shell: geom.Shell, d: Any, got: _Rows) -> list[Check]:
    flat = sc.coplanar(got.parts, rows.corners)
    deep = sc.solids(got.parts, rows.corners)
    at = [_centre(got.parts[i - 1]) for i, _, _ in deep["offenders"]]
    pairs = [max(shell.spring_distance(_centre(got.parts[i - 1])), shell.spring_distance(_centre(got.parts[j - 1])))
             for i, j, _ in deep["offenders"]]
    fig = d.ACCEPT_SKIN_OVERLAPS
    most = max([dd for _, _, dd in deep["offenders"]], default=0.0)
    return [(len(flat["offenders"]) == 0, "roof skin: no coplanar overlap among its %d parts (%d pairs, the first %s)"
             % (flat["checked"], len(flat["offenders"]), flat["offenders"][:HOLES_LISTED])),
            (d.accepted(pairs, fig), "roof skin: no part in another past %g studs (%d pairs, at most %d within %g of a "
             "mouth spring: brief 46 item 26; the deepest %.3f, the first %s%s)"
             % (sc.PENETRATION_TOL, len(deep["offenders"]), fig.limit, fig.reach, most,
                deep["offenders"][:HOLES_LISTED], _where(shell, at)))]


def _tiles(d: Any, lay: Layout, got: _Rows) -> list[Check]:
    """The raised tiles' share of the whole cells, overall and per lobe and SPREAD_BAND radial band."""
    share = 1.0 / d.TILE_MOD
    tiled = sum(c.tiled for c in lay.cells)
    whole = len(lay.cells)
    overall = tiled / whole if whole > 0 else 0.0
    bands: dict[tuple[int, int], list[int]] = {}
    for c in lay.cells:
        b = bands.setdefault((c.lobe, int(c.r // SPREAD_BAND)), [0, 0])
        b[0] += 1
        b[1] += c.tiled
    judged = {k: v[1] / v[0] for k, v in bands.items() if v[0] >= SPREAD_MIN_CELLS}
    off = sorted((abs(f - share) / share, k) for k, f in judged.items())
    worst = off[-1] if len(off) > 0 else (0.0, (NO_INDEX, NO_INDEX))
    return [(abs(overall - share) <= COUNT_TOL * share and got.kinds.count(K_RAISED) == tiled,
             "roof skin raised tiles: %d on %d whole cells (%.4f, one in %d is %.4f, within %g of it)"
             % (tiled, whole, overall, d.TILE_MOD, share, COUNT_TOL)),
            (len(judged) > 0 and worst[0] <= SPREAD_TOL,
             "roof skin raised tiles spread evenly: %d bands (lobe and %g radial studs) of at least %d cells, the "
             "farthest lobe %d band %d at %.0f%% off one in %d (at most %.0f%%)"
             % (len(judged), SPREAD_BAND, SPREAD_MIN_CELLS, worst[1][0], worst[1][1], 100 * worst[0], d.TILE_MOD,
                100 * SPREAD_TOL))]


class _Bar(NamedTuple):
    """A box the joints gate reads as a bar: its index, centre, axes, half sizes along them, the axes it runs along
    (run), its section's larger side (other) and thin side, and its strip."""
    index: int
    centre: Vec
    axes: tuple[Vec, Vec, Vec]
    half: tuple[float, float, float]
    run: int
    other: int
    thin: int
    strip: str
    family: int

    def along(self, d: Sequence[float]) -> float:
        return sum(abs(_dot(a, d)) * h for a, h in zip(self.axes, self.half))

    def end(self, s: float) -> Vec:
        return _add(self.centre, self.axes[self.run], s * self.half[self.run])

    def distance(self, p: Vec) -> float:
        q = _add(p, self.centre, -1.0)
        return math.sqrt(sum(max(0.0, abs(_dot(q, a)) - h) ** 2 for a, h in zip(self.axes, self.half)))


def _bars(parts: Sequence[SkinPart]) -> list[_Bar]:
    """The structural boxes the gate reads as bars, in build order, each in the gate's family: the first family whose
    founding bar's section matches its own within JOINT_SECTION (as Kit.Joint.audit files them, in record order)."""
    out: list[_Bar] = []
    founders: list[tuple[float, float]] = []
    for i, p in enumerate(parts):
        if p.shape != rows.SHAPE_BOX or p.kind not in STRUCTURAL_KINDS:
            continue
        half = (p.size[0] / 2, p.size[2] / 2, p.size[1] / 2)     # along local X, Y (up) and Z
        order = sorted(range(3), key=lambda a: -half[a])
        if half[order[0]] < JOINT_ASPECT * half[order[1]]:
            continue
        sec = (half[order[1]], half[order[2]])
        fam = next((f for f, g in enumerate(founders)
                    if all(abs(a - b) <= JOINT_SECTION * max(a, b) for a, b in zip(sec, g))), len(founders))
        if fam == len(founders):
            founders.append(sec)
        out.append(_Bar(i, p.centre, (p.x_axis, p.y_axis, _cross(p.x_axis, p.y_axis)), half, order[0], order[1],
                        order[2], p.strip, fam))
    return out


def _parallel(m: _Bar, n: _Bar) -> bool:
    """The gate's straight-on snap: the two turn apart less than their half-width across the turn reads."""
    a, b = m.axes[m.run], n.axes[n.run]
    cr = _cross(a, b)
    sn = math.sqrt(_dot(cr, cr))
    if sn == 0:
        return True
    k = _unit(cr)
    wide = max(m.along(_cross(k, a)), n.along(_cross(k, b)))
    return wide * sn <= JOINT_TOL * (1 + abs(_dot(a, b)))


def _apart(m: _Bar, e: Vec, n: _Bar) -> bool:
    """Two parallel bars clear of each other across m's thin side or its other side, read from m's end e (the gate
    takes each bar's whole box along m's axes): they may touch, overlapping at most CLASH_TOL."""
    q = _add(e, n.centre, -1.0)
    q = _add(q, n.axes[n.run], -_dot(q, n.axes[n.run]))
    return any(m.half[ax] + n.along(m.axes[ax]) - abs(_dot(q, m.axes[ax])) <= CLASH_TOL for ax in (m.thin, m.other))


def _turned(m: _Bar, n: _Bar) -> tuple[float, float, float, float]:
    """Two bars turned apart: their depths along the turn's axis, the skew between their centre lines and where along
    m's line (from its centre) they pass closest."""
    a, b = m.axes[m.run], n.axes[n.run]
    k = _unit(_cross(a, b))
    w = _add(m.centre, n.centre, -1.0)
    c, da, db = _dot(a, b), _dot(a, w), _dot(b, w)
    den = 1 - c * c
    t, r = (c * db - da) / den, (db - c * da) / den
    return m.along(k), n.along(k), math.dist(_add(m.centre, a, t), _add(n.centre, b, r)), t


def _meets(m: _Bar, e: Vec, n: _Bar) -> bool:
    """Whether the gate reads m's end e as meeting n (not clear of it: side by side, or along the turn)."""
    if _parallel(m, n):
        return not _apart(m, e, n)
    dm, dn, skew, _ = _turned(m, n)
    return dm + dn - skew > CLASH_TOL


def _corner(m: _Bar, s: float, n: _Bar, joined: bool) -> bool:
    """Whether the gate reads m's end s and n, turned apart, as a corner or a T: like depths along the turn, their
    lines crossing on that end's side within JOINT_REACH of it, and not clear of each other along the turn unless the
    end already meets a bar in line with it."""
    dm, dn, skew, t = _turned(m, n)
    if abs(dm - dn) > JOINT_SECTION * max(dm, dn) or s * t <= 0:
        return False
    if joined and dm + dn - skew <= CLASH_TOL:
        return False
    return abs(m.half[m.run] - s * t) <= JOINT_REACH


def clashes(parts: Sequence[SkinPart], start: int = 0) -> list[tuple[int, int]]:
    """The pairs of plates (indices into parts, one at least start) the joints gate reads as meeting but which don't
    join: bars of one family within JOINT_REACH of an end, on two strips side by side and not clear of each other or
    turned across each other (a corner), or of one strip turned too far for a straight-on joint (a crease in S). The
    gate reads each bar's whole box, so plates that turn apart along their length read as meeting; layout halves one
    of each pair, so it reads as a tile."""
    bars = _bars(parts)
    if len(bars) == 0:
        return []
    cell = 2 * max(b.half[b.run] for b in bars) + JOINT_REACH
    grid: dict[tuple[int, int], list[_Bar]] = {}
    for b in bars:
        grid.setdefault((math.floor(b.centre[0] / cell), math.floor(b.centre[1] / cell)), []).append(b)
    out = set()
    for m in bars:
        if m.index < start:
            continue
        gx, gy = math.floor(m.centre[0] / cell), math.floor(m.centre[1] / cell)
        near = [n for i in (-1, 0, 1) for j in (-1, 0, 1) for n in grid.get((gx + i, gy + j), [])
                if n.index != m.index and n.family == m.family]
        for s in (-1.0, 1.0):
            e = m.end(s)
            partners = [n for n in near if n.distance(e) <= JOINT_REACH]
            joined = any(_meets(m, e, n) for n in partners)
            for n in partners:
                if n.strip == m.strip:
                    bad = not _parallel(m, n)
                elif _parallel(m, n):
                    bad = not _apart(m, e, n)
                else:
                    bad = _corner(m, s, n, joined)
                if bad:
                    out.add((min(m.index, n.index), max(m.index, n.index)))
    return sorted(out)


def _clash_lines(lay: Layout) -> list[Check]:
    found = clashes(lay.parts)
    return [(len(found) == 0, "roof skin: no two plates the joints gate reads as meeting unjoined (%d pairs, the "
             "first %s)" % (len(found), found[:HOLES_LISTED]))]


def checks(ctx: Any, tables: Any, shell: Any, dims: Any) -> list:
    got = skin_rows(tables)
    if len(got.parts) == 0:
        return [(False, "roof skin: no %s parts in the Roof tables" % SKIN_MODEL)]
    lay = layout(shell, dims)
    cap = chunk_cap()
    big = max(got.chunks.values())
    counts = ", ".join("%d %s" % (got.kinds.count(k), k) for k in KINDS)
    return (_matches(lay, got) + _on_s(shell, dims, got) + _coverage(shell, dims, got, lay) + _faces(shell, dims, got)
            + _tiles(dims, lay, got) + _clash_lines(lay)
            + [(len(lay.dropped) == 0, "roof skin: every strip stretch laid (%d left: %s)"
                % (len(lay.dropped), "; ".join(lay.dropped[:HOLES_LISTED]))),
               (big <= cap, "roof skin: %d chunk models, the largest %d parts (at most %d)" % (len(got.chunks), big, cap)),
               (INFO, "roof skin parts: %d (%s)" % (len(got.parts), counts))])
