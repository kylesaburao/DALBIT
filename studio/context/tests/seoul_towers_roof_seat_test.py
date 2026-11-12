#!/usr/bin/env python3
"""Where the stadium roof seats on the towers (studio/context/seoul_towers_roof_seat.py) on the plan core's real ctx,
with every tower's design loft (as seoul_towers_loft_test switches it on): face_band's outline, facade depths, floor
lines and drum-side facets for each tower over the roof's band (a facet whose chord midpoint lies past the opening, as
SKY GATE's nose sets them, an INFO); the separating-axis test on boxes and wedges. On today's kit towers, with the stub
roof below: a shoe only for a spring whose back seats on an exposed member (a kit tower's stone takes the rest,
STONE_SHOE_DEPTH), every seat check passing, the section's facade views counted, a kit tower's seat plan with no facade
fill, recess or plan. Then off the kit (off_kit: the same records, ST.KIT None), with a stub roof (STUB: springs on each
design tower's drum-side face at STUB_Z on its bearing and its joint's two opening edges, an edge line SLOT_W off the
outline through the spine's depth below it, between them, rising STUB_RISE at the bearing, an envelope STUB_REACH out
from each spring), the shoes (one per spring, ids, sizes, front face on the bearing face; with the edge springs STUB_OUT
off the outline, Proud, their shoes that much deeper, each front face SLOT_W from its spring's member end, each seated
in the facade), slot_gap the least over the roof's band, the slot broken where a spine envelope passes (Spined) with
check_slot passing, the seat's rows built on the design towers and every seat check passing on them (each spring's shoe,
nothing meeting a shoe or an envelope, the slot following the edge, the shoes' front faces), a box on a facet outside
the seat window caught by rule_hits; with a return on SKY GATE's nose (Tipped), its bearer in the plan, its plates'
holes in the recess fill's cuts and every seat check (the bearer's too) passing; with SKY GATE's edge_r spring square to
portal column 003's side face toward the arrival, SHOE_DEPTH out (Landed: the return's root on the column), its shoe
seated wholly on that face, SHOE_DEPTH deep, and the other towers' seat lines unchanged, while a spring SKEW_DEG off the
face's normal doesn't seat and a shoe past the face's end doesn't seat wholly; an edge shoe reaches the face
(reach_proud on a square: a grazing spring's shoe deepened until its nearer back corner is SET past the face, one
already in or one whose run misses left as it is; with GUST's edge_l spring GRAZE_DEG off tangent, GRAZE_OUT past where
its shoe would reach, Grazed, its shoe seats only when the roof names its edge roles, the other shoes unchanged). Back
on the kit: the envelope check's exempt rows NEEDLE's fin's only (a pilaster measured), nothing built for an archive
tower; without the roof, add builds nothing and prints one NOTE line, and the section's Facade carries no windows. Run
from the repo root:
    python3 studio/context/tests/seoul_towers_roof_seat_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import contextlib
import io
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_facade_recess as RC  # noqa: E402
import seoul_towers_facade_recess_geom as G  # noqa: E402
import seoul_towers_fill_cuts as FC  # noqa: E402
import seoul_towers_roof_seat as RS  # noqa: E402
import seoul_towers_roof_seat_checks as RSC  # noqa: E402
import seoul_towers_roof_brace as RB  # noqa: E402
import seoul_roof_dims as RD  # noqa: E402
import seoul_towerkit_fin as KFIN  # noqa: E402

BAND = (100.0, 140.0)    # the roof's band round its springs at about z 120 (answer 123), as b1 reads it
FAILS = []
INFO = "INFO"
SEAT_STEM = Path(RS.__file__).stem   # the seat as seoul_towers.MODULES names it
DESIGN = {k: TL.DESIGN for k in TL.SOURCE}
ARCHIVE = {k: TL.ARCHIVE for k in TL.SOURCE}

# The stub roof (b1's seoul_roof isn't written yet): its roles, springs, sections, edge and envelopes.
ROLE_SPINE, ROLE_EDGE_L, ROLE_EDGE_R = "spine", "edge_l", "edge_r"
STUB_Z = 120.0                                    # answer 123: the spines spring at about 120
SEAT_SPRING = ("SkyGate", ROLE_SPINE)             # the stub spring at the real roof's spring height (roof_springs):
                                                  # SKY GATE's spine, whose shoe meets the recess's lit panels at STUB_Z
STUB_SECTION = {ROLE_SPINE: (3.0, 5.0), ROLE_EDGE_L: (2.0, 4.0), ROLE_EDGE_R: (2.0, 4.0)}   # (w, h), studs
STUB_RISE = 2.0                                   # the stub edge's rise at the bearing (a sloped slot)
STUB_STEP = 2.0                                   # degrees between the stub edge's points
STUB_REACH = 40.0                                 # each stub envelope's length out from its spring
STUB_IN = 0.9                                     # the edge springs stand this share of the opening's half angle out
STUB_OUT = 3.5                                    # Proud: the edge springs this far out from the outline along dir
RAY_EPS = 1e-12                                   # a ray this near parallel to a segment misses it
COLUMN_003 = "rigging.portal_column.003"          # s3's id of the portal column SKY GATE's return lands on
SKEW_DEG = 33.0                                   # degrees: a spring this far off the face's normal must not seat
SQUARE_EPS = 1e-9                                 # two plan normals this near square (dot) are square
TIP_TOWER, TIP_FACET = "SkyGate", 1               # the user's: the return's tip bearer on SKY GATE's nose facet
TIP_DECK, TIP_OUT = 105.0, 29.0                   # the stub return's deck line, its tip this far out from the facet
TIP_BACK, TIP_LINE_DEG, TIP_LINE_LEN = 1.5, 45.0, 6.0   # the stub line crosses the beam this far short of the tip
GRAZE_TOWER, GRAZE_DEG, GRAZE_OUT = "Gust", 8.0, 0.5   # Grazed: the edge_l spring this far off tangent to the face,
                                                       # its shoe's nearer back corner this far out at its depth
SQUARE_SIDE = 100.0                               # check_reach's square outline (room for a grazing run)


@contextlib.contextmanager
def off_kit():
    """The design towers' records off the kit (ST.KIT None on today's design rings, as the brace suite's stand-in reads
    SKY GATE): the seat's iteration 2 path (a shoe on every spring, the facade's own windows, recess cuts and slot
    glass, the tip bearer on the facade) that a kit tower's stone leaves unbuilt. Every reader of the records goes
    through seoul_towers.tower_records, so it is swapped for the call."""
    records = ST.tower_records
    ST.tower_records = lambda *args, **kw: [{**t, ST.KIT: None} for t in records(*args, **kw)]
    try:
        yield
    finally:
        ST.tower_records = records


def report(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok:
        FAILS.append(msg)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def raises(fn):
    try:
        fn()
    except ValueError:
        return True
    return False


def check_face_band(ctx):
    design = {t["key"]: t for t in ST.tower_records(ctx, sources={k: TL.DESIGN for k in TL.SOURCE})}
    root = (ctx.root.x, ctx.root.y)
    envelopes = RC.rig_envelopes(ctx)
    for key in RS.TOWER_KEYS:
        fb = RS.face_band(ctx, key, *BAND)
        t = design[key]
        recess = RC.plan(t, envelopes)
        zs = (BAND[0], (BAND[0] + BAND[1]) / 2, BAND[1])
        same = all(fb[RS.FB_OUTLINE_AT](z) == RC.stepped(t, recess, z)[0]
                   and fb[RS.FB_EDGES_AT](z) == RC.stepped(t, recess, z)[1] for z in zs)
        plain = all(fb[RS.FB_OUTLINE_AT](z) == ST.envelope(t, z) for z in zs if RC.profile_at(recess, z) == {})
        stepped = [z for z in zs if RC.profile_at(recess, z) != {}]
        report(same and plain and all(TL.area(fb[RS.FB_OUTLINE_AT](z)) > 0 for z in zs)
               and fb[RS.FB_SIDES] == t["sides"] and callable(fb[RS.FB_SOFFIT]),
               f"{key} face_band: outline_at is the design loft's envelope, stepped in at the recess (z {stepped}), "
               f"with its edges; CCW, {fb[RS.FB_SIDES]} sides; its soffit read when called")
        faces = sorted(f[RS.MF_ID] for f in fb[RS.FB_MEMBER_FACES])
        want = sorted(e[RC.ENV_ID] for e, _ in RC.exposed(t, envelopes)
                      if RC.zrange(e)[0] < BAND[1] and RC.zrange(e)[1] > BAND[0])
        report(faces == want, f"{key} face_band: the exposed members' faces toward the root {faces}")
        want_rings = [z for z, _ in t["rings"] if BAND[0] < z < BAND[1]]
        report(fb[RS.FB_RINGS] == want_rings, f"{key} face_band: rings in the band {fb[RS.FB_RINGS]}")
        depths = (fb[RS.FB_GLASS_IN], fb[RS.FB_GLASS_T], fb[RS.FB_MULLION_D], fb[RS.FB_FIN_D], fb[RS.FB_SLAB_OUT],
                  fb[RS.FB_SET])
        report(depths == (ST.TIER["glass_in"], ST.KIT_GLASS_T, ST.TIER["fin2_d"], ST.TIER["fin_d"],
                          ST.TIER["slab_out"], ST.SET), f"{key} face_band: the facade's depths {depths}")
        want_slabs = [z for _, z in ST.floor_lines(t) if BAND[0] <= z <= BAND[1]]
        report(fb[RS.FB_SLABS] == want_slabs and len(want_slabs) > 0, f"{key} face_band: floor lines "
                                                                       f"{fb[RS.FB_SLABS]}")
        j = ST.joint(ctx, RS.NAME_EN[key])
        bearing = DL.angle_of(ctx, j[TJ.J_CENTRE])
        poly = ST.envelope(t, sum(BAND) / 2)   # the drum side is the loft's facets
        near = DL.ray_hits(poly, root, bearing)[0]
        hit = (root[0] + near * math.cos(math.radians(bearing)), root[1] + near * math.sin(math.radians(bearing)))
        on = min(range(len(poly)), key=lambda k: _seg_dist(hit, poly[k], poly[(k + 1) % len(poly)]))
        nrm = RS.facet_normals(poly)
        facing = all(nrm[k][0] * (root[0] - poly[k][0]) + nrm[k][1] * (root[1] - poly[k][1]) > 0
                     for k in fb[RS.FB_DRUM_SIDE])
        mid = ((poly[on][0] + poly[(on + 1) % len(poly)][0]) / 2, (poly[on][1] + poly[(on + 1) % len(poly)][1]) / 2)
        off = DL.wrap(DL.angle_of(ctx, mid) - bearing)
        half = j[TJ.J_OPENING][TJ.O_HALF]
        if abs(off) > half:   # the contract's rule: a facet whose chord midpoint lies past the opening isn't drum side
            report(facing and fb[RS.FB_CENTRE] == j[TJ.J_CENTRE] and on not in fb[RS.FB_DRUM_SIDE],
                   f"{INFO} {key} face_band: the bearing meets facet {on} at a nose, its chord midpoint {off:.2f} "
                   f"degrees off, past the opening's half angle {half:.2f}: drum side {fb[RS.FB_DRUM_SIDE]} leaves "
                   f"it out, each facing the root")
            continue
        report(on in fb[RS.FB_DRUM_SIDE] and facing and fb[RS.FB_CENTRE] == j[TJ.J_CENTRE],
               f"{key} face_band: drum side {fb[RS.FB_DRUM_SIDE]} holds the facet on the bearing ({on}), each "
               f"facing the root")
    report(raises(lambda: RS.face_band(ctx, "Tower", *BAND)) and raises(lambda: RS.face_band(ctx, "Needle", 0, 10))
           and raises(lambda: RS.face_band(ctx, "Needle", 140, 100)),
           "face_band raises on an unknown tower, a band in the lobby and a band upside down")
    report(RS.SLOT_W == 2.0, f"SLOT_W {RS.SLOT_W} (b3's value, answer 127)")


def _seg_dist(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (dx * dx + dy * dy)))
    return math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dy * t)


# ---------------------------------------------------------------------------------------------------- the stub roof
def ray_cross(o, deg, a, b):
    """Where the ray from o at bearing deg crosses segment a-b: (distance, point) or None."""
    d = (math.cos(math.radians(deg)), math.sin(math.radians(deg)))
    ex, ey = b[0] - a[0], b[1] - a[1]
    den = d[0] * ey - d[1] * ex
    if abs(den) < RAY_EPS:
        return None
    t = ((a[0] - o[0]) * ey - (a[1] - o[1]) * ex) / den
    u = ((a[0] - o[0]) * d[1] - (a[1] - o[1]) * d[0]) / den
    return (t, (o[0] + d[0] * t, o[1] + d[1] * t)) if t > 0 and 0 <= u <= 1 else None


class Stub:
    """A stand-in for b1's seoul_roof on the design towers: every spring and edge point on face_band's (stepped)
    outline, or on an exposed rig member's face where the ray from the root meets that first at the spring's height
    (answer 142: its point SHOE_DEPTH out from the face)."""

    def __init__(self, ctx):
        self.towers = {t["key"]: t for t in ST.tower_records(ctx, sources=DESIGN)}
        self.bands = {key: RS.face_band(ctx, key, *BAND) for key in RS.TOWER_KEYS}
        real = RS.load_roof()
        self.seat_z = {} if real is None else {(sp[RS.SP_TOWER], sp[RS.SP_ROLE]): sp[RS.SP_POINT][2]
                                               for sp in real.roof_springs(ctx)}

    def _z(self, key, role):
        """A spring's height: the real roof's for SEAT_SPRING (when the roof exists), else STUB_Z."""
        return self.seat_z.get((key, role), STUB_Z) if (key, role) == SEAT_SPRING else STUB_Z

    def _frame(self, ctx, key):
        j = ST.joint(ctx, RS.NAME_EN[key])
        return DL.angle_of(ctx, j[TJ.J_CENTRE]), j[TJ.J_OPENING][TJ.O_HALF] * STUB_IN

    def _hit(self, ctx, key, deg, z):
        """(point, outward normal, member face or None) where the ray from the root first meets the tower at z."""
        root = (ctx.root.x, ctx.root.y)
        fb = self.bands[key]
        poly = fb[RS.FB_OUTLINE_AT](z)
        best = None
        for k, nrm in enumerate(RS.facet_normals(poly)):
            got = ray_cross(root, deg, poly[k], poly[(k + 1) % len(poly)])
            if got is not None and (best is None or got[0] < best[0]):
                best = (got[0], got[1], nrm, None)
        for f in fb[RS.FB_MEMBER_FACES]:
            got = ray_cross(root, deg, f[RS.MF_A], f[RS.MF_B]) if f[RS.MF_Z0] <= z <= f[RS.MF_Z1] else None
            if got is not None and (best is None or got[0] < best[0]):
                best = (got[0], got[1], f[RS.MF_OUT], f)
        return best[1], best[2], best[3]

    def roof_springs(self, ctx):
        out = []
        for key in RS.TOWER_KEYS:
            bearing, half = self._frame(ctx, key)
            for role, off in ((ROLE_EDGE_L, -half), (ROLE_SPINE, 0.0), (ROLE_EDGE_R, half)):
                z = self._z(key, role)
                p, nrm, face = self._hit(ctx, key, bearing + off, z)
                if face is not None:
                    p = (p[0] + nrm[0] * RS.SHOE_DEPTH, p[1] + nrm[1] * RS.SHOE_DEPTH)
                    d = nrm
                else:
                    r = math.radians(bearing + off)
                    d = (-math.cos(r), -math.sin(r))
                out.append({RS.SP_TOWER: key, RS.SP_ROLE: role, RS.SP_POINT: (p[0], p[1], z), RS.SP_DIR: d,
                            RS.SP_SECTION: STUB_SECTION[role]})
        return out

    def roof_edge(self, ctx, key):
        """SLOT_W off the tower through the roof's band below the edge (its spine's depth, as b1's roof keeps it): on
        each ray, off the outline the ray meets first over the band's heights."""
        bearing, half = self._frame(ctx, key)
        n = max(2, math.ceil(2 * half / STUB_STEP))
        reach = STUB_SECTION[ROLE_SPINE][1]
        root = (ctx.root.x, ctx.root.y)
        out = []
        for i in range(n + 1):
            off = -half + 2 * half * i / n
            z = STUB_Z + STUB_RISE * (1 - (off / half) ** 2)
            hits = [self._hit(ctx, key, bearing + off, zb) for zb in (z - reach, z - reach / 2, z)]
            p, nrm, _ = min(hits, key=lambda h: math.dist(root, h[0]))
            out.append((p[0] + nrm[0] * RS.SLOT_W, p[1] + nrm[1] * RS.SLOT_W, z))
        return out

    def roof_envelopes(self, ctx):
        out = []
        for sp in self.roof_springs(ctx):
            (px, py, pz), (dx, dy), (w, h) = sp[RS.SP_POINT], sp[RS.SP_DIR], sp[RS.SP_SECTION]
            out.append({RS.ENV_ID: f"stub.roof.{sp[RS.SP_TOWER]}.{sp[RS.SP_ROLE]}", RS.ENV_ROLE: sp[RS.SP_ROLE],
                        RS.ENV_C: (px + dx * STUB_REACH / 2, py + dy * STUB_REACH / 2, pz),
                        RS.ENV_S: (STUB_REACH, w, h), RS.ENV_YAW: math.degrees(math.atan2(dy, dx))})
        return out


