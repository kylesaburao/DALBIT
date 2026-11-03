"""The checks of the Seoul 2100 stadium's drum and concourse (seoul_stadium_drum, brief 42, s2): they rebuild the
drum on a fresh writer (ctx.rows()) and read it through the writer (part, corners), so they do not depend on the
section tables' row format. seoul_stadium_drum.checks is the entry the facade calls; it delegates here.

API
- checks(ctx, tables) -> list[(bool, str)]: every surviving fascia and column id in one Meta row and the omitted ones
  absent, no surviving arc cut by an opening, nothing inside an opening's span (seoul_stadium_drum.span_region)
  below its head nor, but the arch band, in the glazing line there below dims.CONCOURSE_CLEAR (it lists the spans
  the band crosses: their transoms stop under it), nothing inside a gallery's width below dims.GALLERY_ROOF_TOP
  outside the glazing line, the inner fascia face clear and whole, every part clear of the rig's megacolumns by
  MEGACOLUMN_MARGIN, every fin built, the arch's springs and crown, parts per model at most seoul_plan.CHUNK and the
  totals against DRUM_BUDGET, and no coplanar overlap (seoul_stadium_checks.coplanar). `tables` is not read.

Units: archive metres and degrees, as seoul_stadium_drum's; plan studs come back to metres through ctx.xy and
ctx.studs inverted.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Sequence

import seoul_rows as rows
import seoul_stadium_checks as sc
import seoul_stadium_dims as dims
import seoul_stadium_drum as drum
import seoul_stadium_geom as geom

ROLE_MEGACOLUMN = "portal_column"  # rigging.portal_column.*: s3's six rig megacolumns
ROTATION = "rotation_z_deg"
MEGACOLUMN_MARGIN = 1.0  # every drum part at least this clear of a megacolumn's faces (a walkway's width)
DRUM_BUDGET = 5000       # the brief: drum and concourse under about 5,000 of answer 39 item 6's 6,500
PREFILTER_DEG = 2 * drum.FACET_DEG  # a part whose centroid is further than this outside a span cannot reach it
MAX_LISTED = 5


class Solid(NamedTuple):
    index: int
    hull: list[drum.Point]  # its plan footprint's convex hull, archive metres
    z0: float
    z1: float


def _hull(points: Sequence[drum.Point]) -> list[drum.Point]:
    pts = sorted(set(points))
    if len(pts) < geom.MIN_POLYGON_SIDES:
        return list(pts)

    def half(seq: Sequence[drum.Point]) -> list[drum.Point]:
        out: list[drum.Point] = []
        for p in seq:
            while len(out) >= 2 and drum.cross((out[-1][0] - out[-2][0], out[-1][1] - out[-2][1]),
                                               (p[0] - out[-2][0], p[1] - out[-2][1])) <= 0:
                out.pop()
            out.append(p)
        return out

    lower, upper = half(pts), half(pts[::-1])
    return lower[:-1] + upper[:-1]


def _solids(ctx: Any, rec: drum.Record) -> list[Solid]:
    per_m = ctx.studs(1.0)
    ox, oy = ctx.xy(0.0, 0.0)
    out: list[Solid] = []
    for i in rec.parts:
        pts = rec.w.corners(i)
        xy = [((oy - p[1]) / per_m, (p[0] - ox) / per_m) for p in pts]  # ctx.xy inverted
        out.append(Solid(i, _hull(xy), min(p[2] for p in pts) / per_m, max(p[2] for p in pts) / per_m))
    return out


def _facet_proj(p: drum.Point) -> float:
    """p's distance out along its facet's normal (an apothem)."""
    deg = math.degrees(math.atan2(p[1], p[0]))
    n = drum.polar(1.0, drum.theta(drum.facet_of(deg)) + drum.FACET_DEG / 2)
    return p[0] * n[0] + p[1] * n[1]


def _near(solid: Solid, deg: float, half_deg: float) -> bool:
    cx = sum(p[0] for p in solid.hull) / len(solid.hull)
    cy = sum(p[1] for p in solid.hull) / len(solid.hull)
    off = (math.degrees(math.atan2(cy, cx)) - deg + drum.FULL_TURN / 2) % drum.FULL_TURN - drum.FULL_TURN / 2
    return abs(off) <= half_deg + PREFILTER_DEG


def _listed(bad: Sequence[Any]) -> str:
    return "%d%s" % (len(bad), (": " + ", ".join(str(b) for b in bad[:MAX_LISTED])) if len(bad) > 0 else "")


def _check_ids(ctx: Any, rec: drum.Record, plan: drum.Plan) -> list[drum.Check]:
    out: list[drum.Check] = []
    for role in (drum.ROLE_FASCIA, drum.ROLE_COLUMN):
        objs = ctx.role(role)
        wrong = [o[drum.ID] for o in objs if o[drum.ID] not in plan.omitted and len(rec.metas.get(o[drum.ID], ())) != 1]
        present = [o[drum.ID] for o in objs if o[drum.ID] in plan.omitted and o[drum.ID] in rec.metas]
        kept = len([o for o in objs if o[drum.ID] not in plan.omitted])
        out.append((len(wrong) == 0, "every surviving %s id in one Meta row (%d kept; wrong %s)" % (
            role, kept, _listed(wrong))))
        out.append((len(present) == 0, "the omitted %s ids absent (built %s)" % (role, _listed(present))))
    cut = []
    for obj in ctx.role(drum.ROLE_FASCIA):
        if obj[drum.ID] in plan.omitted:
            continue
        a0 = obj[drum.GEOM][drum.START]
        hit = [s[drum.SPAN_KEY] for s in plan.spans if a0 < s[drum.SPAN_A1] and a0 + drum.FACET_DEG > s[drum.SPAN_A0]]
        if len(hit) > 0 or drum.facet_of(a0) not in rec.full:
            cut.append(obj[drum.ID])
    out.append((len(cut) == 0, "no surviving archive arc cut by an opening, each a full bay (cut %s)" % _listed(cut)))
    return out


def _r_range(poly: Sequence[drum.Point]) -> drum.Interval:
    """The polygon's nearest and furthest distance from the centre (the nearest may lie on an edge)."""
    near = math.inf
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        d = (q[0] - p[0], q[1] - p[1])
        dd = d[0] * d[0] + d[1] * d[1]
        f = 0.0 if dd == 0 else max(0.0, min(1.0, -(p[0] * d[0] + p[1] * d[1]) / dd))
        near = min(near, math.hypot(p[0] + f * d[0], p[1] + f * d[1]))
    return near, max(math.hypot(*p) for p in poly)


