"""The stadium roof's contract checks (brief 42, answers 119 to 131, 137 to 139; b1's section `Roof`): how the shell
fits its peers, run by seoul_roof.checks before the roof's modules' own. Plan studs, z above the street; each line
reports its value.
The suite: python3 studio/context/tests/seoul_roof_test.py

API
    checks(ctx, tables, ins, springs, spines, depth, envelopes) -> [(passed, message)]: ins a seoul_roof.Inputs,
        springs roof_springs' records, spines spine_curves' records, depth the deepest member under S, envelopes s3's
        rig_envelopes(ctx). The lines:
          heights   S at the centre and at each mouth's crown (seoul_roof.heights: answer 7's lowered design), the
                    arrival mouth's crown on the arrival's bearing; the springs' heights (INFO)
          springs   each spine's end plate on its tower's face (seoul_roof.plate_gap over the plate's height: none of
                    it inside the outlines, the nearest on them, within dims.FIT_TOL), SKY GATE's too (brief 43 answer
                    10); each edge's end plate (its section's width square to dir through the spring, its beam's end
                    face less slot_w along dir) on or outside its tower's outlines over its height (plate_gap, the
                    springs' one set-back rule) and its end face (the point plus slot_w along dir) at least slot_w
                    outside it; a spring landing on a member (the return's root, answer 142) is its own end face
          soffit    over SKY GATE's spine seat (an iteration 2 tower's; INFO on a kit tower's stone, which has no
                    recess): the roof seat's recess soffit (face_band's SEAT_SOFFIT field, the
                    built recess's soffit z, None when nothing roofs the seat) at least the higher of the spine's top
                    plus the seat's SHOE_MARGIN and the slot band's top (the deck line plus half
                    seoul_towers_fill_cuts.SLOT_H); a lower soffit FAILs
          towers    every roof point near a tower (its edge's points and chord midpoints, the mouths' first and last
                    stretch with their chord midpoints, the shell just inside) at least slot_w outside the tower's
                    outline at every height of the roof's band there
          fins      the open band from the drum's fin crown (seoul_stadium_dims.DRUM_TOP) to the roof's underside over
                    the fins at least dims.OPEN_BAND_MIN, and the mouths at least dims.DRY_MARGIN past the fins
          terraces  the roof's underside over each terrace's ends (the Towers section's Terraces row, terrace_of: the
                    ledge's ends) at least dims.TERRACE_HEADROOM over its floor; INFO for a tower with no row
          rings     each rig ring's top at least dims.RING_CLEAR under the spines' and the shell's underside (the
                    hangers' length at the spines, INFO)
          rig       every rig envelope inside the outline but the trusses (the spines replace them) and answer 137's
                    dropped beams (dims.DROPPED_RIG, an INFO line while they are there), and every show fixture, at
                    least dims.FIXTURE_CLEAR under the underside;
                    an exposed member (s3's Exposed field, at a tower's face beside the seats) at least dims.BEAM_GAP;
                    a member its tower houses (housed_ids) left out: a housed column stands in the stone, and the roof
                    runs under a housed beam to the stone (the director's call A) with its top (S plus skin_up) that
                    clearance under the beam's underside
          seats     each spring's end box and shoe (seoul_towers_roof_seat.shoes(ctx)) at least
                    dims.BEAM_GAP from every rig envelope but the trusses and the dropped beams (beam 002 included);
                    a member-landing spring's shoe sits on its member's envelope (answer 142: the one holding the
                    return's arrival face corner), which it alone is not measured against
          estimate  the lattice's ribs, nodes and shingle cells and the part estimate against answers 130 and 145 (INFO)
    seat_boxes(ctx, ins, springs) -> [(name, (centre, size, yaw), spring)]: each spring's end box and shoe (the seats
        line's boxes; seoul_roof_checks' seat zones).
    terrace_of(tables, key) -> (its ends' points, floor z) or None; terrace_outline_of(tables, key) -> (its ledge's
        outline, floor z) or None: a tower's Terraces row (seoul_roof_checks' terrace region).
    housed_ranges(ctx, envelopes) -> {column Id: ((z0, z1), ...)}: each rig column its tower houses (a COLUMN
        envelope every rule covering it HOUSED) and those rules' z ranges, clipped to the envelope (rules_for) and
        merged; seoul_roof_checks leaves the column's rows out of its rig clearance over them.
    rig_need(envelope) -> studs: the clearance a rig envelope keeps under the roof (dims.BEAM_GAP for an exposed member,
        s3's Exposed field; else dims.FIXTURE_CLEAR), which the towers keep from it too (seoul_towers_stadium_checks).
    housed_ids(ctx, envelopes) -> frozenset of rig envelope Ids whose columns their towers house (housed_ranges'
        columns, and each collecting beam that frames into one: frames_into).
    frames_into(beam, column) -> whether a collecting beam's envelope has an end (along its yaw) in the column
        envelope's plan box.
"""
from __future__ import annotations

