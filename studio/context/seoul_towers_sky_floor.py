#!/usr/bin/env python3
"""The towers' sky floors' levels and floor plan (brief 42, s4), as seoul_towers_sky.py's header describes.

    level(ctx, key, levels=LEVEL_M), design_level(ctx, tower), is_design(tower), sky_towers(towers, stem=None)
    kit_sky_z(ctx, tower) -> z or None: a kit tower module's sky_z(ctx) (SKY_Z_FN), the level design_level uses for it;
        None for a tower off the kit or a module without one (DESIGN_LEVEL_M's floor line then)
    kind(tower) -> the floor's kind: a design tower's DESIGN_KIND, but KIND_ENVELOPE for a kit tower (brief 60: its sky
        floor an empty shell inside its form at its sky z, none of the iteration 2 crowns' rooms or pods); an archive
        tower's is Floor's to settle
    glass_in(tower) -> how far the glass's inner face stands in from the tower's outline: the kit skin's for a kit
        tower (seoul_towerkit_values GLASS_SET and GLASS_T), else the facade's (GLASS_IN and GLASS_T)
    outline(tower, z) -> the tower's plan outline at z: a kit tower's form's (its one outline there), else its envelope
    Floor(ctx, tower): one sky floor's plan (z, glass line, deck, lift layout, the core's faces, the guards' runs).
        A design pod's Floor (fl.gate) also holds its lobby in the crown's body and the door between them:
        pod {x0, y0, x1, y1, z0, level, z1}, door (seoul_towers_crown.sky_gate_door's), door_y (the door wall's glass
        line), lobby {floor, ceiling, deck, low, zLow, zHigh, sLow, sHigh} (the body's plan at the floor, the
        ceiling and the slab's bottom and the room's top, and the far face's across there), walls (the pod's, in
        faces()' form), door_wall and route (the door's way in, CLEAR_PRIMARY deep)
    Floor.faces() -> the furniture plan's faces: the core's (core_faces()), or a design pod's walls (inward normals)
    Floor.guard_runs(), lobby_runs() -> [(a, b)]: the guards' centre lines (a design pod's open across its door, its
        lobby's across the landing)
    Floor.regions(), contains(p, tol), passage(), arrival(): a design pod's walkable plan (the lobby, the landing, the
        pod), its parts' bounds, the door's clear way and the point CLEAR_PRIMARY / 2 inside the pod's door
The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_kit as KT  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
from seoul_towers_sky_values import (  # noqa: E402
    BAND_H, CLEAR_AISLE, CLEAR_PRIMARY, DESIGN_BUILT, DESIGN_KIND, DESIGN_LEVEL_M, DOOR_H, EPS, FLOOR, FLOOR_IN,
    GLASS_IN, GLASS_T, GUARD_SET, KIND_ENVELOPE, KIND_POD, KIND_ROOM, LEVEL_M, LOBBY_TOP, MULLION_D, POD_GLASS_IN, SET, SHOE,
    SKIP_NOTE, SLAB_T, STAND_Z, WALL_NORMALS)
from seoul_towers_sky_geom import (  # noqa: E402
    _add, _dot, _len, _sub, ccw, inset, inside, ray_hit, _rect_poly)
from seoul_towers_sky_pod import (  # noqa: E402
    crown, gate_box, pod_box)

CORE_FACES = ("back", "north", "south", "hall")   # the core's faces (Floor.core_faces' names)
SKY_Z_FN = "sky_z"         # a kit tower module's sky floor level: sky_z(ctx) -> z (its floor's top)


# ---------------------------------------------------------------------------------------------------- levels
def level(ctx, key, levels=None):
    j = round((ctx.z((LEVEL_M if levels is None else levels)[key]) - LOBBY_TOP) / FLOOR)
    return LOBBY_TOP + j * FLOOR, j


def design_level(ctx, tower):
    """A design tower's sky floor (z, j): a kit tower's its module's sky z (SKY_Z_FN) where it gives one; NEEDLE's its
    crown room's finished floor (needle_room's level), SKY GATE's its pod's (sky_gate_pod's level), j the floor line
    nearest it; GUST's and every other kit tower's the floor line nearest DESIGN_LEVEL_M (as level())."""
    key = tower["key"]
    own = kit_sky_z(ctx, tower)
    if own is not None:
        z = own
    elif kind(tower) == KIND_ROOM:
        z = crown().needle_room(ctx, tower)["level"]
    elif kind(tower) == KIND_POD:
        z = crown().sky_gate_pod(ctx, tower)["level"]
    else:
        return level(ctx, key, DESIGN_LEVEL_M)
    return z, round((z - LOBBY_TOP) / FLOOR)


def kit_sky_z(ctx, tower):
    """A kit tower's sky floor level from its module (SKY_Z_FN), or None when it isn't a kit tower or gives none."""
    if not ST.is_kit(tower):
        return None
    fn = getattr(KT.module(tower["key"]), SKY_Z_FN, None)
    return None if fn is None else fn(ctx)


def is_design(tower):
    return tower["source"] == TL.DESIGN


def kind(tower):
    return KIND_ENVELOPE if ST.is_kit(tower) else DESIGN_KIND[tower["key"]]


def glass_in(tower):
    return KV.GLASS_SET + KV.GLASS_T if ST.is_kit(tower) else GLASS_IN + GLASS_T


def outline(tower, z):
    if not ST.is_kit(tower):
        return ST.envelope(tower, z)
    got = tower[ST.KIT].form.outlines_at(z)
    if len(got) != 1:
        raise ValueError("seoul_towers_sky: %s's form has %d outlines at its sky floor's z %g, not one"
                         % (tower["key"], len(got), z))
    return list(got[0])


def sky_towers(towers, stem=None):
    """The towers built here: the archive towers and the design towers whose kind is in DESIGN_BUILT; given stem, a
    SKIP_NOTE line for each design tower left out."""
    out = []
    for t in towers:
        if is_design(t) and kind(t) not in DESIGN_BUILT:
            if stem is not None:
                print(SKIP_NOTE % (stem, t["key"], kind(t)))
            continue
        out.append(t)
    return out


# ---------------------------------------------------------------------------------------------------- the floor plan
class Floor:
    """One sky floor's plan: its z, the glass line (the floor's outline), the deck (inside the guards), the lift
    layout and the core's faces; a design pod's (gate) also its lobby, door and walls (module docstring)."""

    def __init__(self, ctx, tower):
        self.ctx, self.tower, self.key = ctx, tower, tower["key"]
        self.design = is_design(tower)
        if self.design:
            self.z, self.j = design_level(ctx, tower)
            self.kind = kind(tower)
            if self.kind not in DESIGN_BUILT:
                raise ValueError("seoul_towers_sky: %s's design %s floor isn't built here" % (self.key, self.kind))
        else:
            self.z, self.j = level(ctx, self.key)
        self.top = self.z + BAND_H
        self.lay = LF.lift_layout(ctx, tower)
        if not self.design:
            self.kind = KIND_POD if self.z > tower["top"] else KIND_ENVELOPE
        self.gate = self.design and self.kind == KIND_POD   # the design pod: the crown's, its lobby in the body
        if self.gate:
            _gate_plan(self, ctx, tower)
            return
        if self.kind == KIND_ROOM:            # the crown's room: plumb glass, so the ceiling's outline is the floor's
            self.pod = None
            self.glass = ccw(inset(ccw(crown().needle_room(ctx, tower)["outline"]), FLOOR_IN))
            self.ceiling_poly = self.glass
        elif self.kind == KIND_POD:
            self.pod = pod_box(ctx, self.z)
            b = self.pod
            g = POD_GLASS_IN + GLASS_T / 2
            self.glass = ccw(_rect_poly((b["x0"] + g, b["y0"], b["x1"] - g, b["y1"])))
            self.ceiling_poly = self.glass
        else:
            self.pod = None
            floor_in = glass_in(tower) + SET   # FLOOR_IN's rule on the tower's own glass
            self.glass = ccw(inset(ccw(outline(tower, self.z)), floor_in))
            self.ceiling_poly = ccw(inset(ccw(outline(tower, self.top)), floor_in))
        self.deck = ccw(inset(self.glass, GUARD_SET + SHOE))
        self.centre = (self.lay["cx"], self.lay["cy"])

    def p(self, u, v):
        return (self.lay["x"](u), self.lay["cy"] + v)

    def rect(self, u0, u1, v0, v1):
        xa, xb = sorted((self.lay["x"](u0), self.lay["x"](u1)))
        return (xa, self.lay["cy"] + v0, xb, self.lay["cy"] + v1)

    def core_rect(self):
        L = self.lay
        return self.rect(L["ub"], L["um"], L["vb0"], L["vb1"])

    def core_faces(self):
        """name -> (outward normal, face centre, unit tangent, half width) of the core's four faces."""
        L, s = self.lay, self.lay["s"]
        vm, um = (L["vb0"] + L["vb1"]) / 2, (L["ub"] + L["um"]) / 2
        hv, hu = (L["vb1"] - L["vb0"]) / 2, (L["um"] - L["ub"]) / 2
        out = dict(hall=((s, 0.0), self.p(L["um"], vm), hv), back=((-s, 0.0), self.p(L["ub"], vm), hv),
                   north=((0.0, 1.0), self.p(um, L["vb1"]), hu), south=((0.0, -1.0), self.p(um, L["vb0"]), hu))
        return {k: (n, c, (-n[1], n[0]), h) for k, (n, c, h) in out.items()}

    def faces(self):
        """The furniture plan's faces: the core's, or a design pod's walls (the same form, the normal inward)."""
        return self.walls if self.gate else self.core_faces()

    def depth(self, face, along=0.0):
        n, c, t, _ = self.faces()[face]
        hit = ray_hit(self.deck, _add(c, t, along), n)
        return 0.0 if hit is None else hit

    def core_depth(self, face):
        """The floor out from the core's face to the deck it stands on (a design pod's: its lobby's)."""
        n, c, _, _ = self.core_faces()[face]
        hit = ray_hit(self.lobby["deck"] if self.gate else self.deck, c, n)
        return 0.0 if hit is None else hit

    def guard_runs(self):
        """The guards' centre-line runs: [(a, b)] plan segments along the glass, GUARD_SET + SHOE / 2 in (a design
        pod's open across its door)."""
        line = ccw(inset(self.glass, GUARD_SET + SHOE / 2))
        runs = _runs(line)
        if self.gate:
            return _open(runs, self.door, self.door["width"] / 2, -1)
        if self.kind != KIND_POD:
            return runs
        sl = self.pod["slot"]
        x0, x1 = sl["xPost0"] - CLEAR_AISLE, sl["xPost1"] + CLEAR_AISLE   # an aisle short of each post
        out = []
        for a, b in runs:
            if abs(a[1] - b[1]) > EPS:      # the pod's ends: whole
                out.append((a, b))
                continue
            lo, hi = sorted((a[0], b[0]))
            for p, q in ((lo, min(hi, x0)), (max(lo, x1), hi)):
                if q - p > TR.MIN_LEG:
                    out.append(((p, a[1]), (q, a[1])))
        return out

    def lobby_runs(self):
        """A design pod's lobby guards inside the body's glass, open across the landing (the door's frame wide)."""
        line = ccw(inset(self.lobby["floor"], GUARD_SET + SHOE / 2))
        return _open(_runs(line), self.door, self.door["width"] / 2 + self.door["frame"], 1)

    # ------------------------------------------------------------------------------------------ a design pod's checks
    def regions(self):
        """Where one walks on a design pod's floor (convex plan polygons): the lobby's floor, the landing a route cell
        longer each end, the pod's box."""
        d, cell = self.door, LY.ROUTE_CELL
        ts = [_t(d, q) for q in d["landing"]]
        landing = ccw([_plan(d, s, t) for s, t in ((d["sFloor"] - cell, min(ts)), (d["sPod"] + cell, min(ts)),
                                                   (d["sPod"] + cell, max(ts)), (d["sFloor"] - cell, max(ts)))])
        return [self.lobby["floor"], landing, _box_poly(self.pod)]

    def contains(self, p, tol):
        """A point (x, y, z) inside a design pod's box (its fascia past it), the landing, or the lobby's glass at z."""
        b, lb, fd = self.pod, self.lobby, MULLION_D / 2 + tol
        if b["x0"] - fd <= p[0] <= b["x1"] + fd and b["y0"] - fd <= p[1] <= b["y1"] + fd:
            return True
        if inside(ccw(inset(self.door["landing"], -tol)), (p[0], p[1])):
            return True
        z = min(max(p[2], lb["zLow"]), lb["zHigh"])
        s_far = lb["sLow"] + (lb["sHigh"] - lb["sLow"]) * (z - lb["zLow"]) / (lb["zHigh"] - lb["zLow"])
        return inside(ccw(inset(lb["low"], -tol)), (p[0], p[1])) and _s(self.door, p) <= s_far + tol

    def passage(self):
        """The door's clear way (x0, y0, z0, x1, y1, z1): the door's clear width, from the lobby's floor edge to the
        pod's deck, from STAND_Z over the floor to the coplanar set under the door's head."""
        d = self.door
        c = self.walls[self.door_wall][1]
        pts = [_plan(d, s, d["t"] + e) for s in (d["sFloor"], _s(d, c)) for e in (-d["width"] / 2, d["width"] / 2)]
        xs, ys = [q[0] for q in pts], [q[1] for q in pts]
        return (min(xs), min(ys), self.z + STAND_Z, max(xs), max(ys), self.z + DOOR_H - SET)

    def arrival(self):
        """CLEAR_PRIMARY / 2 inside the pod's door, on its middle line."""
        n, c, t, _ = self.walls[self.door_wall]
        along = _dot(_sub(self.door["centre"], c), t)
        return _add(_add(c, t, along), n, CLEAR_PRIMARY / 2)


