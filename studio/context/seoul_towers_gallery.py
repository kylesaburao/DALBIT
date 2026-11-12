#!/usr/bin/env python3
"""The towers' podium galleries (brief 42, s4; answer 6): seoul_towers.section calls add_gallery per tower and
check_galleries among its checks, and re-exports this module's names (the lobby reads gallery_geometry).

API: Frame, entry_u, jamb_rects, free_runs, free_spans, drum_u, drum_breaks, drum_start, drum_fill, gallery_wall,
gallery_cove, gallery_geometry, add_gallery, guard_spec, gallery_joint, gallery_brass, check_galleries, check_heads.
s5's heads in the galleries are seoul_towers_heads.py's. The suite: python3 studio/context/tests/seoul_towers_test.py.

The galleries (bespoke rows; answer 6): a walkable glazed gallery from the drum to each tower on the gallery's axis
(the archive box's yaw). The drum end: s2's glazing is a regular DRUM_SIDES-gon with a vertex on each gallery axis,
its outer face GALLERY_START_M from the centre at the vertices; every gallery part ends [SET] off that faceted face
(drum_u), so nothing meets it with a flat cut. To the tower's base polygon:
- floor slab (P:Stone, the house lobby floor) from the archive's ground slab bottom to the floor (both scene
  constants), to the farthest point the base polygon crosses the gallery's width (no gap outside the tower); at the
  drum, per facet a box and a wedge on the facet (drum_fill);
- roof slab (P:Concrete), its top at the archive box's top, ROOF_SLAB_T thick, notched round the portal jambs
  (stadium.portal_jamb, s2's piers, which rise through it), to the same far end; at the drum as the floor;
- clear glass walls (P:Glass, GALLERY_GLASS_T, outer face on the archive's half width) between P:Fin mullions at the
  house pitch, each wall ending where its line meets the base polygon, interrupted round the jambs; at the drum
  each wall's run starts square at the facet's nearest point across its own depth (a gap of at most the facet's
  slope over that depth, reported by the check);
- under the roof along each wall the house ceiling cove (Fitout.cove: ledge, lip, hidden Glow strip, a Cove light),
  starting at the drum as the walls do;
- a P:Brass recessed line along each roof edge, clear of s2's fin band on the roof;
- a P:Brass movement joint on the floor along the drum's facets, one member a facet.
The drum end stays open (s2's entrance). Galleries table, per gallery for the lobby and s2: {key, sourceId, tower,
origin {x, y}, yaw, axisDeg, u0 (the drum end on the axis), uFar, uWall {left, right}, uWallStart {left, right},
drum {sides, vertexR}, halfWidth, floorTop, ceiling, roofTop}; a point (u, v) of a gallery is origin + u * (cos yaw,
sin yaw) + v * (-sin yaw, cos yaw).
"""
import math
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers_heads as TH  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_values import (  # noqa: E402
    ATTR_COMPONENT, ATTR_GROUP, ATTR_PLACEMENT, ATTR_SOURCE, BRASS_LINE, BRASS_LINE_D, COVE_D, COVE_DROP, COVE_NAMES,
    COVE_T, CP, DIFFUSER_T, FIN_BRASS, FIN_CLEAR, FIN_CONCRETE, FIN_FIN, FIN_GLOW, FIN_STONE, GLOW_W, GROUP,
    FACADE_DIGITS, LIGHT_COVE, MULLION_D, MULLION_PITCH, MULLION_W, ROLE_JAMB, SET, TOWERS, part_col)

SG = runpy.run_path(str(HERE / "skygarden_plan.py"), run_name="notmain")   # the house guard (the Sky Garden's)
SNAP = 10 ** -FACADE_DIGITS  # gallery cut points closer than the tables' places are one (the jambs' archive centres
                             # differ in their fourth decimal)
