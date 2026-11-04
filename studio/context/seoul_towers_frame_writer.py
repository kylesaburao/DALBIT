#!/usr/bin/env python3
"""The towers' megaframes' writer (brief 42, s4): one tower's frame planned on its nodes and written into its Frame
chunk models, as seoul_towers_frame.py's header describes (the patterns, the girdles, the legs, the members with their
lit edges, the collars and shoes, the run ids).

    Chunks(rows, tower): a tower's Frame chunk models; take(n) -> the model n parts go in
    Frame(ctx, rows, ids, tower, spec): one tower's frame (seoul_towers_frame's API)
    _keep_off(ctx, tower, lobby): plan polygons the legs keep FOOT_CLEAR off
    _lobby_openings(): seoul_towers_lobby's openings(ctx, record), or None without it (a NOTE line)
The suite: python3 studio/context/tests/seoul_towers_frame_test.py
"""
import math
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_frame_levels as FL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_frame_geom import (  # noqa: E402
    _offset, _radial, _seg_poly_dist)
from seoul_towers_frame_values import (  # noqa: E402
    BRACE, BRACE_SECTIONS, C_GIRDLE, C_LEG, C_MEMBER, C_NODE, C_SHOE, CHUNK_CAP, CHUNK_MARK, COLLAR_PROUD, COLLAR_SPAN,
    COLUMN, DOMAIN_DIRECTION, DOMAIN_ORIGIN, DOMAIN_RADIUS, EDGE, FALL, FOOT_CLEAR, FOOT_SPLAY, FRAME_KEY, GIRDLE,
    GUST, LIT, LOBBY_OPENINGS_FN, LOBBY_STEM, NEEDLE, RISE, ROLE_PREFIX, RUN_ID, RUN_LABEL, SET, SHOE_H, SHOE_SPAN,
    SIDE, SPEC, STEEL, STRIP, STRIP_NAME, STRUCT, TOPOLOGY_PATH, TOPOLOGY_RING, UP, WHITE)


# ---------------------------------------------------------------------------------------------------- the writer
class Chunks:
    """A tower's Frame chunk models: parts go in the current chunk while it has room for the whole group."""

    def __init__(self, rows, tower):
        self.rows, self.tower = rows, tower
        self.models, self.count = [], 0

    def take(self, n):
        if len(self.models) == 0 or self.count + n > CHUNK_CAP:
            name = "%s%s%d" % (self.tower["key"], CHUNK_MARK, len(self.models) + 1)
            self.models.append(self.rows.model(name, self.tower["model"], SR.STREAM_PERSISTENT, attrs={
                ST.ATTR_SOURCE: self.tower["sourceId"], ST.ATTR_GROUP: ST.GROUP, ST.ATTR_COMPONENT: FRAME_KEY,
                ST.ATTR_PLACEMENT: self.tower["key"]}))
            self.count = 0
        self.count += n
        return self.models[-1]


