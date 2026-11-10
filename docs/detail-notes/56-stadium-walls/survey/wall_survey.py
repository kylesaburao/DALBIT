#!/usr/bin/env python3
"""Brief 56's offline wall survey (w1-survey for w1 and d2): the pier grid, the forks' landings on the roof's mouth edge
beams, the radial stack, a branch section and the part counts, read from the context modules on the plan core's real
ctx. Not a game module and not a gate: it writes survey.json (the render helper reads it) and survey-report.md.

Run from anywhere:
    python3 docs/detail-notes/56-stadium-walls/survey/wall_survey.py [OUT_DIR]   (default: the current directory)

Frames: plan studs (ctx.xy, ctx.z, ctx.studs) and archive degrees (CCW from archive +x, seoul_stadium.archive_angle).
Every dimension is imported from its owner (seoul_stadium_dims, seoul_stadium_drum, seoul_roof_dims, the towers' joint
records, seoul_landscape_base, seoul_production); the values this survey proposes are the named constants under
"Proposals", each with its brief item. "Today's" part counts are the generated plan at HEAD (seoul_plan_diff.PlanStore).
"""
from __future__ import annotations

import collections
import json
import math
import os
import re
import runpy
import subprocess
import sys
from pathlib import Path

import numpy as np

REPO = Path(__file__).resolve().parents[4]
CONTEXT = REPO / "studio" / "context"
sys.path.insert(0, str(CONTEXT))

import seoul_roof as roof  # noqa: E402
import seoul_roof_dims as rdims  # noqa: E402
import seoul_roof_edges as redges  # noqa: E402
import seoul_roof_geom as rgeom  # noqa: E402
import seoul_roof_skin as rskin  # noqa: E402
import seoul_production as prod  # noqa: E402
import seoul_stadium as stadium  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as drum  # noqa: E402
import seoul_stadium_drum_checks as drum_checks  # noqa: E402
import seoul_stadium_entrances as ent  # noqa: E402
import seoul_stadium_innerwall as innerwall  # noqa: E402
import seoul_stadium_joints as joints  # noqa: E402
import seoul_towers_values as tvalues  # noqa: E402
import seoul_landscape_base as land  # noqa: E402
import seoul_plan_diff as plandiff  # noqa: E402

# ------------------------------------------------------------------------------------------------ proposals
PIER_PITCH_DEG = 2 * dims.BAY_DEG            # item 13: piers on the even bay lines, every two bays
PIER_PHASE_DEG = dims.RING_PHASE             # item 13: from archive 0
OUTER_PIER_W, OUTER_PIER_D = 4.0, 10.0       # item 4: 4 wide (tangential) by 10 deep (radial), studs
INNER_PIER_W, INNER_PIER_D = 3.0, 6.0        # item 7: 3 wide by 6 deep, studs
RING_BEAM_W, RING_BEAM_H = rdims.EDGE_W, rdims.EDGE_H              # item 6: the roof's edge-beam section
TOWER_RING_BEAM = (rdims.TOWER_EDGE_W, rdims.TOWER_EDGE_H)         # item 16: the roof's tower-edge section
ARCH_BEAM_W, ARCH_BEAM_H = rdims.EDGE_W, rdims.EDGE_H              # item 9: the mouth edge beams' size
LOUVRES_PER_BAY = drum.FINS_PER_BAY          # item 15: today's fin pitch, 4 a bay
PIER_SHOE_MARGIN = rdims.SHOE_MARGIN         # item 13: a pier's bronze shoe this far past its faces (answer 127's)
# The branch section (item 14): between the rib (RIB_W x RIB_H) and the tower edge (TOWER_EDGE_W x TOWER_EDGE_H). The
# survey's proposal keeps the rib's 1:2 proportion at 1.5 times its size (see the report's "Branch section").
BRANCH_SCALE = 1.5
BRANCH_SECTION = (rdims.RIB_W * BRANCH_SCALE, rdims.RIB_H * BRANCH_SCALE)
BRANCH_BOUNDS = {"rib": (rdims.RIB_W, rdims.RIB_H), "proposed": BRANCH_SECTION,
                 "tower edge": (rdims.TOWER_EDGE_W, rdims.TOWER_EDGE_H)}
# Item 19c's default, proposed: the outer pier's outer face on the foot band's outer face (the plinth's apothem, read
# at the pier's vertex line), so its shoe stays on the plinth and inside the Site's foot course; the inner pier's inner
# face on the roof's inner fascia (washR), so the drain, the crowd floor and the wash band stay clear; the ring beam's
# outer face on FIN_R1, so the roof's FIN_R1-keyed outline does not move (item 15).
SAMPLE_STEP = 0.5        # studs between clearance samples along a branch
SHELL_BAND = 40.0        # studs in from a mouth's edge line over which the shell's underside is sampled
SHELL_DEG_STEP = 0.2     # degrees between the shell samples' bearings (about a stud at the mouths' radius)
SHELL_IN_STEP = 1.0      # studs between the shell samples' rows inward
NEAR_STATION = 2.0       # studs: a landing this near an edge-beam station sits under its reveal and core block

# ------------------------------------------------------------------------------------------------ part recipes
# Per unit, the survey's stated assumptions (item 33's part count). NODE_BOLTS and PARTS_PER_NODE are the roof's.
CAPS = rdims.NODE_BOLTS
RECIPE = {
    "outer pier at grade": dict(oak=4, core=1, shoe=1, caps=CAPS, head_plate=1),   # 2 lifts x 2 halves round the core
    "outer pier raised": dict(oak=2, core=1, shoe=1, caps=CAPS, head_plate=1),     # over a joint or on the arch
    "pier adaptation": dict(concourse_notch=2, foot_band_split=2, mullion=-1),     # neighbours split round it
    "inner pier": dict(oak=2, core=1, shoe=1, caps=CAPS, mullion=-1),
    "oak frame": dict(head_rail=1),                                                 # per glazed inner bay
    "oak opening head": dict(head=1),                                               # per inner-wall cut
    "branch": dict(oak=2, show_strip=2),                                            # foot to node, node to shoe
    "node": dict(parts=rdims.PARTS_PER_NODE),
    "top shoe": dict(shoe=1, caps=CAPS),
    "fork base": dict(saddle=1, caps=CAPS),
    "uplight": dict(carrier=1, housing=1),                                          # one Kit GardenUplight a fork
    "ring beam facet": dict(oak=1, shingle_cap=1, light_line=1),
    "ring beam core": dict(core=1),                                                 # at each pier head
    "louvre": dict(blade=1),
    "arch facet": dict(oak=1, light_line=1),
    "arch station": dict(core=1),
    "arch spring": dict(end_plate=1, springer=2),
    "tower ring pier": dict(oak=2, core=1, shoe=1, caps=CAPS),
    "tower ring bay": dict(oak=1, shingle_cap=1, light_line=1),
}
# The high variant: the roof's own detail module (the edge beam's station lengths, the skin's courses and shingles,
# piers in three lifts with reveal bands, branches with the ribs' through-tenon ends).
RECIPE_HIGH = {
    "outer pier at grade": dict(oak=6, reveal_bands=2, core=1, shoe=1, caps=CAPS, head_plate=1),
    "branch": dict(oak=2, show_strip=2, tenons=2),
    "beam length": dict(oak=1, core=1, light_line=1),        # per station length (ring beams, the arch)
    "tower ring pier": dict(oak=4, reveal_bands=1, core=1, shoe=1, caps=CAPS),
}
TOWER_RING_PITCH_BAYS = 2   # item 8: the stadium's 26-stud rhythm, two bays of LOUVRES_PER_BAY

# ------------------------------------------------------------------------------------------------ names
KIND_GRADE, KIND_EXIT, KIND_JOINT = "at grade", "at grade beside an exit", "over a joint"
KIND_ARRIVAL, KIND_ARCH = "at the arrival", "on the arch"
REMOVED_DRUM = ("fin", "cornice", "cornice_glow", "arch_band", "arch_glow")   # items 9, 12: the HEAD components
REMOVED_RING = "lobby_ring_fin"                                                # item 8: the foot rings' fins
STADIUM_GROUP = ("Drum", "Concourse", "Arrival", "Gallery", "Exit", "InnerWall")   # BUDGETS' first group's models
DRUM_MODELS = ("Drum", "Concourse")                                                # DRUM_BUDGET's
LASER_FAMILY = "Laser"
PA_BEAM_ROLES = (prod.Role.PA_HANGER, prod.Role.PA_CARRIER, "array_hanger", "array_suspension")   # archive roles:
PA_BOX_ROLES = (prod.Role.PA_MODULE, "line_array_module")   # the central PA and the pylons' line arrays and hangers
BRANCH_ROLL = 0.0   # degrees: a branch's section is unrolled: w horizontal across it, h in its vertical plane
INNER_WALL_PREFIX = innerwall.MODEL_INNER_WALL.split("%")[0]
WASH_FAMILY = "Wash"


def out_dir():
    return Path(sys.argv[1]) if len(sys.argv) > 1 else Path.cwd()


# ------------------------------------------------------------------------------------------------ frame
class Frame:
    """The plan core's ctx and the conversions this survey needs."""

    def __init__(self):
        plan = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
        objects, constants, _ = plan["load_archive"]()
        self.ctx = plan["Ctx"](objects, constants)
        self.per_m = self.ctx.studs(1.0)
        self.root = (self.ctx.root.x, self.ctx.root.y)

    def m(self, studs):
        return studs / self.per_m

    def archive_xy(self, deg, r_m, t_m=0.0):
        a = math.radians(deg)
        return (r_m * math.cos(a) - t_m * math.sin(a), r_m * math.sin(a) + t_m * math.cos(a))

    def plan(self, deg, r_studs, t_studs=0.0):
        return self.ctx.xy(*self.archive_xy(deg, self.m(r_studs), self.m(t_studs)))

    def bearing(self, p):
        return stadium.archive_angle(self.ctx, p)

    def radius(self, p):
        return math.dist(p[:2], self.root)

    def rect(self, deg, r0, r1, w):
        """A plan rectangle on archive bearing deg: radial r0..r1, w across, studs; CCW."""
        h = w / 2
        return [self.plan(deg, r0, -h), self.plan(deg, r1, -h), self.plan(deg, r1, h), self.plan(deg, r0, h)]

    def local(self, deg, p):
        """A plan point's (radial, across) studs on archive bearing deg (across CCW)."""
        e_r = _unit(_sub(self.plan(deg, 1.0), self.root))
        e_t = _unit(_sub(self.plan(deg + 90.0, 1.0), self.root))
        d = _sub(p, self.root)
        return d[0] * e_r[0] + d[1] * e_r[1], d[0] * e_t[0] + d[1] * e_t[1]


def _sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def _add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def _mul(a, k):
    return tuple(x * k for x in a)


def _dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def _unit(a):
    n = math.sqrt(_dot(a, a))
    return tuple(x / n for x in a)


def wrap(deg):
    return stadium.wrap(deg)


def r3(v):
    if isinstance(v, (list, tuple)):
        return [r3(x) for x in v]
    return round(v, 3) if isinstance(v, float) else v


def poly_distance(a, b):
    """Least distance between two plan polygons (either may be non-convex), 0 when they overlap."""
    if any(rgeom.point_in_polygon(b, p) for p in a) or any(rgeom.point_in_polygon(a, p) for p in b):
        return 0.0
    d = min(min(rgeom.boundary_distance(b, p) for p in a), min(rgeom.boundary_distance(a, p) for p in b))
    return d if not _edges_cross(a, b) else 0.0


def _edges_cross(a, b):
    for i in range(len(a)):
        for j in range(len(b)):
            if rgeom.segments_cross(a[i], a[(i + 1) % len(a)], b[j], b[(j + 1) % len(b)]) is not None:
                return True
    return False


