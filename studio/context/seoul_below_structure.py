#!/usr/bin/env python3
"""The technical levels' structure (brief 42, s5's fit-out contract): every Structure record no space module builds,
and the sumps in the dock hall. Python 3, stdlib only; not run by Rojo (.py). It emits rows into the writer.

What it builds
- Structure.Footing: site.perimeter_footing.001, the annular grade beam under the stadium's perimeter, as the layout's
  ring segments (chords breaking at each element that crosses it). Each segment is the exact trapezoid between its two
  radial end lines and its inner and outer chords: a box over the inner chord and two right wedges closing the outer
  corners (seoul_below_corridor.right_wedge), so neighbouring segments meet flush on their shared radial line. Plain
  board-formed Concrete (the footing is buried: its faces show only at the breaks), structural "s". Every part keeps
  the archive's id as its SourceObjectId. s2's perimeter columns stand on its top.
- Structure.Lintels: a beam over (or under) each break, from the record's z0 to z1, filling the break's annular
  sector between the segments either side, which carry it on their end faces. A sector wider than the footing's
  widest segment is split into equal chords no wider, so the beam keeps the ring's facets.
- Structure.Columns: kit.column at each record (board-formed Concrete with a brass ring at base and capital), its
  shaft RECESS narrower each side than the record so its rings stay inside the record's footprint.
- The dock hall's sumps (Drainage.Sumps inside the Dock record's hall): a pit as the record (a slab at z0, CORE_WALL
  walls up to the floor's finish, a steel kerb frame on the walls' tops and a Grate cover over the opening, both flush
  with the floor at z1), its water and a float switch on a post (the plant sump's float sizes).
Everything stays inside its record's envelope: a segment's or column's or sump's rect (w x d, z0..z1); a lintel's
annular sector (its arc w at the outer radius, the ring's radii, z0..z1).

API
    build(ctx, layout, w, kit) -> None      every record above into w
    emit(ctx, layout, w, kit) -> [Built]    the same, returning what each record made (the offline test reads it)
    ring(ctx) -> Ring                       the footing's ring from the archive: centre (plan), r0, r1, its id
    segment_half(rg, rec) -> float          a Footing record's half angle (degrees) about its bisector
    sector(rg, rec) -> (mid, half)          a Lintel record's bisector and half angle (degrees)
    dock_sumps(layout) -> [record]          the Drainage sumps inside the Dock record's hall
    STRUCTURE, FOOTING, LINTELS, COLUMNS, SUMPS: the layout keys; KIND_*: a Built's kind

Frames: every frame here stands at z 0 (kit.Frame(cx, cy, 0, yaw)), so the heights it hands the kit are absolute.

The suite: python3 studio/context/tests/seoul_below_structure_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
from seoul_below_corridor import right_wedge  # noqa: E402
from seoul_below_plant_equipment import FLOAT_BOX, FLOAT_POST, SUMP as PLANT_SUMP  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
STRUCTURE, FOOTING, LINTELS, COLUMNS = "Structure", "Footing", "Lintels", "Columns"  # the layout's Structure keys
DRAINAGE, SUMPS, DOCK, HALL = "Drainage", "Sumps", "Dock", "hall"  # the Drainage and Dock records' keys
FOOTING_ROLE = "perimeter_footing"  # the archive's role of site.perimeter_footing.001
KIND_FOOTING, KIND_LINTEL, KIND_COLUMN, KIND_SUMP = "footing", "lintel", "column", "sump"
ROLE_LINTEL, ROLE_COLUMN, ROLE_SUMP = "structure.lintel", "structure.column", "structure.sump"  # house id roles
FOOTING_MODEL = "Perimeter footing"  # the footing's and its lintels' model
COLUMNS_MODEL = "Structure columns"  # the columns' model (a numbered one per MODEL_CAP parts)
WHO = "seoul_below_structure"

# ---------------------------------------------------------------------------------------------------- sizes
MODEL_CAP = 900  # why= the contract's about 1,000 parts a model, less a column's parts of slack
RING_TOL = 1e-3  # why= a record off the archive's ring by more than the rows' rounding is a different ring
WATER_SHARE = 1.0 / 3.0  # why= a sump runs a third full: its float switch's cut-in level
FLOAT_DIA = FLOAT_POST[2] * PLANT_SUMP[3]  # why= the plant sump's float post: its share of the kerb's thickness


class Ring:
    """The footing's annulus: centre (ox, oy) in plan studs, radii r0 < r1, the archive id."""

    def __init__(self, ox, oy, r0, r1, source_id):
        self.ox, self.oy, self.r0, self.r1, self.source_id = ox, oy, r0, r1, source_id

    def at(self, r, a):
        """The plan point r from the centre at plan angle a (degrees)."""
        return (self.ox + r * math.cos(math.radians(a)), self.oy + r * math.sin(math.radians(a)))


