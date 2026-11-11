#!/usr/bin/env python3
"""No gap where a Seoul tower meets the ground (brief 52 item 1): over each tower's published footprint
(seoul_towers.footprints, part FOOTPRINT_TOWER) and a FRINGE band round it, every cell of a CELL grid is walkable,
blocked or open, from every non-decor Parts row of the working tree's SeoulPlan sections (seoul_plan.SECTIONS), each
part's exact vertical extent over the cell's centre (box, wedge, cylinder, ball). Outside every Site.District plate cut
the district's ground plate is walkable (the plate covers all but the cuts).
- Grade: the lobby floor's top, the Towers Arrivals rows' z (one value for every tower).
- Walkable: a part's top within a stair riser (Plan.STAIR_RISER) of grade.
- Blocked: a part reaching more than a riser over grade with its bottom under a standing head (grade + Plan.AVATAR_H).
- Open: neither; a top lower than a riser under grade (the raft's top at a hull corner) is open, as is the void.
The below-street heads are left out: the Towers BelowHeads rows' stair, shaft and landing and the Arrivals rect.
A check fails for a tower when an open 4-connected component holds a FIT by FIT block of cells (an opening PLAYER_W wide,
Plan.PLAYER_W, the narrowest a player collides, at any alignment to the grid) and touches a walkable cell, and lists each
such component's area and extent. FRINGE is one PLAYER_W round the footprint. A self-test plants a gap (one Gust walk tile
and its bed dropped: the Stone tile at grade, at least a player wide each way, outside GUST's footprint and nearest its
edge, with a bed under it) and requires the check to report one.
Run from the repo root:
    python3 studio/context/tests/seoul_tower_feet_test.py
Prints PASS or FAIL per tower, then ALL PASS or the failure count; exits 1 on a failure.
"""
import collections
import json
import runpy
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

CONTEXT = Path(__file__).resolve().parent.parent
REPO = CONTEXT.parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_plan_diff as PD  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_site as SS  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_layout as TLY  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402

CELL = 0.5            # studs: the grid's cell
STEP = PLAN["CP"]["P"]["STAIR_RISER"]
HEAD = PLAN["CP"]["P"]["AVATAR_H"]
WIDTH = PLAN["CP"]["P"]["PLAYER_W"]   # studs: the narrowest a player collides; an opening this wide is a gap
FIT = int(WIDTH / CELL)   # cells: an opening WIDTH wide holds at least this many cell centres each way, at any alignment
FRINGE = WIDTH        # studs: the band round the footprint the grid covers, one player width
PLANT_TOWER = "GUST"  # the planted gap's tower (nameEn)
PLANT_FINISH = "P:Stone"   # the walk tiles' finish (seoul_landscape_base.path: Stone tiles on a Concrete bed)
PLANT_MIN_AREA = 1.0  # studs squared: the planted gap must report more than this
PLATE_CUTS = "PlateCuts"   # seoul_site's District key of the ground plate's cuts (rects {x0, y0, x1, y1})
RECT = ("x0", "y0", "x1", "y1")
HEADS = (DP.HEAD_STAIR, DP.HEAD_SHAFT, DP.HEAD_LANDING)
P = SR._P
NEIGHBOURS = ((1, 0), (-1, 0), (0, 1), (0, -1))
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


# ---------------------------------------------------------------------------------------------------- the plan
def load_plan():
    """The working tree's SeoulPlan pages, required by the luau CLI and printed as JSON (seoul_plan_diff's dump)."""
    if shutil.which("luau") is None:
        raise RuntimeError("seoul_tower_feet_test: the luau CLI isn't on PATH")
    pattern = PD.PAGE_GLOB.split(")", 1)[1]
    with tempfile.TemporaryDirectory() as folder:
        for page in REPO.glob(pattern):
            shutil.copy(page, folder)
        Path(folder, PD.DUMP_NAME).write_text(PD.PLAN_DUMP, encoding="utf-8")
        done = subprocess.run(("luau", PD.DUMP_NAME), cwd=folder, capture_output=True,
                              timeout=PD.SUBPROCESS_TIMEOUT_S)
    if done.returncode != 0:
        raise RuntimeError("seoul_tower_feet_test: luau: " + done.stderr.decode(errors="replace").strip())
    return json.loads(done.stdout)


