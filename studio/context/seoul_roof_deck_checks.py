"""The stadium roof deck's checks (b1's section `Roof`): seoul_roof_deck.checks, on the layout written through ctx's
rows. seoul_roof_deck's docstring is the deck's design and the checks' contract ("API", checks).
The suite: python3 studio/context/tests/seoul_roof_deck_test.py

API
    checks(ctx, tables, shell, dims) -> [(passed, message)]: seoul_roof_deck.checks (its docstring).
"""
from __future__ import annotations

import math
from typing import Any, Sequence

import seoul_roof_fin_holes as fin_holes
import seoul_roof_geom as geom
import seoul_roof_lattice as lattice
import seoul_roof_ribs as ribs
import seoul_roof_ribs_layout as rlay
import seoul_rows as rows
import seoul_stadium_checks as sc
from seoul_roof_deck_base import (
    BOARD_MIN, BOX_BOTTOM, BOX_CORNERS, COVER_CELL, COVER_STEP, COVER_TOL, INFO, LAYER_TOL, P2, PEN_TOL, WARN, Check,
    Deck, Vec, _add, _along, _dot, _dot2, _mul, _sub,
)
from seoul_roof_deck_lay import _member_rows, deck
from seoul_roof_deck_write import _chunk, _counts_line, _misfit_line, write


# --------------------------------------------------------------------------------------------- checks
def _owners(d: Deck) -> tuple[list[int], set[int]]:
    """Each part's board number in d.boards, and the misfit boards' numbers."""
    of = [k for k, b in enumerate(d.boards) for _ in b.parts]
    return of, {k for k, b in enumerate(d.boards) if b.misfit}


def _sum(vs: Sequence[Vec]) -> Vec:
    out = (0.0, 0.0, 0.0)
    for v in vs:
        out = _add(out, v)
    return out


def _check_layer(shell: geom.Shell, dims: Any, d: Deck, corners: list[list[Vec]]) -> list[Check]:
    of, misfit = _owners(d)
    bad, warn = [], []
    worst = 0.0
    for i, cs in enumerate(corners):
        pts = list(cs) + ([_mul(_sum([cs[x] for x in BOX_BOTTOM]), 1.0 / len(BOX_BOTTOM))]
                          if len(cs) == BOX_CORNERS else [])
        err = 0.0
        for c in pts:
            n = shell.normal(c[0], c[1])
            h = _dot(_sub(c, shell.point(c[0], c[1])), n)
            err = max(err, -h, h - dims.DECK_T)
        if err > LAYER_TOL:
            (warn if of[i] in misfit else bad).append((i + 1, round(err, 3), tuple(round(v, 1) for v in cs[0][:2])))
        worst = max(worst, err if of[i] not in misfit else 0.0)
    return [(len(bad) == 0, "every deck part's corners inside the deck layer (S to S + DECK_T) within LAYER_TOL "
             "(%d parts, worst past it %.4f outside misfits; %d over: %s)" % (len(corners), worst, len(bad), bad[:6])),
            (INFO, "%s deck layer: %d parts of misfit boards past it: %s; %s"
             % (WARN, len(warn), warn[:8], _misfit_line(d)))]


def _check_misfits(shell: geom.Shell, dims: Any, d: Deck) -> list[Check]:
    """The misfit boards within dims' accepted figure (brief 46 item 26)."""
    fig = dims.ACCEPT_MISFIT_BOARDS
    at = [shell.spring_distance(b.centre) for b in d.boards if b.misfit]
    return [(dims.accepted(at, fig), "misfit boards: %d (at most %d, within %g of a mouth spring: brief 46 item 26; the "
             "farthest %.1f)" % (len(at), fig.limit, fig.reach, max(at, default=0.0)))]


def _hash(polys: list[list[P2]]) -> dict[tuple[int, int], list[int]]:
    cells: dict[tuple[int, int], list[int]] = {}
    for i, poly in enumerate(polys):
        xs, ys = [p[0] for p in poly], [p[1] for p in poly]
        for cx in range(math.floor((min(xs) - COVER_TOL) / COVER_CELL), math.floor((max(xs) + COVER_TOL) / COVER_CELL)
                        + 1):
            for cy in range(math.floor((min(ys) - COVER_TOL) / COVER_CELL),
                            math.floor((max(ys) + COVER_TOL) / COVER_CELL) + 1):
                cells.setdefault((cx, cy), []).append(i)
    return cells