class Built:
    """What one record made: its kind, record and Parts span (first, last; inclusive)."""

    def __init__(self, kind, record, first, last):
        self.kind, self.record, self.first, self.last = kind, record, first, last


def ring(ctx):
    """The footing's ring from the archive's one perimeter_footing object, in plan studs."""
    objs = ctx.role(FOOTING_ROLE)
    if len(objs) != 1:
        raise ValueError("%s: the archive has %d %s objects, not one" % (WHO, len(objs), FOOTING_ROLE))
    g = objs[0]["geometry"]
    ox, oy = ctx.xy(*g["center_xy"])
    return Ring(ox, oy, ctx.studs(g["inner_radius_m"]), ctx.studs(g["outer_radius_m"]), objs[0]["id"])


def _bisector(rg, rec):
    """A ring record's bisector (its yaw less a quarter turn), checked against its centre's direction and depth."""
    mid = rec["yaw"] - 90.0
    dx, dy = rec["cx"] - rg.ox, rec["cy"] - rg.oy
    off = -dx * math.sin(math.radians(mid)) + dy * math.cos(math.radians(mid))
    if abs(off) > RING_TOL or abs(rec["d"] - (rg.r1 - rg.r0)) > RING_TOL:
        raise ValueError("%s: %s isn't a segment of %s (off its bisector %.4f, depth %.4f)"
                         % (WHO, rec.get("name", "a footing record"), rg.source_id, off, rec["d"]))
    return mid


def segment_half(rg, rec):
    """A Footing record's half angle: its w is the outer chord."""
    _bisector(rg, rec)
    return math.degrees(math.asin(rec["w"] / (2 * rg.r1)))


def sector(rg, rec):
    """A Lintel record's (bisector, half angle): its w is the break's arc at the outer radius."""
    return _bisector(rg, rec), math.degrees(rec["w"] / (2 * rg.r1))


# ---------------------------------------------------------------------------------------------------- the footing
def _trapezoid(w, kit, rg, mid, half, z0, z1, *, meta, model):
    """The chord trapezoid between the radial lines at mid -/+ half and the ring's two circles, z0 to z1: a box over
    the inner chord and a right wedge closing each outer corner."""
    f = kit.Frame(rg.ox, rg.oy, 0.0, mid)
    c, s = math.cos(math.radians(half)), math.sin(math.radians(half))
    u0, u1, v0, v1 = rg.r0 * c, rg.r1 * c, rg.r0 * s, rg.r1 * s
    fin, flags = kit.FIN["wall"], kit.FLAG_STRUCT
    parts = [f.box(w, (u0 + u1) / 2, 0.0, z0, u1 - u0, 2 * v0, z1 - z0, finish=fin, model=model, flags=flags,
                   meta=meta)]
    for k in (-1, 1):
        parts.append(right_wedge(w, f.pt(u1, k * v0), f.pt(u0, k * v0), f.pt(u1, k * v1), z0, z1, finish=fin,
                                 meta=meta, flags=flags, model=model))
    return parts


def _footing(w, kit, rg, records, model):
    meta = w.meta(rg.source_id, kit.GROUP, KIND_FOOTING, FOOTING_MODEL)
    out = []
    for rec in records:
        first = w.count() + 1
        _trapezoid(w, kit, rg, rec["yaw"] - 90.0, segment_half(rg, rec), rec["z0"], rec["z1"], meta=meta,
                   model=model)
        out.append(Built(KIND_FOOTING, rec, first, w.count()))
    return out


def _lintels(w, kit, rg, records, widest, model):
    """Each lintel's sector in equal chords no wider than the widest footing segment."""
    out = []
    for n, rec in enumerate(records, 1):
        mid, half = sector(rg, rec)
        meta = kit.meta(w, ROLE_LINTEL, n, KIND_LINTEL, rec["name"])
        k = max(1, math.ceil(half / widest - RING_TOL))
        first = w.count() + 1
        for i in range(k):
            a = mid - half + half * (2 * i + 1) / k
            _trapezoid(w, kit, rg, a, half / k, rec["z0"], rec["z1"], meta=meta, model=model)
        out.append(Built(KIND_LINTEL, rec, first, w.count()))
    return out


# ---------------------------------------------------------------------------------------------------- columns
def _columns(w, kit, records):
    """kit.column at each record, its shaft narrower by RECESS each side so its rings stay in the record's
    footprint; a new model every MODEL_CAP parts."""
    recess = kit.house()["RECESS"]
    out, model, start, count = [], 0, 0, 0
    for n, rec in enumerate(records, 1):
        if model == 0 or w.count() - start >= MODEL_CAP:
            count += 1
            model, start = w.model("%s %d" % (COLUMNS_MODEL, count)), w.count()
        size = min(rec["w"], rec["d"]) - 2 * recess
        if size <= 0:
            raise ValueError("%s: %s is too slender for a column with its rings" % (WHO, rec["name"]))
        f = kit.Frame(rec["cx"], rec["cy"], 0.0, rec["yaw"])
        first = w.count() + 1
        kit.column(w, f, 0.0, 0.0, rec["z0"], rec["z1"], size, model=model,
                   meta=kit.meta(w, ROLE_COLUMN, n, KIND_COLUMN, rec["name"]))
        out.append(Built(KIND_COLUMN, rec, first, w.count()))
    return out