def solid_rows(plan):
    """Every non-decor Parts row of the sections, decoded, with its plan bounding box (x0, y0, z0, x1, y1, z1)."""
    out = []
    for key, _ in PLAN["SECTIONS"]:
        tables = plan[key]
        encoded = {k: tables[k] for k in SR.COLUMNS if k in tables}
        encoded[SR.KEY_STRINGS] = tables[SR.KEY_STRINGS]
        for row in SR.reader(encoded).decoded()[SR.KEY_PARTS]:
            if SR.FLAG_DECOR in row[P["flags"]]:
                continue
            cs = SR.corners(row)
            out.append((row, tuple(min(c[k] for c in cs) for k in range(3)) + tuple(max(c[k] for c in cs)
                                                                                for k in range(3))))
    return out


# ---------------------------------------------------------------------------------------------------- a part's extent
def _axes(row):
    """The part's local X, Y, Z axes in plan coordinates (x, y, z up)."""
    centred = list(row)
    centred[P["cx"]] = centred[P["cy"]] = centred[P["cz"]] = 0.0
    return SR._plan_points(centred, [(1, 0, 0), (0, 1, 0), (0, 0, 1)])


class Span:
    """The z interval a vertical line at each grid point spends inside one part, as lo, hi arrays (nan off it)."""

    def __init__(self, shape):
        self.lo = np.full(shape, -np.inf)
        self.hi = np.full(shape, np.inf)
        self.ok = np.ones(shape, bool)

    def slab(self, a, b, half):
        """|a + t b| <= half."""
        if abs(b) < TLY.EPS:
            self.ok &= np.abs(a) <= half + TLY.EPS
            return
        t1, t2 = (-half - a) / b, (half - a) / b
        self.lo = np.maximum(self.lo, np.minimum(t1, t2))
        self.hi = np.minimum(self.hi, np.maximum(t1, t2))

    def side(self, a, b):
        """a + t b <= 0."""
        if abs(b) < TLY.EPS:
            self.ok &= a <= TLY.EPS
        elif b > 0:
            self.hi = np.minimum(self.hi, -a / b)
        else:
            self.lo = np.maximum(self.lo, -a / b)

    def round(self, pairs, r):
        """sum (a + t b)^2 <= r^2 over the pairs."""
        qa = sum(b * b for _, b in pairs)
        qb = sum(2 * a * b for a, b in pairs)
        qc = sum(a * a for a, _ in pairs) - r * r
        if qa < TLY.EPS:
            self.ok &= qc <= TLY.EPS
            return
        disc = qb * qb - 4 * qa * qc
        self.ok &= disc >= 0
        root = np.sqrt(np.maximum(disc, 0))
        self.lo = np.maximum(self.lo, (-qb - root) / (2 * qa))
        self.hi = np.minimum(self.hi, (-qb + root) / (2 * qa))


def extent(row, xs, ys):
    """(lo, hi) z of the part over each plan point (nan where the vertical line misses it), by its shape."""
    axes = _axes(row)
    cz = row[P["cz"]]
    dx, dy = xs - row[P["cx"]], ys - row[P["cy"]]
    a = [e[0] * dx + e[1] * dy for e in axes]
    b = [e[2] for e in axes]
    hx, hy, hz = row[P["sx"]] / 2, row[P["sz"]] / 2, row[P["sy"]] / 2
    span = Span(xs.shape)
    shape = row[P["shape"]]
    if shape in (SR.SHAPE_BOX, SR.SHAPE_WEDGE):
        for k, half in enumerate((hx, hy, hz)):
            span.slab(a[k], b[k], half)
        if shape == SR.SHAPE_WEDGE:
            span.side(a[1] * hz - a[2] * hy, b[1] * hz - b[2] * hy)
    elif shape == SR.SHAPE_CYL:
        span.slab(a[0], b[0], hx)
        span.round([(a[1], b[1]), (a[2], b[2])], min(hy, hz))
    elif shape == SR.SHAPE_BALL:
        span.round(list(zip(a, b)), hx)
    else:
        raise ValueError(f"seoul_tower_feet_test: part shape {shape} has no vertical extent here")
    hit = span.ok & (span.lo <= span.hi)
    return np.where(hit, span.lo + cz, np.nan), np.where(hit, span.hi + cz, np.nan)


# ---------------------------------------------------------------------------------------------------- the grid
def inside(xs, ys, poly):
    """Even-odd: the grid points inside a closed polygon."""
    out = np.zeros(xs.shape, bool)
    for k in range(len(poly)):
        (x1, y1), (x2, y2) = poly[k], poly[(k + 1) % len(poly)]
        if y1 == y2:
            continue
        out ^= ((y1 > ys) != (y2 > ys)) & (xs < x1 + (ys - y1) * (x2 - x1) / (y2 - y1))
    return out