ARCHIVE_ORIGIN_M = (0.0, 0.0)   # the archive's origin, the audience floor's centre: the galleries' radial axis
GALLERY_START_M = 74.81      # s2's drum glazing: its outer face at the polygon's vertices (seoul-s2 58db2a2b)
DRUM_SIDES = 120             # s2's drum glazing: a 120-gon on the 3-degree grid, a vertex on each gallery axis
FIN_BAND_OUT_M = 75.6        # s2's fins stand on the gallery roof from GALLERY_START_M to here: nothing of ours there
GALLERY_GLASS_T = 0.4        # s4's decision with s2: the gallery's glass, inner face this far inside the half width
ROOF_SLAB_T = 2              # s4's decision: the gallery roof slab, its top at the archive's 6.2 m
JOINT_STRIP_W = BRASS_LINE   # the movement joint's width across the floor: the house's brass line height
MIN_BAY = 2 * MULLION_W      # a wall run shorter than its two end posts gets no glass (a check fails instead)
GALLERY_COMPONENT = dict(floor="floor_slab", roof="roof_slab", glass="glazing", mullion="mullion")
HOUSE_ROLE = dict(brass="gallery_brass_line", cove="gallery_cove", joint="gallery_movement_joint",
                  guard="gallery_stair_guard")
CLEAR_PRIMARY = CP["P"]["CLEAR_PRIMARY"]   # the house's primary route width, kept along each gallery past s5's heads
GUARD_NAMES = dict(n_shoe="GuardShoe", n_guard="GuardGlass", n_rail="GuardRail", n_trim="LandingTrim")


class Frame:
    """A gallery's frame: u along its axis from the archive's origin, v across (left positive), plan studs."""

    def __init__(self, ctx, yaw):
        self.o = ctx.xy(*ARCHIVE_ORIGIN_M)
        self.yaw = yaw
        self.d = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
        self.n = (-self.d[1], self.d[0])

    def plan(self, u, v):
        return (self.o[0] + u * self.d[0] + v * self.n[0], self.o[1] + u * self.d[1] + v * self.n[1])

    def uv(self, p):
        dx, dy = p[0] - self.o[0], p[1] - self.o[1]
        return (dx * self.d[0] + dy * self.d[1], dx * self.n[0] + dy * self.n[1])

    def box(self, rows, u0, u1, v0, v1, z0, z1, **kw):
        cx, cy = self.plan((u0 + u1) / 2, (v0 + v1) / 2)
        return rows.box(cx, cy, (z0 + z1) / 2, u1 - u0, v1 - v0, z1 - z0, self.yaw, **kw)


def entry_u(poly, v):
    """The least u where the line at v crosses the polygon ((u, v) points), or None."""
    best = None
    for k in range(len(poly)):
        (ua, va), (ub, vb) = poly[k], poly[(k + 1) % len(poly)]
        if (va - v) * (vb - v) > 0 or va == vb:
            continue
        u = ua + (ub - ua) * (v - va) / (vb - va)
        best = u if best is None else min(best, u)
    return best


def jamb_rects(ctx, frame, u_lo, u_hi, half):
    """The portal jambs' (u0, u1, v0, v1) in the frame, grown by SET, that meet the gallery's footprint."""
    out = []
    for obj in ctx.role(ROLE_JAMB):
        g = obj["geometry"]
        a = math.radians(g["rotation_z_deg"])
        hx, hy = g["size"][0] / 2, g["size"][1] / 2
        pts = []
        for sx in (-1, 1):
            for sy in (-1, 1):
                x = g["center"][0] + sx * hx * math.cos(a) - sy * hy * math.sin(a)
                y = g["center"][1] + sx * hx * math.sin(a) + sy * hy * math.cos(a)
                pts.append(frame.uv(ctx.xy(x, y)))
        r = (min(p[0] for p in pts) - SET, max(p[0] for p in pts) + SET,
             min(p[1] for p in pts) - SET, max(p[1] for p in pts) + SET)
        if r[0] < u_hi and r[1] > u_lo and r[2] < half and r[3] > -half:
            out.append(r)
    return out


def free_runs(u0, u1, v0, v1, obstacles):
    """The u runs between u0 and u1 that no obstacle covering any of v0..v1 interrupts."""
    cuts = sorted((r[0], r[1]) for r in obstacles if r[2] < v1 and r[3] > v0 and r[0] < u1 and r[1] > u0)
    runs, a = [], u0
    for c0, c1 in cuts:
        if c0 - a > SNAP:
            runs.append((a, c0))
        a = max(a, c1)
    if u1 - a > SNAP:
        runs.append((a, u1))
    return runs