import importlib
import importlib.util
import math
from typing import Any, Optional, Sequence

import seoul_roof_dims as dims
import seoul_roof_geom as geom
import seoul_roof_lattice as lattice
import seoul_roof_pieces as roof_pieces
import seoul_stadium as stadium
import seoul_stadium_dims as sdims

Check = tuple[bool, str]
Range = tuple[float, float]   # a z range, z0 to z1
Box = tuple[Sequence[float], Sequence[float], float]   # (centre, size, yaw): rig_envelopes' C, S and Yaw
INFO = True
PRODUCTION, RIG, RINGS, FIXTURES = "Production", "Rig", "Rings", "Fixtures"
RING_ID, RING_IN, RING_OUT, RING_TOP = "Id", "InnerR", "OuterR", "ZMax"
FX_ID, FX_POS, FX_SIZE = "Id", "Position", "Size"
X, Y, Z = "x", "y", "z"
TOWERS, TERRACES = "Towers", "Terraces"   # seoul_plan.SECTIONS' key; seoul_towers_layout.KEY_TERRACES
TERRACE_ENDS = "ends"     # a Terraces row's ends (seoul_towers_terrace.terrace_row); its z is Z, its points X and Y
TERRACE_OUTLINE = "outline"   # a Terraces row's ledge outline (seoul_towers_terrace.terrace_row), points X and Y
E_ID, E_ROLE, E_C, E_S, E_YAW = "Id", "Role", "C", "S", "Yaw"
K_TOWER, K_ROLE, K_POINT, K_DIR, K_SECTION, K_POINTS = "tower", "role", "point", "dir", "section", "points"
ROLE_SPINE = "spine"      # seoul_roof.ROLE_SPINE
ROOF_MODULE = "seoul_roof"   # its plate_gap and band_outlines, read in the checks (it loads this module lazily)
ROOF_SEAT, SEAT_SHOE_PAIRS = "seoul_towers_roof_seat", "shoe_pairs"
SEAT_SOFFIT = "FB_SOFFIT"   # the roof seat's name for face_band's soffit() -> the built recess's soffit z over a seat
FILL_CUTS = "seoul_towers_fill_cuts"   # b4's SLOT_H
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
    centre, crown = importlib.import_module(ROOF_MODULE).heights(ctx)
    out = [(abs(s.height(*s.root) - centre) <= dims.FIT_TOL,
            "roof centre: S %.2f at the stage (answer 7's lowered centre %.2f)" % (s.height(*s.root), centre))]
    arrival = sdims.ARRIVAL[1]
    for k in range(len(s.edges)):
        c = s.mouth_crown(k)
        a = _archive_deg(ctx, c)
        out.append((abs(c[2] - crown) <= dims.FIT_TOL,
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


def _under_beam(r: dict[str, Any]) -> bool:
    """Whether a spring is SKY GATE's spine's, under exposed beam 002 (dims.SEAT_BEAM_TOWER)."""
    return r[K_TOWER] == dims.SEAT_BEAM_TOWER and r[K_ROLE] == ROLE_SPINE


def _seat_module() -> Any:
    return importlib.import_module(ROOF_SEAT)


def _seat_band(ctx: Any, ins: Any, springs: list[dict[str, Any]]) -> dict[str, Any]:
    """The roof seat's face_band at SKY GATE over the roof's band there: from its spine seat's foot (the spring less
    half the section's h and the seat's SHOE_MARGIN) to the mouths' crown plus the skin."""
    seat = _seat_module()
    spine = next(r for r in springs if _under_beam(r))
    z0 = spine[K_POINT][2] - spine[K_SECTION][1] / 2 - seat.SHOE_MARGIN
    return seat.face_band(ctx, dims.SEAT_BEAM_TOWER, z0, ins.shell.params.mouth_crown_z + dims.skin_up())


def _landed(ins: Any) -> tuple[str, str]:
    """(tower, role) of the spring landing on a member (answer 142): the return's root (seoul_roof.return_spring)."""
    root = importlib.import_module(ROOF_MODULE).return_spring(ins)
    return root[K_TOWER], root[K_ROLE]


def _springs_on_faces(ins: Any, springs: list[dict[str, Any]]) -> list[Check]:
    """Each spine's spring on its tower's outline at its own height; each edge's end plate (its section's width square
    to dir through the spring, seoul_roof.plate_gap over its height) on or outside the outlines (the springs' one
    set-back rule) and its end face slot_w outside them; a spring landing on a member (the return's root) stands on its
    own end face."""
    out = []
    keys = [t.key for t in ins.towers]
    roof = importlib.import_module(ROOF_MODULE)
    landed = _landed(ins)
    for r in springs:
        i, p, z = keys.index(r[K_TOWER]), r[K_POINT], r[K_POINT][2]
        if r[K_ROLE] == ROLE_SPINE:
            out.append(_plate_on_face(ins.towers[i], r))
            continue
        (w, h), slot = r[K_SECTION], 0.0 if (r[K_TOWER], r[K_ROLE]) == landed else ins.slot_w
        d = roof.plate_gap(roof.band_outlines(ins.towers[i], z - h / 2, z + h / 2), p[:2], r[K_DIR], w)
        e = geom.polygon_distance(ins.towers[i].outline_at(z), (p[0] + r[K_DIR][0] * slot,
                                                                 p[1] + r[K_DIR][1] * slot))
        out.append((d >= -dims.FIT_TOL and e >= ins.slot_w - dims.FIT_TOL,
                    "roof spring %s %s: its end plate %.3f studs outside the outlines over z %.2f to %.2f at its "
                    "nearest, its end face %.3f (at least the slot %g)" % (r[K_TOWER], r[K_ROLE], d, z - h / 2,
                                                                           z + h / 2, e, ins.slot_w)))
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


def _soffit(ins: Any, springs: list[dict[str, Any]], band: dict[str, Any]) -> list[Check]:
    """SKY GATE's recess soffit over its spine's seat clears the spine's top plus SHOE_MARGIN and the slot band's
    top."""
    seat = _seat_module()
    r = next(r for r in springs if _under_beam(r))
    deck = ins.shell.seats[[t.key for t in ins.towers].index(r[K_TOWER])].deck_z
    top = r[K_POINT][2] + r[K_SECTION][1] / 2 + seat.SHOE_MARGIN
    slot = deck + importlib.import_module(FILL_CUTS).SLOT_H / 2
    need = max(top, slot)
    z1 = ins.shell.params.mouth_crown_z + dims.skin_up()
    soffit = band[getattr(seat, SEAT_SOFFIT)]()
    what = "the roof seat's soffit over %s's spine seat: %s; the spine's top plus SHOE_MARGIN %.2f, the slot band's " \
        "top %.2f" % (r[K_TOWER], "none up to z %.2f" % z1 if soffit is None else "z %.2f" % soffit, top, slot)
    if soffit is None or soffit >= need - dims.FIT_TOL:
        return [(True, "roof %s (clear)" % what)]
    return [(False, "roof %s: %.2f studs too low" % (what, need - soffit))]


def _soffit_lines(ctx: Any, ins: Any, springs: list[dict[str, Any]]) -> list[Check]:
    """_soffit over SKY GATE's spine seat; a kit tower's stone has no recess, so no soffit (INFO)."""
    tower = next(t for t in ins.towers if t.key == dims.SEAT_BEAM_TOWER)
    if tower.stone_at is not None:
        return [(INFO, "roof seat over %s's spine: a kit tower's stone, no recess soffit over it" % tower.key)]
    return _soffit(ins, springs, _seat_band(ctx, ins, springs))


# --------------------------------------------------------------------------------------------- the towers
def _near_points(s: geom.Shell, i: int) -> list[geom.Point2]:
    """Roof points near tower i: its edge's points and chord midpoints, the shell inward of them, the mouths'
    stretch beside it (points and chord midpoints) and the return landing on it (its chord, INWARD_STEP apart)."""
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
    ret = s.return_edge((i - 1) % n)
    if ret is not None:
        e, j = ret
        steps = max(1, math.ceil(math.dist(e, j) / INWARD_STEP))
        out += [(e[0] + (j[0] - e[0]) * q / steps, e[1] + (j[1] - e[1]) * q / steps) for q in range(steps + 1)]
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
        if kind in (geom.MOUTH_KIND, geom.RETURN_KIND):
            reach = min(reach, s.edge_radius(a) - fin_r)
    return [(band >= dims.OPEN_BAND_MIN, "roof over the fin crown: open band at least %.1f studs (crown z %.1f, "
             "underside S less %.1f; at least %g)" % (band, top, depth, dims.OPEN_BAND_MIN)),
            (reach >= dims.DRY_MARGIN, "roof dry over the drum: the mouths and the return reach at least %.1f studs past "
             "the fins (r %.1f; at least %g)" % (reach, fin_r, dims.DRY_MARGIN))]


def terrace_outline_of(tables: dict[str, Any], key: str) -> Optional[tuple[list[geom.Point2], float]]:
    """The tower's terrace ledge as the Towers section built it (its Terraces row's outline, the ledge less the joint
    it leaves out) and its floor z; None when the tables hold no row for it."""
    row = tables.get(TOWERS, {}).get(TERRACES, {}).get(key)
    if row is None:
        return None
    return [(p[X], p[Y]) for p in row[TERRACE_OUTLINE]], row[Z]


def terrace_of(tables: dict[str, Any], key: str) -> Optional[tuple[list[geom.Point2], float]]:
    """The tower's terrace as the Towers section built it (its Terraces row, seoul_towers_terrace.terrace_row): its two
    ends' inner and outer points (seoul_towers_terrace_ledge: where the roof's headroom over the ledge runs out) and
    its floor z; None when the tables hold no row for it. Never the tower's joint: the ledge's ends come from the
    roof's underside, so the roof's own geometry never reads them."""
    row = tables.get(TOWERS, {}).get(TERRACES, {}).get(key)
    if row is None:
        return None
    pts = [(e[f][X], e[f][Y]) for e in row[TERRACE_ENDS] for f in (stadium.E_INNER, stadium.E_OUTER)]
    return pts, row[Z]


def _terraces(tables: dict[str, Any], ins: Any, depth: float) -> list[Check]:
    s, out = ins.shell, []
    for t in ins.towers:
        terrace = terrace_of(tables, t.key)
        if terrace is None:
            out.append((INFO, "roof over %s's terrace: the tables hold no %s row for it" % (t.key, TERRACES)))
            continue
        pts, floor = terrace
        inside = [p for p in pts if s.inside(*p)]
        if len(inside) == 0:
            out.append((INFO, "roof over %s's terrace: its ends lie outside the roof's plan" % t.key))
            continue
        head = min(s.height(*p) - depth for p in inside) - floor
        out.append((head >= dims.TERRACE_HEADROOM, "roof over %s's terrace: underside %.1f studs over its floor "
                    "(z %g; at least %g)" % (t.key, head, floor, dims.TERRACE_HEADROOM)))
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
    return roof_pieces.rect_corners((c[0], c[1]), size[0], size[1], yaw)


def _under(s: geom.Shell, pts: Sequence[geom.Point2], top: float, depth: float) -> float:
    """The least clearance from a top to the roof's underside over those plan points."""
    return min(s.height(*p) - depth for p in pts) - top


def rig_need(e: dict[str, Any]) -> float:
    """The clearance a rig envelope keeps under the roof: dims.BEAM_GAP for an exposed member (s3's Exposed field: it
    stands at a tower's face beside the seats), else dims.FIXTURE_CLEAR."""
    return dims.BEAM_GAP if EXPOSED in e else dims.FIXTURE_CLEAR


def _beam_role() -> str:
    import seoul_towers_venue_checks as venue   # lazily: the tower modules read the roof back

    return venue.PR.ENVELOPE_BEAM


def frames_into(beam: dict[str, Any], column: dict[str, Any]) -> bool:
    """Whether an end of the beam's envelope (its length along its yaw, plan) stands in the column envelope's plan box:
    the beam frames into that column."""
    t = math.radians(beam[E_YAW])
    half = (math.cos(t) * beam[E_S][0] / 2, math.sin(t) * beam[E_S][0] / 2)
    box = _box_corners(column[E_C], column[E_S], column[E_YAW])
    return any(geom.point_in_polygon(box, (beam[E_C][0] + k * half[0], beam[E_C][1] + k * half[1])) for k in (-1, 1))


def merged(ranges: Sequence[Range]) -> tuple[Range, ...]:
    """The z ranges joined where they meet or overlap, lowest first."""
    out: list[Range] = []
    for z0, z1 in sorted(ranges):
        if len(out) > 0 and z0 <= out[-1][1]:
            out[-1] = (out[-1][0], max(out[-1][1], z1))
        else:
            out.append((z0, z1))
    return tuple(out)


def housed_ranges(ctx: Any, envelopes: Sequence[dict[str, Any]]) -> dict[str, tuple[Range, ...]]:
    """The rig columns their towers house (seoul_towers_venue_checks.RIG_RULES, HOUSED over every rule covering a
    COLUMN envelope, tower_of's tower's rules) -> those rules' z ranges, clipped to the envelope and merged."""
    import seoul_towers as towers_mod   # lazily: the tower modules read the roof back
    import seoul_towers_venue_checks as venue

    records = towers_mod.tower_records(ctx)
    found: dict[str, list[Range]] = {}
    for e in (e for e in envelopes if e[E_ROLE] == venue.PR.ENVELOPE_COLUMN):
        rules = venue.rules_for(e, venue.tower_of(e[E_C][:2], records)["key"])
        if len(rules) > 0 and all(r.mode == venue.HOUSED for r, _, _ in rules):
            found.setdefault(e[E_ID], []).extend((z0, z1) for _, z0, z1 in rules)
    return {key: merged(ranges) for key, ranges in found.items()}


def housed_ids(ctx: Any, envelopes: Sequence[dict[str, Any]]) -> frozenset:
    """The rig envelopes whose columns their towers house (housed_ranges' columns), and each collecting beam framing
    into one."""
    import seoul_towers_venue_checks as venue   # lazily: the tower modules read the roof back

    columns = housed_ranges(ctx, envelopes)
    housed = [e for e in envelopes if e[E_ROLE] == venue.PR.ENVELOPE_COLUMN and e[E_ID] in columns]
    beams = [e for e in envelopes if e[E_ROLE] == venue.PR.ENVELOPE_BEAM and any(frames_into(e, c) for c in housed)]
    return frozenset(e[E_ID] for e in housed + beams)


def _rig_clear(ctx: Any, tables: dict[str, Any], ins: Any, depth: float, envelopes: list[dict[str, Any]]
               ) -> list[Check]:
    s, role, housed = ins.shell, _truss_role(), housed_ids(ctx, envelopes)
    worst_env, worst_fx, worst_in = (math.inf, 0.0, 0.0, ""), (math.inf, ""), (math.inf, 0.0, 0.0, "")
    for e in _kept(envelopes):
        if e[E_ROLE] == role or not s.inside(e[E_C][0], e[E_C][1]):
            continue
        pts = _box_corners(e[E_C], e[E_S], e[E_YAW]) + [(e[E_C][0], e[E_C][1])]
        need = rig_need(e)
        if e[E_ID] in housed:   # a housed column stands in its tower's stone; the roof runs under a housed beam,
            if e[E_ROLE] == _beam_role():   # its top that clearance under the beam's underside
                under = e[E_C][2] - e[E_S][2] / 2 - max(s.height(*p) + dims.skin_up() for p in pts)
                worst_in = min(worst_in, (under - need, under, need, e[E_ID]))
            continue
        clear = _under(s, pts, e[E_C][2] + e[E_S][2] / 2, depth)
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
    under = [] if worst_in[3] == "" else [
        (worst_in[0] >= 0.0, "roof under the rig its towers house (housed_ids): its top least %.1f studs under %s's "
         "underside (at least %g)" % (worst_in[1], worst_in[3], worst_in[2]))]
    return [rig] + under + [
            (worst_fx[0] >= dims.FIXTURE_CLEAR, "roof over the show's fixtures: least %.1f studs over %s (at least %g)"
             % (worst_fx[0], worst_fx[1], dims.FIXTURE_CLEAR))]


# --------------------------------------------------------------------------------------------- the seats
def _prism(c: Sequence[float], size: Sequence[float], yaw: float) -> tuple[list[geom.Point2], float, float]:
    return _box_corners(c, size, yaw), c[2] - size[2] / 2, c[2] + size[2] / 2


def seat_boxes(ctx: Any, ins: Any, springs: list[dict[str, Any]]) -> list[tuple[str, Box, dict[str, Any]]]:
    """Per spring (roof_springs' records, in their order) its end box, SPRING_BOX_L along dir from the roof's edge
    (slot_w out), and its shoe (seoul_towers_roof_seat.shoe_pairs(ctx): none where a kit tower's stone takes the spring). Each
    entry is (name, (centre, size, yaw), spring); the checks module's seat zones are these boxes."""
    out: list[tuple[str, Box, dict[str, Any]]] = []
    for r in springs:
        p, d, (w, h) = r[K_POINT], r[K_DIR], r[K_SECTION]
        yaw = math.degrees(math.atan2(d[1], d[0]))
        a = ins.slot_w + dims.SPRING_BOX_L / 2
        end = ((p[0] + d[0] * a, p[1] + d[1] * a, p[2]), (dims.SPRING_BOX_L, w, h), yaw)
        out.append(("%s %s %s" % (r[K_TOWER], r[K_ROLE], END_SUFFIX), end, r))
    out += [("shoe %s" % e[E_ID], (e[E_C], e[E_S], e[E_YAW]), r)
            for e, r in getattr(_seat_module(), SEAT_SHOE_PAIRS)(ctx)]   # a kit tower's stone takes none
    return out


def _seated_on(ins: Any, rig: list[dict[str, Any]], spring: dict[str, Any]) -> set[str]:
    """The rig envelopes a member-landing spring's shoe sits on (answer 142): those holding its arrival face's corner
    (Shell.return_face) at the spring's height."""
    s = ins.shell
    face = next(f for f in (s.return_face(k) for k in range(len(s.seats))) if f is not None)
    z = spring[K_POINT][2]
    return {e[E_ID] for e in rig if abs(z - e[E_C][2]) <= e[E_S][2] / 2
            and geom.polygon_distance(_box_corners(e[E_C], e[E_S], e[E_YAW]), face[0]) <= dims.FIT_TOL}


def _seats(ctx: Any, ins: Any, springs: list[dict[str, Any]], envelopes: list[dict[str, Any]]) -> list[Check]:
    """Each seat box BEAM_GAP clear of the rig; a member-landing spring's shoe (the return's root) may sit on its member
    (answer 142), its end box keeping the gap."""
    role = _truss_role()
    rig = [e for e in _kept(envelopes) if e[E_ROLE] != role]
    landed = _landed(ins)
    worst = (math.inf, "", "")
    for name, (c, size, yaw), r in seat_boxes(ctx, ins, springs):
        a = _prism(c, size, yaw)
        seated = set()
        if (r[K_TOWER], r[K_ROLE]) == landed and not name.endswith(END_SUFFIX):
            seated = _seated_on(ins, rig, r)
        for e in [e for e in rig if e[E_ID] not in seated]:
            d = geom.prism_distance(a, _prism(e[E_C], e[E_S], e[E_YAW]))
            worst = min(worst, (d, name, e[E_ID]))
    return [(worst[0] >= dims.BEAM_GAP, "roof seats clear of the rig: least %.2f studs, %s to %s (at least %g)"
             % (worst[0], worst[1], worst[2], dims.BEAM_GAP))]


# --------------------------------------------------------------------------------------------- the estimate
def _estimate(ins: Any) -> list[Check]:
    s = ins.shell
    lobes = lattice.ribs(s, dims.EDGE_SAMPLES)
    lines = sum(len(f) for lobe in lobes for f in lobe)
    nodes = sum(len(lattice.crossings(k, lobe[0], lobe[1])) for k, lobe in enumerate(lobes))
    courses = lattice.courses(s, dims.COURSE_DIV, dims.EDGE_SAMPLES)
    cells = sum(len(lattice.crossings(k, lobe[0], lobe[1])) for k, lobe in enumerate(courses))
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
    return (_heights(ctx, ins, springs) + _springs_on_faces(ins, springs) + _soffit_lines(ctx, ins, springs)
            + _tower_clear(ins, depth) + _fins(ctx, ins, depth) + _terraces(tables, ins, depth)
            + _rings(tables, ins, spines, depth)
            + _dropped(envelopes) + _rig_clear(ctx, tables, ins, depth, envelopes) + _seats(ctx, ins, springs, envelopes)
            + _estimate(ins))