class Proud(Stub):
    """The stub with its edge springs STUB_OUT out from the outline along their dir (as b1's edge beams' ends stand a
    slot off the tower)."""

    def roof_springs(self, ctx):
        out = []
        for sp in super().roof_springs(ctx):
            if sp[RS.SP_ROLE] != ROLE_SPINE:
                (px, py, pz), (dx, dy) = sp[RS.SP_POINT], sp[RS.SP_DIR]
                sp = dict(sp, **{RS.SP_POINT: (px + dx * STUB_OUT, py + dy * STUB_OUT, pz)})
            out.append(sp)
        return out


class Tipped(Stub):
    """The stub with a return whose tip stands TIP_OUT out from the middle of SKY GATE's nose facet's plain stretch,
    the warm line's one row crossing the bearer just short of it, and the roof's dims (seoul_roof_dims)."""
    dims = RD

    def roof_return(self, ctx):
        t = self.towers[TIP_TOWER]
        z = TIP_DECK - RD.EDGE_H - RD.TOWER_EDGE_H / 2
        fb = self.bands[TIP_TOWER]
        outline, edges = fb[RS.FB_OUTLINE_AT](z), fb[RS.FB_EDGES_AT](z)
        i = max((i for i, (k, d) in enumerate(edges) if k == TIP_FACET and d is not None and d <= 0.0),
                key=lambda i: math.dist(outline[i], outline[(i + 1) % len(outline)]))
        a, b = outline[i], outline[(i + 1) % len(outline)]
        nrm = RS.facet_normals(ST.envelope(t, z))[TIP_FACET]
        tip = ((a[0] + b[0]) / 2 + nrm[0] * TIP_OUT, (a[1] + b[1]) / 2 + nrm[1] * TIP_OUT, TIP_DECK)
        return {RB.RET_TOWER: TIP_TOWER, RB.RET_POINTS: [tip, tip], RB.RET_SECTION: (RD.EDGE_W, RD.EDGE_H)}

    def roof_tip_line(self, ctx):
        tip, under = self.roof_return(ctx)[RB.RET_POINTS][0], TIP_DECK - RD.EDGE_H
        _, _, _, out = RB._facet(self.towers[TIP_TOWER], tip, under)
        c = (tip[0] - out[0] * TIP_BACK, tip[1] - out[1] * TIP_BACK)
        a = math.atan2(out[1], out[0]) + math.radians(TIP_LINE_DEG)
        u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        poly = [(c[0] + u[0] * i * TIP_LINE_LEN / 2 + v[0] * j * RD.EDGE_LIGHT_W / 2,
                 c[1] + u[1] * i * TIP_LINE_LEN / 2 + v[1] * j * RD.EDGE_LIGHT_W / 2)
                for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        return [(poly, under - RD.EDGE_LIGHT_T, under)]


def arrival_face(ctx, stub):
    """Portal column 003's side face toward the arrival: of its member_sides square to its face toward the root, the
    one facing away from SKY GATE's centre (FB_CENTRE), out over the open strip to the arrival mouth."""
    fb = stub.bands[TIP_TOWER]
    front = next(f for f in fb[RS.FB_MEMBER_FACES] if f[RS.MF_ID] == COLUMN_003)
    n = front[RS.MF_OUT]
    sides = [f for f in fb[RS.FB_MEMBER_SIDES]
             if f[RS.MF_ID] == COLUMN_003 and abs(f[RS.MF_OUT][0] * n[0] + f[RS.MF_OUT][1] * n[1]) < SQUARE_EPS]
    c = fb[RS.FB_CENTRE]

    def away(f):
        a, b, m = f[RS.MF_A], f[RS.MF_B], f[RS.MF_OUT]
        return m[0] * ((a[0] + b[0]) / 2 - c[0]) + m[1] * ((a[1] + b[1]) / 2 - c[1])

    return max(sides, key=away)


def landing_spring(spring, face, skew_deg=0.0, at=0.5):
    """The spring moved onto the face: its point SHOE_DEPTH out from the face's point at fraction at between its ends,
    its dir the face's outward normal turned skew_deg, at the highest its shoe (the section plus SHOE_MARGIN above)
    stands within the face's heights: the column's top is the return's skin top (s3's portal_top)."""
    a, b, n = face[RS.MF_A], face[RS.MF_B], face[RS.MF_OUT]
    z = face[RS.MF_Z1] - (spring[RS.SP_SECTION][1] / 2 + RS.SHOE_MARGIN)
    q = (a[0] + (b[0] - a[0]) * at, a[1] + (b[1] - a[1]) * at)
    r = math.radians(skew_deg)
    d = (n[0] * math.cos(r) - n[1] * math.sin(r), n[0] * math.sin(r) + n[1] * math.cos(r))
    return dict(spring, **{RS.SP_POINT: (q[0] + n[0] * RS.SHOE_DEPTH, q[1] + n[1] * RS.SHOE_DEPTH, z),
                           RS.SP_DIR: d})


class Landed(Stub):
    """The stub with SKY GATE's edge_r spring square to portal column 003's side face toward the arrival, SHOE_DEPTH out
    from its middle (b2's call: the return's root lands on the column, answer 142's member rule)."""

    def roof_springs(self, ctx):
        face = arrival_face(ctx, self)
        return [landing_spring(sp, face) if (sp[RS.SP_TOWER], sp[RS.SP_ROLE]) == (TIP_TOWER, ROLE_EDGE_R) else sp
                for sp in super().roof_springs(ctx)]


def check_landing(ctx, stub):
    """The shoe at J: seated wholly on the column's arrival face, SHOE_DEPTH deep (not proud); a skewed spring and a
    shoe past the face's end don't seat; the other towers' seat lines as the stub's."""
    landed = Landed(ctx)
    face = arrival_face(ctx, landed)
    sides = landed.bands[TIP_TOWER][RS.FB_MEMBER_SIDES]
    pairs = RS.shoe_pairs(ctx, landed)
    shoe = next(s for s, sp in pairs if (sp[RS.SP_TOWER], sp[RS.SP_ROLE]) == (TIP_TOWER, ROLE_EDGE_R))
    seat = RSC.seat_of(shoe, sides)
    report(seat is not None and seat[RS.MF_ID] == COLUMN_003 and seat[RS.MF_OUT] == face[RS.MF_OUT]
           and RSC.seats_wholly(shoe, seat) and abs(shoe[RS.ENV_S][0] - RS.SHOE_DEPTH) <= ST.SET,
           f"landed: SKY GATE's edge_r shoe seats wholly on {None if seat is None else seat[RS.MF_ID]}'s arrival face "
           f"{face[RS.MF_OUT]}, {shoe[RS.ENV_S][0]:.3f} deep (SHOE_DEPTH {RS.SHOE_DEPTH})")
    spring = next(sp for _, sp in pairs if (sp[RS.SP_TOWER], sp[RS.SP_ROLE]) == (TIP_TOWER, ROLE_EDGE_R))
    skew = RS.shoe_box(landing_spring(spring, face, SKEW_DEG))
    edge = RS.shoe_box(landing_spring(spring, face, at=0.0))
    at_end = RSC.seat_of(edge, sides)
    report(RSC.seat_of(skew, sides) is None and at_end is not None and not RSC.seats_wholly(edge, at_end),
           f"landed: a spring SKEW_DEG {SKEW_DEG} off the face's normal doesn't seat; a shoe centred on the face's end "
           f"seats but not wholly")
    towers = ST.tower_records(ctx, sources=DESIGN)
    lines = {t["key"]: line for t, line in zip(towers, RSC.check_seats(ctx, RS.seat_plans(ctx, landed, towers,
                                                                                         note=False)))}
    before = {t["key"]: line for t, line in zip(towers, RSC.check_seats(ctx, RS.seat_plans(ctx, stub, towers,
                                                                                         note=False)))}
    same = all(lines[k] == before[k] for k in lines if k != TIP_TOWER)
    ok, msg = lines[TIP_TOWER]
    report(ok and f"'{ROLE_EDGE_R}': '{COLUMN_003}'" in msg and same,
           f"landed: check_seats {msg}; the other towers' lines as the stub's ({same})")


def graze_spring(spring, nrm, deg=GRAZE_DEG, out=GRAZE_OUT, depth=RS.SHOE_DEPTH):
    """The spring turned deg off tangent to a face of outward normal nrm (through its point), leaving it, and moved
    out along nrm so its shoe's nearer back corner, depth back along the new dir, stands out past the face."""
    r = math.radians(deg)
    t = (-nrm[1], nrm[0])
    d = (nrm[0] * math.sin(r) + t[0] * math.cos(r), nrm[1] * math.sin(r) + t[1] * math.cos(r))
    half = spring[RS.SP_SECTION][0] / 2 + RS.SHOE_MARGIN
    g = half * math.cos(r) + depth * math.sin(r) + out
    px, py, pz = spring[RS.SP_POINT]
    return dict(spring, **{RS.SP_POINT: (px + nrm[0] * g, py + nrm[1] * g, pz), RS.SP_DIR: d})


class Grazed(Stub):
    """The stub with GRAZE_TOWER's edge_l spring GRAZE_DEG off tangent to the face it springs from (the mouth's line
    after the mirror), its shoe's nearer back corner GRAZE_OUT out from the face; the roof names no edge roles."""

    def roof_springs(self, ctx):
        bearing, half = self._frame(ctx, GRAZE_TOWER)
        _, nrm, _ = self._hit(ctx, GRAZE_TOWER, bearing - half, STUB_Z)
        return [graze_spring(sp, nrm) if (sp[RS.SP_TOWER], sp[RS.SP_ROLE]) == (GRAZE_TOWER, ROLE_EDGE_L) else sp
                for sp in super().roof_springs(ctx)]


class GrazedEdges(Grazed):
    """Grazed, with the roof naming its edge roles (seoul_roof's ROLE_EDGE_L and ROLE_EDGE_R)."""
    ROLE_EDGE_L, ROLE_EDGE_R = ROLE_EDGE_L, ROLE_EDGE_R


def check_reach():
    """reach_proud on a square: a grazing spring's shoe grows until its nearer back corner is SET past the face (read
    inside); a spring with a back corner inside, or one whose back runs miss the square, keeps its proud."""
    square = [(0.0, 0.0), (SQUARE_SIDE, 0.0), (SQUARE_SIDE, SQUARE_SIDE), (0.0, SQUARE_SIDE)]
    base = {RS.SP_TOWER: GRAZE_TOWER, RS.SP_ROLE: ROLE_EDGE_L, RS.SP_POINT: (SQUARE_SIDE, SQUARE_SIDE / 2, STUB_Z),
            RS.SP_SECTION: STUB_SECTION[ROLE_EDGE_L], RS.SP_DIR: (1.0, 0.0)}
    graze = graze_spring(base, (1.0, 0.0))
    got = RS.reach_proud(graze, 0.0, square)
    want = GRAZE_OUT / math.sin(math.radians(GRAZE_DEG)) + ST.SET
    rect = RS.box_rect(RS.shoe_box(graze, got))
    near = min(rect[0][0], rect[3][0])
    inside = RS.reach_proud(base, 0.0, square)
    away = dict(base, **{RS.SP_POINT: (SQUARE_SIDE * 2, SQUARE_SIDE / 2, STUB_Z), RS.SP_DIR: (-1.0, 0.0)})
    report(abs(got - want) <= TR.UNIT_EPS and near < SQUARE_SIDE and SQUARE_SIDE - near <= ST.SET
           and inside == 0.0 and RS.reach_proud(away, 0.0, square) == 0.0,
           f"reach_proud: a spring GRAZE_DEG {GRAZE_DEG} off tangent, its back corner GRAZE_OUT {GRAZE_OUT} out, "
           f"deepens "
           f"by {got:.4f} (want {want:.4f}), the corner {SQUARE_SIDE - near:.4f} inside the face; a back corner in "
           f"keeps proud {inside}; a run that misses keeps it")


def check_stone_through():
    """The envelope check's exempt rows are NEEDLE's fin's (the kit's fin component), not the kit's pilasters or
    another component's: catches a pilaster let off the roof envelopes."""
    class Stub:
        metas = [("a", "g", KFIN.COMPONENT, "p"), ("b", "g", KFIN.COMPONENT_PILASTER, "p"), ("c", "g", "other", "p")]
        parts = [1, 2, 3, 0, 1]

        def col(self, i, name):
            return self.parts[i - 1]

    got = RSC._rows_of(Stub(), RSC.STONE_THROUGH)
    report(got == {1, 5}, f"the envelope check exempts the fin's rows only, not the pilasters' ({sorted(got)})")


def check_grazed(ctx, stub):
    """With the roof naming its edge roles, GRAZE_TOWER's grazing edge_l shoe reaches the face and seats in the
    facade; without them it doesn't; every other shoe as the stub's."""
    towers = ST.tower_records(ctx, sources=DESIGN)
    plain, named = Grazed(ctx), GrazedEdges(ctx)
    before = RS.shoes(ctx, stub)
    loose = RS.shoes(ctx, plain)
    pairs = RS.shoe_pairs(ctx, named)
    reached = [s for s, _ in pairs]
    which = [i for i, (_, sp) in enumerate(pairs) if (sp[RS.SP_TOWER], sp[RS.SP_ROLE]) == (GRAZE_TOWER, ROLE_EDGE_L)]
    if not which:
        report(False, f"grazed: no shoe for {GRAZE_TOWER}'s edge_l spring")
        return
    i = which[0]
    same = all(reached[j] == before[j] for j in range(len(before)) if j != i)
    outline = named.bands[GRAZE_TOWER][RS.FB_OUTLINE_AT](STUB_Z)
    rect = RS.box_rect(reached[i])
    near = [RS.plan_dist(outline, c) for c in (rect[0], rect[3]) if G.inside(c, outline)]
    lines = {}
    for name, roof in (("plain", plain), ("named", named)):
        got = RSC.check_seats(ctx, RS.seat_plans(ctx, roof, towers, note=False))
        lines[name] = next(line for t, line in zip(towers, got) if t["key"] == GRAZE_TOWER)
    report(len(which) == 1 and same and reached[i][RS.ENV_S][0] > loose[i][RS.ENV_S][0] and near
           and min(near) <= ST.SET and lines["named"][0] and not lines["plain"][0],
           f"grazed: {GRAZE_TOWER}'s edge_l shoe {loose[i][RS.ENV_S][0]:.3f} deep without the roof's edge roles "
           f"(seats: {lines['plain'][0]}), {reached[i][RS.ENV_S][0]:.3f} with them, a back corner {near} inside the "
           f"face (seats: {lines['named'][1]}); the other shoes as the stub's ({same})")
    for ok, msg in RS.check_shoe_fronts(ctx, named):
        report(ok, "grazed " + msg)


def check_tip(ctx):
    """With a return on SKY GATE: its bearer in the seat plan, its plates' holes in the recess fill's cuts on the nose
    facet, and every seat check (the bearer's too) passing on the built rows."""
    tipped = Tipped(ctx)
    towers, _, tables = seat_tables(ctx, tipped)
    plans = RS.seat_plans(ctx, tipped, towers, note=False)
    p = next(q for q in plans if q[RS.P_TOWER]["key"] == TIP_TOWER)
    b = p[RS.P_BEARER]
    held = [(row, i) for row, cuts in (p[RS.P_RECESS] or {}).items() for i, (h, _) in cuts.items()
            if RC.Lines(p[RS.P_TOWER], p[RS.P_PLAN]["rows"][row]["profile"]).edges[i][0] == TIP_FACET and h]
    others = [q[RS.P_TOWER]["key"] for q in plans if q[RS.P_BEARER] is not None and q is not p]
    report(b is not None and held and not others,
           f"tip: SKY GATE's bearer {None if b is None else b.id}, its plates' holes on the nose facet's recess "
           f"rows (row, edge) {held}; no bearer on {others}")
    for ok, msg in RS.checks(ctx, tables, roof=tipped, sources=DESIGN):
        report(ok, "tip " + msg)


def check_proud(ctx, stub):
    """Each shoe's depth follows its spring's distance from the outline; its front face stays on the spring."""
    proud = Proud(ctx)
    flat = {s[RS.ENV_ID]: s[RS.ENV_S][0] for s in RS.shoes(ctx, stub)}
    deep = {s[RS.ENV_ID]: s[RS.ENV_S][0] for s in RS.shoes(ctx, proud)}
    by_key = {t["key"]: t for t in ST.tower_records(ctx, sources=DESIGN)}
    springs = {s[RS.ENV_ID]: sp for s, sp in RS.shoe_pairs(ctx, proud)}
    roles = {i: sp[RS.SP_ROLE] for i, sp in springs.items()}
    edges = [i for i, r in roles.items() if r != ROLE_SPINE]
    offs = {i: RS.spring_proud(by_key[springs[i][RS.SP_TOWER]], springs[i]) for i in edges}
    grown = all(0 < offs[i] <= STUB_OUT + ST.SET and abs(deep[i] - flat[i] - offs[i]) <= ST.SET for i in edges)
    same = all(deep[i] == flat[i] for i, r in roles.items() if r == ROLE_SPINE)
    report(edges and grown and same and all(abs(flat[i] - RS.SHOE_DEPTH) <= ST.SET for i in edges),
           f"shoes: an edge spring STUB_OUT {STUB_OUT} out along its dir deepens its shoe by its plan offset from the "
           f"outline ({ {i[-3:]: round(o, 3) for i, o in offs.items()} }; depths "
           f"{ {i[-3:]: round(deep[i], 3) for i in edges} }, on the outline SHOE_DEPTH {RS.SHOE_DEPTH}); the spines' "
           f"stay")
    for ok, msg in RS.check_shoe_fronts(ctx, proud):
        report(ok, "proud " + msg)
    towers = ST.tower_records(ctx, sources=DESIGN)
    for ok, msg in RSC.check_seats(ctx, RS.seat_plans(ctx, proud, towers, note=False)):
        report(ok, "proud seats: " + msg)


class Spined(Stub):
    """The stub with a spine envelope role (ROOF_ENV_SPINE) on its spine envelopes: the slot breaks where they pass."""
    ENV_SPINE = ROLE_SPINE


def check_slot_gap_and_spines(ctx, stub):
    """slot_gap takes the least distance over the roof's band; the slot breaks where a spine envelope passes."""
    t = next(x for x in ST.tower_records(ctx, sources=DESIGN) if x["key"] == "Gust")
    lines = RC.Lines(t, {})
    edge = stub.roof_edge(ctx, t["key"])
    q = edge[len(edge) // 2]
    reach = STUB_SECTION[ROLE_SPINE][1]
    low = RS.plan_dist(lines.at(q[2] - reach, 0.0), q)
    at = RS.plan_dist(lines.at(q[2], 0.0), q)
    got = RS.slot_gap(lines, q, reach)
    report(abs(got - min(low, at)) <= ST.SET and got <= at,
           f"slot_gap: {got:.3f} over the band {reach} below the edge (at the edge's height {at:.3f}, the band's "
           f"bottom {low:.3f})")
    spined = Spined(ctx)
    towers = ST.tower_records(ctx, sources=DESIGN)
    plain = RS.seat_plans(ctx, stub, towers, note=False)
    broken = RS.seat_plans(ctx, spined, towers, note=False)
    spines = RS.spine_boxes(ctx, spined)
    cut = sum(1 for key in RS.TOWER_KEYS for a, b in zip(spined.roof_edge(ctx, key), spined.roof_edge(ctx, key)[1:])
              if not RS.slot_clear(a, b, spines))

    def breaks(plans):
        """The slot lines' breaks (seoul_towers_fill_cuts.SLOT_GAP points), in the seat's own windows and the recess
        fill's cuts."""
        lines = [line for p in plans for f in p[RS.P_FILLS] for line in f[RS.P_SLOT].values()]
        lines += [cut_[1] for p in plans for row in (p[RS.P_RECESS] or {}).values() for cut_ in row.values()]
        return sum(1 for line in lines for _, z in line if z is FC.SLOT_GAP)

    report(len(spines) == len(RS.TOWER_KEYS) and RS.spine_boxes(ctx, stub) == [] and cut > 0
           and breaks(broken) > breaks(plain),
           f"spine_boxes: {len(spines)} spine envelopes (none on a roof naming no spine role); the slot breaks at "
           f"{cut} edge runs where they pass ({breaks(plain)} slot breaks without them, {breaks(broken)} with)")
    for ok, msg in RSC.check_slot(ctx, spined, broken):
        report(ok, "spined " + msg)


def check_overlap():
    box = RSC.corners_of({RS.ENV_C: (0, 0, 0), RS.ENV_S: (2, 2, 2), RS.ENV_YAW: 0})
    near = RSC.corners_of({RS.ENV_C: (1.5, 0, 0), RS.ENV_S: (2, 2, 2), RS.ENV_YAW: 30})
    touch = RSC.corners_of({RS.ENV_C: (2, 0, 0), RS.ENV_S: (2, 2, 2), RS.ENV_YAW: 0})
    apart = RSC.corners_of({RS.ENV_C: (2.5, 0, 0), RS.ENV_S: (2, 2, 2), RS.ENV_YAW: 45})
    rows = PLAN["Ctx"](*PLAN["load_archive"]()[:2]).rows()
    wedge_model = rows.model("Probe")
    tri = TR.triangle(rows, (0.5, -1, -1), (0.5, 1, -1), (0.5, 0, 1), 0.3, finish=ST.FIN_GLASS, model=wedge_model)
    wedge = rows.corners(tri[0])
    far_wedge = [(x + 10, y, z) for x, y, z in wedge]
    report(RSC.overlap(box, near, RSC.TOUCH_TOL) and not RSC.overlap(box, touch, RSC.TOUCH_TOL)
           and not RSC.overlap(box, apart, RSC.TOUCH_TOL) and RSC.overlap(box, wedge, RSC.TOUCH_TOL)
           and not RSC.overlap(box, far_wedge, RSC.TOUCH_TOL),
           "overlap: boxes overlapping, touching and apart, and a wedge in and out of a box")


def seat_tables(ctx, stub):
    """The recess's and the seat's rows on the design towers (with their foundations), merged as the section merges
    them, and the Facade with both modules' windows; the seat's own windows apart."""
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows, sources=DESIGN)
    for record, row in zip(towers, ST.TOWERS):
        ST.add_foundation(ctx, rows, record, row[5])
    extra, owners = {}, {}
    bands, windows = {t["key"]: [] for t in towers}, {t["key"]: [] for t in towers}
    ST.merge_module(extra, bands, "seoul_towers_facade_recess", RC.add(ctx, rows, towers, roof=stub), windows, owners)
    got = RS.add(ctx, rows, towers, roof=stub)
    ST.merge_module(extra, bands, "seoul_towers_roof_seat", got, windows, owners)
    tables = rows.tables()
    views = [ST.facade_view(t) for t in towers]   # as the section: a kit tower's facade is empty
    tables["Facade"] = dict(detail=ST.facade_detail(),
                            towers=[ST.facade_table(t, [], windows[t["key"]]) for t in views])
    tables["FacadeCount"] = {t["key"]: ST.facade_count(t, [], windows[t["key"]])[0] for t in views}
    return towers, got.get(ST.FACADE_WINDOWS, {}), tables


def check_shoes(ctx, stub):
    """One shoe per spring, in roof_springs' order, but none for a spring bearing on a kit tower's stone
    (STONE_SHOE_DEPTH): a shoe there only where its back seats on an exposed member's face."""
    springs = stub.roof_springs(ctx)
    pairs = RS.shoe_pairs(ctx, stub)
    shoes = [s for s, _ in pairs]
    want = [sp for sp in springs if not ST.is_kit(stub.towers[sp[RS.SP_TOWER]])
            or RSC.seat_of(RS.shoe_box(sp), stub.bands[sp[RS.SP_TOWER]][RS.FB_MEMBER_SIDES]) is not None]
    ids = [s[RS.ENV_ID] for s in shoes]
    want_ids = [f"house.skyscrapers.{RS.SHOE_ROLE}.{i:03d}" for i in range(1, len(want) + 1)]
    sized = all(abs(s[RS.ENV_S][0] - RS.SHOE_DEPTH) <= ST.SET   # the stub's springs stand on the outline
                and s[RS.ENV_S][1:] == (sp[RS.SP_SECTION][0] + 2 * RS.SHOE_MARGIN,
                                        sp[RS.SP_SECTION][1] + 2 * RS.SHOE_MARGIN) and s[RS.ENV_ROLE] == RS.SHOE_ROLE
                for s, sp in pairs)
    kit = sorted(k for k, t in stub.towers.items() if ST.is_kit(t))
    report(len(springs) == 3 * len(RS.TOWER_KEYS) and [sp for _, sp in pairs] == want and (want or kit)
           and ids == want_ids and sized,
           f"shoes: {len(shoes)} for {len(springs)} springs (none on the stone of kit towers {kit}, "
           f"STONE_SHOE_DEPTH {RS.STONE_SHOE_DEPTH}), ids {ids[:1]}..{ids[-1:]}, each the section plus "
           f"SHOE_MARGIN {RS.SHOE_MARGIN} a side, SHOE_DEPTH {RS.SHOE_DEPTH} deep")
    report(RS.shoes(ctx, None) == [] if RS.load_roof() is None else True,
           "shoes: none while seoul_roof doesn't exist")


def check_seat(ctx, stub):
    """The seat's checks on its rows; the facade's count with the seat windows (as the section counts it: a kit
    tower's facade view is empty; off the kit the loft's rings aren't a curtain wall's, so it is counted only on the
    kit); a seat plan per tower with shoes, a kit tower's with no facade fill, recess or plan; one filler per cell;
    rule_hits on a facet outside a seat window (only off the kit: a kit tower has no window)."""
    towers, windows, tables = seat_tables(ctx, stub)
    for ok, msg in RS.checks(ctx, tables, roof=stub, sources=DESIGN):
        report(ok, msg)
    kit = sorted(t["key"] for t in towers if ST.is_kit(t))
    if kit:
        for ok, msg in ST.check_facade([ST.facade_view(t) for t in towers], tables):
            report(ok, msg)
    else:
        report(True, f"{INFO} facade: off the kit the design rings' level steps aren't a curtain wall's; the kit run "
                     f"counts the section's facade views")
    plans = RS.seat_plans(ctx, stub, towers)
    held = all(set(f[RS.P_HOLES]) <= {k - 1 for k in f[RS.P_WINDOW][RS.W_FACETS]} for p in plans
               for f in p[RS.P_FILLS])
    own = sorted(p[RS.P_TOWER]["key"] for p in plans if p[RS.P_FILLS])
    shod = [t["key"] for t in towers if any(sp[RS.SP_TOWER] == t["key"] for _, sp in RS.shoe_pairs(ctx, stub))]
    bare = all(p[RS.P_FILLS] == [] and p[RS.P_RECESS] is None and p[RS.P_PLAN] is None for p in plans
               if ST.is_kit(p[RS.P_TOWER]))
    report([p[RS.P_TOWER]["key"] for p in plans] == shod and (shod or kit) and held and bare and sorted(windows) == own
           and not set(own) & set(kit),
           f"seat plans: one per design tower with shoes {shod}, every own hole's facet in its window "
           f"({[[f[RS.P_WINDOW] for f in p[RS.P_FILLS]] for p in plans]}); kit towers {kit} with no facade fill, "
           f"recess or plan ({bare})")
    for p in plans:
        t, rec = p[RS.P_TOWER], p[RS.P_RECESS] or {}
        cells = {(k, row) for row, cuts in rec.items()
                 for k in {RC.Lines(t, p[RS.P_PLAN]["rows"][row]["profile"]).edges[i][0] for i in cuts}}
        mine = {(k - 1, f[RS.P_WINDOW][RS.W_Z0], f[RS.P_WINDOW][RS.W_Z1]) for f in p[RS.P_FILLS]
                for k in f[RS.P_WINDOW][RS.W_FACETS]}
        rows = {row: (r["z0"], r["z1"]) for row, r in enumerate((p[RS.P_PLAN] or {}).get("rows", []))}
        both = [(k, row) for k, row in cells for kk, z0, z1 in mine
                if kk == k and z0 < rows[row][1] and z1 > rows[row][0]]
        report(not both, f"{t['key']}: one filler per facade cell: the recess fill takes the seat's cuts on (facet, "
                         f"row) {sorted(cells)}, the seat's windows hold {sorted(mine)}, both {both}")
    spine = {sp[RS.SP_TOWER]: sp for sp in stub.roof_springs(ctx) if sp[RS.SP_ROLE] == ROLE_SPINE}
    faces = stub.bands["SkyGate"][RS.FB_MEMBER_FACES]
    shoe = RS.shoe_box(spine["SkyGate"])
    seat = RSC.seat_of(shoe, faces)
    on = None if seat is None else seat[RS.MF_ID]
    report(on is None, f"SkyGate: the spine's shoe seats on no rig member ({on}): exposed beam 002 stands under the "
                       f"roof (s3's portal_top), so the spine reaches its seat on the tower")
    p = next((q for q in plans if q[RS.P_FILLS]), None)
    if p is None:
        report(bool(kit), f"{INFO} rule_hits: no seat window on kit towers {kit} (the run off the kit probes it)")
        return
    t, w = p[RS.P_TOWER], p[RS.P_FILLS][0][RS.P_WINDOW]
    n = t["sides"]
    free = next(k for k in range(n) if all((k + d) % n + 1 not in w[RS.W_FACETS] for d in (-1, 0, 1)))
    poly = ST.envelope(t, STUB_Z)
    a, b = poly[free], poly[(free + 1) % n]
    nrm = RS.facet_normals(poly)[free]
    mid = ((a[0] + b[0]) / 2 + nrm[0] * 0.5, (a[1] + b[1]) / 2 + nrm[1] * 0.5)
    probe = {RS.ENV_C: (mid[0], mid[1], STUB_Z), RS.ENV_S: (2.0, 2.0, 2.0),
             RS.ENV_YAW: math.degrees(math.atan2(nrm[1], nrm[0]))}
    report(len(RSC.rule_hits(t, [w], probe)) > 0 and RSC.rule_hits(t, [w], dict(probe, C=(mid[0] + nrm[0] * 20,
                                                                                         mid[1] + nrm[1] * 20,
                                                                                         STUB_Z))) == [],
           f"rule_hits: a box on {t['key']}'s facet {free} outside the window meets the rule's facade, one 20 out "
           f"doesn't")


def check_archive_and_absent(ctx, stub):
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows, sources=ARCHIVE)
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        got = RS.add(ctx, rows, towers, roof=stub)
    shod = sorted({sp[RS.SP_TOWER] for _, sp in RS.shoe_pairs(ctx, stub)})   # a kit tower's stone takes no shoe
    report(got == {} and rows.count() == 0 and out.getvalue().count("NOTE") == len(shod),
           f"add builds nothing for an archive tower, with a NOTE for each the roof shoes {shod}")
    if RS.load_roof() is not None:
        report(True, f"{INFO} seoul_roof exists: the absent-roof path isn't run")
        return
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        got = RS.add(ctx, rows, towers)
        tables = ST.section(ctx)
    notes = [line for line in out.getvalue().splitlines() if "seoul_towers_roof_seat" in line]
    load = ST.load_modules
    ST.load_modules = lambda note=True: [(stem, ns) for stem, ns in load(note) if stem != SEAT_STEM]
    try:
        with contextlib.redirect_stdout(io.StringIO()):
            without = ST.section(ctx)
    finally:
        ST.load_modules = load
    report(got == {} and len(notes) == 2 and tables["Facade"] == without["Facade"] and SEAT_STEM in ST.MODULES,
           f"without seoul_roof: add builds nothing with one NOTE line a call ({notes[:1]}; one from add, one from "
           f"the section, which runs the seat as a towers module), and the section's Facade is the one without the "
           f"seat (its windows the other modules')")