def free_spans(v0, v1, u0, u1, obstacles):
    """The v spans across v0..v1 that no obstacle covering u0..u1 interrupts."""
    flipped = [(r[2], r[3], r[0], r[1]) for r in obstacles]
    return free_runs(v0, v1, u0, u1, flipped)


def drum_u(g, v, extra=SET):
    """u of the drum glazing's outer face, offset `extra` outward along each facet's normal, at v in the gallery's
    frame: the regular DRUM_SIDES-gon with a vertex on the axis, its vertices at radius g["drum_r"]."""
    step = 2 * math.pi / DRUM_SIDES
    r = (g["drum_r"] * math.cos(step / 2) + extra) / math.cos(step / 2)
    a = abs(v)
    i = 0
    while r * math.sin((i + 1) * step) <= a:
        i += 1
    u0, v0 = r * math.cos(i * step), r * math.sin(i * step)
    u1, v1 = r * math.cos((i + 1) * step), r * math.sin((i + 1) * step)
    return u0 + (u1 - u0) * (a - v0) / (v1 - v0)


def drum_breaks(g, v0, v1, extra=SET):
    """v0, v1 and the drum polygon's vertices (offset `extra`) between them, in order."""
    step = 2 * math.pi / DRUM_SIDES
    r = (g["drum_r"] * math.cos(step / 2) + extra) / math.cos(step / 2)
    out = {v0, v1}
    i = 0
    while r * math.sin(i * step) < max(abs(v0), abs(v1)):
        for vi in (r * math.sin(i * step), -r * math.sin(i * step)):
            if v0 + SNAP < vi < v1 - SNAP:
                out.add(vi)
        i += 1
    return sorted(out)


def drum_start(g, v0, v1):
    """The least u past the drum's face (and its joint) over v0..v1: a box starting here clears every facet."""
    return drum_u(g, 0 if v0 <= 0 <= v1 else min(abs(v0), abs(v1)))


def drum_fill(rows, frame, g, v0, v1, z0, z1, u_box, **kw):
    """The slab between the drum's facets (SET off their outer face) and u_box across v0..v1: per facet a box from
    the facet's farther end to u_box and a wedge on the facet itself (its right angle at that end's u)."""
    vs = drum_breaks(g, v0, v1)
    zm = (z0 + z1) / 2
    for va, vb in zip(vs, vs[1:]):
        (u_lo, v_lo), (u_hi, v_hi) = sorted(((drum_u(g, va), va), (drum_u(g, vb), vb)))
        if u_box - u_hi > SNAP:
            frame.box(rows, u_hi, u_box, va, vb, z0, z1, **kw)
        if u_hi - u_lo > SNAP:
            corner, a, b = ((*frame.plan(u, v), zm) for u, v in ((u_hi, v_lo), (u_hi, v_hi), (u_lo, v_lo)))
            TR.right_triangle(rows, corner, a, b, z1 - z0, **kw)


def gallery_wall(rows, frame, side, u1, g, obstacles, metas):
    """One side's glazing and mullions, then its cove, each from the drum's facet to u1 round the obstacles; False
    when a run is too short."""
    outer = side * g["half"]
    v_mid = side * (g["half"] - GALLERY_GLASS_T / 2)
    face = side * (g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2)  # the mullions' inner face: the cove's wall
    span = sorted((outer + side * (MULLION_D - GALLERY_GLASS_T) / 2, face))   # the mullions' depth, both faces
    cove = sorted((face, face - side * COVE_D))
    ok = True
    cove_obs = obstacles + TH.band_rects(g["shafts"], cove[0], cove[1], SET)
    for a, b in free_runs(drum_start(g, *cove), u1, cove[0], cove[1], cove_obs):
        gallery_cove(rows, frame, side, face, a, b, g, metas["cove"])
    wall_obs = obstacles + TH.band_rects(g["shafts"], span[0], span[1], SET)
    for a, b in free_runs(drum_start(g, *span), u1, span[0], span[1], wall_obs):
        if b - a < MIN_BAY:
            ok = False
            continue
        bays = max(1, round((b - a) / MULLION_PITCH))
        posts = [a + MULLION_W / 2 + (b - a - MULLION_W) * q / bays for q in range(bays + 1)]
        for p in posts:
            frame.box(rows, p - MULLION_W / 2, p + MULLION_W / 2, v_mid - MULLION_D / 2, v_mid + MULLION_D / 2,
                      g["floor"], g["ceiling"], finish=FIN_FIN, meta=metas["mullion"], flags=SR.FLAG_STRUCTURAL,
                      model=g["model"])
        for p, q in zip(posts, posts[1:]):
            vs = sorted((outer, outer - side * GALLERY_GLASS_T))
            frame.box(rows, p + MULLION_W / 2, q - MULLION_W / 2, vs[0], vs[1], g["floor"], g["ceiling"],
                      finish=FIN_CLEAR, meta=metas["glass"], flags=SR.FLAG_STRUCTURAL, model=g["model"])
    return ok