def _check_openings(solids: Sequence[Solid], plan: drum.Plan, rec: drum.Record) -> list[drum.Check]:
    inner = drum.R_IN * math.cos(drum.HALF_FACET)
    head_bad, line_bad = [], []
    crossed: dict[str, float] = {}
    for span in plan.spans:
        region = drum.span_region(span)
        for s in solids:
            if not _near(s, span[drum.SPAN_DEG], span[drum.SPAN_HALF_DEG]):
                continue
            clipped = drum.clip(s.hull, region)
            if len(clipped) < geom.MIN_POLYGON_SIDES or geom.polygon_area(clipped) < drum.AREA_EPS:
                continue
            near, far = _r_range(clipped)
            if far <= inner + drum.LENGTH_EPS:
                continue
            if s.z0 < span[drum.SPAN_HEAD] - drum.LENGTH_EPS:
                head_bad.append((span[drum.SPAN_KEY], s.index))
            if near >= drum.R_OUT - drum.LENGTH_EPS or s.z0 >= dims.CONCOURSE_CLEAR - drum.LENGTH_EPS:
                continue
            if s.index in rec.band:
                edges = [plan.arch.underside(span[drum.SPAN_A0]), plan.arch.underside(span[drum.SPAN_A1])]
                crossed[span[drum.SPAN_KEY]] = min(z for z in edges if z is not None)
            else:
                line_bad.append((span[drum.SPAN_KEY], s.index))
    over = ", ".join("%s from %.2f m" % (key, z) for key, z in sorted(crossed.items())) or "none"
    return [(len(head_bad) == 0, "nothing inside an opening's span below its head (%s)" % _listed(head_bad)),
            (len(line_bad) == 0, "nothing but the arch band in the glazing line inside a span below the concourse's "
             "clear height (%s)" % _listed(line_bad)),
            (True, "the arch band's underside crosses these spans under the concourse's clear height, so their "
             "transoms stop under it: %s" % over)]


def _check_galleries(solids: Sequence[Solid], plan: drum.Plan) -> list[drum.Check]:
    outside = drum.R_OUT * math.cos(drum.HALF_FACET) + drum.LENGTH_EPS
    bad = []
    for span in [s for s in plan.spans if s[drum.SPAN_KIND] == drum.KIND_GALLERY]:
        region = drum.strip(span[drum.SPAN_DEG], span[drum.SPAN_WIDTH])
        for s in solids:
            if s.z0 >= dims.GALLERY_ROOF_TOP - drum.LENGTH_EPS:
                continue
            if not _near(s, span[drum.SPAN_DEG], 2 * span[drum.SPAN_HALF_DEG]):
                continue
            clipped = drum.clip(s.hull, region)
            if len(clipped) < geom.MIN_POLYGON_SIDES or geom.polygon_area(clipped) < drum.AREA_EPS:
                continue
            if max(_facet_proj(p) for p in clipped) > outside:
                bad.append((span[drum.SPAN_KEY], s.index))
    return [(len(bad) == 0, "nothing inside a gallery's width below its roof outside the glazing line (%s)" %
             _listed(bad))]


