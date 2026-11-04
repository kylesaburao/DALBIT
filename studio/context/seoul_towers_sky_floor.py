#!/usr/bin/env python3
"""The towers' sky floors' levels and floor plan (brief 42, s4), as seoul_towers_sky.py's header describes.

    level(ctx, key, levels=LEVEL_M), design_level(ctx, tower), is_design(tower), sky_towers(towers, stem=None)
    crown(): seoul_towers_crown, imported when first asked (it loads seoul_towers_sky itself as it imports)
    Floor(ctx, tower): one sky floor's plan (z, glass line, deck, lift layout, the core's faces, the guards' runs)
The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
from seoul_towers_sky_values import (  # noqa: E402
    BAND_H, CLEAR_AISLE, DESIGN_BUILT, DESIGN_KIND, DESIGN_LEVEL_M, EPS, FLOOR, FLOOR_IN, GLASS_T, GUARD_SET,
    KIND_ENVELOPE, KIND_POD, KIND_ROOM, LEVEL_M, LOBBY_TOP, POD_GLASS_IN, POD_NOTE, SHOE)
from seoul_towers_sky_geom import (  # noqa: E402
    _add, ccw, inset, ray_hit, _rect_poly)
from seoul_towers_sky_pod import (  # noqa: E402
    pod_box)


# ---------------------------------------------------------------------------------------------------- levels
def level(ctx, key, levels=None):
    j = round((ctx.z((LEVEL_M if levels is None else levels)[key]) - LOBBY_TOP) / FLOOR)
    return LOBBY_TOP + j * FLOOR, j


def crown():
    """seoul_towers_crown, imported when first asked: it loads seoul_towers_sky itself (its BAND_H) as it imports."""
    import seoul_towers_crown as CR
    return CR


def design_level(ctx, tower):
    """A design tower's sky floor (z, j): NEEDLE's its crown room's finished floor (needle_room's level, j the floor line
    nearest it), GUST's the floor line nearest DESIGN_LEVEL_M (as level())."""
    key = tower["key"]
    if DESIGN_KIND[key] != KIND_ROOM:
        return level(ctx, key, DESIGN_LEVEL_M)
    z = crown().needle_room(ctx, tower)["level"]
    return z, round((z - LOBBY_TOP) / FLOOR)


def is_design(tower):
    return tower["source"] == TL.DESIGN


def sky_towers(towers, stem=None):
    """The towers built here: the archive towers and the design towers whose kind is in DESIGN_BUILT; given stem, a
    POD_NOTE line for each design tower left out."""
    out = []
    for t in towers:
        if is_design(t) and DESIGN_KIND[t["key"]] not in DESIGN_BUILT:
            if stem is not None:
                print(POD_NOTE % (stem, t["key"]))
            continue
        out.append(t)
    return out


# ---------------------------------------------------------------------------------------------------- the floor plan
class Floor:
    """One sky floor's plan: its z, the glass line (the floor's outline), the deck (inside the guards), the lift
    layout and the core's faces."""

    def __init__(self, ctx, tower):
        self.ctx, self.tower, self.key = ctx, tower, tower["key"]
        self.design = is_design(tower)
        if self.design:
            self.z, self.j = design_level(ctx, tower)
            self.kind = DESIGN_KIND[self.key]
            if self.kind not in DESIGN_BUILT:
                raise ValueError("seoul_towers_sky: %s's design %s floor isn't built here" % (self.key, self.kind))
        else:
            self.z, self.j = level(ctx, self.key)
        self.top = self.z + BAND_H
        self.lay = LF.lift_layout(ctx, tower)
        if not self.design:
            self.kind = KIND_POD if self.z > tower["top"] else KIND_ENVELOPE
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
            self.glass = ccw(inset(ccw(ST.envelope(tower, self.z)), FLOOR_IN))
            self.ceiling_poly = ccw(inset(ccw(ST.envelope(tower, self.top)), FLOOR_IN))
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

    def faces(self):
        """name -> (outward normal, face centre, unit tangent, half width) of the core's four faces."""
        L, s = self.lay, self.lay["s"]
        vm, um = (L["vb0"] + L["vb1"]) / 2, (L["ub"] + L["um"]) / 2
        hv, hu = (L["vb1"] - L["vb0"]) / 2, (L["um"] - L["ub"]) / 2
        out = dict(hall=((s, 0.0), self.p(L["um"], vm), hv), back=((-s, 0.0), self.p(L["ub"], vm), hv),
                   north=((0.0, 1.0), self.p(um, L["vb1"]), hu), south=((0.0, -1.0), self.p(um, L["vb0"]), hu))
        return {k: (n, c, (-n[1], n[0]), h) for k, (n, c, h) in out.items()}

    def depth(self, face, along=0.0):
        n, c, t, _ = self.faces()[face]
        hit = ray_hit(self.deck, _add(c, t, along), n)
        return 0.0 if hit is None else hit

    def guard_runs(self):
        """The guards' centre-line runs: [(a, b)] plan segments along the glass, GUARD_SET + SHOE / 2 in."""
        line = ccw(inset(self.glass, GUARD_SET + SHOE / 2))
        n = len(line)
        runs = [(line[k], line[(k + 1) % n]) for k in range(n)]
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