def edge_distance(xs, ys, poly):
    """Each grid point's distance to a closed polygon's boundary."""
    best = np.full(xs.shape, np.inf)
    for k in range(len(poly)):
        (x1, y1), (x2, y2) = poly[k], poly[(k + 1) % len(poly)]
        vx, vy = x2 - x1, y2 - y1
        t = np.clip(((xs - x1) * vx + (ys - y1) * vy) / max(vx * vx + vy * vy, TLY.EPS), 0, 1)
        best = np.minimum(best, np.hypot(xs - (x1 + t * vx), ys - (y1 + t * vy)))
    return best


def near(xs, ys, poly, d):
    """The grid points within d of a closed polygon's boundary."""
    return edge_distance(xs, ys, poly) <= d


def rect_poly(r):
    return DP.rect_poly(tuple(r[k] for k in RECT))


def points(rows):
    return [(p["x"], p["y"]) for p in rows]


def ground(xs, ys, parts, grade, cuts, holes):
    """(walk, blocked, gap) over the 1D points xs, ys: the plate (walkable outside its cuts), then each part's extent."""
    walk = np.ones(xs.shape, bool)
    for r in cuts:
        walk &= ~((xs >= r["x0"]) & (xs <= r["x1"]) & (ys >= r["y0"]) & (ys <= r["y1"]))
    blocked = np.zeros(xs.shape, bool)
    lo, hi = (xs.min(), ys.min()), (xs.max(), ys.max())
    for row, box in parts:
        if box[3] < lo[0] or box[0] > hi[0] or box[4] < lo[1] or box[1] > hi[1] or box[2] >= grade + HEAD \
                or box[5] < grade - STEP:
            continue
        sel = np.nonzero((xs >= box[0]) & (xs <= box[3]) & (ys >= box[1]) & (ys <= box[4]))[0]
        if len(sel) == 0:
            continue
        z0, z1 = extent(row, xs[sel], ys[sel])
        hit = ~np.isnan(z1)
        top = np.where(hit, z1, -np.inf)
        walk[sel] |= hit & (np.abs(top - grade) <= STEP)
        blocked[sel] |= hit & (top > grade + STEP) & (np.where(hit, z0, np.inf) < grade + HEAD)
    kept = np.zeros(xs.shape, bool)
    for poly in holes:
        kept |= inside(xs, ys, poly)
    walk &= ~blocked
    return walk, blocked, ~walk & ~blocked & ~kept


def classify(foot, parts, grade, cuts, holes, cell=CELL, fringe=FRINGE):
    """(xs, ys, walk, gap) over the footprint and its fringe on a grid of cell, the 2D arrays; only the domain's cells
    are evaluated."""
    lo = np.min(foot, axis=0) - fringe
    hi = np.max(foot, axis=0) + fringe
    xs, ys = np.meshgrid(np.arange(lo[0] + cell / 2, hi[0], cell), np.arange(lo[1] + cell / 2, hi[1], cell))
    domain = inside(xs, ys, foot) | near(xs, ys, foot, fringe)
    walk, _, gap = ground(xs[domain], ys[domain], parts, grade, cuts, holes)
    walk2, gap2 = np.zeros(xs.shape, bool), np.zeros(xs.shape, bool)
    walk2[domain], gap2[domain] = walk, gap
    return xs, ys, walk2, gap2


def gaps(xs, ys, walk, gap):
    """The open components a player fits in that touch walkable ground: [(area, x0, x1, y0, y1)]."""
    fits = gap.copy()
    for di in range(FIT):
        for dj in range(FIT):
            shifted = np.zeros_like(gap)
            shifted[:gap.shape[0] - di, :gap.shape[1] - dj] = gap[di:, dj:]
            fits &= shifted
    label = np.zeros(gap.shape, np.int64)
    out = []
    rows, cols = gap.shape
    for start in zip(*np.nonzero(fits)):
        if label[start]:
            continue
        label[start] = len(out) + 1
        queue, cells, touches = collections.deque([start]), [], False
        while queue:
            i, j = queue.popleft()
            cells.append((i, j))
            for di, dj in NEIGHBOURS:
                a, b = i + di, j + dj
                if 0 <= a < rows and 0 <= b < cols:
                    touches |= bool(walk[a, b])
                    if gap[a, b] and not label[a, b]:
                        label[a, b] = label[start]
                        queue.append((a, b))
        ii, jj = np.array(cells).T
        out.append((touches, len(cells) * CELL * CELL, xs[ii, jj].min(), xs[ii, jj].max(), ys[ii, jj].min(),
                    ys[ii, jj].max()))
    return [o[1:] for o in out if o[0]]