def check_shoe_pieces():
    """shoe_pieces: an edge line past the box's corner cuts it above the oak, on the tower's side; a line clear of it
    leaves it whole, as no oak depth does."""
    shoe = {RS.ENV_C: (0.0, 0.0, 10.0), RS.ENV_S: (6.0, 6.0, 14.0), RS.ENV_YAW: 0.0}
    root = (0.0, 100.0)
    edge = [(-10.0, 1.0, 15.0), (10.0, 1.0, 15.0)]
    got = RS.shoe_pieces(shoe, edge, root, 8.0)
    want_top = 1.0 - RS.SHOE_ROOF_GAP
    report(len(got) == 2 and got[0][1:] == (3.0, 7.0) and got[1][1:] == (7.0, 17.0)
           and abs(max(p[1] for p in got[1][0]) - want_top) < 1e-9 and min(p[1] for p in got[1][0]) == -3.0
           and sorted(got[0][0]) == sorted(RS.box_rect(shoe)),
           f"shoe_pieces: the whole box under the oak, cut SHOE_ROOF_GAP {RS.SHOE_ROOF_GAP} on the tower's side above "
           f"({got})")
    clear = [(-10.0, 5.0, 15.0), (10.0, 5.0, 15.0)]
    report(len(RS.shoe_pieces(shoe, clear, root, 8.0)) == 1 and len(RS.shoe_pieces(shoe, edge, root, 0.0)) == 1,
           "shoe_pieces: whole when the edge line misses the box, or the roof publishes no oak depth")
    rows = SR.RowWriter()
    model = rows.model("Probe", 0, SR.STREAM_DEFAULT)
    RS._build_shoe(rows, shoe, got, 0, model)
    report(rows.count() >= 3,
           f"_build_shoe: a cut shoe builds its lower box and its fan's wedges ({rows.count()} rows)")


