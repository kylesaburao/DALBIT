"""The stadium roof's contract checks (brief 42, answers 119 to 131, 137 to 139; b1's section `Roof`): how the shell
fits its peers, run by seoul_roof.checks before the roof's modules' own. Plan studs, z above the street; each line
reports its value.
The suite: python3 studio/context/tests/seoul_roof_test.py

API
    checks(ctx, tables, ins, springs, spines, depth, envelopes) -> [(passed, message)]: ins a seoul_roof.Inputs,
        springs roof_springs' records, spines spine_curves' records, depth the deepest member under S, envelopes s3's
        rig_envelopes(ctx). The lines:
          heights   S at the centre (dims.CENTRE_Z) and at each mouth's crown (dims.MOUTH_CROWN_Z), the arrival mouth's
                    crown on the arrival's bearing; the springs' heights (INFO)
          springs   each spine's end plate on its tower's face (seoul_roof.plate_gap over the plate's height: none of
                    it inside the outlines, the nearest on them, within dims.FIT_TOL); SKY GATE's (answer
                    142) the roof seat's SHOE_DEPTH out along MF_OUT from beam 002's face (face_band's
                    FB_MEMBER_FACES), between its ends and inside its heights, its dir square to the face; each
                    edge's spring (its beam's end face less slot_w along dir) outside its tower's outline at its height
                    and its end face (the point plus slot_w along dir) at least slot_w outside it
          soffit    over SKY GATE's spine seat: the recess soffit (the lowest height above the spring where the facets
                    recessed at the spring stop being recessed in face_band's edges_at) at least the higher of the
                    spine's top plus the seat's SHOE_MARGIN and the slot band's top (the deck line plus half
                    seoul_towers_fill_cuts.SLOT_H); while it is lower, a FAIL once the roof seat publishes its soffit
                    (SEAT_SOFFIT, face_band's field), else a PROVISIONAL line (b4's raise of the soffit is to land)
          towers    every roof point near a tower (its edge's points and chord midpoints, the mouths' first and last
                    stretch with their chord midpoints, the shell just inside) at least slot_w outside the tower's
                    outline at every height of the roof's band there
          fins      the open band from the drum's fin crown (seoul_stadium_dims.DRUM_TOP) to the roof's underside over
                    the fins at least dims.OPEN_BAND_MIN, and the mouths at least dims.DRY_MARGIN past the fins
          terraces  the roof's underside over each joint's terrace ends at least dims.TERRACE_HEADROOM over its floor
          rings     each rig ring's top at least dims.RING_CLEAR under the spines' and the shell's underside (the
                    hangers' length at the spines, INFO)
          rig       every rig envelope inside the outline but the trusses (the spines replace them) and answer 137's
                    dropped beams (dims.DROPPED_RIG, an INFO line while they are there) and the beam SKY GATE's spine
                    bears on (dims.SEAT_BEAM), and every show fixture, at least dims.FIXTURE_CLEAR under the underside;
                    an exposed member (s3's Exposed field, at a tower's face beside the seats) at least dims.BEAM_GAP
          seats     each spring's end box and shoe (b3's shoes(ctx), else a box round the spring) at least
                    dims.BEAM_GAP from every rig envelope but the trusses and the dropped beams (SKY GATE's spine
                    bears on its beam)
          estimate  the lattice's ribs, nodes and shingle cells and the part estimate against answers 130 and 145 (INFO)
    seat_boxes(ctx, ins, springs) -> [(name, (centre, size, yaw), spring)]: each spring's end box and shoe (the seats
        line's boxes; seoul_roof_checks' seat zones).
"""
from __future__ import annotations

import importlib
import importlib.util
import math
from typing import Any, Optional, Sequence

import seoul_roof_dims as dims
import seoul_roof_geom as geom
import seoul_stadium as stadium
import seoul_stadium_dims as sdims

