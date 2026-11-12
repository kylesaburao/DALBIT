#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the production section's Rig table, s3's. The archive's overhead rig read through ctx into
the contract's rows (docs/detail-notes/seoul/production.md "Rig"), with the portal's decisions against the towers
(answers 117, 118 and 137) and the roof's spines (answers 120, 123, 127 and 139; seoul_production_spines). Loaded by
seoul_production.py (its _rig, rig_envelopes and spine_lines call this file's), which it loads by path in turn for the
shared roles, shapes and helpers.

API
    rig(ctx) -> dict          the Rig table: Footings, Columns (each with its built top Top, lowered: portal_top,
                              and Cap, False on RETURN_COLUMN alone),
                              Beams (less DROPPED_BEAMS, lowered: portal_top), Trusses (trimmed to their seats; none
                              while the roof's spine curves carry the rings), Hangers (the ring hangers), Rings (the
                              archive's three, thickened, then the house rings: seoul_production_rings), CrossMembers
                              (trimmed to the rings' faces), Pa
    spines(ctx) -> (sources, [spine], [truss])   the seats' distinct sources (seoul_production_spines.SEAT_*,
                              comma-joined), each truss's spine and the trusses as built
    spine_lines(ctx) -> [spine]   the spines alone (for the roof to clad and the checks)
    envelopes(ctx) -> [box]   rig_envelopes' boxes, EXPOSED_KEY on the exposed members'; no truss's while the roof
                              exposes its spine curves (has_curves: the roof isn't called)
    portal_top(ctx) -> (rig_top, return_top)   the portal's lowered tops (the user, "Lower the rig columns", brief 60):
                              rig_top the roof's lowest underside less its FIXTURE_CLEAR (seoul_roof_dims.rig_top),
                              which every column's cap plate and every collecting beam's top flange stays at or under;
                              return_top the deck line of RETURN_COLUMN's truss plus the roof's skin_up (the return's
                              skin top, seoul_roof_dims.deck_z), that column's built top, with no cap plate on it
                              (the roof's return and its shoe close over it). Shell-free: from
                              the drum's top and the archive's truss chords through seoul_roof_dims alone
    DROPPED_BEAMS, TOWER_NEEDLE, TOWER_SKY_GATE, EXPOSED, EXPOSED_KEY, HANGER_ID, RETURN_COLUMN   the decisions' names

A spine's points are rounded as the table's (seoul_production.PRECISION). The roof's functions this reads
(seoul_production_spines.ROOF) and the towers' lofts (seoul_production_spines.LOFT) must not call spine_lines,
rig_envelopes or the section, which read them; nothing here reaches the towers' roof seat (seoul_towers_roof_seat),
which reads rig_envelopes.
"""
import math
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
SP = runpy.run_path(str(HERE / "seoul_production.py"), run_name="notmain")
RIG = runpy.run_path(str(HERE / "seoul_production_rig.py"), run_name="notmain")
SPN = runpy.run_path(str(HERE / "seoul_production_spines.py"), run_name="notmain")
RINGS = runpy.run_path(str(HERE / "seoul_production_rings.py"), run_name="notmain")  # sections and house rings
ROOF_DIMS = runpy.run_path(str(HERE / "seoul_roof_dims.py"), run_name="notmain")   # the shell-free deck line
STADIUM_DIMS = runpy.run_path(str(HERE / "seoul_stadium_dims.py"), run_name="notmain")   # the drum's top
Role, RING_ROLES, PRECISION = SP["Role"], SP["RING_ROLES"], SP["PRECISION"]
_beam, _box, _one, _r, _v = SP["_beam"], SP["_box"], SP["_one"], SP["_r"], SP["_v"]
_azimuth, _mid, _angle_gap, _sag_limit, _pa_hangs = (SP[k] for k in ("_azimuth", "_mid", "_angle_gap", "_sag_limit",
                                                                     "_pa_hangs"))

# The rig's portal against the towers (answers 117, 118 and 137), by archive id: the rig's group, a role, its number.
RIG_ID = "rigging.%s.%03d"
# Answer 137: NEEDLE's and GUST's collecting beams go (the spines end at the towers' shoes, so they hold nothing).
DROPPED_BEAMS = frozenset(RIG_ID % (Role.COLLECTOR, n) for n in (1, 3))
# s4's tower keys (seoul_towers_values.TOWERS' first column; the plan test holds them to it).
TOWER_NEEDLE = "Needle"
TOWER_SKY_GATE = "SkyGate"
# The members that stand exposed in front of a tower's face, in no stone: SKY GATE's column 003 and its collecting beam
# (answers 117, 137), the beam under the roof (portal_top). NEEDLE's two columns (megacolumns 001 and 002) are housed
# in stone, in its collar from the street to the drum's top and in its drum-side fin's stub above, GUST's 005 and 006
# in its collar and stone pilasters, and SKY GATE's column 004 in its collar and a stone pilaster above (brief 60), so
# none stands exposed. Each id -> that tower's key.
EXPOSED = {RIG_ID % (Role.MEGACOLUMN, 3): TOWER_SKY_GATE, RIG_ID % (Role.COLLECTOR, 2): TOWER_SKY_GATE}
EXPOSED_KEY = "Exposed"   # rig_envelopes' field on an exposed member's envelopes
# The column SKY GATE's roof return lands on (answer 142: its shoe on the column's face): it stands outside the roof's
# plan, so its shaft rises to the return's skin top (portal_top's return_top) with no cap plate (the director's call:
# a cap there meets the shoe and the skin), carrying the shoe and showing nothing above the roof; every other column and
# every collecting beam stops at portal_top's rig_top, under the roof.
RETURN_COLUMN = RIG_ID % (Role.MEGACOLUMN, 3)
# The ring hangers beyond the archive's three primary hangers (answer 139: every ring hangs from the spines), "house.
# <archive group>.<role>.<nnn>", s1's form.
HANGER_ID = "house.rigging.ring_hanger.%03d"
# The rings whose inner face stays put as they triple (brief 43 answer 19: the PA hangs inside the production ring, so
# it grows outward); every other ring keeps its outer face (seoul_production_rings.thickened).
INNER_FACE_KEPT = frozenset((Role.PRODUCTION_RING,))
SOURCE_SEP = ", "   # spines' sources joined for the checks' note


def _segments(radius, sag):
    n = 3
    while radius * (1 - math.cos(math.pi / n)) > sag:
        n += 1
    return n


def _ring_row(rid, role, material, centre, section, sag):
    inner, outer, z_min, z_max = section
    return dict(Id=rid, Role=role, Material=material, Centre=_v(centre), InnerR=_r(inner), OuterR=_r(outer),
                ZMin=_r(z_min), ZMax=_r(z_max), Segments=_segments(outer, sag))


def _archive_mid(ctx, role):
    g = _one(ctx, role)["geometry"]
    return ctx.studs((g["inner_radius_m"] + g["outer_radius_m"]) / 2)


def _rings(ctx):
    """Rig.Rings: the archive's rings in RING_ROLES' order with their thickened sections, then the house rings outward
    (seoul_production_rings: answers 13 to 20)."""
    sag = _sag_limit(ctx)
    out = []
    for role in RING_ROLES:
        o = _one(ctx, role)
        g = o["geometry"]
        section = RINGS["thickened"](ctx.studs(g["inner_radius_m"]), ctx.studs(g["outer_radius_m"]),
                                     ctx.z(g["z_min"]), ctx.z(g["z_max"]), role in INNER_FACE_KEPT)
        out.append(_ring_row(o["id"], role, o["material"], ctx.xy(*g["center_xy"]), section, sag))
    production = _one(ctx, Role.PRODUCTION_RING)
    g = production["geometry"]
    thick = next(r for r in out if r["Role"] == Role.PRODUCTION_RING)
    step = _archive_mid(ctx, Role.PRODUCTION_RING) - _archive_mid(ctx, Role.SECONDARY_RING)
    for n, mid in enumerate(RINGS["new_mids"](step, (thick["InnerR"] + thick["OuterR"]) / 2), 1):
        section = RINGS["new_section"](mid, ctx.studs(g["outer_radius_m"] - g["inner_radius_m"]),
                                       ctx.studs(g["z_max"] - g["z_min"]), ctx.z(g["z_max"]))
        out.append(_ring_row(RINGS["NEW_RING_ID"] % n, RINGS["NEW_RING_ROLE"], production["material"],
                             ctx.xy(*g["center_xy"]), section, sag))
    return out


def _cross_members(ctx, rings):
    """The archive's cross members, each trimmed along its line to the faces of the rings its ends stand in."""
    centre = rings[0]["Centre"]
    bands = [(r["InnerR"], r["OuterR"]) for r in rings]
    out = []
    for m in _all_of(ctx, Role.CROSS, _beam):
        a, b = RINGS["trimmed"](m["A"], m["B"], centre, bands)
        out.append(dict(m, A=_v(a), B=_v(b)))
    return out


def _trusses(ctx):
    """The archive's radial trusses as they stand (before the trim)."""
    azimuths = sorted({round(_azimuth(ctx, _mid(o)), PRECISION) for o in ctx.role(Role.CHORD)})
    out = [dict(Azimuth=a, Chords=[], Verticals=[], Diagonals=[]) for a in azimuths]
    for role, key in ((Role.CHORD, "Chords"), (Role.VERTICAL, "Verticals"), (Role.TRUSS_DIAGONAL, "Diagonals")):
        for o in sorted(ctx.role(role), key=lambda o: o["id"]):
            a = _azimuth(ctx, _mid(o))
            truss = min(out, key=lambda t: _angle_gap(t["Azimuth"], a))
            truss[key].append(_beam(ctx, o))
    return out


def _rounded_truss(truss):
    out = dict(truss)
    for key in SPN["TRUSS_KEYS"]:
        out[key] = [dict(m, A=_v(m["A"]), B=_v(m["B"])) for m in truss[key]]
    return out


def _rounded_spine(spine):
    out = dict(spine)
    for key in (SPN["SPINE_LINE"], SPN["SPINE_HANG"]):
        out[key] = [_v(p) for p in spine[key]]
    out[SPN["SPINE_SEAT"]] = _v(spine[SPN["SPINE_SEAT"]])
    out[SPN["SPINE_W"]], out[SPN["SPINE_H"]] = _r(spine[SPN["SPINE_W"]]), _r(spine[SPN["SPINE_H"]])
    return out


def _beams(ctx):
    """The collecting beams built: the archive's less DROPPED_BEAMS."""
    return [_beam(ctx, o) for o in sorted(ctx.role(Role.COLLECTOR), key=lambda o: o["id"])
            if o["id"] not in DROPPED_BEAMS]


def spines(ctx):
    """(sources, spines, trusses as built): each archive truss trimmed to its seat (seoul_production_spines.seats) and
    taken as a level spine, sources the seats' distinct sources, comma-joined; or, when the roof exposes its spine
    curves, the curves as the spines and no truss built (the roof's spines are the trusses, answer 123)."""
    trusses = _trusses(ctx)
    centre = _rings(ctx)[0]["Centre"]
    curves = SPN["curves"](ctx, trusses, centre)
    if curves is not None:
        return SPN["SEAT_ROOF"], [_rounded_spine(s) for s in curves], []
    built, out = [], []
    for truss, (s, seat, source) in zip(trusses, SPN["seats"](ctx, trusses, centre)):
        cut = _rounded_truss(SPN["trim"](truss, centre, s))
        built.append(cut)
        out.append(_rounded_spine(SPN["level_spine"](cut, centre, source, seat)))
    return SOURCE_SEP.join(sorted({s[SPN["SPINE_SOURCE"]] for s in out})), out, built


def spine_lines(ctx):
    """The spines (module docstring), one per truss in the Rig table's truss order."""
    return spines(ctx)[1]


def _all_of(ctx, role, kind):
    return [kind(ctx, o) for o in sorted(ctx.role(role), key=lambda o: o["id"])]


def _chord(ctx, obj):
    """An archive chord as ctx.beam gives it, unrounded (seoul_roof_dims.Chord, as seoul_roof reads it)."""
    b = ctx.beam(obj)
    return (b["A"], b["B"], b["W"], b["H"]) if isinstance(b, dict) else tuple(b)


def _truss_bands(ctx):
    """Each radial truss's (centre z, depth) over its archive chords (seoul_roof_dims.truss_band), as _trusses groups
    them."""
    raw = {o["id"]: _chord(ctx, o) for o in ctx.role(Role.CHORD)}
    return [(t, ROOF_DIMS["truss_band"]([raw[c["Id"]] for c in t["Chords"]])) for t in _trusses(ctx)]


def _floor(v):
    """v rounded down to PRECISION: a lowered top never rounds up past its limit."""
    scale = 10 ** PRECISION
    return math.floor(v * scale) / scale


def portal_top(ctx):
    """(rig_top, return_top): the module docstring's."""
    top = ctx.z(STADIUM_DIMS["DRUM_TOP"])
    bands = _truss_bands(ctx)
    column = next(o for o in ctx.role(Role.MEGACOLUMN) if o["id"] == RETURN_COLUMN)
    c = _box(ctx, column)["C"]
    _, (z, h) = min(bands, key=lambda tb: min(math.dist(c[:2], p[:2]) for m in tb[0]["Chords"]
                                              for p in (m["A"], m["B"])))
    return ROOF_DIMS["rig_top"](top, [b for _, b in bands]), ROOF_DIMS["deck_z"](top, z, h) + ROOF_DIMS["skin_up"]()


def _lowered_column(c, built):
    """A column box cut to the built top (its cap plate on it), when the archive's shaft stands higher; its height and
    centre rounded down (_floor), so its top never passes built."""
    bottom, shaft_top = c["C"][2] - c["S"][2] / 2, c["C"][2] + c["S"][2] / 2
    if shaft_top <= built:
        return c
    height = _floor(built - bottom)
    return dict(c, C=(c["C"][0], c["C"][1], _floor(bottom + height / 2)), S=(c["S"][0], c["S"][1], height))


def _lowered_beam(b, built):
    """A collecting beam moved down so its top flange's top (seoul_production_rig.column_top's) is at most built, the
    columns' built top it frames into."""
    flange = max(b["A"][2], b["B"][2]) + b["H"] / 2 + RIG["FLANGE_T"] / 2
    if flange <= built:
        return b
    dz = built - flange
    return dict(b, A=(b["A"][0], b["A"][1], _floor(b["A"][2] + dz)), B=(b["B"][0], b["B"][1], _floor(b["B"][2] + dz)))


def _portal(ctx):
    """The Rig table's Footings, Columns (each with its built Top) and Beams, lowered (portal_top): every column's and
    beam's built top portal_top's rig_top less the cap plate (seoul_production_rig.CAP_T), RETURN_COLUMN's its
    return_top with no cap plate (Cap False); the beams' tops flush with the columns' built top."""
    rig_top, return_top = portal_top(ctx)
    built = _floor(rig_top - RIG["CAP_T"])
    beams = [_lowered_beam(b, built) for b in _beams(ctx)]
    ends = [(b["Id"], b["A"], b["B"], b["W"], b["H"]) for b in beams]
    columns = []
    for c in _all_of(ctx, Role.MEGACOLUMN, _box):
        cap = c["Id"] != RETURN_COLUMN
        c = _lowered_column(c, built if cap else _floor(return_top))
        columns.append(dict(c, **{RIG["COLUMN_TOP"]: _r(RIG["column_top"]((c["Id"], c["C"], c["S"], c["Yaw"]), ends)),
                                  RIG["COLUMN_CAP"]: cap}))
    return dict(Footings=_all_of(ctx, Role.FOOTING, _box), Columns=columns, Beams=beams)


def _rounded_hanger(h):
    out = dict(h, A=_v(h["A"]), B=_v(h["B"]))
    saddle = h.get(SPN["HANGER_SADDLE"])
    if saddle is not None:
        out[SPN["HANGER_SADDLE"]] = dict(saddle, **{SPN["SADDLE_SEAT"]: _v(saddle[SPN["SADDLE_SEAT"]]),
                                                    SPN["SADDLE_C"]: _v(saddle[SPN["SADDLE_C"]])})
    return out


def rig(ctx):
    """The Rig table (module docstring)."""
    rings = _rings(ctx)
    _, lines, built = spines(ctx)
    hangers = [_rounded_hanger(h)
               for h in SPN["ring_hangers"](rings, lines, _all_of(ctx, Role.PRIMARY_HANGER, _beam),
                                            Role.PRODUCTION_RING, HANGER_ID)]
    return dict(_portal(ctx), Trusses=built, Hangers=hangers, Rings=rings, CrossMembers=_cross_members(ctx, rings),
                Pa=_pa_hangs(ctx))


def envelopes(ctx):
    """rig_envelopes' boxes (seoul_production.rig_envelopes): the portal's and, while the roof exposes no spine curves,
    the trusses as built (trimmed to their seats); with the curves no truss is built (answer 123), so none is boxed and
    the roof isn't called."""
    built = [] if SPN["has_curves"]() else spines(ctx)[2]
    out = RIG["envelopes"](dict(_portal(ctx), **{RIG["RIG_TRUSSES"]: built}))
    for e in out:
        if e["Id"] in EXPOSED:
            e[EXPOSED_KEY] = EXPOSED[e["Id"]]
    return out