def gallery_cove(rows, frame, side, face, a, b, g, meta):
    """Fitout.cove off the wall face at v = face, reaching into the gallery, hung under the ceiling."""
    z_ledge = g["ceiling"] - COVE_DROP

    def off(d0, d1, z0, z1, finish, flags):
        vs = sorted((face - side * d0, face - side * d1))
        return frame.box(rows, a, b, vs[0], vs[1], z0, z1, finish=finish, meta=meta, flags=flags, model=g["model"])

    ledge = off(0, COVE_D, z_ledge, z_ledge + COVE_T, FIN_CONCRETE, SR.FLAG_STRUCTURAL)
    lip = off(COVE_D - COVE_T, COVE_D, z_ledge + COVE_T, g["ceiling"] - COVE_DROP / 2, FIN_CONCRETE,
              SR.FLAG_STRUCTURAL)
    glow = off(COVE_D - COVE_T - GLOW_W, COVE_D - COVE_T, z_ledge + COVE_T, z_ledge + COVE_T + DIFFUSER_T, FIN_GLOW,
               SR.FLAG_DECOR + SR.FLAG_NO_SHADOW + SR.FLAG_STRUCTURAL)
    for part, name in zip((ledge, lip, glow), COVE_NAMES):
        rows.name(part, name)
    rows.light(glow, LIGHT_COVE, "", 0, 0, 0, "", shadows=True)


def gallery_geometry(ctx, record, gid):
    """The gallery's frame and its measures: (frame, g) with g's u, v and z values in studs."""
    obj = ctx.objects[gid]
    geo = obj["geometry"]
    frame = Frame(ctx, ctx.yaw(geo["rotation_z_deg"]))
    poly = [frame.uv(p) for p in record["rings"][0][1]]
    half = ctx.studs(geo["size"][1]) / 2
    roof_top = ctx.z(geo["center"][2] + geo["size"][2] / 2)
    walls = {s: entry_u(poly, s * half) for s in (-1, 1)}
    inside = [u for u, v in poly if -half < v < half and u < frame.uv(record["centre"])[0]]
    far = max([w for w in walls.values() if w is not None] + inside)
    g = dict(half=half, floor=ctx.z(ctx.constants["floor_z"]), bottom=ctx.z(ctx.constants["ground_slab_bottom"]),
             roof_top=roof_top, ceiling=roof_top - ROOF_SLAB_T, drum_r=ctx.studs(GALLERY_START_M), far=far,
             walls=walls, fins=ctx.studs(FIN_BAND_OUT_M), axis_deg=geo["rotation_z_deg"])
    g["u0"] = drum_u(g, 0)
    return frame, g