Check = tuple[bool, str]
Box = tuple[Sequence[float], Sequence[float], float]   # (centre, size, yaw): rig_envelopes' C, S and Yaw
INFO = True
PROVISIONAL = stadium.PROVISIONAL
PRODUCTION, RIG, RINGS, FIXTURES = "Production", "Rig", "Rings", "Fixtures"
RING_ID, RING_IN, RING_OUT, RING_TOP = "Id", "InnerR", "OuterR", "ZMax"
FX_ID, FX_POS, FX_SIZE = "Id", "Position", "Size"
X, Y, Z = "x", "y", "z"
E_ID, E_ROLE, E_C, E_S, E_YAW = "Id", "Role", "C", "S", "Yaw"
K_TOWER, K_ROLE, K_POINT, K_DIR, K_SECTION, K_POINTS = "tower", "role", "point", "dir", "section", "points"
ROLE_SPINE = "spine"      # seoul_roof.ROLE_SPINE
ROOF_MODULE = "seoul_roof"   # its plate_gap and band_outlines, read in the checks (it loads this module lazily)
ROOF_SEAT, SEAT_SHOES = "seoul_towers_roof_seat", "shoes"
SEAT_SOFFIT = "FB_SOFFIT"   # the roof seat's name for face_band's soffit() -> the built recess's soffit z over a seat
FILL_CUTS, RECESS = "seoul_towers_fill_cuts", "seoul_towers_facade_recess"   # b4's SLOT_H and Z_STEP
RIG_MODULE = "seoul_production_rig"
ANGLE_STEP = 1.0          # degrees between the samples round the fins and the rings
NEAR_TOWER = 60.0         # studs: the mouths' stretch and the shell's depth checked against a tower
INWARD_STEP = 4.0         # studs between the shell's samples inward from a tower edge
BEARING_TOL = 0.5         # degrees: the arrival mouth's crown on the arrival's bearing
END_SUFFIX = "end"        # a seat box's name ends so for a member's end box
EXPOSED = "Exposed"       # s3's rig_envelopes field on an exposed member (seoul_production_rigtable.EXPOSED_KEY)


def _fmt(p: Sequence[float]) -> str:
    return "(" + ", ".join("%.1f" % v for v in p) + ")"


def _archive_deg(ctx: Any, p: Sequence[float]) -> float:
    return stadium.archive_angle(ctx, p)


# --------------------------------------------------------------------------------------------- heights and springs
def _heights(ctx: Any, ins: Any, springs: list[dict[str, Any]]) -> list[Check]:
    s = ins.shell
    out = [(abs(s.height(*s.root) - dims.CENTRE_Z) <= dims.FIT_TOL,
            "roof centre: S %.2f at the stage (dims.CENTRE_Z %g)" % (s.height(*s.root), dims.CENTRE_Z))]
    arrival = sdims.ARRIVAL[1]
    for k in range(len(s.edges)):
        c = s.mouth_crown(k)
        a = _archive_deg(ctx, c)
        out.append((abs(c[2] - dims.MOUTH_CROWN_Z) <= dims.FIT_TOL,
                    "roof mouth %s-%s: crown S %.2f at archive %.1f degrees, plan r %.1f"
                    % (s.seats[k].key, s.seats[(k + 1) % len(s.seats)].key, c[2], a, math.dist(s.root, c[:2]))))
    crowns = [_archive_deg(ctx, s.mouth_crown(k)) for k in range(len(s.edges))]
    near = min(crowns, key=lambda a: abs(stadium.wrap(a - arrival)))
    out.append((abs(stadium.wrap(near - arrival)) <= BEARING_TOL,
                "roof arrival mouth: crown at archive %.2f degrees (the arrival %g)" % (near, arrival)))
    for r in springs:
        out.append((INFO, "roof spring %s %s: point %s dir (%.3f, %.3f) section %.2f x %.2f" % (
            r[K_TOWER], r[K_ROLE], _fmt(r[K_POINT]), r[K_DIR][0], r[K_DIR][1], r[K_SECTION][0], r[K_SECTION][1])))
    return out


def _on_beam(ins: Any, r: dict[str, Any]) -> bool:
    return r[K_TOWER] == dims.SEAT_BEAM_TOWER and r[K_ROLE] == ROLE_SPINE


def _seat_module() -> Any:
    return importlib.import_module(ROOF_SEAT)


def _seat_band(ctx: Any, ins: Any, springs: list[dict[str, Any]]) -> dict[str, Any]:
    """The roof seat's face_band at SKY GATE over the roof's band there: from its spine seat's foot (the spring less
    half the section's h and the seat's SHOE_MARGIN) to the mouths' crown plus the skin."""
    seat = _seat_module()
    spine = next(r for r in springs if _on_beam(ins, r))
    z0 = spine[K_POINT][2] - spine[K_SECTION][1] / 2 - seat.SHOE_MARGIN
    return seat.face_band(ctx, dims.SEAT_BEAM_TOWER, z0, dims.MOUTH_CROWN_Z + dims.skin_up())