def _covered(p: P2, polys: list[list[P2]], cells: dict[tuple[int, int], list[int]], tol: float) -> bool:
    for i in cells.get((math.floor(p[0] / COVER_CELL), math.floor(p[1] / COVER_CELL)), []):
        if sc.point_distance(polys[i], p) <= tol if tol > 0 else geom.point_in_polygon(polys[i], p):
            return True
    return False


def _near(p: P2, polys: list[list[P2]], cells: dict[tuple[int, int], list[int]], within: float) -> list[int]:
    """The polygons within `within` of p among those hashed in p's cell and its neighbours."""
    cx, cy = math.floor(p[0] / COVER_CELL), math.floor(p[1] / COVER_CELL)
    near = {i for dx in (-1, 0, 1) for dy in (-1, 0, 1) for i in cells.get((cx + dx, cy + dy), [])}
    return [i for i in near if sc.point_distance(polys[i], p) <= within]


def _grid(pts: list[P2]) -> list[P2]:
    """The COVER_STEP grid's points inside the polygon."""
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    i0, j0 = math.floor(min(xs) / COVER_STEP), math.floor(min(ys) / COVER_STEP)
    i1, j1 = math.ceil(max(xs) / COVER_STEP), math.ceil(max(ys) / COVER_STEP)
    return [(i * COVER_STEP, j * COVER_STEP) for i in range(i0, i1 + 1) for j in range(j0, j1 + 1)
            if geom.point_in_polygon(pts, (i * COVER_STEP, j * COVER_STEP))]


def _seg_dist(a: P2, b: P2, p: P2) -> float:
    e = (b[0] - a[0], b[1] - a[1])
    ll = _dot2(e, e)
    u = 0.0 if ll < geom.EPS else max(0.0, min(1.0, _dot2((p[0] - a[0], p[1] - a[1]), e) / ll))
    return math.dist(p, _along(a, e, u))


def _seam_lines(shell: geom.Shell, dims: Any) -> list[tuple[P2, P2]]:
    """The first families' rib lines (plan), each run's seam over its rib."""
    return [(ln.a, ln.b) for firsts, _ in lattice.ribs(shell, dims.EDGE_SAMPLES) for ln in firsts]


def _spine_tops(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]]) -> list[tuple[P2, P2, float]]:
    """Each spine's line (plan) and half its width: the spine's top, which the boards beside it run up to."""
    return [(b.a, b.b, spines[b.key][0] / 2) for k in range(len(shell.seats))
            for b in lattice.lobe_bounds(shell, k, dims.EDGE_SAMPLES) if b.kind == geom.SPINE_KIND]


def _check_cover(shell: geom.Shell, dims: Any, d: Deck, corners: list[list[Vec]], lat: ribs.Lattice,
                 spines: Sequence[tuple[float, float]]) -> list[Check]:
    """Every point of the cover on the grid under a board, a rib's or a spine's top or within COVER_TOL of a board; a
    point left open within BOARD_MIN of a misfit board is S's crease's, and one on a seam's rib line where the lattice
    has no rib top is the lattice's: each listed by place."""
    of, misfit = _owners(d)
    seams = _seam_lines(shell, dims)
    feet = [[(q[0], q[1]) for q in sc.hull([(c[0], c[1]) for c in cs])] for cs in corners]
    tops = []
    for p in lat.parts:
        if p.component in (ribs.C_RIB, rlay.C_CAP):   # a cap is its piece's end, drawn back off a turn
            cs = rows.corners(ribs.part_row(p))
            tops.append([(q[0], q[1]) for q in sc.hull([(cs[x][0], cs[x][1]) for x in ribs.TOP_CORNERS])])
    fh, th = _hash(feet), _hash(tops)
    spine_tops = _spine_tops(shell, dims, spines)
    total, missed, creased, no_rib, opened = 0, [], [], [], 0
    for p in (q for poly in d.cover for q in _grid([v for v, _ in poly])):
        total += 1
        if (_covered(p, feet, fh, COVER_TOL) or _covered(p, tops, th, 0.0)
                or any(_seg_dist(a, b, p) <= half for a, b, half in spine_tops)):
            continue
        if fin_holes.left_open(d.fin_cut, p, COVER_TOL):
            opened += 1
            continue
        if any(of[i] in misfit for i in _near(p, feet, fh, BOARD_MIN)):
            creased.append(p)
        elif any(_seg_dist(a, b, p) <= dims.RIB_W / 2 for a, b in seams):
            no_rib.append(p)
        else:
            missed.append(p)
    return [(len(missed) == 0, "every point of the cover (a %g stud grid, %d points) under a deck board, a rib's or a "
             "spine's top or within COVER_TOL of a board, outside misfit boards (%d not: %s)"
             % (COVER_STEP, total, len(missed), missed[:10])),
            (INFO, "%s deck cover: %d points not covered within BOARD_MIN of misfit boards (%s); %d on a seam's rib "
             "line with no rib top over them (%s); %d left open round a kit tower's fin (seoul_roof_fin_holes)"
             % (WARN, len(creased), creased[:12], len(no_rib), no_rib[:12], opened))]