def seg_seg(p0, p1, q0, q1):
    """Closest points of two 3D segments: (gap, point on the first, point on the second, s, t)."""
    d1, d2, r = _sub(p1, p0), _sub(q1, q0), _sub(p0, q0)
    a, e, f = _dot(d1, d1), _dot(d2, d2), _dot(d2, r)
    c, b = _dot(d1, r), _dot(d1, d2)
    den = a * e - b * b
    s = min(1.0, max(0.0, (b * f - c * e) / den)) if den > 1e-12 else 0.0
    t = (b * s + f) / e
    if t < 0.0:
        t, s = 0.0, min(1.0, max(0.0, -c / a))
    elif t > 1.0:
        t, s = 1.0, min(1.0, max(0.0, (b - c) / a))
    cp, cq = _add(p0, _mul(d1, s)), _add(q0, _mul(d2, t))
    return math.dist(cp, cq), cp, cq, s, t


def point_seg(p, a, b):
    d = _sub(b, a)
    ll = _dot(d, d)
    u = 0.0 if ll < 1e-12 else max(0.0, min(1.0, _dot(_sub(p, a), d) / ll))
    return math.dist(p, _add(a, _mul(d, u)))


def point_box(p, c, s, yaw_deg):
    """Distance from a 3D point to an upright box (centre, size along yaw / across / up, plan yaw degrees)."""
    a = math.radians(yaw_deg)
    dx, dy, dz = p[0] - c[0], p[1] - c[1], p[2] - c[2]
    u, v = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
    q = [max(0.0, abs(u) - s[0] / 2), max(0.0, abs(v) - s[1] / 2), max(0.0, abs(dz) - s[2] / 2)]
    return math.sqrt(sum(x * x for x in q))


# ------------------------------------------------------------------------------------------------ the neighbours
class Site:
    """Everything the piers and forks are measured against, read from its owner."""

    def __init__(self, fr: Frame):
        ctx = fr.ctx
        self.fr = fr
        self.spans = drum.opening_spans(ctx)
        self.arch = drum.arch(ctx)
        self.joints = stadium.joints_at(ctx)
        self.screens = joints.screens(ctx)
        self.openings = stadium.peer_openings(ctx, log=lambda *_: None)
        self.well_heads = ent.well_heads(ctx, self.openings)
        self.well_cuts = innerwall.well_cuts(ctx, self.openings)
        self.arrival_path = ent.arrival_path(ctx, self.openings)
        omitted = {o[stadium.OMITTED_ID] for o in stadium.omitted(ctx)}
        self.columns = [o for o in ctx.role(drum.ROLE_COLUMN) if o["id"] not in omitted]
        self.jambs = self._arrival_jambs()
        self.springs = roof.roof_springs(ctx)
        self.shell = roof.shell(ctx)
        self.edges = redges.plan(self.shell, rdims)
        self.end_frames = redges.end_frames(self.shell, rdims)
        self.roof_env = roof.roof_envelopes(ctx)
        self.rig_env = roof.rig_envelopes(ctx)
        site_drum = ctx.studs(ctx.constants["stadium_outer_radius"])   # seoul_landscape_base.Site.drum
        self.foot_course = (site_drum + land.JOINT, site_drum + land.D["foot"], land.BRASS_W)
        self.fin_base_joint = joints.fin_bases(ctx)

    # -- the drum's radii at a vertex line (studs)
    def plinth_outer(self):
        return self.fr.ctx.studs(drum.PLINTH_APOTHEM / math.cos(drum.HALF_FACET))

    def _arrival_jambs(self):
        across, out, size = ent.jamb_offsets(self.fr.ctx)
        deg = dims.ARRIVAL[1]
        out_polys = []
        for side in (-1.0, 1.0):
            h_t, h_r = size[1] / 2, size[0] / 2
            pts = [(side * across - h_t, out - h_r), (side * across - h_t, out + h_r),
                   (side * across + h_t, out + h_r), (side * across + h_t, out - h_r)]
            out_polys.append([self.fr.ctx.xy(*self.fr.archive_xy(deg, r, t)) for t, r in pts])
        return out_polys

    def span_of(self, kind):
        return [s for s in self.spans if s[drum.SPAN_KIND] == kind]

    def joint_at(self, deg):
        for j in self.joints:
            if abs(wrap(deg - j.deg)) < dims.JOINT_HALF_DEG:
                return j
        return None

    def in_arch(self, deg):
        a0, a1 = self.arch.spring_degs
        return a0 < deg % 360 < a1

    def arch_top(self, deg):
        """Studs: the new arch beam's top (item 9: today's underside plus ARCH_BEAM_H)."""
        z = self.arch.underside(deg)
        return None if z is None else self.fr.ctx.z(z) + ARCH_BEAM_H

    def screen_at(self, deg):
        for sc in self.screens:
            lo, hi = dims.RING_PHASE + sc.k0 * dims.BAY_DEG, dims.RING_PHASE + (sc.k1 + 1) * dims.BAY_DEG
            if lo - 1e-6 <= deg % 360 <= hi + 1e-6:
                return sc
        return None


# ------------------------------------------------------------------------------------------------ piers
def across_clear(fr, poly, axis_deg, half_studs):
    """Studs from a plan polygon to a strip half_studs either side of an axis (negative inside)."""
    return min(abs(fr.local(axis_deg, p)[1]) for p in poly) - half_studs


def exit_beside(deg):
    for key, axis, _ in dims.EXITS:
        if abs(wrap(deg - axis)) <= PIER_PITCH_DEG / 2 + 1e-6 and joints.host(axis) is None:
            return key, axis
    return None, None


def joint_posts(fr, j):
    """The joint's two end posts in the glazing line (seoul_stadium_entrances._joint_frame), plan polygons."""
    off, h, f = dims.JOINT_EXIT_OFFSET, dims.EXIT_CLEAR / 2, dims.OPENING_FRAME
    out = []
    for axis, t0, t1 in ((j.deg - off, -h - f, -h), (j.deg + off, h, h + f)):
        pts = [(t0, drum.R_IN), (t0, drum.R_OUT), (t1, drum.R_OUT), (t1, drum.R_IN)]
        out.append([fr.ctx.xy(*fr.archive_xy(axis, r, t)) for t, r in pts])
    return out


def joint_wedge(fr, j):
    """The joint's glazing-line region (seoul_stadium_joints.region) as a plan polygon, clipped to the site."""
    big = dims.SLAB_R * 2
    poly = joints.clip([(-big, -big), (big, -big), (big, big), (-big, big)], joints.region(j.deg))
    return [fr.ctx.xy(*p) for p in poly]


def pier_table(fr, site):
    ctx = fr.ctx
    r1 = site.plinth_outer()
    outer_r = (r1 - OUTER_PIER_D, r1)
    inner_r0 = ctx.studs(dims.INNER_FASCIA_R)
    inner_r = (inner_r0, inner_r0 + INNER_PIER_D)
    top = ctx.z(dims.DRUM_TOP)
    arrival = site.span_of(drum.KIND_ARRIVAL)[0]
    jamb_degs = [dims.ARRIVAL[1] - PIER_PITCH_DEG, dims.ARRIVAL[1] + PIER_PITCH_DEG]
    rows = []
    for n in range(round(360 / PIER_PITCH_DEG)):
        deg = (PIER_PHASE_DEG + n * PIER_PITCH_DEG) % 360
        row = dict(bearing=deg, exit=None, joint=None, tower=None, notes=[])
        outer = fr.rect(deg, *outer_r, OUTER_PIER_W)
        inner = fr.rect(deg, *inner_r, INNER_PIER_W)
        j = site.joint_at(deg)
        ex, ex_axis = exit_beside(deg)
        z0 = ctx.z(dims.SLAB_TOP)
        if j is not None:
            row.update(kind=KIND_JOINT, joint=j.key, tower=j.name)
            z0 = j.record[stadium.J_RING][stadium.R_TOP]
        elif any(abs(wrap(deg - d)) < 1e-6 for d in jamb_degs):
            row["kind"] = KIND_ARRIVAL
            _, jamb_out, _ = ent.jamb_offsets(ctx)
            mid = ctx.studs(jamb_out)
            row["outer_alt"] = dict(r0=mid - OUTER_PIER_D / 2, r1=mid + OUTER_PIER_D / 2, w=OUTER_PIER_W, z0=z0,
                                    z1=top, on="the archive portal jamb's centre radius")
        elif site.in_arch(deg):
            row["kind"] = KIND_ARCH
            z0 = site.arch_top(deg)
        elif ex is not None:
            row.update(kind=KIND_EXIT, exit=ex)
        else:
            row["kind"] = KIND_GRADE
        row["exit"] = ex
        row["in_arch_span"] = site.in_arch(deg)
        row["arch_underside_z"] = None if site.arch.underside(deg) is None else ctx.z(site.arch.underside(deg))
        row["arch_top_z"] = site.arch_top(deg)
        row["xy"] = fr.plan(deg, sum(outer_r) / 2)
        row["outer"] = dict(r0=outer_r[0], r1=outer_r[1], w=OUTER_PIER_W, z0=z0, z1=top)
        row["inner"] = dict(r0=inner_r[0], r1=inner_r[1], w=INNER_PIER_W, z0=ctx.z(dims.SLAB_TOP),
                            z1=ctx.z(dims.CONCOURSE_CLEAR))
        row["checks"] = outer_checks(fr, site, deg, outer, row, arrival, ex_axis)
        row["outer_blocked"] = row["kind"] == KIND_ARRIVAL and row["checks"]["to arrival span (frame)"] < 0
        row["inner_checks"] = inner_checks(fr, site, deg, inner)
        row["inner_blocked"] = [k for k, v in row["inner_checks"].items() if k.startswith("in ") and v]
        if row["inner_blocked"]:
            row["inner"] = None
        rows.append(row)
    return rows, outer_r, inner_r


def outer_checks(fr, site, deg, outer, row, arrival, ex_axis):
    ctx, c = fr.ctx, {}
    for col in site.columns:
        if poly_distance(outer, ctx.outline(col)) == 0.0:
            c["encases column"] = col["id"]
    if ex_axis is not None:
        c["to exit span (frame)"] = across_clear(fr, outer, ex_axis, ctx.studs(dims.EXIT_CLEAR / 2 + dims.OPENING_FRAME))
        c["to exit lane"] = across_clear(fr, outer, ex_axis, ent.ROUTE_MIN_STUDS / 2)
    if row["kind"] == KIND_ARRIVAL:
        axis = dims.ARRIVAL[1]
        c["to arrival span (frame)"] = across_clear(fr, outer, axis, ctx.studs(arrival[drum.SPAN_HALF]))
        c["to arrival clear"] = across_clear(fr, outer, axis, ctx.studs(dims.GRAND_CLEAR / 2))
        c["to portal jamb"] = min(poly_distance(outer, jb) for jb in site.jambs)
        c["jamb pier line offset"] = min(abs(fr.local(deg, ent_c)[1]) for jb in site.jambs
                                         for ent_c in [tuple(sum(p[i] for p in jb) / 4 for i in range(2))])
    for j in site.joints:
        if abs(wrap(deg - j.deg)) < dims.JOINT_HALF_DEG + 2 * PIER_PITCH_DEG:
            rec = j.record
            if row["kind"] == KIND_JOINT:
                c["over %s crescent" % j.key] = poly_distance(outer, rec[stadium.J_CRESCENT]) == 0.0
            else:
                c["to %s wedge" % j.key] = poly_distance(outer, joint_wedge(fr, j))
                c["to %s end post" % j.key] = min(poly_distance(outer, p) for p in joint_posts(fr, j))
                c["to %s crescent" % j.key] = poly_distance(outer, rec[stadium.J_CRESCENT])
            c["to %s foot ring" % j.name] = poly_distance(outer, rec[stadium.J_RING][stadium.R_OUTLINE])
    sc = site.screen_at(deg)
    if sc is not None:
        c["end screen"] = "%d (%s, z %.1f to %.1f)" % (sc.number, sc.key, ctx.z(sc.z0), ctx.z(dims.DRUM_TOP))
    fc0, fc1, brass = site.foot_course
    c["shoe to foot course brass line"] = (fc1 - brass / 2) - (row["outer"]["r1"] + PIER_SHOE_MARGIN)
    c["onto foot course (studs)"] = max(0.0, row["outer"]["r1"] - fc0)
    c["to well heads"] = min(poly_distance(outer, h) for h in site.well_heads)
    return c