def _on_member(r: dict[str, Any], band: dict[str, Any]) -> Check:
    """SKY GATE's spine spring the roof seat's SHOE_DEPTH out along beam 002's face's MF_OUT (answer 142)."""
    seat = _seat_module()
    faces = [f for f in band[seat.FB_MEMBER_FACES] if f[seat.MF_ID] == dims.SEAT_BEAM]
    if len(faces) == 0:
        return (False, "roof spring %s %s: face_band holds no face of %s" % (r[K_TOWER], r[K_ROLE], dims.SEAT_BEAM))
    f, p, d = faces[0], r[K_POINT], r[K_DIR]
    a, b, n = f[seat.MF_A], f[seat.MF_B], f[seat.MF_OUT]
    out = (p[0] - a[0]) * n[0] + (p[1] - a[1]) * n[1]
    along = ((p[0] - a[0]) * (b[0] - a[0]) + (p[1] - a[1]) * (b[1] - a[1])) / math.dist(a, b) ** 2
    square = math.dist(d, n)
    ok = (abs(out - seat.SHOE_DEPTH) <= dims.FIT_TOL and 0.0 <= along <= 1.0 and square <= dims.FIT_TOL
          and f[seat.MF_Z0] <= p[2] <= f[seat.MF_Z1])
    return (ok, "roof spring %s %s off %s's face toward the stadium (answer 142): %.4f studs out along its normal "
            "(SHOE_DEPTH %g), at %.3f along it, dir %.5f off its normal, z %.2f (its band %.2f to %.2f)" % (
                r[K_TOWER], r[K_ROLE], dims.SEAT_BEAM, out, seat.SHOE_DEPTH, along, square, p[2], f[seat.MF_Z0],
                f[seat.MF_Z1]))


def _springs_on_faces(ins: Any, springs: list[dict[str, Any]], band: dict[str, Any]) -> list[Check]:
    """Each spine's spring on its tower's outline at its own height, SKY GATE's SHOE_DEPTH off beam 002's face;
    each edge's spring outside the outline, its end face slot_w outside it."""
    out = []
    keys = [t.key for t in ins.towers]
    for r in springs:
        i, p, z = keys.index(r[K_TOWER]), r[K_POINT], r[K_POINT][2]
        if _on_beam(ins, r):
            out.append(_on_member(r, band))
            continue
        if r[K_ROLE] == ROLE_SPINE:
            out.append(_plate_on_face(ins.towers[i], r))
            continue
        outline = ins.towers[i].outline_at(z)
        d = geom.polygon_distance(outline, p[:2])
        e = geom.polygon_distance(outline, (p[0] + r[K_DIR][0] * ins.slot_w, p[1] + r[K_DIR][1] * ins.slot_w))
        out.append((d >= -dims.FIT_TOL and e >= ins.slot_w - dims.FIT_TOL,
                    "roof spring %s %s: %.3f studs outside the outline at z %.2f, its end face %.3f (at least the "
                    "slot %g)" % (r[K_TOWER], r[K_ROLE], d, z, e, ins.slot_w)))
    return out


def _plate_on_face(tower: Any, r: dict[str, Any]) -> Check:
    """A spine's end plate seated on its tower's face: none of it inside the outlines over its height, the nearest on
    them (seoul_roof.plate_gap), within dims.FIT_TOL."""
    roof = importlib.import_module(ROOF_MODULE)
    p, d, (w, h) = r[K_POINT], r[K_DIR], r[K_SECTION]
    gap = roof.plate_gap(roof.band_outlines(tower, p[2] - h / 2, p[2] + h / 2), p[:2], d, w)
    back = geom.polygon_distance(tower.outline_at(p[2]), p[:2])
    return (abs(gap) <= dims.FIT_TOL, "roof spring %s %s: its end plate %.4f studs outside the face at its nearest "
            "over z %.2f to %.2f (on it within %g), the spring %.4f off the outline at z %.2f" % (
                r[K_TOWER], r[K_ROLE], gap, p[2] - h / 2, p[2] + h / 2, dims.FIT_TOL, back, p[2]))