# ---------------------------------------------------------------------------------------------------- a design pod
def _gate_plan(fl, ctx, tower):
    """A design pod's plan on fl (the module docstring's fields)."""
    cr = crown()
    fl.pod, fl.door = gate_box(ctx, tower)
    b, d = fl.pod, fl.door
    g = POD_GLASS_IN + GLASS_T / 2
    fl.glass = ccw(_rect_poly((b["x0"] + g, b["y0"] + g, b["x1"] - g, b["y1"] - g)))
    fl.ceiling_poly = fl.glass
    fl.deck = ccw(inset(fl.glass, GUARD_SET + SHOE))
    fl.centre = ((b["x0"] + b["x1"]) / 2, (b["y0"] + b["y1"]) / 2)
    floor = cr.sky_gate_body(ctx, tower, fl.z)
    z_low, z_high = fl.z - SLAB_T - SET, fl.top + SET
    low, high = cr.sky_gate_body(ctx, tower, z_low), cr.sky_gate_body(ctx, tower, z_high)
    fl.lobby = dict(floor=floor, ceiling=cr.sky_gate_body(ctx, tower, fl.top), deck=ccw(inset(floor, GUARD_SET + SHOE)),
                    low=low, zLow=z_low, zHigh=z_high, sLow=max(_s(d, q) for q in low),
                    sHigh=max(_s(d, q) for q in high))
    fl.walls = _walls(fl.deck)
    fl.door_wall = next(k for k, (n, _, _, _) in fl.walls.items() if _dot(n, d["across"]) > 0.5)
    n, c, t, _ = fl.walls[fl.door_wall]
    fl.door_y = b["y1"] - POD_GLASS_IN if n[1] < 0 else b["y0"] + POD_GLASS_IN
    o = _add(c, t, _dot(_sub(d["centre"], c), t))
    half = d["width"] / 2
    fl.route = ccw([_add(_add(o, t, a), n, e) for a, e in ((-half, 0.0), (half, 0.0), (half, CLEAR_PRIMARY),
                                                            (-half, CLEAR_PRIMARY))])


