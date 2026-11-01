"""NPC approach survey (offline, plan geometry only).

For every seat group render_plan.py registers, is it reached from its floor's arrival point at the NPC agent
widths, and is the stair route wide enough? Reuses render_plan's obstacles, targets and walk rule: a point on the
WALK_STEP grid is walkable at a width when its exact distance to every obstacle is at least half that width, and a
target is reached when one of the grid points round it is in the flood from the arrival point.

    python3 plans/npc_approaches.py                    # this checkout's plans/render_plan.py
    python3 plans/npc_approaches.py --plan PATH        # another render_plan.py (e.g. a branch's, saved to a file)

The navmesh truth (PathfindingService in Play) is a separate, later check; this is the plan's geometry.
"""
import argparse
import heapq
import importlib.util
import math
import sys
from pathlib import Path

NPC_WIDTH = 4                               # customers and staff: AgentRadius 2
UMBRA_NPC_WIDTH = 3                         # UMBRA's seat groups: AgentRadius 1.5 (README §4, U10)
STAIR_NAVMESH_WIDTH = 10                    # the cross-floor stair route passes the navmesh at radius <= 5 (G1)


def load_plan(path):
    """Import a render_plan.py from a path and run its build() once, with target() wrapped so every registered
    target carries the caller's locals (for grouping). build() writes nothing and prints nothing."""
    spec = importlib.util.spec_from_file_location("render_plan_survey", path)
    r = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(r)
    ctx = []                                # per target, parallel to r.TARGETS: (caller function, caller locals)
    plain = r.target

    def target(level, name, pts, width=r.CLEAR_AISLE):
        f = sys._getframe(1)
        ctx.append((f.f_code.co_name, dict(f.f_locals)))
        plain(level, name, pts, width)

    r.target = target
    r.build()
    assert len(ctx) == len(r.TARGETS)
    return r, ctx


# ---------------------------------------------------------------- seat groups
# Seat-group target names and the caller locals that identify one group. Names emitted by table() are grouped by
# the table's centre automatically; names not listed here are reported as other targets (doors, rooms, staff).
GROUP_LOCALS = {
    "standing table": ("sx", "sy"),
    "lounge group": ("ty",),
    "cabana": ("cy",),
    "garden lounge (south)": (),
    "garden lounge (north)": (),
    "club high-top stool": ("x", "y"),
    "club standing top": ("x", "y"),
    "club banquette": ("x0", "y0"),
    "club lounge sofa group": ("g",),
    "VIP rail stools": ("t",),
    "club VIP booth": ("x0",),
    "service bar": (),
    "speakeasy bar": (),
    "speakeasy cluster seat": ("k",),
    "speakeasy banquette": ("x0", "y0"),
    "speakeasy booth": ("x0",),
    "floor-seating cushion": (),
    "communal counter (south side)": (),
    "communal counter (north side)": (),
    "glass bar (inside, at the stools)": (),
    "bar lounge seat": ("tx", "ty"),
    "nook reading chairs": (),
    "nook bench": (),
    "waiting lounge": (),                   # the names below are from the 5c3 layout (not on main yet)
    "lawn game table": ("gx", "gy"),
    "dining booth": ("cx", "cy"),
    "window ledge": ("box",),
    "floor cushions": ("box",),
    "lobby bench": ("r",),
}
GROUP_ALIAS = {"communal counter (south side)": "communal counter", "communal counter (north side)": "communal counter",
               "glass bar (inside, at the stools)": "glass bar stools"}
PER_SEAT = {"club high-top stool", "speakeasy cluster seat", "floor-seating cushion", "bar lounge seat",
            "club banquette", "speakeasy banquette"}   # one target per seat (banquettes: per cocktail table)


def zone(r, level, x, y):
    if level == "main":
        return "HWA main" if x < r.INT_X else ("portal" if x < r.PORTAL_X1 else "east wing")
    if x < r.INT_X:
        return "HWA lower"
    return "UMBRA" if y < r.PARTITION_Y else "ECLIPSE"