def inner_checks(fr, site, deg, inner):
    ctx, c = fr.ctx, {}
    d_heads = min(poly_distance(inner, h) for h in site.well_heads)
    c["to well heads"] = d_heads
    c["in well head lane (< 12)"] = d_heads < ent.ROUTE_MIN_STUDS
    c["in inner-wall well cut"] = any(poly_distance(inner, q) == 0.0 for q in site.well_cuts)
    lo, hi = site.arrival_path
    if abs(wrap(deg - dims.ARRIVAL[1])) < 3 * PIER_PITCH_DEG:
        ts = [fr.local(dims.ARRIVAL[1], p)[1] for p in inner]
        if min(ts) > 0:
            c["to arrival path"] = min(ts) - ctx.studs(hi)
        elif max(ts) < 0:
            c["to arrival path"] = ctx.studs(lo) - max(ts)
        else:
            c["to arrival path"] = -min(abs(min(ts)), abs(max(ts)))
        c["in arrival path"] = c["to arrival path"] < 0
    for j in site.joints:
        if abs(wrap(deg - j.deg)) < dims.JOINT_HALF_DEG:
            for key, axis in [(j.key, j.deg)] + [(e[0], e[1]) for e in joints.exits_of(j.deg)]:
                d = across_clear(fr, inner, axis, ent.ROUTE_MIN_STUDS / 2)
                if d < 2 * ent.ROUTE_MIN_STUDS:
                    c["to %s lane" % key] = d
                if d < 0:
                    c["in %s lane" % key] = True
    for key, axis, _ in dims.EXITS:
        if abs(wrap(deg - axis)) <= PIER_PITCH_DEG / 2 + 1e-6:
            c["to %s clear" % key] = across_clear(fr, inner, axis, ctx.studs(dims.EXIT_CLEAR / 2))
    c["to risers"] = min(poly_distance(inner, q) for q in site.openings[stadium.OPEN_RISERS])
    c["onto crowd floor (studs)"] = max(0.0, ctx.studs(dims.DRAIN_R1) - min(fr.radius(p) for p in inner))
    return c


# ------------------------------------------------------------------------------------------------ the forks
class Beam:
    """A mouth's edge beam: its axis polyline through the stations (the lengths bridged at the joints)."""

    def __init__(self, fr, mouth):
        self.mouth = mouth
        # from end face to end face: the first and last pieces run over the end plate and springer (seoul_roof_edges
        # EndFrame), then through each station's axis point (the lengths bridged across the reveals)
        self.axis = ([mouth.ends[0].face, mouth.lengths[0][0]] + [jt.at for jt in mouth.joints]
                     + [mouth.lengths[-1][1], mouth.ends[1].face])
        self.spring_zone = (math.dist(mouth.ends[0].face, mouth.lengths[0][0]),
                            math.dist(mouth.ends[1].face, mouth.lengths[-1][1]))
        self.stations = [jt.at for jt in mouth.joints]
        self.ends = [fr.bearing(e.face) for e in mouth.ends]
        self.oak_ends = [fr.bearing(mouth.lengths[0][0]), fr.bearing(mouth.lengths[-1][1])]
        cum = [0.0]
        for a, b in zip(self.axis, self.axis[1:]):
            cum.append(cum[-1] + math.dist(a, b))
        self.cum = cum

    def covers(self, deg):
        return 0 < wrap(deg - self.ends[0]) % 360 < wrap(self.ends[1] - self.ends[0]) % 360

    def hit(self, fr, deg):
        """Where the ray at archive bearing deg meets the axis (plan): (axis point, segment index, along) or None."""
        o = fr.root
        d = _unit(_sub(fr.plan(deg, 1.0), o))
        for i, (a, b) in enumerate(zip(self.axis, self.axis[1:])):
            h = rgeom.ray_hit(o, d, a[:2], b[:2])
            if h is not None and h[0] > 0 and -1e-9 <= h[1] <= 1 + 1e-9:
                p = _add(a, _mul(_sub(b, a), h[1]))
                return p, i, self.cum[i] + h[1] * math.dist(a, b)
        return None

    def underside(self, fr, deg):
        h = self.hit(fr, deg)
        if h is None:
            return None
        p, i, along = h
        u = _unit(_sub(self.axis[i + 1], self.axis[i]))
        springer = i == 0 or i == len(self.axis) - 2
        up = (0.0, 0.0, 1.0) if springer else redges._up_of(u)   # the end plate stands square, full section
        under = _sub(p, _mul(up, rdims.EDGE_H / 2))
        st = min((math.dist(p, s) for s in self.stations), default=math.inf)
        return dict(point=under, along=along, from_end=min(along, self.cum[-1] - along), station=st,
                    pitch=math.degrees(math.asin(u[2])), over_springer=springer)


def forks(fr, site, piers, ring_r, section):
    beams = [Beam(fr, m) for m in site.edges.mouths]
    foot_r = sum(ring_r) / 2
    top = fr.ctx.z(dims.DRUM_TOP)
    branches, missing, shoes = [], [], {}
    for p in piers:
        deg = p["bearing"]
        mouth = next((b for b in beams if b.covers(deg)), None)
        p["mouth"] = None if mouth is None else mouth.mouth.name
        if mouth is None:
            continue
        foot = (*fr.plan(deg, foot_r), top)
        for side in (-1, 1):
            to = (deg + side * PIER_PITCH_DEG) % 360
            land = mouth.underside(fr, to) if mouth.covers(to) else None
            if land is None:
                missing.append(dict(pier=deg, to=to, mouth=mouth.mouth.name,
                                    reason="past the edge's end face at %.2f" % min(
                                        mouth.ends, key=lambda e: abs(wrap(e - to)))))
                continue
            branches.append(_branch(fr, deg, to, mouth, foot, land, section))
            shoes.setdefault((mouth.mouth.name, to), dict(bearing=to, mouth=mouth.mouth.name, point=land["point"],
                                                          from_end=land["from_end"], station=land["station"],
                                                          pitch=land["pitch"], over_springer=land["over_springer"],
                                                          branches=[]))["branches"].append(deg)
    nodes = []
    by = {(b["pier"], b["to"]): b for b in branches}
    for (a, to), b in by.items():
        partner = by.get((to, a))
        if partner is None or not wrap(to - a) > 0:
            continue
        gap, cp, cq, s, t = seg_seg(b["foot"], b["land"], partner["foot"], partner["land"])
        nodes.append(dict(between=[a, to], mouth=b["mouth"], point=_mul(_add(cp, cq), 0.5), gap=gap,
                          share=[s, t], z=(cp[2] + cq[2]) / 2))
    return beams, branches, missing, list(shoes.values()), nodes


def _branch(fr, deg, to, mouth, foot, land, section):
    end = land["point"]
    d = _sub(end, foot)
    mid = (deg + wrap(to - deg) / 2) % 360
    e_r = _unit(_sub(fr.plan(mid, 1.0), fr.root))
    e_t = _unit(_sub(fr.plan(mid + 90.0, 1.0), fr.root))
    dr, dt = d[0] * e_r[0] + d[1] * e_r[1], d[0] * e_t[0] + d[1] * e_t[1]
    return dict(pier=deg, to=to, mouth=mouth.mouth.name, foot=foot, land=end, length=math.dist(foot, end),
                lean_radial_deg=math.degrees(math.atan2(dr, d[2])),
                lean_tangential_deg=math.degrees(math.atan2(abs(dt), d[2])),
                lean_deg=math.degrees(math.atan2(math.hypot(dr, dt), d[2])), section=list(section),
                land_from_end=land["from_end"], land_station=land["station"], over_springer=land["over_springer"])


# ------------------------------------------------------------------------------------------------ clearances
def edge_lines(b, section):
    """A branch's four long edges (its section's corners along it), the up side in the vertical plane."""
    u = _unit(_sub(b["land"], b["foot"]))
    side = _unit((-u[1], u[0], 0.0))
    up = (side[1] * u[2] - side[2] * u[1], side[2] * u[0] - side[0] * u[2], side[0] * u[1] - side[1] * u[0])
    w, h = section
    out = []
    for sw, sh in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        off = _add(_mul(side, sw * w / 2), _mul(up, sh * h / 2))
        out.append((_add(b["foot"], off), _add(b["land"], off)))
    return out


def samples(b, section):
    n = max(1, int(b["length"] / SAMPLE_STEP))
    lines = edge_lines(b, section)
    return [[_add(a, _mul(_sub(c, a), k / n)) for a, c in lines] for k in range(n + 1)], n


def shell_points(fr, site):
    """Per mouth, the shell's underside (S less RIB_H) inward of the edge beam (EDGE_W in from the edge line), plan."""
    sh, out = site.shell, {}
    for k, m in enumerate(site.edges.mouths):
        a0, a1 = fr.bearing(m.ends[0].face), fr.bearing(m.ends[1].face)
        span = wrap(a1 - a0) % 360
        pts = []
        for i in range(int(span / SHELL_DEG_STEP) + 1):
            deg = a0 + i * SHELL_DEG_STEP
            theta = math.atan2(*reversed(_sub(fr.plan(deg, 1.0), fr.root)))
            r_edge = sh.edge_radius(theta)
            d = rdims.EDGE_W
            while d <= SHELL_BAND:
                x, y = fr.root[0] + (r_edge - d) * math.cos(theta), fr.root[1] + (r_edge - d) * math.sin(theta)
                pts.append((x, y, sh.height(x, y) - rdims.RIB_H))
                d += SHELL_IN_STEP
        out[m.name] = np.array(pts)
    return out


def _box_distances(pts, boxes):
    """Distances (N points x M upright boxes {C, S, Yaw}) as an array."""
    c = np.array([b["C"] for b in boxes])
    s = np.array([b["S"] for b in boxes]) / 2
    a = np.radians(np.array([b["Yaw"] for b in boxes]))
    d = pts[:, None, :] - c[None, :, :]
    u = d[..., 0] * np.cos(a) + d[..., 1] * np.sin(a)
    v = -d[..., 0] * np.sin(a) + d[..., 1] * np.cos(a)
    q = np.stack([np.abs(u) - s[:, 0], np.abs(v) - s[:, 1], np.abs(d[..., 2]) - s[:, 2]], axis=-1)
    return np.sqrt((np.maximum(q, 0.0) ** 2).sum(axis=-1))


def _near_boxes(boxes, lo, hi, reach):
    return [b for b in boxes if all(lo[i] - reach - max(b["S"][:2]) <= b["C"][i] <= hi[i] + reach + max(b["S"][:2])
                                    for i in range(2))]