def _recessed(band: dict[str, Any], z: float) -> set[int]:
    """The loft's facets face_band's edges_at recesses at z (an edge on the facet some depth in from it)."""
    return {k for k, depth in band[_seat_module().FB_EDGES_AT](z) if depth is not None and depth > 0}


def _soffit_at(band: dict[str, Any], z0: float, z1: float) -> Optional[float]:
    """The recess soffit over a seat at z0: the lowest height to z1 where a facet recessed at z0 stops being recessed
    (sampled on the recess's Z_STEP, then halved to dims.FIT_TOL); None when it holds to z1 or nothing is recessed."""
    held = _recessed(band, z0)
    if len(held) == 0:
        return None
    step = importlib.import_module(RECESS).Z_STEP
    lo, hi = z0, None
    while hi is None and lo < z1:
        z = min(lo + step, z1)
        if held <= _recessed(band, z):
            lo = z
        else:
            hi = z
    if hi is None:
        return None
    while hi - lo > dims.FIT_TOL:
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if held <= _recessed(band, mid) else (lo, mid)
    return hi


def _soffit(ins: Any, springs: list[dict[str, Any]], band: dict[str, Any]) -> list[Check]:
    """SKY GATE's recess soffit over its spine's seat clears the spine's top plus SHOE_MARGIN and the slot band's
    top."""
    seat = _seat_module()
    r = next(r for r in springs if _on_beam(ins, r))
    deck = ins.shell.seats[[t.key for t in ins.towers].index(r[K_TOWER])].deck_z
    top = r[K_POINT][2] + r[K_SECTION][1] / 2 + seat.SHOE_MARGIN
    slot = deck + importlib.import_module(FILL_CUTS).SLOT_H / 2
    need = max(top, slot)
    z1 = dims.MOUTH_CROWN_Z + dims.skin_up()
    published = hasattr(seat, SEAT_SOFFIT) and getattr(seat, SEAT_SOFFIT) in band
    soffit = band[getattr(seat, SEAT_SOFFIT)]() if published else _soffit_at(band, r[K_POINT][2], z1)
    what = "%s soffit over %s's spine seat: %s; the spine's top plus SHOE_MARGIN %.2f, the slot band's top %.2f" % (
        "the roof seat's" if published else "face_band's recess", r[K_TOWER],
        "none up to z %.2f" % z1 if soffit is None else "z %.2f" % soffit, top, slot)
    if soffit is None or soffit >= need - dims.FIT_TOL:
        return [(True, "roof %s (clear)" % what)]
    if published:
        return [(False, "roof %s: %.2f studs too low" % (what, need - soffit))]
    return [(INFO, "%s roof %s: %.2f studs too low until b4's recess raise lands (%s.%s)"
             % (PROVISIONAL, what, need - soffit, ROOF_SEAT, SEAT_SOFFIT))]