def add_gallery(ctx, rows, ids, record, gid, gkey):
    frame, g = gallery_geometry(ctx, record, gid)
    g["model"] = rows.model(gkey, 0, SR.STREAM_ATOMIC, attrs={
        ATTR_SOURCE: gid, ATTR_GROUP: GROUP, ATTR_COMPONENT: "podium_gallery", ATTR_PLACEMENT: record["key"]})
    metas = {k: rows.meta(gid, GROUP, c, gkey) for k, c in GALLERY_COMPONENT.items()}
    for k, role in HOUSE_ROLE.items():
        metas[k] = rows.meta(ids.next(role), GROUP, role, gkey)
    u0, far, half = g["u0"], g["far"], g["half"]
    obstacles = jamb_rects(ctx, frame, u0, far, half)
    heads = TH.heads_uv(frame, record["letter"], half)
    g["shafts"] = [heads["shaft"]]
    floor = dict(finish=FIN_STONE, meta=metas["floor"], flags=SR.FLAG_STRUCTURAL, model=g["model"])
    TH.slab_minus(rows, frame, u0, far, -half, half, g["bottom"], g["floor"],
                  [TH.rect_poly(heads["cut"]), heads["shaft"]], **floor)
    TH.stair_guard(rows, frame, heads, g["floor"], guard_spec(g),
                   dict(meta=metas["guard"], flags=SR.FLAG_STRUCTURAL, model=g["model"]))
    drum_fill(rows, frame, g, -half, half, g["bottom"], g["floor"], u0, **floor)
    roof = dict(finish=FIN_CONCRETE, meta=metas["roof"], flags=SR.FLAG_STRUCTURAL, model=g["model"])
    drum_fill(rows, frame, g, -half, half, g["ceiling"], g["roof_top"], u0, **roof)
    roof_breaks = [u0]
    for e in sorted({e for r in obstacles for e in (r[0], r[1]) if u0 + SNAP < e < far - SNAP} | {far}):
        if e - roof_breaks[-1] > SNAP:
            roof_breaks.append(e)
    for a, b in zip(roof_breaks, roof_breaks[1:]):
        for v0, v1 in free_spans(-half, half, a + SNAP, b - SNAP, obstacles):
            frame.box(rows, a, b, v0, v1, g["ceiling"], g["roof_top"], **roof)
            for side in (-1, 1):
                edge = side * half
                if abs((v1 if side > 0 else v0) - edge) < SET:
                    gallery_brass(rows, frame, side, max(a, g["fins"]), min(b, g["walls"][side]), g, metas["brass"])
    ok = all(gallery_wall(rows, frame, s, g["walls"][s], g, obstacles, metas) for s in (-1, 1))
    gallery_joint(rows, frame, g, metas["joint"])
    starts = {s: drum_start(g, *sorted((s * g["half"], s * (g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2))))
              for s in (-1, 1)}
    return dict(key=gkey, sourceId=gid, tower=record["key"], origin=dict(x=frame.o[0], y=frame.o[1]), yaw=frame.yaw,
                u0=u0, uFar=far, uWall=dict(left=g["walls"][1], right=g["walls"][-1]),
                uWallStart=dict(left=starts[1], right=starts[-1]), drum=dict(sides=DRUM_SIDES, vertexR=g["drum_r"]),
                halfWidth=half, floorTop=g["floor"], ceiling=g["ceiling"], roofTop=g["roof_top"],
                axisDeg=g["axis_deg"], jambs=len(obstacles), wallsOk=ok)


def guard_spec(g):
    """The house guard and the landing trim for TH.stair_guard (the Sky Garden's guard, as the sky floors')."""
    return dict(shoe=SG["GUARD"], shoe_h=SG["DECK_RISE"], glass=SG["GUARD_GLASS"], rail=SG["GUARD_RAIL"],
                rail_h=SG["GUARD_RAIL_H"], guard_h=SG["GUARD_H"], trim_w=BRASS_LINE, trim_t=BRASS_LINE_D, set=SET,
                wall_face=g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2, stone=FIN_STONE, fin_glass=FIN_CLEAR,
                brass=FIN_BRASS, **GUARD_NAMES)


def gallery_joint(rows, frame, g, meta):
    """The brass movement joint on the floor along the drum's facets, its drum side SET off their outer face, between
    the walls' mullions."""
    inner = g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2 - SET
    extra = SET + JOINT_STRIP_W / 2
    z = g["floor"] + BRASS_LINE_D / 2
    pts = [(*frame.plan(drum_u(g, v, extra), v), z) for v in drum_breaks(g, -inner, inner, extra)]
    for p0, p1 in zip(pts, pts[1:]):
        TR.member(rows, p0, p1, JOINT_STRIP_W, BRASS_LINE_D, finish=FIN_BRASS, meta=meta, flags=SR.FLAG_STRUCTURAL,
                  model=g["model"])


def gallery_brass(rows, frame, side, a, b, g, meta):
    """The recessed brass line along one roof edge, centred on the slab's side face."""
    if b <= a:
        return
    edge = side * g["half"]
    z = (g["ceiling"] + g["roof_top"]) / 2
    frame.box(rows, a, b, edge - BRASS_LINE_D / 2, edge + BRASS_LINE_D / 2, z - BRASS_LINE / 2, z + BRASS_LINE / 2,
              finish=FIN_BRASS, meta=meta, flags=SR.FLAG_DECOR + SR.FLAG_STRUCTURAL, model=g["model"])