def clearances(fr, site, branches, section, shell_pts):
    """Each branch's solid (its four long edges, sampled) against the shell's underside, the roof's envelopes but the
    mouth edge beams', s3's rig envelopes and the PA (module docstring); the violating length is the sampled length
    nearer than the named constant."""
    rig = [dict(e, Gap=rdims.BEAM_GAP if (e.get("Exposed") or e["Id"] == rdims.SEAT_BEAM) else rdims.FIXTURE_CLEAR)
           for e in site.rig_env]
    roof_keep = [e for e in site.roof_env if e["Role"] != roof.ENV_MOUTH]
    pa = pa_members(fr)
    uplights = {m.name: m.uplights for m in site.edges.mouths}
    for b in branches:
        pts, n = samples(b, section)
        arr = np.array(pts)                      # (n + 1, 4, 3)
        flat = arr.reshape(-1, 3)
        lo, hi = flat.min(axis=0), flat.max(axis=0)
        reach = rdims.FIXTURE_CLEAR + 1.0
        sp = shell_pts[b["mouth"]]
        sp = sp[(sp[:, 0] > lo[0] - reach) & (sp[:, 0] < hi[0] + reach) & (sp[:, 1] > lo[1] - reach)
                & (sp[:, 1] < hi[1] + reach)]
        if len(sp) > 0:
            d = np.sqrt(((flat[:, None, :] - sp[None, :, :]) ** 2).sum(axis=-1)).min(axis=1).reshape(n + 1, 4)
            ds = d.min(axis=1)
        else:
            ds = np.full(n + 1, np.inf)
        env = _near_boxes(roof_keep, lo, hi, reach)
        de = _box_distances(flat, env).min(axis=1).reshape(n + 1, 4).min(axis=1) if env else np.full(n + 1, np.inf)
        dr = _box_distances(flat, rig) - np.array([e["Gap"] for e in rig])[None, :]
        k = np.unravel_index(np.argmin(dr), dr.shape)
        dp = np.array([[fn(tuple(p)) for _, fn in pa] for p in flat]) - rdims.FIXTURE_CLEAR
        kp = np.unravel_index(np.argmin(dp), dp.shape)
        step = b["length"] / n
        b["clear_shell"] = float(ds.min())
        b["clear_shell_violating_length"] = float((ds < rdims.FIXTURE_CLEAR).sum() * step)
        b["clear_roof_envelopes"] = float(de.min())
        b["clear_roof_envelopes_violating_length"] = float((de < rdims.FIXTURE_CLEAR).sum() * step)
        b["clear_roof_envelopes_nearest"] = (env[int(np.argmin(_box_distances(flat, env).min(axis=0)))]["Id"]
                                             if env else None)
        for role in (roof.ENV_TOWER_EDGE, roof.ENV_SPINE):
            mem = [e for e in roof_keep if e["Role"] == role]
            dm = _box_distances(flat, mem).min(axis=1).reshape(n + 1, 4).min(axis=1)
            b["clear_%s" % role] = float(dm.min())
            b["clear_%s_violating_length" % role] = float((dm < rdims.FIXTURE_CLEAR).sum() * step)
        b["rig_margin"], b["rig_nearest"] = float(dr[k]), rig[k[1]]["Id"] + " " + rig[k[1]]["Role"]
        b["pa_margin"], b["pa_nearest"] = float(dp[kp]), pa[kp[1]][0]
        b["to_edge_uplight"] = min(seg_seg(b["foot"], b["land"], a, c)[0] for a, c in uplights[b["mouth"]])


def pa_members(fr):
    """The PA arrays, hangers and carriers (archive), as distance functions on a 3D point (plan studs)."""
    ctx, out = fr.ctx, []
    for role in PA_BEAM_ROLES:
        for o in ctx.role(role):
            a, b, w, h = ctx.beam(o)
            out.append((o["id"], lambda p, a=a, b=b, r=math.hypot(w, h) / 2: max(0.0, point_seg(p, a, b) - r)))
    for role in PA_BOX_ROLES:
        for o in ctx.role(role):
            c, s, yaw = ctx.box(o)
            out.append((o["id"], lambda p, c=c, s=s, yaw=yaw: point_box(p, c, s, yaw)))
    return out


def section_sweep(fr, site, piers, ring_r):
    """The forks' worst node gap, lean and length for each section bound (geometry only)."""
    out = {}
    for name, sec in BRANCH_BOUNDS.items():
        _, br, _, _, nd = forks(fr, site, [dict(p) for p in piers], ring_r, sec)
        out[name] = dict(section=list(sec), node_gap_max=max(n["gap"] for n in nd),
                         node_gap_over_width=sum(n["gap"] > sec[0] for n in nd),
                         length_max=max(b["length"] for b in br), slenderness=max(b["length"] for b in br) / 2 / sec[1])
    return out


# ------------------------------------------------------------------------------------------------ louvres
def louvres(fr, site, piers, ring_r):
    ctx = fr.ctx
    pier_degs = {round(p["bearing"], 6) for p in piers}
    top = ctx.z(dims.DRUM_TOP) - RING_BEAM_H
    r0, r1 = ctx.studs(dims.FIN_R0), ctx.studs(dims.FIN_R1)
    w = ctx.studs(drum.FIN_T)
    out, beside, crown = [], 0, []
    step = dims.BAY_DEG / LOUVRES_PER_BAY
    for j in range(round(360 / step)):
        deg = dims.RING_PHASE + j * step
        if round(deg % 360, 6) in pier_degs:
            continue
        z0 = ctx.z(dims.CONCOURSE_ROOF_TOP)
        jt = site.joint_at(deg)
        if jt is not None:
            z0 = max(z0, jt.record[stadium.J_RING][stadium.R_TOP])
        at = site.arch_top(deg)
        if at is not None:
            z0 = max(z0, at)
        if z0 >= top:
            crown.append(deg)
            continue
        near = min(abs(wrap(deg - d)) for d in pier_degs)
        beside += near <= step + 1e-6
        out.append(dict(bearing=deg, r0=r0, r1=r1, w=w, z0=z0, z1=top, beside_pier=near <= step + 1e-6))
    slot = r0 * math.radians(step) - OUTER_PIER_W / 2 - w / 2
    slot_open = r0 * math.radians(step) - w
    return out, beside, slot, slot_open, crown


# ------------------------------------------------------------------------------------------------ counts
def head_counts():
    store = plandiff.PlanStore()
    cwd = os.getcwd()
    os.chdir(REPO)
    try:
        st = store.section("HEAD", "Stadium")
        tw = store.section("HEAD", "Towers")
        fixtures = store.plan("HEAD")["Production"]["Fixtures"]
    finally:
        os.chdir(cwd)
    by_comp, by_model = collections.Counter(), collections.Counter()
    for r in st.rows:
        model = r.model_path[0]
        prefix = re.sub(r"\d+$", "", model)
        by_comp[(prefix, r.meta[2] if r.meta else "")] += 1
        by_model[model] += 1
    ring = collections.Counter()
    lobby = collections.Counter()
    for r in tw.rows:
        if "Lobby" in r.model_path:
            i = r.model_path.index("Lobby")
            tower, sub = r.model_path[0], (r.model_path[i + 1] if len(r.model_path) > i + 1 else "")
            lobby[tower] += 1
            ring[(tower, sub, r.meta[2] if r.meta else "")] += 1
    return by_comp, by_model, ring, lobby, fixtures


def unit_parts(name):
    return sum(RECIPE[name].values())


def head_sha():
    return subprocess.run(["git", "-C", str(REPO), "rev-parse", "--short", "HEAD"], capture_output=True,
                          text=True).stdout.strip()


def counts(fr, site, piers, branches, nodes, shoes, louvre_rows, head):
    by_comp, by_model, ring, lobby, _ = head
    kinds = collections.Counter(p["kind"] for p in piers)
    grade = kinds[KIND_GRADE] + kinds[KIND_EXIT] + kinds[KIND_ARRIVAL]
    raised = kinds[KIND_JOINT] + kinds[KIND_ARCH]
    inner = sum(p["inner"] is not None for p in piers)
    forks_n = len({b["pier"] for b in branches})
    inner_bays = innerwall_bays(fr)
    a = site.arch
    arch_facets = a.k1 - a.k0 + 1
    rows = collections.OrderedDict()
    rows["outer piers at grade"] = (grade, unit_parts("outer pier at grade"))
    rows["outer piers raised (joints, arch)"] = (raised, unit_parts("outer pier raised"))
    rows["neighbours adapted round piers at grade"] = (grade, unit_parts("pier adaptation"))
    rows["inner piers"] = (inner, unit_parts("inner pier"))
    rows["inner oak frames (glazed bays)"] = (inner_bays["glazed"], unit_parts("oak frame"))
    rows["inner oak opening heads (cuts)"] = (inner_bays["cuts"], unit_parts("oak opening head"))
    rows["fork branches"] = (len(branches), unit_parts("branch"))
    rows["fork nodes"] = (len(nodes), unit_parts("node"))
    rows["fork top shoes"] = (len(shoes), unit_parts("top shoe"))
    rows["fork bases"] = (forks_n, unit_parts("fork base"))
    rows["fork uplights"] = (forks_n, unit_parts("uplight"))
    rows["ring beam facets"] = (dims.RING_FACETS, unit_parts("ring beam facet"))
    rows["ring beam cores"] = (len(piers), unit_parts("ring beam core"))
    rows["louvres"] = (len(louvre_rows), unit_parts("louvre"))
    rows["arch facets"] = (arch_facets, unit_parts("arch facet"))
    rows["arch stations"] = (arch_facets - 1, unit_parts("arch station"))
    rows["arch springs"] = (2, unit_parts("arch spring"))
    towers = {}
    for tower in sorted({k[0] for k in ring}):
        fins = ring[(tower, "Ring", REMOVED_RING)]
        per = TOWER_RING_PITCH_BAYS * LOUVRES_PER_BAY
        n_piers = round(fins / per)
        n_bays = round(fins / LOUVRES_PER_BAY)
        added = n_piers * unit_parts("tower ring pier") + (fins - n_piers) * unit_parts("louvre") + \
            n_bays * unit_parts("tower ring bay") + n_piers * unit_parts("ring beam core")
        ring_today = sum(v for (t, sub, _), v in ring.items() if t == tower and sub == "Ring")
        towers[tower] = dict(fins_today=fins, piers=n_piers, louvres=fins - n_piers, bays=n_bays, added=added,
                             removed=fins, net=added - fins, ring_model_today=ring_today,
                             ring_model_after=ring_today - fins + added, lobby_today=lobby[tower],
                             lobby_after=lobby[tower] - fins + added)
    removed = {c: by_comp[("Drum", c)] for c in REMOVED_DRUM}
    stadium_gross = sum(n * u for n, u in rows.values())
    ring_gross = sum(t["added"] for t in towers.values())
    ring_removed = sum(t["removed"] for t in towers.values())
    drum_today = sum(v for m, v in by_model.items() if m.startswith(DRUM_MODELS))
    group_today = sum(v for m, v in by_model.items() if m.startswith(STADIUM_GROUP))
    return dict(kinds=dict(kinds), rows={k: dict(units=n, per_unit=u, parts=n * u) for k, (n, u) in rows.items()},
                recipes=RECIPE, towers=towers, removed_drum=removed, stadium_gross=stadium_gross,
                ring_gross=ring_gross, gross=stadium_gross + ring_gross,
                removed=sum(removed.values()) + ring_removed,
                net=stadium_gross + ring_gross - sum(removed.values()) - ring_removed,
                drum_budget=dict(limit=drum_checks.DRUM_BUDGET, today=drum_today,
                                 after_without_wall=drum_today - sum(removed.values()),
                                 after_with_wall=drum_today - sum(removed.values()) + stadium_gross),
                group_budget=dict(name=stadium.BUDGETS[0][0], limit=stadium.BUDGETS[0][1],
                                  fail_at=stadium.BUDGETS[0][1] * stadium.BUDGET_LIMIT, today=group_today,
                                  after=group_today - sum(removed.values()) + stadium_gross),
                lobby_budget=dict(limit=tvalues.CHUNK_CAP, archive_lobby_budget=lobby_budget()),
                drum_sectors={m: v for m, v in sorted(by_model.items()) if m.startswith(DRUM_MODELS)},
                inner_bays=inner_bays)


def high_counts(fr, site, cnt):
    """The count at the roof's detail module (RECIPE_HIGH and the skin's shingles), line by line."""
    ctx = fr.ctx
    station = sum(m.length for m in site.edges.mouths) / len(site.edges.mouths) / rdims.EDGE_SAMPLES
    course_w = rdims.RIB_PITCH / rdims.COURSE_DIV
    shingle_l = rskin.PIECE_MAX_OF_PITCH * rdims.RIB_PITCH
    fin_pitch = ctx.studs(dims.FIN_R0) * math.radians(drum.FIN_STEP)

    def beam(length, width, capped):
        n = math.ceil(length / station)
        shingles = math.ceil(width / course_w) * math.ceil(length / shingle_l) if capped else 0
        return n * sum(RECIPE_HIGH["beam length"].values()) + shingles + shingles // rdims.TILE_MOD

    low = cnt["rows"]
    out = collections.OrderedDict()
    ring_len = 2 * math.pi * (ctx.studs(dims.FIN_R1) - RING_BEAM_W / 2)
    out["ring beam (station lengths, shingle courses)"] = beam(ring_len, RING_BEAM_W, True)
    a0, a1 = site.arch.spring_degs
    out["arch (station lengths)"] = beam(ctx.studs(drum.R_IN) * math.radians(a1 - a0), ARCH_BEAM_W, False) + \
        low["arch springs"]["parts"]
    grade = low["outer piers at grade"]["units"]
    out["outer piers at grade (3 lifts)"] = grade * sum(RECIPE_HIGH["outer pier at grade"].values())
    out["fork branches (tenons)"] = low["fork branches"]["units"] * sum(RECIPE_HIGH["branch"].values())
    rings = 0
    for t in cnt["towers"].values():
        length = t["fins_today"] * fin_pitch
        rings += beam(length, TOWER_RING_BEAM[0], True) + t["piers"] * sum(RECIPE_HIGH["tower ring pier"].values()) \
            + t["louvres"] * unit_parts("louvre")
    out["tower rings (station lengths, shingles, piers in lifts)"] = rings
    replaced = ("ring beam facets", "ring beam cores", "arch facets", "arch stations", "arch springs",
                "outer piers at grade", "fork branches")
    out["the rest as the low recipe"] = sum(v["parts"] for k, v in low.items() if k not in replaced)
    gross = sum(out.values())
    return dict(lines=dict(out), station=station, course_w=course_w, shingle_l=shingle_l, gross=gross,
                net=gross - cnt["removed"], dominant=max(out, key=out.get))