def check_oblique_seat_and_merge():
    """_in_facade: a corner inside the outline seats a shoe whose back centre stays out (brief 46 item 15); _at_shoe: a
    sample within near of a hole's side is at the shoe."""
    outline = [(-10.0, -10.0), (10.0, -10.0), (10.0, 0.0), (-10.0, 0.0)]
    spring = {RS.SP_POINT: (4.0, 3.0, 0.0)}
    corner = {RS.ENV_C: (0.0, 3.0, 0.0), RS.ENV_S: (8.0, 6.5, 2.0), RS.ENV_YAW: 0.0}
    clear = {RS.ENV_C: (0.0, 8.0, 0.0), RS.ENV_S: (8.0, 6.5, 2.0), RS.ENV_YAW: 0.0}
    report(RSC._in_facade(corner, spring, outline)[0] and not RSC._in_facade(clear, spring, outline)[0],
           "_in_facade: a corner inside the outline seats the shoe; a box wholly outside doesn't")
    cells = {0: ((), [(0.5, 0.6, 0.0, 10.0)], ())}
    report(RSC._at_shoe(cells, [(0, 0.49)], 5.0, 0.02) and not RSC._at_shoe(cells, [(0, 0.49)], 5.0),
           "_at_shoe: within near of a hole's side counts")
    slot_z = 5.0
    lit = {0: (((RSC.RF.SLOT, 0.5, 0.6, 4.0, 4.0, 6.0, 6.0),), (), ((0.5, slot_z), (0.6, slot_z)))}
    report(RSC._slot_z(lit, [(0, 0.5 - RSC.U_EPS / 2)], slot_z) == slot_z,
           "_slot_z: a sample rounded just off the slot line's end reads on it")