# ---------------------------------------------------------------------------------------------------- sumps
def dock_sumps(layout):
    """The Drainage sumps whose centre is inside the Dock record's hall (none without a Dock record)."""
    dock = layout.get(DOCK)
    if dock is None:
        return []
    hall = dock[HALL]
    c, s = math.cos(math.radians(hall["yaw"])), math.sin(math.radians(hall["yaw"]))
    out = []
    for sm in (layout.get(DRAINAGE) or {}).get(SUMPS, []):
        dx, dy = sm["cx"] - hall["cx"], sm["cy"] - hall["cy"]
        u, v = dx * c + dy * s, -dx * s + dy * c
        if abs(u) <= hall["w"] / 2 and abs(v) <= hall["d"] / 2:
            out.append(sm)
    return out


def _sump(w, kit, sm, meta, model):
    """A sump pit (module header): slab, walls, kerb frame and Grate cover flush at z1, water, the float switch."""
    H, FIN, S = kit.house(), kit.FIN, kit.FLAG_STRUCT
    f = kit.Frame(sm["cx"], sm["cy"], 0.0, sm["yaw"])
    hw, hd, t = sm["w"] / 2, sm["d"] / 2, H["CORE_WALL"]
    z0, z1, ft, slab = sm["z0"], sm["z1"], H["FINISH_T"], H["LANDING_SLAB"]
    cw, cd, top = 2 * hw - 2 * t, 2 * hd - 2 * t, z1 - ft
    if min(cw, cd) < 2 * FLOAT_BOX[0] or top - z0 - slab <= FLOAT_BOX[2]:
        raise ValueError("%s: sump %s is too small for its slab, walls and float switch" % (WHO, sm["name"]))

    def box(u, v, za, su, sv, sz, fin, flags=S):
        f.box(w, u, v, za, su, sv, sz, finish=FIN[fin], model=model, flags=flags, meta=meta)

    box(0.0, 0.0, z0, 2 * hw, 2 * hd, slab, "slab")
    for k in (-1, 1):
        box(0.0, k * (hd - t / 2), z0 + slab, 2 * hw, t, top - z0 - slab, "wall")
        box(k * (hw - t / 2), 0.0, z0 + slab, t, cd, top - z0 - slab, "wall")
        box(0.0, k * (hd - t / 2), top, 2 * hw, t, ft, "steel")
        box(k * (hw - t / 2), 0.0, top, t, cd, ft, "steel")
    box(0.0, 0.0, top, cw, cd, ft, "grate")
    water = (top - z0 - slab) * WATER_SHARE
    box(0.0, 0.0, z0 + slab, cw, cd, water, "water", kit.DECOR_LOCKED)
    pu, pv = cw / 2 - FLOAT_BOX[0], cd / 2 - FLOAT_BOX[0]
    f.vcyl(w, pu, pv, z0 + slab, top, FLOAT_DIA, finish=FIN["steel"], model=model, flags=kit.TRIM_LOCKED, meta=meta)
    box(pu, pv, z0 + slab + water - FLOAT_BOX[2] / 2, FLOAT_BOX[0], FLOAT_BOX[1], FLOAT_BOX[2], "hood",
        kit.TRIM_LOCKED)


def _sumps(w, kit, records):
    out = []
    for n, sm in enumerate(records, 1):
        model = w.model(sm["name"])
        first = w.count() + 1
        _sump(w, kit, sm, kit.meta(w, ROLE_SUMP, n, KIND_SUMP, sm["name"]), model)
        out.append(Built(KIND_SUMP, sm, first, w.count()))
    return out


# ---------------------------------------------------------------------------------------------------- build
def emit(ctx, layout, w, kit):
    """Every record's rows into w (module header); returns a Built per record."""
    st = layout.get(STRUCTURE) or {}
    out = []
    footing, lintels = st.get(FOOTING, []), st.get(LINTELS, [])
    if footing or lintels:
        rg = ring(ctx)
        model = w.model(FOOTING_MODEL)
        out += _footing(w, kit, rg, footing, model)
        if lintels and not footing:
            raise ValueError("%s: lintels with no footing segments to take their chord" % WHO)
        widest = max(segment_half(rg, rec) for rec in footing) if footing else 0.0
        out += _lintels(w, kit, rg, lintels, widest, model)
    out += _columns(w, kit, st.get(COLUMNS, []))
    out += _sumps(w, kit, dock_sumps(layout))
    return out


def build(ctx, layout, w, kit):
    """Every Structure record and the dock hall's sumps into w (module header)."""
    emit(ctx, layout, w, kit)