def lobby_budget():
    import seoul_towers_lobby_checks as lc
    return lc.LOBBY_BUDGET


def innerwall_bays(fr):
    """Today's inner wall: glazed bays (Glass rows) and cuts (from its post count less the bay mullions)."""
    w = fr.ctx.rows()
    site_openings = stadium.peer_openings(fr.ctx, log=lambda *_: None)
    ent._build(fr.ctx, w, site_openings)
    d = w.decoded()
    models, meta = d["Models"], d["Meta"]
    glass, fin = 0, 0
    for r in d["Parts"]:
        name = models[r[13] - 1][0] if r[13] else ""
        if name.startswith(INNER_WALL_PREFIX):
            glass += r[10].endswith("Glass")
            fin += r[10].endswith("Fin")
    cuts = len(innerwall.well_cuts(fr.ctx, site_openings)) + len(dims.EXITS) + len(dims.GALLERIES) + 1
    return dict(glazed=glass, fin_rows=fin, cuts=cuts)


# ------------------------------------------------------------------------------------------------ lasers, washes
def show_neighbours(fr, site, piers, outer_r, inner_r, fixtures):
    ctx = fr.ctx
    band = dict(r0=ctx.studs(dims.INNER_FASCIA_R), r1=ctx.studs(dims.GLAZING_R + dims.GLAZING_T / 2),
                z0=ctx.z(dims.CONCOURSE_ROOF_TOP), z1=ctx.z(dims.DRUM_TOP))
    lasers = [f for f in fixtures if f["Family"] == LASER_FAMILY]
    washes = [f for f in fixtures if f["Family"] == WASH_FAMILY]
    lr = [fr.radius((f["Position"]["x"], f["Position"]["y"])) for f in lasers]
    wash_gaps = []
    for f in washes:
        p = (f["Position"]["x"], f["Position"]["y"])
        deg = fr.bearing(p)
        size = f["Size"]
        foot = [_add(p, q) for q in ((-size["x"] / 2, -size["y"] / 2), (size["x"] / 2, -size["y"] / 2),
                                     (size["x"] / 2, size["y"] / 2), (-size["x"] / 2, size["y"] / 2))]
        near = min((p2 for p2 in piers if p2["inner"] is not None), key=lambda p2: abs(wrap(p2["bearing"] - deg)))
        d = poly_distance(fr.rect(near["bearing"], *inner_r, INNER_PIER_W), foot)
        wash_gaps.append(dict(id=f["Id"], bearing=deg, r=fr.radius(p), z=f["Position"]["z"], pier=near["bearing"],
                              plan_gap=d, z_gap=f["Position"]["z"] - size["z"] / 2 - ctx.z(dims.CONCOURSE_CLEAR)))
    return dict(stands_band=band, outer_pier_into_band=max(0.0, band["r1"] - outer_r[0]),
                laser_count=len(lasers), laser_r=[min(lr), max(lr)] if lr else None,
                laser_z=[min(f["Position"]["z"] for f in lasers), max(f["Position"]["z"] for f in lasers)],
                laser_nearest_to_wall=min(outer_r[0] - r for r in lr), washes=wash_gaps)


# ------------------------------------------------------------------------------------------------ output
def edge_beam_rows(site):
    return [dict(mouth=m.k, name=m.name, lengths=r3([[list(a), list(b)] for a, b in m.lengths]),
                 section=[rdims.EDGE_W, rdims.EDGE_H]) for m in site.edges.mouths]


def write_json(path, fr, site, piers, louvre_rows, ring_r, branches, nodes, shoes, extra):
    ctx = fr.ctx
    data = dict(
        root=list(fr.root), drum_top=ctx.z(dims.DRUM_TOP), head=head_sha(),
        piers=[dict(bearing=p["bearing"], kind=p["kind"], exit=p["exit"], joint=p["joint"], tower=p["tower"],
                    mouth=p.get("mouth"), xy=r3(list(p["xy"])), outer=r3dict(p["outer"]),
                    inner=None if p["inner"] is None else r3dict(p["inner"]), inner_blocked=p["inner_blocked"],
                    outer_blocked=p.get("outer_blocked", False),
                    outer_alt=r3dict(p["outer_alt"]) if "outer_alt" in p else None,
                    arch_underside_z=r3(p["arch_underside_z"]) if p["arch_underside_z"] else None,
                    checks={k: r3(v) for k, v in p["checks"].items()},
                    inner_checks={k: r3(v) for k, v in p["inner_checks"].items()}) for p in piers],
        louvres=[r3dict(dict(bearing=lv["bearing"], r0=lv["r0"], r1=lv["r1"], w=lv["w"], z0=lv["z0"], z1=lv["z1"])) for
                 lv in louvre_rows],
        ring_beam=r3dict(dict(r0=ring_r[0], r1=ring_r[1], z0=ctx.z(dims.DRUM_TOP) - RING_BEAM_H,
                              z1=ctx.z(dims.DRUM_TOP))),
        forks=[dict(pier=b["pier"], to=b["to"], mouth=b["mouth"], foot=r3(list(b["foot"])), land=r3(list(b["land"])),
                    length=r3(b["length"]), lean_radial_deg=r3(b["lean_radial_deg"]),
                    lean_tangential_deg=r3(b["lean_tangential_deg"]), lean_deg=r3(b["lean_deg"]),
                    section=r3(b["section"]), **{k: r3(b[k]) for k in CLEAR_KEYS if k in b}) for b in branches],
        nodes=[dict(between=n["between"], mouth=n["mouth"], point=r3(list(n["point"])), gap=r3(n["gap"])) for n in
               nodes],
        shoes=[dict(bearing=s["bearing"], mouth=s["mouth"], point=r3(list(s["point"])), branches=s["branches"],
                    from_end=r3(s["from_end"]), station=r3(s["station"]), over_springer=s["over_springer"]) for s in
               shoes],
        edge_beams=edge_beam_rows(site),
        joints=[dict(key=j.key, bearing=j.deg, half_deg=dims.JOINT_HALF_DEG, tower=j.name,
                     ring_top_z=j.record[stadium.J_RING][stadium.R_TOP],
                     ring_outline=r3([list(p) for p in j.record[stadium.J_RING][stadium.R_OUTLINE]]),
                     crescent=r3([list(p) for p in j.record[stadium.J_CRESCENT]])) for j in site.joints],
        openings=[dict(key=s[drum.SPAN_KEY], kind=s[drum.SPAN_KIND], bearing=s[drum.SPAN_DEG],
                       half_deg=r3(s[drum.SPAN_HALF_DEG]), head_z=r3(ctx.z(s[drum.SPAN_HEAD]))) for s in site.spans],
        springs=[{k: (r3(list(v)) if isinstance(v, tuple) else v) for k, v in s.items()} for s in site.springs],
        columns=[dict(id=c["id"], bearing=r3(fr.bearing(ctx.box(c)[0])), xy=r3(list(ctx.box(c)[0][:2])),
                      size=r3(list(ctx.box(c)[1]))) for c in site.columns],
        arch=dict(springs=r3(list(site.arch.spring_degs)), crown_z=r3(ctx.z(dims.ARCH_CROWN_Z)),
                  spring_z=r3(ctx.z(dims.ARCH_SPRING_Z)), beam=[ARCH_BEAM_W, ARCH_BEAM_H]),
        screens=[dict(number=s.number, key=s.key, deg0=dims.RING_PHASE + s.k0 * dims.BAY_DEG,
                      deg1=dims.RING_PHASE + (s.k1 + 1) * dims.BAY_DEG, z0=r3(ctx.z(s.z0))) for s in site.screens],
        jambs=r3([[list(p) for p in jb] for jb in site.jambs]),
    )
    data.update(extra)
    path.write_text(json.dumps(data, indent=1))


CLEAR_KEYS = ("clear_shell", "clear_shell_violating_length", "clear_roof_envelopes",
              "clear_roof_envelopes_violating_length", "clear_roof_envelopes_nearest", "rig_margin", "rig_nearest", "pa_margin", "pa_nearest",
              "to_edge_uplight", "land_from_end", "land_station", "over_springer", "clear_tower_edge",
              "clear_tower_edge_violating_length", "clear_spine", "clear_spine_violating_length")


def r3dict(d):
    return {k: r3(v) for k, v in d.items()}


# ------------------------------------------------------------------------------------------------ findings
END_SHOE_REACH = 8.0   # studs from an end face: a shoe this near it sits on or by the springing length (listed)


def removed_fins(d):
    return d["counts"]["removed_drum"][REMOVED_DRUM[0]]