class Frame:
    """One tower's frame: nodes (key -> point, outward normal), members planned between node keys, then written."""

    def __init__(self, ctx, rows, ids, tower, spec=None):
        self.ctx, self.rows, self.ids, self.tower = ctx, rows, ids, tower
        self.spec = SPEC[tower["letter"]] if spec is None else spec
        self.centre = tower["centre"]
        self.levels = FL.levels(tower, self.spec)
        self.polys = FL.polygons(tower, self.levels)
        self.verts = FL.frame_vertices(tower, self.spec)
        self.n = len(self.verts)
        self.last = len(self.levels) - 1
        self.foot = FL.foot_level(self.levels, _foot_clear(ctx, tower), BRACE_SECTIONS)
        # GUST's brace halves run column_step / 2 frame facets (through the mid vertex); every other member one
        span = self.spec["column_step"] // 2 if tower["letter"] == GUST else 1
        base = _offset(tower, self.spec, self.polys, self.verts,
                       FL.loft_span(self.verts, tower["sides"], max(span, self.spec["girdle_step"])))
        # between levels off the rings, far enough out that each vertex line's chord clears the loft's rings
        self.off = FL.chord_offset(base, FL.chord_bulges(tower, self.levels, self.polys, self.verts))
        self.nodes = {}          # key -> (point, normal)
        self.plan = []           # (key0, key1, (w, d), component)
        self.chunks = Chunks(rows, tower)
        self.parts = 0
        self.legs, self.legs_left = 0, 0
        self.members = 0
        self.runs = {}           # run id -> [topology, samples]
        self.lines = []          # ShowLines rows

    # nodes
    def vertex(self, i, k):
        key = (i, k % self.n)
        if key not in self.nodes:
            z, pts = self.levels[i], self.polys[i]
            p = pts[self.verts[k % self.n]]
            r = _radial(self.centre, p)
            self.nodes[key] = ((p[0] + r[0] * self.off, p[1] + r[1] * self.off, z), r)
        return key

    def mean(self, key, keys):
        pts = [self.nodes[k][0] for k in keys]
        p = tuple(sum(q[j] for q in pts) / len(pts) for j in range(3))
        self.nodes[key] = (p, _radial(self.centre, p))
        return key

    def bar(self, a, b, size, run, comp=C_MEMBER):
        self.plan.append((a, b, size, comp, run))

    def run(self, family, index, topology=TOPOLOGY_PATH):
        """A pattern line's run id: a helix's or column's index wraps round the vertices; a girdle's is its level."""
        rid = RUN_ID % (self.tower["key"], RUN_LABEL % (family, index if family == GIRDLE else index % self.n))
        self.runs.setdefault(rid, [topology, 0])
        return rid

    # patterns
    def needle(self):
        for s in range(self.foot, self.last - BRACE_SECTIONS + 1, BRACE_SECTIONS):
            for k in range(0, self.n, 2):
                mid = self.vertex(s + 1, k + 1)
                rise = self.run(RISE, (k - s) % self.n // 2)
                fall = self.run(FALL, (k + 2 + s) % self.n // 2)
                for a, b, run in ((k, k + 2, rise), (k + 2, k, fall)):
                    self.bar(self.vertex(s, a), mid, self.spec["diag"], run)
                    self.bar(mid, self.vertex(s + 2, b), self.spec["diag"], run)

    def columns(self):
        for i in range(self.foot, self.last):
            for k in range(0, self.n, self.spec["column_step"]):
                run = self.run(COLUMN, k // self.spec["column_step"])
                self.bar(self.vertex(i, k), self.vertex(i + 1, k), self.spec["column"], run)

    def gust_braces(self):
        step = self.spec["column_step"]
        for s in range(self.foot, self.last - BRACE_SECTIONS + 1, BRACE_SECTIONS):
            for k in range(0, self.n, step):
                mid = self.vertex(s + 1, k + step // 2)
                run = self.run(BRACE, (k + step + step // 2 * s) % self.n // step)   # constant along the brace line
                self.bar(self.vertex(s, k + step), mid, self.spec["brace"], run)
                self.bar(mid, self.vertex(s + 2, k), self.spec["brace"], run)

    def x_braces(self):
        for s in range(self.foot, self.last - BRACE_SECTIONS + 1, BRACE_SECTIONS):
            for k in range(self.n):
                corners = [self.vertex(s, k), self.vertex(s, k + 1), self.vertex(s + 2, k), self.vertex(s + 2, k + 1)]
                x = self.mean(("x", s, k), corners)
                rise = self.run(RISE, k - s // 2)       # (s, k) up to (s + 2, k + 1)
                fall = self.run(FALL, k + 1 + s // 2)   # (s, k + 1) up to (s + 2, k)
                self.bar(corners[0], x, self.spec["brace"], rise)
                self.bar(x, corners[3], self.spec["brace"], rise)
                self.bar(corners[1], x, self.spec["brace"], fall)
                self.bar(x, corners[2], self.spec["brace"], fall)

    def girdle(self, i):
        step = self.spec["girdle_step"]
        run = self.run(GIRDLE, i, TOPOLOGY_RING)
        for k in range(0, self.n, step):
            self.bar(self.vertex(i, k), self.vertex(i, k + step), self.spec["girdle"], run, C_GIRDLE)

    # the foot
    def legs_down(self, keep_off):
        found = self.ctx.objects[_tower_ids(self.tower)[0]]
        (fx, fy, _), (fsx, fsy, _), fyaw = ST.box_parts(self.ctx, found)
        u = (math.cos(math.radians(fyaw)), math.sin(math.radians(fyaw)))
        v = (-u[1], u[0])
        size = self.spec.get("column", self.spec.get("diag"))
        shoe = SHOE_SPAN * size[0]
        reach = max(size[0] / 2, shoe / math.sqrt(2)) + FOOT_CLEAR
        base = self.polys[0]
        for k in range(0, self.n, self.spec["leg_step"]):
            top = self.vertex(self.foot, k)
            b = base[self.verts[k]]
            r = _radial(self.centre, b)
            t = self._foot_reach(b, r, (fx, fy), u, v, fsx / 2, fsy / 2)
            foot = (b[0] + r[0] * t, b[1] + r[1] * t, SHOE_H)
            if any(_seg_poly_dist(self.nodes[top][0], foot, poly) < reach for poly in keep_off):
                self.legs_left += 1
                continue
            self.nodes[("foot", k)] = (foot, r)
            self.bar(top, ("foot", k), size, self.foot_run(k), C_LEG)
            self.legs += 1

    def foot_run(self, k):
        """The line a leg at vertex k starts: NEEDLE's rising diagonal from its foot node, else the column."""
        if self.tower["letter"] == NEEDLE:
            return self.run(RISE, (k - self.foot) % self.n // 2)
        return self.run(COLUMN, k // self.spec["column_step"])

    def _foot_reach(self, p, r, c, u, v, hu, hv):
        """How far out along r from p a foot goes: FOOT_SPLAY past the offset, kept over the raft."""
        t = self.off + FOOT_SPLAY
        for axis, half in ((u, hu), (v, hv)):
            pu = (p[0] - c[0]) * axis[0] + (p[1] - c[1]) * axis[1]
            ru = r[0] * axis[0] + r[1] * axis[1]
            if abs(ru) > 1e-9:
                t = min(t, ((half if ru > 0 else -half) - pu) / ru)
        return t

    # writing
    def node_sizes(self):
        size = {}
        for a, b, (w, d), _, _ in self.plan:
            for k in (a, b):
                w0, d0 = size.get(k, (0.0, 0.0))
                size[k] = (max(w0, w), max(d0, d))
        return size

    def samples(self):
        """Each planned member's sample on its run: a path's from the bottom up (by its ends' mean height), a ring's
        in plan order (CCW round the tower)."""
        by_run = {}
        for i, (a, b, _, _, run) in enumerate(self.plan):
            by_run.setdefault(run, []).append(i)
        out = [0] * len(self.plan)
        for run, members in by_run.items():
            if self.runs[run][0] == TOPOLOGY_PATH:
                members.sort(key=lambda i: (self.nodes[self.plan[i][0]][0][2] + self.nodes[self.plan[i][1]][0][2], i))
            for n, i in enumerate(members, start=1):
                out[i] = n
            self.runs[run][1] = len(members)
        return out

    def write_members(self, sizes):
        for (a, b, (w, d), comp, run), sample in zip(self.plan, self.samples()):
            self.member(self.nodes[a][0], self.nodes[b][0], w, d, comp,
                        (COLLAR_SPAN * sizes[a][0] / 2, COLLAR_SPAN * sizes[b][0] / 2), (run, sample))

    def strip(self, a, b, up, model, meta, show, edge):
        """A Tower white strip a to b (depth along up), named for its run, sample and edge, in ShowLines."""
        part = TR.member(self.rows, a, b, STRIP, STRIP, finish=WHITE, meta=meta, flags=LIT, model=model, up=up)
        run, sample = show
        self.rows.name(part, STRIP_NAME % (run, sample, edge))
        self.lines.append(dict(part=part, run=run, sample=sample))
        self.parts += 1

    def member(self, p0, p1, w, d, comp, trims, show):
        """A P:Stainless member p0 to p1 (its depth radial off the tower's axis) and its two lit edges, trims[0] and
        trims[1] short of its ends; show the (run, sample) its strips light."""
        model = self.chunks.take(1 + len(SIDE))
        meta = self.rows.meta(self.ids.next(ROLE_PREFIX + comp), ST.GROUP, comp, self.tower["key"])
        part = TR.member(self.rows, p0, p1, w, d, finish=STEEL, meta=meta, flags=STRUCT, model=model,
                         centre=self.centre)
        row = self.rows.part(part)
        x, y, z = TR.axes(row[7], row[8], row[9])
        for side in SIDE:
            off = TR.add(TR.scale(y, d / 2), TR.scale(z, side * w / 2))
            a = TR.add(TR.add(p0, off), TR.scale(x, trims[0]))
            b = TR.add(TR.add(p1, off), TR.scale(x, -trims[1]))
            self.strip(a, b, y, model, meta, show, EDGE[side])
        self.parts += 1
        self.members += 1

    def write_nodes(self, sizes):
        for key, (w, d) in sizes.items():
            p, normal = self.nodes[key]
            if key[0] == "foot":
                self.shoe(p, normal, w)
                continue
            length = d + 2 * COLLAR_PROUD
            self.collar(p, normal, length, COLLAR_SPAN * w, C_NODE)

    def collar(self, p, normal, length, dia, comp):
        model = self.chunks.take(1)
        meta = self.rows.meta(self.ids.next(ROLE_PREFIX + comp), ST.GROUP, comp, self.tower["key"])
        hint = UP if abs(normal[2]) < 1 - 1e-9 else (1.0, 0.0, 0.0)
        yaw, pitch, roll = TR.angles(normal, hint)
        self.rows.cyl(p[0], p[1], p[2], length, dia, dia, yaw, pitch, roll, finish=STEEL, meta=meta, flags=STRUCT,
                      model=model)
        self.parts += 1

    def shoe(self, p, normal, w):
        model = self.chunks.take(1)
        meta = self.rows.meta(self.ids.next(ROLE_PREFIX + C_SHOE), ST.GROUP, C_SHOE, self.tower["key"])
        s = SHOE_SPAN * w
        h = SHOE_H + SET
        yaw = math.degrees(math.atan2(normal[1], normal[0]))
        self.rows.box(p[0], p[1], SHOE_H - h / 2, s, s, h, yaw, finish=STEEL, meta=meta, flags=STRUCT, model=model)
        self.parts += 1

    def domains(self):
        return [dict(id=rid, group=self.tower["key"], topology=topo, sampleCount=n, origin=DOMAIN_ORIGIN,
                     direction=DOMAIN_DIRECTION, radius=DOMAIN_RADIUS) for rid, (topo, n) in sorted(self.runs.items())]

    def build(self, keep_off):
        letter = self.tower["letter"]
        if letter == NEEDLE:
            self.needle()
        else:
            self.columns()
            if letter == GUST:
                self.gust_braces()
            else:
                self.x_braces()
        self.girdle(self.foot)
        self.girdle(self.last)
        self.legs_down(keep_off)
        sizes = self.node_sizes()
        self.write_members(sizes)
        self.write_nodes(sizes)
        return sizes


def _tower_ids(tower):
    """(foundation id, gallery id) of a tower record (seoul_towers.TOWERS)."""
    for row in ST.TOWERS:
        if row[0] == tower["key"]:
            return row[5], row[6]
    raise ValueError("seoul_towers_frame: %s isn't one of seoul_towers.TOWERS" % tower["key"])


def _foot_clear(ctx, tower):
    """The height the foot level stands above: the lobby's top (seoul_towers LOBBY_TOP) or the podium gallery's roof
    (its archive box's top), the higher."""
    (_, _, gz), (_, _, gsz), _ = ST.box_parts(ctx, ctx.objects[_tower_ids(tower)[1]])
    return max(ST.LOBBY_TOP, gz + gsz / 2)


def _keep_off(ctx, tower, lobby):
    """Plan polygons the legs keep FOOT_CLEAR off: the tower's podium gallery and the lobby's openings."""
    polys = [ctx.outline(ctx.objects[_tower_ids(tower)[1]])]
    if lobby is not None:
        polys += [list(p) for p in lobby(ctx, tower)]
    return polys


def _lobby_openings():
    path = HERE / (LOBBY_STEM + ".py")
    if not path.exists():
        print("NOTE seoul_towers_frame: %s.py not yet written; the legs clear the galleries only" % LOBBY_STEM)
        return None
    fn = runpy.run_path(str(path), run_name="notmain").get(LOBBY_OPENINGS_FN)
    if fn is None:
        print("NOTE seoul_towers_frame: %s has no %s(ctx, record); the legs clear the galleries only"
              % (LOBBY_STEM, LOBBY_OPENINGS_FN))
    return fn