def _walls(deck):
    """name -> (inward normal, the deck edge's middle, its tangent, half its length): a design pod's walls."""
    xs, ys = [q[0] for q in deck], [q[1] for q in deck]
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    mids = dict(north=((x0 + x1) / 2, y1), south=((x0 + x1) / 2, y0), east=(x1, (y0 + y1) / 2),
                west=(x0, (y0 + y1) / 2))
    halves = dict(north=(x1 - x0) / 2, south=(x1 - x0) / 2, east=(y1 - y0) / 2, west=(y1 - y0) / 2)
    return {k: (n, mids[k], (-n[1], n[0]), halves[k]) for k, n in WALL_NORMALS.items()}


def _box_poly(b):
    return ccw(_rect_poly((b["x0"], b["y0"], b["x1"], b["y1"])))


def _s(d, p):
    """p's offset across (toward the post) from the crown's centre (the door's origin)."""
    return _dot(_sub(p, d["origin"]), d["across"])


def _t(d, p):
    """p's offset along the axis from the crown's centre."""
    return _dot(_sub(p, d["origin"]), d["along"])


def _plan(d, s, t):
    return _add(_add(d["origin"], d["across"], s), d["along"], t)


def _runs(poly):
    n = len(poly)
    return [(poly[k], poly[(k + 1) % n]) for k in range(n) if _len(_sub(poly[(k + 1) % n], poly[k])) > TR.MIN_LEG]


def _open(runs, d, half, side):
    """runs with the run facing the far face (side -1: the pod's, the least across; +1: the lobby's, the most) parted
    over half each side of the door's middle; the runs keep their order and direction."""
    level = [k for k, (a, b) in enumerate(runs) if abs(_s(d, a) - _s(d, b)) < EPS]
    k = max(level, key=lambda i: side * _s(d, runs[i][0]))
    a, b = runs[k]
    ta, tb = _t(d, a), _t(d, b)
    f0, f1 = sorted(((d["t"] - half - ta) / (tb - ta), (d["t"] + half - ta) / (tb - ta)))
    seg = _len(_sub(b, a))
    parts = [(_add(a, _sub(b, a), p), _add(a, _sub(b, a), q)) for p, q in ((0.0, min(1.0, f0)), (max(0.0, f1), 1.0))
             if (q - p) * seg > TR.MIN_LEG]
    return runs[:k] + parts + runs[k + 1:]