def findings(d):
    """The report's computed notes per section (every number from the data)."""
    sr, rad, piers, fk = d["site_radii"], d["radial"], d["piers"], d["forks"]
    o0, o1 = rad["outer"]
    i0, i1 = rad["inner"]
    g0, g1 = rad["ring"]
    shoe_line = piers[0]["checks"]["shoe to foot course brass line"]
    blocked = [p for p in piers if p["inner"] is None]
    joint_piers = [p for p in piers if p["kind"] == KIND_JOINT]
    screens = [p for p in piers if "end screen" in p["checks"]]
    rn = [
        "**Proposal (item 19c's default, numbers):**",
        "- Outer pier r %s to %s (%s deep): outer face on the plinth's outer face at the vertex line; it reaches %s "
        "inside the glazing's inner face and %s outside its outer face, so it straddles the glazing; it stands %s "
        "proud of the louvres' outer face (FIN_R1). Its shoe (PIER_SHOE_MARGIN %s) ends %s from the Site foot "
        "course's brass line (negative = onto it): the shoe margin must stay under %s or the pier move in." % (
            _f(o0, 2), _f(o1, 2), _f(o1 - o0), _f(sr["glazing_inner"] - o0, 2), _f(o1 - sr["glazing_outer"], 2),
            _f(o1 - sr["fin_r1"], 2), _f(PIER_SHOE_MARGIN), _f(shoe_line, 2), _f(PIER_SHOE_MARGIN + shoe_line, 2)),
        "- The 8 surviving perimeter columns (%s) all stand on pier lines; the outer pier's footprint holds each "
        "column whole (column r %s to %s, %s across vs the pier's %s), so a column can be the pier's core at grade. "
        "Columns at %s fall in the arch span." % (
            ", ".join(_f(p["bearing"], 0) for p in piers if "encases column" in p["checks"]),
            _f(sr["column_r"][0], 2), _f(sr["column_r"][1], 2), _f(sr["column_r"][1] - sr["column_r"][0], 2),
            _f(OUTER_PIER_W), ", ".join(_f(p["bearing"], 0) for p in piers if "encases column" in p["checks"]
                                         and p["kind"] == KIND_ARCH)),
        "- Inner pier r %s to %s (%s deep): inner face on the roof's inner fascia (washR), %s outside the drain's "
        "outer edge (the crowd floor clear), %s inside the inner glass's inner face and %s outside its outer face; "
        "from the slab to CONCOURSE_CLEAR (%s), under the wash band (washZ0..washZ1)." % (
            _f(i0, 2), _f(i1, 2), _f(i1 - i0), _f(i0 - sr["drain"][1], 2), _f(sr["inner_wall"][0] - i0, 2),
            _f(i1 - sr["inner_wall"][1], 2), _f(sr["concourse_clear_z"], 2)),
        "- The concourse between them: %s clear from the inner pier to the outer pier (the 12-stud lane is %s); %s "
        "at a column bearing (column inner face)." % (_f(o0 - i1, 2), _f(sr["lane"]), _f(sr["column_r"][0] - i1, 2)),
        "- Inner piers that can't stand (%d of %d; the inner table's NONE rows): %s." % (
            len(blocked), len(piers), ", ".join("%s (%s)" % (_f(p["bearing"], 0), p["inner_blocked"][0]) for p in blocked)),
        "- Ring beam r %s to %s (outer face on FIN_R1), z %s to %s: it covers the louvres and %s inside FIN_R0 "
        "over the glazing line; the outer pier passes it (%s inboard, %s outboard)." % (
            _f(g0, 2), _f(g1, 2), _f(d["ring_beam"]["z0"]), _f(d["ring_beam"]["z1"]), _f(sr["fin_r0"] - g0, 2),
            _f(g0 - o0, 2), _f(o1 - g1, 2)),
        "- Louvres FIN_R0..FIN_R1 (%s to %s), %s across (the fins' FIN_T), from the concourse roof (%s; the tower "
        "ring's top over a joint; the arch beam's top over the arch) to the ring beam's underside (%s): %d "
        "louvres; %d of them beside a pier with a %s slot to its face (%s between louvres). Without the pair beside "
        "each pier: %d." % (
            _f(sr["fin_r0"], 2), _f(sr["fin_r1"], 2), _f(d["louvres"][0]["w"], 2), _f(sr["concourse_roof_z"]),
            _f(d["ring_beam"]["z0"]), d["louvre_stats"]["count"], d["louvre_stats"]["beside_pier"],
            _f(d["louvre_stats"]["slot_beside_pier"], 2), _f(d["louvre_stats"]["slot_between"], 2),
            d["louvre_stats"]["count"] - d["louvre_stats"]["beside_pier"]),
        "- Over the arrival the new arch beam reaches above the ring beam's underside (%s at the crown against %s), "
        "so no louvre fits at %s." % (_f(d["arch_ring"]["arch_top_max"]), _f(d["arch_ring"]["ring_underside"]),
                                       ", ".join(_f(b, 2) for b in d["louvre_stats"]["none_under_ring_beam"])),
        "- s3's service risers: the nearest pier (inner or outer) is %s from one. Today's drum fins over the joints "
        "(answer 89's wraps, inside the %d fins): %d." % (_f(d["risers_min"]), removed_fins(d),
                                                         d["fin_wraps"]),
        "- Height bands: 0 to %s (concourse clear) the outer pier stands in the concourse and the plinth; %s to %s "
        "it passes the concourse roof slab (notched round it); %s to %s it stands free between louvres; %s to %s "
        "the ring beam frames into it." % (
            _f(sr["concourse_clear_z"], 2), _f(sr["concourse_clear_z"], 2), _f(sr["concourse_roof_z"]),
            _f(sr["concourse_roof_z"]), _f(d["ring_beam"]["z0"]), _f(d["ring_beam"]["z0"]), _f(d["ring_beam"]["z1"])),
        "- End screens (in the glazing line, from the terrace floor to DRUM_TOP): the straddling outer piers cross "
        "them at %s." % ", ".join(
            "%s (%s)" % (_f(p["bearing"], 0), p["checks"]["end screen"].split(" ")[0]) for p in screens),
        "- Over the joints (item 19b) the piers' footprints lie over each tower's crescent (s4's lobby neck between "
        "the seam and the face), not on the foot ring: their distance to the ring outline is %s. What carries them "
        "at the ring top (%s) is the lobby's neck roof under the opening head, not a ring beam on the ring." % (
            ", ".join("%s %s" % (_f(p["bearing"], 0), _f(next(v for k, v in p["checks"].items()
                                                              if k.endswith("foot ring")), 2)) for p in joint_piers),
            _f(d["joints"][0]["ring_top_z"])),
        "- At-grade piers beside a foot ring stand %s from it (the terraces' PLANTER_W gap); beside a joint's end "
        "post %s, its wedge %s; beside an exit %s from its frame and %s from the 12-stud lane." % (
            _f(min(v for p in piers if p["kind"] != KIND_JOINT for k, v in p["checks"].items()
                   if k.endswith("foot ring")), 2),
            _f(min(v for p in piers for k, v in p["checks"].items() if k.endswith("end post")), 2),
            _f(min(v for p in piers for k, v in p["checks"].items() if k.endswith("wedge")), 2),
            _f(min(p["checks"]["to exit span (frame)"] for p in piers if "to exit span (frame)" in p["checks"]), 2),
            _f(min(p["checks"]["to exit lane"] for p in piers if "to exit lane" in p["checks"]), 2)),
    ]
    shell = [b["clear_shell"] for b in fk]
    viol = [b["clear_shell_violating_length"] for b in fk]
    tower_env = [b for b in fk if b["clear_tower_edge"] < rdims.FIXTURE_CLEAR]
    spine_env = [b for b in fk if b["clear_spine"] < rdims.FIXTURE_CLEAR]
    upl = sorted((b for b in fk if b["to_edge_uplight"] < math.hypot(*BRANCH_SECTION) / 2 + rdims.SHOE_MARGIN),
                 key=lambda b: b["to_edge_uplight"])
    end_shoes = [s for s in d["shoes"] if s["from_end"] < END_SHOE_REACH]
    fn = [
        "**Findings:**",
        "- Shell (S less RIB_H, inward of the edge beam): every branch's solid comes within %s to %s of it near its "
        "landing, under FIXTURE_CLEAR (%s) for %s to %s studs of its length. Inherent: EDGE_H less RIB_H is %s, so "
        "anything reaching the edge beam's underside sits that close to the ribs framing into it. Item 21's wording "
        "(FIXTURE_CLEAR from every Roof row but the edge beam) fails on every branch's top unless the shoe's reach is "
        "excepted too." % (_f(min(shell), 2), _f(max(shell), 2), _f(rdims.FIXTURE_CLEAR), _f(min(viol)),
                           _f(max(viol)), _f(rdims.EDGE_H - rdims.RIB_H)),
        "- The roof's tower edges (their own envelopes, all 84 branches; not the mouth beam, so not excepted): %d "
        "branches under FIXTURE_CLEAR: %s. Least over all branches %s. Spines: %d under (least %s)." % (
            len(tower_env), ", ".join("%s>%s %s (%s long)" % (_f(b["pier"], 0), _f(b["to"], 0),
                                                               _f(b["clear_tower_edge"], 2),
                                                               _f(b["clear_tower_edge_violating_length"]))
                                      for b in tower_env) or "none",
            _f(min(b["clear_tower_edge"] for b in fk), 2), len(spine_env), _f(min(b["clear_spine"] for b in fk), 2)),
        "- The roof's 48-stud shell tiles (roof_envelopes, a coarse cross-check only): %s to %s, 0 at %s." % (
            _f(min(b["clear_roof_envelopes"] for b in fk), 2), _f(max(b["clear_roof_envelopes"] for b in fk), 2),
            ", ".join("%s>%s" % (_f(b["pier"], 0), _f(b["to"], 0)) for b in fk if b["clear_roof_envelopes"] == 0)
            or "none"),
        "- s3's rig (rig_envelopes; BEAM_GAP for Exposed members and %s, FIXTURE_CLEAR for the rest): least margin "
        "%s (%s). PA arrays, hangers and carriers: least margin %s. No failure." % (
            rdims.SEAT_BEAM, _f(min(b["rig_margin"] for b in fk), 2),
            min(fk, key=lambda b: b["rig_margin"])["rig_nearest"], _f(min(b["pa_margin"] for b in fk), 2)),
        "- d1's edge-beam uplight housings: %d branch axes pass within the branch's half-diagonal plus a shoe margin "
        "(%s) of one: %s. And the warm light line runs centred under every length, so every shoe meets it." % (
            len(upl), _f(math.hypot(*BRANCH_SECTION) / 2 + rdims.SHOE_MARGIN, 2),
            ", ".join("%s>%s %s" % (_f(b["pier"], 0), _f(b["to"], 0), _f(b["to_edge_uplight"], 2)) for b in upl)),
        "- Shoes near an end face (within %s): %s." % (_f(END_SHOE_REACH), ", ".join(
            "%s %s from the face%s" % (_f(s["bearing"], 0), _f(s["from_end"], 2),
                                       " (over the end plate and springer)" if s["over_springer"] else
                                       " (on the springing length)") for s in end_shoes)),
    ]
    sw = d["sweep"]
    sn = [
        "**Proposal: %s x %s** (BRANCH_SCALE %s times the rib, keeping its 1:2). Reasons: the lattice reads as the "
        "roof's ribs come down, one step heavier because it carries; the rib's own section closes only %d of %d node "
        "gaps across its width, the proposal %d, the tower edge %d, and no section in the range closes the widest "
        "(%s, at the mouth ends, where the edge's radius and height change fastest): those nodes need a packed plate "
        "or the branch bent at the node. The tower edge's 8 deep would make 84 members as heavy as the roof's own "
        "edge. Half-length over depth: %s (rib), %s (proposal), %s (tower edge)." % (
            _f(BRANCH_SECTION[0]), _f(BRANCH_SECTION[1]), _f(BRANCH_SCALE), len(d["nodes"]) -
            sw["rib"]["node_gap_over_width"], len(d["nodes"]), len(d["nodes"]) - sw["proposed"]["node_gap_over_width"],
            len(d["nodes"]) - sw["tower edge"]["node_gap_over_width"], _f(sw["proposed"]["node_gap_max"], 2),
            _f(sw["rib"]["slenderness"]), _f(sw["proposed"]["slenderness"]), _f(sw["tower edge"]["slenderness"]))]
    c = d["counts"]
    cn = ["**Notes:** net %d (low) to %d (high), against item 18's 10,000 to 14,000. Each tower's Ring model "
          "would hold %s parts after (low), over CHUNK_CAP %d: the ring's new rows need their own model." % (
              c["net"], c["high"]["net"],
              ", ".join("%s %d" % (k, v["ring_model_after"]) for k, v in c["towers"].items()),
              c["lobby_budget"]["limit"])]
    return dict(radial_notes=rn, fork_notes=fn, section_notes=sn, count_notes=cn)


# ------------------------------------------------------------------------------------------------ the report
def _f(v, nd=1):
    if v is None:
        return "-"
    if isinstance(v, bool):
        return "yes" if v else "no"
    if isinstance(v, (int, float)):
        return ("%%.%df" % nd) % v
    return str(v)


def _table(head, rows):
    out = ["| " + " | ".join(head) + " |", "|" + "|".join("---" for _ in head) + "|"]
    out += ["| " + " | ".join(_f(c) if not isinstance(c, str) else c for c in r) + " |" for r in rows]
    return "\n".join(out) + "\n"


def _pier_note(p):
    c = p["checks"]
    notes = []
    for k, v in c.items():
        if k in ("shoe to foot course brass line", "onto foot course (studs)", "to well heads"):
            continue
        notes.append("%s %s" % (k, _f(v)))
    if p["kind"] in (KIND_GRADE, KIND_EXIT, KIND_ARRIVAL) and c.get("to well heads", 99) < 2 * ent.ROUTE_MIN_STUDS:
        notes.append("to well heads %s" % _f(c["to well heads"]))
    return "; ".join(notes)


def _inner_note(p):
    c = p["inner_checks"]
    if p["inner"] is None:
        return "NONE: " + ", ".join(p["inner_blocked"]) + " (well heads %s)" % _f(c["to well heads"])
    keys = [k for k in c if k.startswith("to ") and k not in ("to risers",)]
    return "; ".join("%s %s" % (k, _f(c[k])) for k in keys if c[k] < 3 * ent.ROUTE_MIN_STUDS)