def _above(shell: geom.Shell, cs: Sequence[Vec]) -> float:
    """How far a part stands over S at most (along S's normal), at its corners and the midpoints between them (its
    faces' middles, where a flat top over a convex S stands highest)."""
    pts = list(cs) + [_mul(_add(a, b), 0.5) for i, a in enumerate(cs) for b in cs[i + 1:]]
    return max(_dot(_sub(c, shell.point(c[0], c[1])), shell.normal(c[0], c[1])) for c in pts)


def _check_volumes(shell: geom.Shell, d: Deck, prs: list[list[Any]], lat: ribs.Lattice,
                   members: list[list[Any]]) -> list[Check]:
    """Coplanar faces and interpenetration of the deck's parts; a meeting is the deck's unless its board is a misfit
    or the lattice part it meets stands over S (the deck line every member's top keeps to), each listed by place."""
    of, misfit = _owners(d)
    mine, ribs_n = len(prs), len(lat.parts)
    others = [ribs.part_row(p) for p in lat.parts] + members
    allp = list(prs) + others
    flat_all = [o for o in sc.coplanar(allp, rows.corners)["offenders"] if o[0] <= mine]
    flat = [o for o in flat_all if of[o[0] - 1] not in misfit and (o[1] > mine or of[o[1] - 1] not in misfit)]
    solid = [o for o in sc.solids(allp, rows.corners)["offenders"] if o[0] <= mine]
    hard, at_misfit, over_s = [], [], []
    for o in solid:
        where = tuple(round(v, 1) for v in d.parts[o[0] - 1].c[:2])
        if of[o[0] - 1] in misfit or (o[1] <= mine and of[o[1] - 1] in misfit):
            at_misfit.append((o, where))
        elif mine < o[1] <= mine + ribs_n and _above(shell, rows.corners(allp[o[1] - 1])) > LAYER_TOL:
            over_s.append((lat.parts[o[1] - mine - 1].component, round(o[2], 3), where))
        else:
            hard.append((o, where))
    return [(len(flat) == 0, "no coplanar overlap among the deck's %d parts or with the lattice's %d parts and the "
             "members' rows outside misfit boards (%s)" % (mine, len(others), flat[:6])),
            (len(hard) == 0, "no deck part into another, a lattice part under S or a member's row beyond %.3f "
             "outside misfit boards (%d: %s)" % (PEN_TOL, len(hard), hard[:6])),
            (INFO, "%s deck volumes: %d meetings and %d coplanar overlaps at misfit boards (%s)"
             % (WARN, len(at_misfit), len(flat_all) - len(flat), at_misfit[:8])),
            (INFO, "%s deck volumes: %d meetings with lattice parts standing over S (component, depth, deck part's "
             "plan point: %s)" % (WARN, len(over_s), over_s[:12]))]


def checks(ctx: Any, tables: Any, shell: geom.Shell, dims: Any) -> list[Check]:
    import seoul_roof as roof   # the facade, loaded before its modules
    curves = roof.spine_curves_of(roof.inputs(ctx))
    spines = ribs.sections(curves)
    d = deck(shell, dims, spines, curves)
    lat = ribs.lattice(shell, dims, spines)
    w = ctx.rows()
    chunk = _chunk()
    idx, models = write(w, d, chunk)
    prs = [w.part(i) for i in idx]
    corners = [rows.corners(r) for r in prs]
    by_kind: dict[str, int] = {}
    for p in d.parts:
        by_kind[p.component] = by_kind.get(p.component, 0) + 1
    return (_check_layer(shell, dims, d, corners) + _check_misfits(shell, dims, d) + _check_cover(shell, dims, d, corners, lat, spines)
            + _check_volumes(shell, d, prs, lat, _member_rows(shell, dims, curves))
            + [(all(w.parts_in(m) <= chunk for m in models), "every Deck model at most %d parts (%d models)"
                % (chunk, len(models))),
               (INFO, "roof deck: %d parts (%s); %s" % (len(d.parts), _counts_line(by_kind), _counts_line(d.counts)))])