def check_galleries(ctx, tables, records):
    """Each gallery (records: seoul_towers.tower_records), paired with its tower by the tower's key: one per archive
    tower and none for a design tower (answer 88); on the drum's vertex grid, starting SET off the drum's face on the
    axis, round both jambs, no part inside the drum's face; with the widest gap left between the wall runs' square
    ends and the facet."""
    towers = {t["key"]: t for t in records}
    gids = {row[0]: row[6] for row in TOWERS}
    by_tower = {gal["tower"]: gal for gal in tables["Galleries"]}
    want = sorted(t["key"] for t in records if t["source"] == TL.ARCHIVE)
    out = [(sorted(by_tower) == want and len(by_tower) == len(tables["Galleries"]),
            f"galleries: one per archive tower {want}, none for a design tower (answer 88): {sorted(by_tower)}")]
    decoded = SR.reader(tables).decoded()
    models = [m[0] for m in decoded[SR.KEY_MODELS]]
    grid = 360 / DRUM_SIDES
    for gal in tables["Galleries"]:
        if gal["tower"] not in towers or towers[gal["tower"]]["source"] != TL.ARCHIVE:
            continue   # the count line above fails it
        frame, g = gallery_geometry(ctx, towers[gal["tower"]], gids[gal["tower"]])
        on_grid = abs(gal["axisDeg"] / grid - round(gal["axisDeg"] / grid)) < 1e-9
        start = g["drum_r"] + SET / math.cos(math.pi / DRUM_SIDES)
        mi = models.index(gal["key"]) + 1
        inside = 0
        for row in decoded[SR.KEY_PARTS]:
            if row[part_col("model")] == mi:
                for c in SR.corners(row):
                    u, v = frame.uv(c)
                    inside += u < drum_u(g, v, 0) - SNAP
        gap = max(gal["uWallStart"][k] - drum_u(g, s * g["half"], SET) for k, s in (("left", 1), ("right", -1)))
        out.append((on_grid and abs(gal["u0"] - start) < 1e-9 and gal["wallsOk"] and gal["jambs"] == 2 and inside == 0
                    and gal["uFar"] > gal["u0"],
                    f"{gal['key']}: axis {gal['axisDeg']} on the drum's {grid:g}-degree grid, from r {gal['u0']:.3f} "
                    f"(s2's face + {SET}) to {gal['uFar']:.2f}, walls to {gal['uWall']['left']:.2f} / "
                    f"{gal['uWall']['right']:.2f}, round {gal['jambs']} jambs, {inside} corners inside the drum, "
                    f"widest square-end gap {gap:.3f}"))
        out.append(check_heads(frame, g, gal, [r for r in decoded[SR.KEY_PARTS] if r[part_col("model")] == mi],
                               decoded[SR.KEY_META], ctx, towers[gal["tower"]]))
    return out


def check_heads(frame, g, gal, parts, metas, ctx, record):
    """s5's heads in one gallery (seoul_towers_heads.check_gallery): nothing in the stair's cut or opening, the shaft
    or the landing; the floor exactly the drum-to-tower region less the cuts; the primary route kept past them."""
    h = TH.heads_uv(frame, record["letter"], g["half"])
    floor = [r for r in parts if metas[r[part_col("meta")] - 1][2] == GALLERY_COMPONENT["floor"]]
    region = ([(drum_u(g, v), v) for v in drum_breaks(g, -g["half"], g["half"])]
              + [(g["far"], g["half"]), (g["far"], -g["half"])])
    face = g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2
    jambs = [TH.rect_poly(r) for r in jamb_rects(ctx, frame, g["u0"], g["far"], g["half"])]
    blocks = [TH.rect_poly(h["cut"]), h["shaft"]] + jambs
    spaces = TH.prisms(frame, h, g["floor"], g["ceiling"], g["bottom"])
    return TH.check_gallery(frame, gal["key"], h, parts, SR.corners, floor, region, spaces,
                            (g["u0"], g["far"], TH.ROUTE_STEP, face, blocks), CLEAR_PRIMARY)