# --------------------------------------------------------------------------------------------- the towers
def _near_points(s: geom.Shell, i: int) -> list[geom.Point2]:
    """Roof points near tower i: its edge's points and chord midpoints, the shell inward of them and the mouths'
    stretch beside it (points and chord midpoints)."""
    edge = s.tower_edge(i)
    out = list(edge)
    for a, b in zip(edge, edge[1:]):
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        d = geom.unit2((s.root[0] - mid[0], s.root[1] - mid[1]))
        out += [(mid[0] + d[0] * k * INWARD_STEP, mid[1] + d[1] * k * INWARD_STEP)
                for k in range(0, int(NEAR_TOWER / INWARD_STEP) + 1)]
    n = len(s.edges)
    for k in (i, (i - 1) % n):
        pts = [(p[0], p[1]) for p in s.mouth(k, dims.EDGE_SAMPLES)]
        pts += [((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) for a, b in zip(pts, pts[1:])]
        out += [p for p in pts if min(math.dist(p, edge[0]), math.dist(p, edge[-1])) <= NEAR_TOWER]
    return out


def _tower_clear(ins: Any, depth: float) -> list[Check]:
    s, out = ins.shell, []
    for i, t in enumerate(ins.towers):
        worst = (math.inf, None, 0.0)
        for p in _near_points(s, i):
            z = s.height(*p)
            for j in range(dims.TOWER_SAMPLES):
                zj = z - depth + (depth + dims.skin_up()) * j / (dims.TOWER_SAMPLES - 1)
                d = geom.polygon_distance(t.outline_at(zj), p)
                if d < worst[0]:
                    worst = (d, p, zj)
        out.append((worst[0] >= ins.slot_w - dims.FIT_TOL,
                    "roof clear of %s: least %.2f studs outside its outline at %s z %.1f (slot %g)"
                    % (t.key, worst[0], _fmt(worst[1]), worst[2], ins.slot_w)))
    return out


# --------------------------------------------------------------------------------------------- the drum, terraces
def _fins(ctx: Any, ins: Any, depth: float) -> list[Check]:
    s = ins.shell
    top, fin_r = ctx.z(sdims.DRUM_TOP), ctx.studs(sdims.FIN_R1)
    band, reach = math.inf, math.inf
    for k in range(int(360 / ANGLE_STEP)):
        a = math.radians(k * ANGLE_STEP)
        for r in (ctx.studs(sdims.FIN_R0), fin_r):
            x, y = s.root[0] + r * math.cos(a), s.root[1] + r * math.sin(a)
            if s.inside(x, y):
                band = min(band, s.height(x, y) - depth - top)
        kind, _, _ = s.sector(a)
        if kind == geom.MOUTH_KIND:
            reach = min(reach, s.edge_radius(a) - fin_r)
    return [(band >= dims.OPEN_BAND_MIN, "roof over the fin crown: open band at least %.1f studs (crown z %.1f, "
             "underside S less %.1f; at least %g)" % (band, top, depth, dims.OPEN_BAND_MIN)),
            (reach >= dims.DRY_MARGIN, "roof dry over the drum: the mouths reach at least %.1f studs past the fins "
             "(r %.1f; at least %g)" % (reach, fin_r, dims.DRY_MARGIN))]


def _terraces(ins: Any, depth: float) -> list[Check]:
    s, out = ins.shell, []
    for t in ins.towers:
        terrace = t.joint[stadium.J_TERRACE]
        pts = [p for e in terrace[stadium.T_ENDS] for p in (e[stadium.E_INNER], e[stadium.E_OUTER])]
        inside = [p for p in pts if s.inside(*p)]
        if len(inside) == 0:
            out.append((INFO, "roof over %s's terrace: its ends lie outside the roof's plan" % t.key))
            continue
        head = min(s.height(*p) - depth for p in inside) - terrace[stadium.T_Z]
        out.append((head >= dims.TERRACE_HEADROOM, "roof over %s's terrace: underside %.1f studs over its floor "
                    "(z %g; at least %g)" % (t.key, head, terrace[stadium.T_Z], dims.TERRACE_HEADROOM)))
    return out


# --------------------------------------------------------------------------------------------- the rig
def _rings(tables: dict[str, Any], ins: Any, spines: list[dict[str, Any]], depth: float) -> list[Check]:
    s, out = ins.shell, []
    for ring in tables.get(PRODUCTION, {}).get(RIG, {}).get(RINGS, []):
        r_mid = (ring[RING_IN] + ring[RING_OUT]) / 2
        hangers = []
        for i, sp in enumerate(spines):
            foot = s.spine_foot(i)
            d = geom.unit2((foot[0] - s.root[0], foot[1] - s.root[1]))
            x, y = s.root[0] + d[0] * r_mid, s.root[1] + d[1] * r_mid
            hangers.append(s.height(x, y) - ins.spine_section[i][1] - ring[RING_TOP])
        shell_low = min(s.height(s.root[0] + r * math.cos(math.radians(a)), s.root[1] + r * math.sin(math.radians(a)))
                        for a in range(0, 360, int(ANGLE_STEP)) for r in (ring[RING_IN], ring[RING_OUT])) - dims.RIB_H
        least = min(hangers + [shell_low - ring[RING_TOP]])
        out.append((least >= dims.RING_CLEAR, "roof over ring %s (z top %g, r %.1f): %.1f studs clear; hangers at "
                    "the spines %s studs (at least %g)" % (ring[RING_ID], ring[RING_TOP], r_mid, least,
                                                           "/".join("%.1f" % h for h in hangers), dims.RING_CLEAR)))
    return out


def _truss_role() -> str:
    return importlib.import_module(RIG_MODULE).ENVELOPE_TRUSS


def _kept(envelopes: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """The rig envelopes but answer 137's dropped members (dims.DROPPED_RIG)."""
    return [e for e in envelopes if e[E_ID] not in dims.DROPPED_RIG]


def _dropped(envelopes: list[dict[str, Any]]) -> list[Check]:
    held = [e[E_ID] for e in envelopes if e[E_ID] in dims.DROPPED_RIG]
    if len(held) == 0:
        return []
    return [(INFO, "roof fit leaves out %s: answer 137 drops them with the trusses' tower ends (s3's task)"
             % ", ".join(held))]


def _box_corners(c: Sequence[float], size: Sequence[float], yaw: float) -> list[geom.Point2]:
    return geom.rect_corners((c[0], c[1]), size[0], size[1], yaw)


def _under(s: geom.Shell, pts: Sequence[geom.Point2], top: float, depth: float) -> float:
    """The least clearance from a top to the roof's underside over those plan points."""
    return min(s.height(*p) - depth for p in pts) - top


def _rig_need(e: dict[str, Any]) -> float:
    """The clearance a rig envelope keeps under the roof: dims.BEAM_GAP for an exposed member (s3's Exposed field: it
    stands at a tower's face beside the seats), else dims.FIXTURE_CLEAR."""
    return dims.BEAM_GAP if EXPOSED in e else dims.FIXTURE_CLEAR


def _rig_clear(tables: dict[str, Any], ins: Any, depth: float, envelopes: list[dict[str, Any]]) -> list[Check]:
    s, role = ins.shell, _truss_role()
    worst_env, worst_fx = (math.inf, 0.0, 0.0, ""), (math.inf, "")
    for e in _kept(envelopes):
        if e[E_ROLE] == role or e[E_ID] == dims.SEAT_BEAM or not s.inside(e[E_C][0], e[E_C][1]):
            continue
        pts = _box_corners(e[E_C], e[E_S], e[E_YAW]) + [(e[E_C][0], e[E_C][1])]
        clear, need = _under(s, pts, e[E_C][2] + e[E_S][2] / 2, depth), _rig_need(e)
        worst_env = min(worst_env, (clear - need, clear, need, e[E_ID]))
    for f in tables.get(PRODUCTION, {}).get(FIXTURES, []):
        p, size = f[FX_POS], f[FX_SIZE]
        if not s.inside(p[X], p[Y]):
            continue
        reach = math.sqrt(size[X] ** 2 + size[Y] ** 2 + size[Z] ** 2) / 2
        clear = _under(s, [(p[X], p[Y])], p[Z] + reach, depth)
        worst_fx = min(worst_fx, (clear, f[FX_ID]))
    if worst_env[3] == "":
        rig = (INFO, "roof over the rig: no rig member but the trusses (the spines replace them) stands inside the "
               "roof's plan")
    else:
        rig = (worst_env[0] >= 0.0, "roof over the rig: least %.1f studs over %s (at least %g)"
               % (worst_env[1], worst_env[3], worst_env[2]))
    return [rig,
            (worst_fx[0] >= dims.FIXTURE_CLEAR, "roof over the show's fixtures: least %.1f studs over %s (at least %g)"
             % (worst_fx[0], worst_fx[1], dims.FIXTURE_CLEAR))]


# --------------------------------------------------------------------------------------------- the seats
def _prism(c: Sequence[float], size: Sequence[float], yaw: float) -> tuple[list[geom.Point2], float, float]:
    return _box_corners(c, size, yaw), c[2] - size[2] / 2, c[2] + size[2] / 2


def seat_boxes(ctx: Any, ins: Any, springs: list[dict[str, Any]]) -> list[tuple[str, Box, dict[str, Any]]]:
    """Per spring (roof_springs' records, in their order) its end box, SPRING_BOX_L along dir from the roof's edge
    (slot_w out), and its shoe: b3's (seoul_towers_roof_seat.shoes(ctx), in the springs' order) when published, else a
    stand-in from dims.SHOE_IN behind the spring to the end face, the section grown by dims.SHOE_RIM each side. Each
    entry is (name, (centre, size, yaw), spring); the checks module's seat zones are these boxes."""
    out: list[tuple[str, Box, dict[str, Any]]] = []
    for r in springs:
        p, d, (w, h) = r[K_POINT], r[K_DIR], r[K_SECTION]
        yaw = math.degrees(math.atan2(d[1], d[0]))
        a = ins.slot_w + dims.SPRING_BOX_L / 2
        end = ((p[0] + d[0] * a, p[1] + d[1] * a, p[2]), (dims.SPRING_BOX_L, w, h), yaw)
        b = (ins.slot_w - dims.SHOE_IN) / 2
        shoe = ((p[0] + d[0] * b, p[1] + d[1] * b, p[2]),
                (ins.slot_w + dims.SHOE_IN, w + 2 * dims.SHOE_RIM, h + 2 * dims.SHOE_RIM), yaw)
        out += [("%s %s %s" % (r[K_TOWER], r[K_ROLE], END_SUFFIX), end, r),
                ("%s %s shoe" % (r[K_TOWER], r[K_ROLE]), shoe, r)]
    seat = importlib.import_module(ROOF_SEAT) if importlib.util.find_spec(ROOF_SEAT) is not None else None
    if seat is not None and hasattr(seat, SEAT_SHOES):
        out = [o for o in out if o[0].endswith(END_SUFFIX)]
        out += [("shoe %s" % e[E_ID], (e[E_C], e[E_S], e[E_YAW]), r)
                for e, r in zip(getattr(seat, SEAT_SHOES)(ctx), springs)]   # b3's shoes follow the springs' order
    return out


def _seats(ctx: Any, ins: Any, springs: list[dict[str, Any]], envelopes: list[dict[str, Any]]) -> list[Check]:
    role = _truss_role()
    rig = [e for e in _kept(envelopes) if e[E_ROLE] != role]
    worst = (math.inf, "", "")
    for name, (c, size, yaw), r in seat_boxes(ctx, ins, springs):
        a = _prism(c, size, yaw)
        for e in rig:
            if _on_beam(ins, r) and e[E_ID] == dims.SEAT_BEAM:
                continue   # answer 142: SKY GATE's spine bears on beam 002
            d = geom.prism_distance(a, _prism(e[E_C], e[E_S], e[E_YAW]))
            worst = min(worst, (d, name, e[E_ID]))
    return [(worst[0] >= dims.BEAM_GAP, "roof seats clear of the rig: least %.2f studs, %s to %s (at least %g)"
             % (worst[0], worst[1], worst[2], dims.BEAM_GAP))]


# --------------------------------------------------------------------------------------------- the estimate
def _estimate(ins: Any) -> list[Check]:
    s = ins.shell
    lobes = geom.ribs(s, dims.EDGE_SAMPLES)
    lines = sum(len(f) for lobe in lobes for f in lobe)
    nodes = sum(len(geom.crossings(k, lobe[0], lobe[1])) for k, lobe in enumerate(lobes))
    cells = sum(len(geom.crossings(k, lobe[0], lobe[1])) for k, lobe in enumerate(geom.courses(s, dims.COURSE_DIV,
                                                                                              dims.EDGE_SAMPLES)))
    tiles = cells // dims.TILE_MOD
    segments = lines + 2 * nodes
    parts = segments + nodes * dims.PARTS_PER_NODE + cells + tiles
    within = dims.BUDGET_MIN <= parts <= dims.BUDGET_MAX
    return [(INFO, "roof lattice estimate: %d ribs, %d nodes, %d rib pieces, %d shingle cells, %d raised tiles: about "
             "%d parts before the spines and edges (the budget of answers 130 and 145, %d to %d: %s)"
             % (lines, nodes, segments, cells, tiles, parts, dims.BUDGET_MIN, dims.BUDGET_MAX,
                "within" if within else "outside"))]


def checks(ctx: Any, tables: dict[str, Any], ins: Any, springs: list[dict[str, Any]], spines: list[dict[str, Any]],
           depth: float, envelopes: list[dict[str, Any]]) -> list[Check]:
    band = _seat_band(ctx, ins, springs)
    return (_heights(ctx, ins, springs) + _springs_on_faces(ins, springs, band) + _soffit(ins, springs, band)
            + _tower_clear(ins, depth) + _fins(ctx, ins, depth) + _terraces(ins, depth)
            + _rings(tables, ins, spines, depth)
            + _dropped(envelopes) + _rig_clear(tables, ins, depth, envelopes) + _seats(ctx, ins, springs, envelopes)
            + _estimate(ins))