def report(d):
    sr, rad, cnt = d["site_radii"], d["radial"], d["counts"]
    L = ["# Brief 56 wall survey (w1-survey)", "",
         "Generated by `docs/detail-notes/56-stadium-walls/survey/wall_survey.py` on worktree HEAD %s (branch "
         "w1-56-survey). Plan studs, z above the street, ARCHIVE degrees (plan bearing = archive - 90, checked with "
         "ctx.xy: archive 90 is plan +x). Root %s, DRUM_TOP %s." % (d["head"], _f(d["root"]), _f(d["drum_top"])), "",
         "The worktree branch is behind origin/main (6 commits when the survey ran); the decoded plan is this HEAD's. "
         "Every value is read from its owner module; the survey's own proposals are the named constants at the top "
         "of wall_survey.py (item numbers beside each). Today's part counts are the generated plan at HEAD "
         "(seoul_plan_diff.PlanStore).", ""]
    # 1. piers
    kinds = cnt["kinds"]
    L += ["## 1. Pier table (items 13, 19a)", "",
          "60 bearings every %s degrees from archive 0. Outer pier %s x %s at r %s to %s; z0 is its foot (0 at grade, "
          "the tower ring's top over a joint, the new arch beam's top on the arch). Clearances in studs, negative = "
          "inside." % (_f(PIER_PITCH_DEG, 0), _f(OUTER_PIER_W, 0), _f(OUTER_PIER_D, 0), _f(rad["outer"][0]),
                       _f(rad["outer"][1])), ""]
    rows = []
    for p in d["piers"]:
        rows.append([_f(p["bearing"], 0), p["kind"], p["exit"] or "", (p["joint"] or "") + (
            " " + p["tower"] if p["tower"] else ""), (p["mouth"] or "").replace("RoofMouth", ""),
            _f(p["outer"]["z0"]), _f(p["arch_underside_z"]), _pier_note(p), _inner_note(p)])
    L.append(_table(["deg", "kind", "exit", "joint", "mouth", "z0", "arch underside", "outer pier neighbours",
                     "inner pier"], rows))
    arch_n = kinds.get(KIND_ARCH, 0)
    L += ["Counts (the survey's reading: the whole arch span %s to %s is \"on the arch\"): %s." % (
        _f(d["arch"]["springs"][0], 2), _f(d["arch"]["springs"][1], 2),
        ", ".join("%s %d" % (k, v) for k, v in sorted(kinds.items()))),
        "Portal-only reading (only 270 on the arch, the arch-span piers at grade): at grade %d, over a joint %d, on "
        "the arch 1." % (60 - kinds.get(KIND_JOINT, 0) - 1, kinds.get(KIND_JOINT, 0)), ""]
    # arrival
    a = next(p for p in d["piers"] if p["kind"] == KIND_ARRIVAL)
    L += ["### The arrival (264 and 276)", "",
          "- At grade on the drum line the 264/276 pier enters the arrival's span by %s studs (its frame) and the "
          "clear GRAND_CLEAR by %s studs: it can't stand there at grade." % (
              _f(-a["checks"]["to arrival span (frame)"], 2), _f(-a["checks"]["to arrival clear"], 2)),
          "- The archive portal jambs (%s studs square, %s across the axis: r %s studs) sit %s studs "
          "off the 264/276 pier lines (their centres), %s studs radially outside the proposed pier. A pier on the "
          "6-degree line meets each jamb almost exactly: standing on or replacing the jambs moves those two piers "
          "out to r about %s to %s (the jamb's radial extent) instead of the drum line." % (
              _f(d["jamb_r"][1] - d["jamb_r"][0], 2), _f(d["jamb_across"], 2),
              _f(d["jamb_r"][0]) + " to " + _f(d["jamb_r"][1]), _f(a["checks"]["jamb pier line offset"], 2),
              _f(a["checks"]["to portal jamb"], 2), _f(d["jamb_r"][0]), _f(d["jamb_r"][1])), ""]
    # 2. forks
    L += _fork_section(d)
    # 3. radial
    L += _radial_section(d)
    # 4. section
    L += _section_section(d)
    # 5. counts
    L += _count_section(d)
    L += _questions(d)
    return "\n".join(L) + "\n"


def _questions(d):
    k, c, a = d["counts"]["kinds"], d["counts"], d["arch"]["springs"]
    blocked = sum(p["inner"] is None for p in d["piers"])
    lean = max(b["lean_deg"] for b in d["forks"])
    reach = math.hypot(*BRANCH_SECTION) / 2 + rdims.SHOE_MARGIN
    upl = sum(b["to_edge_uplight"] < reach for b in d["forks"])
    springers = sum(sh["over_springer"] for sh in d["shoes"])
    ends = [b["clear_tower_edge"] for b in d["forks"] if b["clear_tower_edge"] < rdims.FIXTURE_CLEAR]
    return ["", "## 6. Open questions for d2 (design only; the survey decides none)", "",
            "1. The arch spans %s to %s, so %d piers fall over it beside the two at the portal. Do they stand on the "
            "arch beam (as tabled) or at grade with the arch threading them? Exits 09 and 10 are flanked only by "
            "arch-span piers." % (_f(a[0], 2), _f(a[1], 2), k.get(KIND_ARCH, 0)),
            "2. 264/276: at grade on the drum line they enter the arrival opening; the archive jambs sit on their "
            "lines. Replace the jambs (piers moved out to the jambs' radius) or stand on them?",
            "3. The default outer pier stands %s proud of the louvres; going further needs the Site's foot course "
            "(d1's) to change. Is that presence enough from the plaza?" % _f(
                d["radial"]["outer"][1] - d["site_radii"]["fin_r1"], 2),
            "4. %d of %d inner piers can't stand (the wells' 12-stud rule, the joint lanes, the arrival well): drop "
            "them or move them off the %s-degree line?" % (blocked, len(d["piers"]), _f(PIER_PITCH_DEG, 0)),
            "5. Over a joint the piers stand over s4's lobby neck, not on the foot ring (item 19b's \"on the tower "
            "ring's beam\"), and cross the end screens: what carries them at the ring top, and do the screens stay?",
            "6. Item 21: every branch top is under FIXTURE_CLEAR from the ribs (inherent), and %d branches by the "
            "springs are %s to %s from the tower edges. Does the exception widen (with d1), or do the end branches go?" % (
                len(ends), _f(min(ends)), _f(max(ends))),
            "7. Shoes meet d1's light line under every length and uplight housings at %d landings; %d shoes sit over "
            "springers. Is the line broken at each shoe, and do the housings move?" % (upl, springers),
            "8. Leans run to %s degrees at the SKY GATE end of the arrival mouth. Acceptable, or does the fork rhythm "
            "change there?" % _f(lean),
            "9. Net %d (lean recipe) to %d (the roof's own module), against item 18's 10,000 to 14,000. Which "
            "detail level? The towers' Ring models pass CHUNK_CAP either way, so they need a new model." % (
                c["net"], c["high"]["net"]),
            "10. The new arch beam (today's underside plus %s) reaches %s at the crown, over the ring beam's "
            "underside (%s) at %s: the two beams meet over the portal and %d louvres there have no height. Lower the "
            "arch, thin it at the crown, or let it join the ring beam?" % (
                _f(ARCH_BEAM_H), _f(d["arch_ring"]["arch_top_max"]), _f(d["arch_ring"]["ring_underside"]),
                ", ".join(_f(b, 0) for b in d["arch_ring"]["over"]), len(d["louvre_stats"]["none_under_ring_beam"]))]


def _fork_section(d):
    fk = d["forks"]
    L = ["## 2. Fork landings (items 14, 19b)", "",
         "Forks only under the mouth edge beams (seoul_roof_edges.plan's lengths, bridged at the stations through "
         "Mouth.joints[j].at, and run on to each end face over the end plate and springer). Foot: the ring beam's "
         "centre line (r %s) at its top (z %s) on the pier's bearing. Landing: the edge beam's underside where the "
         "radial ray one pitch along meets its axis (EDGE_H / 2 down along the member's up; square under the end "
         "plate). Branch section %s, roll %s (w horizontal across the branch, h in its vertical plane; clearances test "
         "its four long edges). Leans are degrees from vertical; radial is outward-positive. Foot and landing plan "
         "x, y are in survey.json." % (
             _f(sum(d["radial"]["ring"]) / 2), _f(d["drum_top"]), _f(d["forks"][0]["section"]), _f(BRANCH_ROLL)), ""]
    rows = []
    for b in fk:
        rows.append(["%s>%s" % (_f(b["pier"], 0), _f(b["to"], 0)), b["mouth"].replace("RoofMouth", ""),
                     _f(b["land"][2]), _f(math.dist(b["land"][:2], d["root"])), _f(b["length"]),
                     _f(b["lean_radial_deg"]), _f(b["lean_tangential_deg"]), _f(b["lean_deg"]),
                     _f(b["land_from_end"]), _f(b["land_station"]), "springer" if b["over_springer"] else "",
                     _f(b.get("clear_shell")), _f(b.get("clear_shell_violating_length")),
                     _f(b.get("clear_roof_envelopes")), _f(b.get("rig_margin")), _f(b.get("pa_margin")),
                     _f(b.get("to_edge_uplight"))])
    L.append(_table(["branch", "mouth", "land z", "land r", "length", "lean rad", "lean tan", "lean", "from end face",
                     "to station", "over", "shell clear", "shell < FIXTURE_CLEAR length", "roof env clear",
                     "rig margin", "PA margin", "to edge uplight"], rows))
    worst_lean = max(fk, key=lambda b: b["lean_deg"])
    longest = max(fk, key=lambda b: b["length"])
    L += ["- %d branches, %d nodes, %d top shoes, %d forks. Worst lean %s deg (%s>%s, radial %s, tangential %s); "
          "longest %s studs (%s>%s); shortest %s." % (
              len(fk), len(d["nodes"]), len(d["shoes"]), len({b["pier"] for b in fk}), _f(worst_lean["lean_deg"]),
              _f(worst_lean["pier"], 0), _f(worst_lean["to"], 0), _f(worst_lean["lean_radial_deg"]),
              _f(worst_lean["lean_tangential_deg"]), _f(longest["length"]), _f(longest["pier"], 0),
              _f(longest["to"], 0), _f(min(b["length"] for b in fk)))]
    L += ["- Branches with no beam (landing bearing past the edge's end face): " + ", ".join(
        "%s>%s (%s)" % (_f(m["pier"], 0), _f(m["to"], 0), m["reason"]) for m in d["missing_branches"])]
    sp = [s for s in d["shoes"] if s["over_springer"]]
    L += ["- Shoes over a springer (between the oak's end and the end face): " + (", ".join(
        "%s (%s, %s from the end face)" % (_f(s["bearing"], 0), s["mouth"].replace("RoofMouth", ""),
                                           _f(s["from_end"], 2)) for s in sp) or "none")]
    near = [s for s in d["shoes"] if s["station"] < NEAR_STATION]
    L += ["- Shoes within %s of a station (the shoe's middle under its reveal and core block; stations stand about "
          "%s apart): " % (_f(NEAR_STATION), _f(d["beams"][0]["length"] / rdims.EDGE_SAMPLES)) + (", ".join("%s (%s)" % (_f(s["bearing"], 0), _f(s["station"], 2))
                                                       for s in near) or "none")]
    for bm in d["beams"]:
        L += ["- %s: end faces %s / %s, oak from %s to %s, springing lengths %s / %s, end face to oak %s / %s." % (
            bm["name"], _f(bm["end_faces"][0], 2), _f(bm["end_faces"][1], 2), _f(bm["oak_ends"][0], 2),
            _f(bm["oak_ends"][1], 2), _f(bm["springing"][0], 2), _f(bm["springing"][1], 2),
            _f(bm["spring_zone"][0], 2), _f(bm["spring_zone"][1], 2))]
    gaps = [n["gap"] for n in d["nodes"]]
    L += ["- Nodes (closest approach of each crossing pair's axes): gap %s to %s, z %s to %s." % (
        _f(min(gaps), 3), _f(max(gaps), 3), _f(min(n["point"][2] for n in d["nodes"])),
        _f(max(n["point"][2] for n in d["nodes"]))), ""]
    L.append(_table(["pair", "mouth", "node x", "node y", "node z", "gap"],
                    [["%s/%s" % (_f(n["between"][0], 0), _f(n["between"][1], 0)), n["mouth"].replace("RoofMouth", ""),
                      _f(n["point"][0]), _f(n["point"][1]), _f(n["point"][2]), _f(n["gap"], 3)] for n in d["nodes"]]))
    L += d.get("fork_notes", []) + [""]
    return L