def seat_groups(r, ctx):
    """[(level, group name, key, [target indices], seats or None)] in registration order, and the other targets."""
    groups, order, other = {}, [], []
    for i, ((level, name, pts, width), (fn, loc)) in enumerate(zip(r.TARGETS, ctx)):
        if fn == "table":
            key = (level, name, round(loc["cx"], 2), round(loc["cy"], 2))
            per = loc["k"].get("seats", 6) // 2
        elif name in GROUP_LOCALS:
            names = GROUP_LOCALS[name]
            if not all(n in loc for n in names):
                key = (level, name, "#", i)
            else:
                key = (level, GROUP_ALIAS.get(name, name)) + tuple(repr(loc[n]) for n in names)
            per = 1 if name in PER_SEAT else None
        else:
            other.append(i)
            continue
        if key not in groups:
            groups[key] = [level, key[1], [], 0]
            order.append(key)
        g = groups[key]
        g[2].append(i)
        g[3] = None if (per is None or g[3] is None) else g[3] + per
    return [groups[k] for k in order], other


# ---------------------------------------------------------------- walk grid (render_plan.walk_report's rule)
class Floor:
    def __init__(self, r, level, start, cap):
        self.r, self.level, self.start = r, level, start
        self.step = r.WALK_STEP
        self.n = int(r.PLATE / self.step)
        rects, circles, sectors = r.walk_obstacles(level)
        kept = [o for o in r.OBST if o[0] == level and o[2] not in ("room", "raised")]
        n_perim = len(rects) - 2 - len(kept)   # rects: the perimeter, the cross's two arms, then the kept OBST
        names = ["perimeter wall/glass"] * n_perim + ["cross column"] * 2 + [o[1] for o in kept]
        cnames = [f"column ({x:g}, {y:g})" for (x, y) in r.COLS]
        cnames += ["club column ring"] * (len(circles) - len(cnames))
        snames = [s[1] for s in r.SECTORS if s[0] == level and s[2] not in ("room", "raised")]   # parallel to sectors
        assert len(snames) == len(sectors), "walk_obstacles' sector filter changed: update snames"
        self.cap = cap                      # clearances are capped here (render_plan: half the largest target width)
        bucket = self.bucket = 8
        P = r.PLATE
        grid = {}
        for k, (x0, y0, x1, y1) in enumerate(rects):
            for i in range(max(0, int((x0 - cap) // bucket)), min(P // bucket, int((x1 + cap) // bucket)) + 1):
                for j in range(max(0, int((y0 - cap) // bucket)), min(P // bucket, int((y1 + cap) // bucket)) + 1):
                    grid.setdefault((i, j), ([], [], []))[0].append(((x0, y0, x1, y1), names[k]))
        for k, (x, y, rr) in enumerate(circles):
            for i in range(int((x - rr - cap) // bucket), int((x + rr + cap) // bucket) + 1):
                for j in range(int((y - rr - cap) // bucket), int((y + rr + cap) // bucket) + 1):
                    grid.setdefault((i, j), ([], [], []))[1].append(((x, y, rr), cnames[k]))
        for k, sec in enumerate(sectors):
            x, y, rr = sec[0], sec[1], sec[3]
            for i in range(int((x - rr - cap) // bucket), int((x + rr + cap) // bucket) + 1):
                for j in range(int((y - rr - cap) // bucket), int((y + rr + cap) // bucket) + 1):
                    grid.setdefault((i, j), ([], [], []))[2].append((sec, snames[k]))
        self.grid, self.cache = grid, {}

    def dists(self, x, y):
        rs, cs, ss = self.grid.get((int(x // self.bucket), int(y // self.bucket)), ((), (), ()))
        out = []
        for (x0, y0, x1, y1), nm in rs:
            dx, dy = max(x0 - x, 0, x - x1), max(y0 - y, 0, y - y1)
            out.append((math.hypot(dx, dy), nm, (x0, y0, x1, y1)))
        for (cx, cy, rr), nm in cs:
            out.append((max(0.0, math.hypot(x - cx, y - cy) - rr), nm, (cx, cy, rr)))
        for sec, nm in ss:
            out.append((self.r.sector_dist(x, y, sec), nm, sec))
        return out

    def clearance(self, i, j):
        c = self.cache.get((i, j))
        if c is None:
            c = min([self.cap] + [d for d, _, _ in self.dists(i * self.step, j * self.step)])
            self.cache[(i, j)] = c
        return c

    def snap(self, pt):
        return round(pt[0] / self.step), round(pt[1] / self.step)

    def flood(self, width):
        """render_plan.walk_report's flood, verbatim in rule."""
        need = width / 2 - 1e-6
        s0 = self.snap(self.start)
        seen = {s0} if self.clearance(*s0) >= need else set()
        stack = list(seen)
        n = self.n
        while stack:
            i, j = stack.pop()
            for ii, jj in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                if 0 <= ii <= n and 0 <= jj <= n and (ii, jj) not in seen and self.clearance(ii, jj) >= need:
                    seen.add((ii, jj))
                    stack.append((ii, jj))
        return seen

    def widest(self):
        """Max-bottleneck search from the start over the same grid and 4-neighbours: for each point, the largest
        clearance c such that a path of points all with clearance >= c reaches it, and the point where that path is
        narrowest. A point is in flood(w) exactly when its bottleneck >= w/2 - 1e-6."""
        s0 = self.snap(self.start)
        n = self.n
        best = {s0: self.clearance(*s0)}
        where = {s0: s0}
        heap = [(-best[s0], s0)]
        while heap:
            nb, p = heapq.heappop(heap)
            b = -nb
            if b < best.get(p, -1):
                continue
            i, j = p
            for q in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                if 0 <= q[0] <= n and 0 <= q[1] <= n:
                    c = self.clearance(*q)
                    cand = min(b, c)
                    if cand > best.get(q, -1):
                        best[q] = cand
                        where[q] = where[p] if b <= c else q
                        heapq.heappush(heap, (-cand, q))
        self.best, self.where = best, where

    def around(self, pt, rho=0.0):
        """The grid points round pt that count as reaching it: render_plan's floor/ceil corners; with rho > 0 also
        every grid point within rho of a corner (a target pushed rho further out, see target_width_shift)."""
        fi, fj = pt[0] / self.step, pt[1] / self.step
        corners = {(ii, jj) for ii in {math.floor(fi), math.ceil(fi)} for jj in {math.floor(fj), math.ceil(fj)}}
        if rho <= 0:
            return corners
        k = int(math.ceil(rho / self.step))
        out = set()
        for (ci, cj) in corners:
            for di in range(-k, k + 1):
                for dj in range(-k, k + 1):
                    if math.hypot(di, dj) * self.step <= rho + 1e-9:
                        out.add((ci + di, cj + dj))
        return out

    def target_best(self, pts, rho=0.0):
        """(bottleneck, grid point) of the best-reached point round any of the target's alternatives."""
        cands = [(self.best.get(q, -1.0), q) for pt in pts for q in self.around(pt, rho)]
        return max(cands)

    def gap_at(self, q):
        """The two nearest obstacles at grid point q, as text: name, its footprint, distance."""
        x, y = q[0] * self.step, q[1] * self.step
        near = sorted(self.dists(x, y))[:2]
        txt = ", ".join(f"{nm} [{' '.join(f'{v:g}' for v in geo)}] {d:.2f}" for d, nm, geo in near)
        if len(near) == 2:
            txt += f" (gap ~{near[0][0] + near[1][0]:.2f} if they face each other)"
        return (x, y), txt


def reached(fl, pts, target_width, width):
    """Is the target reached at width? Targets sit target_width/2 off their furniture; at a wider agent the
    approach point moves out to width/2, so the corners' neighbourhood grows by the difference."""
    rho = max(0.0, (width - target_width) / 2)
    b, q = fl.target_best(pts, rho)
    return b >= width / 2 - 1e-6, b, q


def fmt_w(b, cap):
    return f">={2 * cap:g}" if b >= cap - 1e-9 else f"{2 * b:.1f}" if b >= 0 else "none"


def survey(path, label):
    r, ctx = load_plan(path)
    widths = sorted({NPC_WIDTH, UMBRA_NPC_WIDTH, STAIR_NAVMESH_WIDTH} | {t[3] for t in r.TARGETS})
    cap = max(widths) / 2
    starts = {"main": r.ARRIVAL_MAIN, "lower": r.ARRIVAL_LOWER}
    floors = {lv: Floor(r, lv, st, cap) for lv, st in starts.items()}
    groups, other = seat_groups(r, ctx)
    print(f"== NPC approach survey: {label} ({path})")

    # self-check: the max-bottleneck search agrees with render_plan's flood at every width used, and every target
    # is reached at its own registered width (what render_plan's walk_report asserts)
    native_bad = 0
    for lv, fl in floors.items():
        fl.widest()
        for w in widths:
            fw = fl.flood(w)
            bw = {q for q, b in fl.best.items() if b >= w / 2 - 1e-6}
            assert fw == bw, f"flood/bottleneck mismatch on {lv} at width {w}"
        for (tl, name, pts, tw) in r.TARGETS:
            if tl == lv and not reached(fl, pts, tw, tw)[0]:
                native_bad += 1
    print(f"self-check: flood == bottleneck search at widths {widths}; "
          f"targets unreached at their own width: {native_bad} (render_plan's walk_report)")

    blocked = []
    for lv in ("main", "lower"):
        fl = floors[lv]
        rows = [g for g in groups if g[0] == lv]
        print(f"\n-- {lv} floor, from {starts[lv]}: seat groups")
        print(f"{'seat group':34} {'zone':10} {'seats':>5} {'@4':>6} {'@3':>6} {'max w':>6}  centre")
        counts = {NPC_WIDTH: 0, UMBRA_NPC_WIDTH: 0}
        n_umbra = 0
        for (_, gname, idx, seats) in rows:
            tgts = [r.TARGETS[i] for i in idx]
            allpts = [p for t in tgts for p in t[2]]
            cx = sum(p[0] for p in allpts) / len(allpts)
            cy = sum(p[1] for p in allpts) / len(allpts)
            zn = zone(r, lv, cx, cy)
            umbra = zn == "UMBRA"
            res = {w: [reached(fl, t[2], t[3], w) for t in tgts] for w in (NPC_WIDTH, UMBRA_NPC_WIDTH)}
            ok = {w: sum(1 for x in res[w] if x[0]) for w in res}
            maxw = min(fl.target_best(t[2])[0] for t in tgts)   # the worst side, at the registered point
            counts[NPC_WIDTH] += ok[NPC_WIDTH] == len(tgts)
            if umbra:
                n_umbra += 1
                counts[UMBRA_NPC_WIDTH] += ok[UMBRA_NPC_WIDTH] == len(tgts)
            c3 = f"{ok[UMBRA_NPC_WIDTH]}/{len(tgts)}" if umbra else ""
            print(f"{gname:34.34} {zn:10} {seats if seats else '-':>5} {ok[NPC_WIDTH]:>3}/{len(tgts):<2} {c3:>6} "
                  f"{fmt_w(maxw, cap):>6}  ({cx:.1f}, {cy:.1f})")
            for w in (NPC_WIDTH,) + ((UMBRA_NPC_WIDTH,) if umbra else ()):
                for t, (good, b, q) in zip(tgts, res[w]):
                    if not good:
                        blocked.append((lv, gname, zn, w, t, b, q))
        print(f"   {lv}: groups fully reached at width {NPC_WIDTH}: {counts[NPC_WIDTH]}/{len(rows)}"
              + (f"; UMBRA groups at width {UMBRA_NPC_WIDTH}: {counts[UMBRA_NPC_WIDTH]}/{n_umbra}" if n_umbra else ""))
        oth = [i for i in other if r.TARGETS[i][0] == lv]
        miss = [i for i in oth if not reached(fl, r.TARGETS[i][2], r.TARGETS[i][3], NPC_WIDTH)[0]]
        print(f"   {lv}: other targets (doors, rooms, zones, staff points) reached at width {NPC_WIDTH}: "
              f"{len(oth) - len(miss)}/{len(oth)}")
        for i in miss:
            t = r.TARGETS[i]
            blocked.append((lv, t[1], zone(r, lv, *t[2][0]), NPC_WIDTH, t, *reached(fl, t[2], t[3], NPC_WIDTH)[1:]))

    print("\n-- not reached (floor, group, zone, agent width, target point, max width there, narrowest point on the "
          "widest path and its two nearest obstacles)")
    if not blocked:
        print("   none")
    for (lv, gname, zn, w, t, b, q) in blocked:
        fl = floors[lv]
        bq = fl.where.get(q)
        sb = fl.best.get(q, -1)
        if bq is None:
            note = "no grid point round it is walkable at any width"
        else:
            (x, y), near = fl.gap_at(bq)
            note = f"narrowest at ({x:g}, {y:g}), clearance {fl.clearance(*bq):.2f}: {near}"
        print(f"   {lv} {gname} [{zn}] @{w}: target {tuple(round(v, 1) for v in t[2][0])} "
              f"(registered width {t[3]:g}), max width {fmt_w(sb, cap)}; {note}")

    # stair route: main spawn -> stair top (main grid); the flights and landing (not in either grid); the stair foot
    # (the lower floor's arrival point)
    print("\n-- stair route (main spawn -> stair top -> flights -> stair foot)")
    fm, flo = floors["main"], floors["lower"]
    st = [t for t in r.TARGETS if t[0] == "main" and t[1] == "stair top"][0]
    b, q = fm.target_best(st[2])
    for w in (STAIR_NAVMESH_WIDTH, NPC_WIDTH):
        print(f"   main: stair top {st[2][0]} from spawn {r.ARRIVAL_MAIN} at width {w}: "
              f"{'reached' if b >= w / 2 - 1e-6 else 'NOT reached'}")
    (x, y), near = fm.gap_at(fm.where[q])
    print(f"   main: widest spawn->stair-top path passes width {fmt_w(b, cap)}"
          + ("" if b >= cap - 1e-9 else f"; its narrowest point ({x:g}, {y:g}): {near}"))
    (w0, w1), (e0, e1) = r.FLIGHT_W
    print(f"   flights: west {w1 - w0:g} wide, east {e1 - e0:g} wide; landing {r.VOID[2] - r.VOID[0]:g} wide, "
          f"{r.LANDING_Y - r.VOID[1]:g} deep at the flight heads and {r.LANDING_N - r.VOID[1]:g} deep between the "
          f"flights ({w1:g}..{e0:g}) (plan only; neither walk grid models the flights)")
    c = flo.clearance(*flo.snap(r.ARRIVAL_LOWER))
    for w in (STAIR_NAVMESH_WIDTH, NPC_WIDTH):
        print(f"   lower: stair foot {r.ARRIVAL_LOWER} clearance {c:.2f}: width {w} "
              f"{'fits' if c >= w / 2 - 1e-6 else 'does NOT fit'}")
    lob = [t for t in r.TARGETS if t[0] == "lower" and t[1] == "lower lift lobby"]
    if lob:
        b2, _ = flo.target_best(lob[0][2])
        print(f"   lower: stair foot -> lower lift lobby {lob[0][2][0]} widest path width {fmt_w(b2, cap)}")
    unknown = sorted({r.TARGETS[i][1] for i in other})
    print(f"\nother target names (not seat groups): {'; '.join(unknown)}")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--plan", default=str(Path(__file__).with_name("render_plan.py")))
    ap.add_argument("--label", default="this checkout")
    a = ap.parse_args()
    survey(a.plan, a.label)


if __name__ == "__main__":
    main()