def _check_fascia(solids: Sequence[Solid], rec: drum.Record) -> list[drum.Check]:
    face = dims.INNER_FASCIA_R * math.cos(drum.HALF_FACET) - drum.LENGTH_EPS
    lo, hi = dims.CONCOURSE_CLEAR + drum.LENGTH_EPS, dims.CONCOURSE_ROOF_TOP - drum.LENGTH_EPS
    bad = [s.index for s in solids if s.z1 > lo and s.z0 < hi and min(_facet_proj(p) for p in s.hull) < face]
    return [(len(bad) == 0, "the inner fascia's face clear from %.1f to %.1f m (proud: %s)" % (
        dims.CONCOURSE_CLEAR, dims.CONCOURSE_ROOF_TOP, _listed(bad))),
            (rec.roof_facets == dims.RING_FACETS, "the roof and its inner fascia whole: %d of %d bays" % (
                rec.roof_facets, dims.RING_FACETS))]


def _check_megacolumns(ctx: Any, solids: Sequence[Solid], rec: drum.Record) -> list[drum.Check]:
    bad = []
    for obj in ctx.role(ROLE_MEGACOLUMN):
        g = obj[drum.GEOM]
        keep = geom.rect(g[drum.CENTRE][0], g[drum.CENTRE][1], g[drum.SIZE][0] + 2 * MEGACOLUMN_MARGIN,
                         g[drum.SIZE][1] + 2 * MEGACOLUMN_MARGIN, g[ROTATION])
        bad += [(obj[drum.ID], s.index) for s in solids if len(geom.clip_convex(s.hull, keep)) >= geom.MIN_POLYGON_SIDES
                and geom.polygon_area(geom.clip_convex(s.hull, keep)) > drum.AREA_EPS]
    fins = len(rec.fins) == dims.RING_FACETS * drum.FINS_PER_BAY
    return [(len(bad) == 0, "every part (the fins included) %.1f m clear of the rig's megacolumns (%s)" % (
        MEGACOLUMN_MARGIN, _listed(bad))),
            (fins, "every fin built: %d of %d" % (len(rec.fins), dims.RING_FACETS * drum.FINS_PER_BAY))]


def _check_arch(plan: drum.Plan) -> list[drum.Check]:
    arch = plan.arch
    off = abs(arch.mid - arch.crown_u)
    crown = arch.z(arch.crown_u)
    ends = (arch.z(arch.u0), arch.z(arch.u1))
    ok = off < drum.MIN_PIECE and abs(crown - dims.ARCH_CROWN_Z) < drum.MIN_PIECE and all(
        abs(z - dims.ARCH_SPRING_Z) < drum.LENGTH_EPS for z in ends)
    return [(ok, "the arch springs at %.2f and %.2f m and crowns at %.2f m over the arrival (%.4f m off its axis)" % (
        ends[0], ends[1], crown, off))]


def _check_models(rec: drum.Record) -> list[drum.Check]:
    import seoul_plan  # the core's chunk cap, read where it is checked (the facade does the same)

    big = [(n, c) for n, c in sorted(rec.counts.items()) if c > seoul_plan.CHUNK]
    drum_models = {drum.MODEL_DRUM % (i + 1) for i in range(drum.SECTORS)}
    drum_parts = sum(c for n, c in rec.counts.items() if n in drum_models)
    total = sum(rec.counts.values())
    listing = ", ".join("%s %d" % (n, c) for n, c in sorted(rec.counts.items()))
    return [(len(big) == 0, "every drum and concourse model at most %d parts (%s)" % (seoul_plan.CHUNK, listing)),
            (total <= DRUM_BUDGET, "drum %d and concourse %d parts, %d in all (aim under %d); %d lights; %d slivers "
             "under %.3f m left out" % (drum_parts, total - drum_parts, total, DRUM_BUDGET, rec.lights, rec.dropped,
                                        drum.MIN_PIECE))]


def _check_coplanar(rec: drum.Record) -> list[drum.Check]:
    found = sc.coplanar([rec.w.part(i) for i in rec.parts], rows.corners)
    pairs = [(rec.parts[i - 1], rec.parts[j - 1]) for i, j, _ in found["offenders"]]
    return [(len(pairs) == 0, "no coplanar overlap among the drum's %d parts (%s)" % (found["checked"],
                                                                                       _listed(pairs)))]


def checks(ctx: Any, tables: dict[str, Any]) -> list[drum.Check]:
    """The drum's checks (module docstring)."""
    rec, plan = drum.emit(ctx, ctx.rows())
    solids = _solids(ctx, rec)
    return (_check_ids(ctx, rec, plan) + _check_openings(solids, plan, rec) + _check_galleries(solids, plan)
            + _check_fascia(solids, rec) + _check_megacolumns(ctx, solids, rec) + _check_arch(plan)
            + _check_models(rec) + _check_coplanar(rec))