def tower_setup(plan, report=False):
    """(feet, grade, cuts, holes): the tower footprints, the lobby grade, the plate cuts and the excluded openings."""
    objects, constants, _ = PLAN["load_archive"]()
    ctx = PLAN["Ctx"](objects, constants)
    feet = [(f["name"], np.array(f["points"])) for f in ST.footprints(ctx) if f["part"] == ST.FOOTPRINT_TOWER]
    towers = plan[{stem: key for key, stem in PLAN["SECTIONS"]}[Path(ST.__file__).stem]]
    arrivals, heads = towers[TLY.KEY_ARRIVALS], towers[DP.KEY_BELOW_HEADS]
    grades = {row["z"] for row in arrivals.values()}
    if report:
        check(len(grades) == 1, f"one grade for every tower's lobby floor (Arrivals z): {sorted(grades)}")
    grade = min(grades)
    holes = [rect_poly(r) for r in arrivals.values()]
    holes += [points(row[k]["poly"]) for row in heads.values() for k in HEADS]
    cuts = plan[PLAN["SITE_KEY"]][SS.DISTRICT_KEY][PLATE_CUTS]
    return feet, grade, cuts, holes


def tower_gaps(plan, parts, report=False):
    """{tower name: gaps} for the plan's tower feet, from the decoded solid rows."""
    feet, grade, cuts, holes = tower_setup(plan, report)
    return {name: gaps(*classify(foot, parts, grade, cuts, holes)) for name, foot in feet}


def beds_under(parts, tile):
    """The beds under a tile: each Concrete part whose footprint holds the tile's centre and whose top is no higher
    than the tile's bottom."""
    cx, cy = tile[0][P["cx"]], tile[0][P["cy"]]
    return [p for p in parts if p is not tile and str(p[0][P["finish"]]).endswith("Concrete")
            and p[1][0] <= cx <= p[1][3] and p[1][1] <= cy <= p[1][4] and p[1][5] <= tile[1][2] + TLY.EPS]


def plant(parts, foot, grade):
    """The rows without one Gust walk tile and the beds under it: the PLANT_FINISH tile with its top at grade (within
    a riser), at least a player wide each way, its centre outside the footprint, a bed under it, nearest the footprint's
    edge."""
    tiles = [p for p in parts if p[0][P["finish"]] == PLANT_FINISH and abs(p[1][5] - grade) <= STEP
             and min(p[0][P["sx"]], p[0][P["sz"]]) >= WIDTH]
    xs = np.array([p[0][P["cx"]] for p in tiles])
    ys = np.array([p[0][P["cy"]] for p in tiles])
    far = np.where(inside(xs, ys, foot), np.inf, edge_distance(xs, ys, foot))
    tile, beds = None, []
    for k in np.argsort(far, kind="stable"):
        if not np.isfinite(far[k]):
            break
        beds = beds_under(parts, tiles[k])
        if beds:
            tile = tiles[k]
            break
    check(tile is not None, f"a walk tile at {PLANT_TOWER}'s foot with a bed under it: "
          + ("none" if tile is None else f"({tile[0][P['cx']]:.3f}, {tile[0][P['cy']]:.3f}), {len(beds)} beds"))
    if tile is None:
        return parts
    return [p for p in parts if p is not tile and p not in beds]


def main():
    plan = load_plan()
    parts = solid_rows(plan)
    found = tower_gaps(plan, parts, True)
    for name, gap_list in found.items():
        check(len(gap_list) == 0, f"{name}: {len(gap_list)} gaps a player fits through at the tower's foot"
              + "".join("\n    area %.2f at x %.1f..%.1f y %.1f..%.1f" % g for g in gap_list))
    feet, grade, _, _ = tower_setup(plan)
    planted = tower_gaps(plan, plant(parts, dict(feet)[PLANT_TOWER], grade)).get(PLANT_TOWER, [])
    check(any(g[0] > PLANT_MIN_AREA for g in planted),
          f"self-test: the planted gap at {PLANT_TOWER} is reported (areas {[round(g[0], 2) for g in planted]})")
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