def check_bridged_gap(ctx):
    """bridged_gap: on a plain outline it is slot_gap (nothing to bridge)."""
    t = next(x for x in ST.tower_records(ctx, sources=DESIGN) if x["key"] == RS.TOWER_KEYS[0])
    lines = RC.Lines(t, {})
    far = (5000.0, 5000.0, 99.0)
    report(abs(RS.bridged_gap(lines, far) - RS.slot_gap(lines, far)) < 1e-9, "bridged_gap: slot_gap with no pocket")


def main():
    check_shoe_pieces()
    check_oblique_seat_and_merge()
    ctx = make_ctx()
    check_bridged_gap(ctx)
    check_face_band(ctx)
    check_overlap()
    stub = Stub(ctx)
    check_shoes(ctx, stub)
    check_seat(ctx, stub)
    with off_kit():
        plain = Stub(ctx)
        check_shoes(ctx, plain)
        check_proud(ctx, plain)
        check_slot_gap_and_spines(ctx, plain)
        check_seat(ctx, plain)
        check_tip(ctx)
        check_landing(ctx, plain)
        check_grazed(ctx, plain)
    check_reach()
    check_stone_through()
    check_archive_and_absent(ctx, stub)
    print("ALL PASS" if not FAILS else f"{len(FAILS)} FAILED")
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