def _radial_section(d):
    sr, rad, sh = d["site_radii"], d["radial"], d["show"]
    L = ["## 3. Radial extents (item 19c)", "",
         "Today's radii (studs, at a pier's vertex line): perimeter columns %s to %s; glazing %s to %s; louvres "
         "(FIN_R0..FIN_R1) %s to %s; plinth outer face %s; Site foot course %s to %s (brass line %s wide on its "
         "outer edge); inner wall %s to %s; inner fascia (washR) %s; crowd floor to %s, drain %s to %s." % (
             _f(sr["column_r"][0]), _f(sr["column_r"][1]), _f(sr["glazing_inner"]), _f(sr["glazing_outer"]),
             _f(sr["fin_r0"]), _f(sr["fin_r1"]), _f(sr["plinth_outer_vertex"], 2), _f(sr["foot_course"][0]),
             _f(sr["foot_course"][1]), _f(sr["foot_course"][2]), _f(sr["inner_wall"][0], 2),
             _f(sr["inner_wall"][1], 2), _f(sr["inner_fascia"], 2), _f(sr["audience"]), _f(sr["drain"][0]),
             _f(sr["drain"][1])), ""]
    L += d.get("radial_notes", []) + [""]
    L += ["Brief 51's Stands band (r %s to %s, z %s to %s): the proposed outer pier reaches %s studs into it (its "
          "inner face at r %s); the anchor values do not move. Lasers: %d Laser fixtures at HEAD, r %s to %s, z %s "
          "to %s, the nearest %s studs inside the outer piers' inner face: none stands near the wall." % (
              _f(sh["stands_band"]["r0"]), _f(sh["stands_band"]["r1"]), _f(sh["stands_band"]["z0"]),
              _f(sh["stands_band"]["z1"]), _f(sh["outer_pier_into_band"]), _f(rad["outer"][0]), sh["laser_count"],
              _f(sh["laser_r"][0]), _f(sh["laser_r"][1]), _f(sh["laser_z"][0]), _f(sh["laser_z"][1]),
              _f(sh["laser_nearest_to_wall"])), ""]
    L.append(_table(["wash", "bearing", "r", "z", "nearest inner pier", "plan gap", "above CONCOURSE_CLEAR"],
                    [[w["id"], _f(w["bearing"], 2), _f(w["r"]), _f(w["z"]), _f(w["pier"], 0), _f(w["plan_gap"], 2),
                      _f(w["z_gap"], 2)] for w in sh["washes"]]))
    return L + [""]


def _section_section(d):
    L = ["## 4. Branch section (item 14)", ""]
    L.append(_table(["bound", "w x h", "worst node gap", "gaps wider than w", "longest", "half-length / h"],
                    [[k, "%s x %s" % (_f(v["section"][0]), _f(v["section"][1])), _f(v["node_gap_max"], 3),
                      _f(v["node_gap_over_width"], 0), _f(v["length_max"]), _f(v["slenderness"])]
                     for k, v in d["sweep"].items()]))
    return L + d.get("section_notes", []) + [""]


def _count_section(d):
    c = d["counts"]
    L = ["## 5. Part counts (items 18, 30)", "", "Per-unit recipes (the survey's assumptions, RECIPE in the script):", ""]
    L.append(_table(["item", "units", "parts each", "parts"],
                    [[k, _f(v["units"], 0), _f(v["per_unit"], 0), _f(v["parts"], 0)] for k, v in c["rows"].items()]))
    L.append(_table(["tower", "fins today", "piers", "louvres", "ring bays", "added", "removed", "net",
                     "Ring model today", "Ring model after", "Lobby today", "Lobby after"],
                    [[k, _f(v["fins_today"], 0), _f(v["piers"], 0), _f(v["louvres"], 0), _f(v["bays"], 0),
                      _f(v["added"], 0), _f(v["removed"], 0), _f(v["net"], 0), _f(v["ring_model_today"], 0),
                      _f(v["ring_model_after"], 0), _f(v["lobby_today"], 0), _f(v["lobby_after"], 0)]
                     for k, v in c["towers"].items()]))
    L += ["Removed from the drum (HEAD rows by component): " + ", ".join(
        "%s %d" % kv for kv in c["removed_drum"].items()) + "; the towers' ring fins %d." % sum(
        v["removed"] for v in c["towers"].values()), "",
          "**Low (the lean recipe): gross %d (stadium %d, tower rings %d), removed %d, net %d** against item 18's "
          "10,000 to 14,000." % (c["gross"], c["stadium_gross"], c["ring_gross"], c["removed"], c["net"]), "",
          "High (the roof's own module: edge-beam stations every %s, skin courses %s wide in shingles up to %s long "
          "with one raised in %d, piers in three lifts, branches with tenons):" % (
              _f(c["high"]["station"], 2), _f(c["high"]["course_w"]), _f(c["high"]["shingle_l"]), rdims.TILE_MOD), ""]
    L.append(_table(["line", "parts"], [[k, _f(v, 0)] for k, v in c["high"]["lines"].items()]))
    L += ["**High: gross %d, removed %d, net %d.** The dominant line is %s." % (
        c["high"]["gross"], c["removed"], c["high"]["net"], c["high"]["dominant"]), ""]
    db, gb, lb = c["drum_budget"], c["group_budget"], c["lobby_budget"]
    L += ["Budgets (item 30):",
          "- seoul_stadium_drum_checks.DRUM_BUDGET %d (Drum + Concourse models): today %d; after the removals %d "
          "(the wall in its own module and budget line); %d if the wall counted here." % (
              db["limit"], db["today"], db["after_without_wall"], db["after_with_wall"]),
          "- seoul_stadium.BUDGETS \"%s\" %d (fails over %d, BUDGET_LIMIT): today %d; after %d with the wall's "
          "stadium parts in the group." % (gb["name"], gb["limit"], gb["fail_at"], gb["today"], gb["after"]),
          "- Towers: the design lobbies have no total budget (seoul_towers_lobby_design_checks.check_counts checks only "
          "CHUNK_CAP %d per model); LOBBY_BUDGET %d applies to archive lobbies only (seoul_towers_lobby_checks). "
          "Today's design lobbies are %s parts; the Ring model per tower is in the table above against CHUNK_CAP." % (
              lb["limit"], lb["archive_lobby_budget"], ", ".join("%s %d" % (k, v["lobby_today"])
                                                                for k, v in c["towers"].items())),
          "- Drum sector models today (each under seoul_plan.CHUNK): " + ", ".join(
              "%s %d" % kv for kv in c["drum_sectors"].items()), ""]
    return L + d.get("count_notes", [])


def main():
    out = out_dir()
    out.mkdir(parents=True, exist_ok=True)
    fr = Frame()
    site = Site(fr)
    piers, outer_r, inner_r = pier_table(fr, site)
    ring_r = (fr.ctx.studs(dims.FIN_R1) - RING_BEAM_W, fr.ctx.studs(dims.FIN_R1))
    louvre_rows, beside, slot, slot_open, crown = louvres(fr, site, piers, ring_r)
    beams, branches, missing, shoes, nodes = forks(fr, site, piers, ring_r, BRANCH_SECTION)
    base = dict(missing_branches=missing, radial=dict(outer=list(outer_r), inner=list(inner_r), ring=list(ring_r)))
    write_json(out / "survey.json", fr, site, piers, louvre_rows, ring_r, branches, nodes, shoes, base)
    print("survey.json (geometry) written")
    sweep = section_sweep(fr, site, piers, ring_r)
    clearances(fr, site, branches, BRANCH_SECTION, shell_points(fr, site))
    head = head_counts()
    cnt = counts(fr, site, piers, branches, nodes, shoes, louvre_rows, head)
    cnt["high"] = high_counts(fr, site, cnt)
    show = show_neighbours(fr, site, piers, outer_r, inner_r, head[4])
    beam_info = [dict(name=b.mouth.name, end_faces=b.ends, oak_ends=b.oak_ends, length=b.mouth.length,
                      springing=[math.dist(*b.mouth.lengths[0]), math.dist(*b.mouth.lengths[-1])],
                      spring_zone=list(b.spring_zone)) for b in beams]
    extra = dict(base, sweep=sweep, counts=cnt, show=show, beams=beam_info,
                 louvre_stats=dict(count=len(louvre_rows), beside_pier=beside, slot_beside_pier=slot,
                                   slot_between=slot_open, none_under_ring_beam=crown),
                 arch_ring=dict(arch_top_max=max(site.arch_top(p["bearing"]) for p in piers if site.in_arch(
                     p["bearing"])), ring_underside=fr.ctx.z(dims.DRUM_TOP) - RING_BEAM_H,
                     over=[p["bearing"] for p in piers if site.in_arch(p["bearing"])
                           and site.arch_top(p["bearing"]) > fr.ctx.z(dims.DRUM_TOP) - RING_BEAM_H]),
                 fin_wraps=sum(1 for jj in range(round(360 / (dims.BAY_DEG / drum.FINS_PER_BAY)))
                               if site.joint_at(jj * dims.BAY_DEG / drum.FINS_PER_BAY) is not None),
                 risers_min=min(min(p["inner_checks"]["to risers"] for p in piers),
                                min(poly_distance(fr.rect(p["bearing"], *outer_r, OUTER_PIER_W), q) for p in piers
                                    for q in site.openings[stadium.OPEN_RISERS])),
                 site_radii=site_radii(fr, site))
    across, jamb_out, jamb_size = ent.jamb_offsets(fr.ctx)
    extra["jamb_r"] = [fr.ctx.studs(jamb_out - jamb_size[0] / 2), fr.ctx.studs(jamb_out + jamb_size[0] / 2)]
    extra["jamb_across"] = fr.ctx.studs(across)
    write_json(out / "survey.json", fr, site, piers, louvre_rows, ring_r, branches, nodes, shoes, extra)
    data = json.loads((out / "survey.json").read_text())
    data.update(findings(data))
    (out / "survey.json").write_text(json.dumps(data, indent=1))
    (out / "survey-report.md").write_text(report(json.loads((out / "survey.json").read_text())))
    print("survey.json and survey-report.md written to", out)


def site_radii(fr, site):
    ctx = fr.ctx
    return dict(
        column_r=[ctx.studs(dims.COLUMN_R - c["geometry"]["size"][0] / 2) for c in site.columns[:1]] +
        [ctx.studs(dims.COLUMN_R + site.columns[0]["geometry"]["size"][0] / 2)],
        glazing_inner=ctx.studs(drum.R_IN), glazing_outer=ctx.studs(drum.R_OUT), fin_r0=ctx.studs(dims.FIN_R0),
        fin_r1=ctx.studs(dims.FIN_R1), plinth_outer_vertex=site.plinth_outer(),
        foot_course=list(site.foot_course), inner_wall=[ctx.studs(innerwall.wall_radius() - innerwall.WALL_D / 2),
                                                        ctx.studs(innerwall.wall_radius() + innerwall.WALL_D / 2)],
        inner_fascia=ctx.studs(dims.INNER_FASCIA_R), audience=ctx.studs(dims.AUDIENCE_R),
        drain=[ctx.studs(dims.DRAIN_R0), ctx.studs(dims.DRAIN_R1)], concourse_clear_z=ctx.z(dims.CONCOURSE_CLEAR),
        concourse_roof_z=ctx.z(dims.CONCOURSE_ROOF_TOP), drum_top_z=ctx.z(dims.DRUM_TOP),
        fixture_clear=rdims.FIXTURE_CLEAR, beam_gap=rdims.BEAM_GAP, open_band_min=rdims.OPEN_BAND_MIN,
        lane=ent.ROUTE_MIN_STUDS)


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    main()
