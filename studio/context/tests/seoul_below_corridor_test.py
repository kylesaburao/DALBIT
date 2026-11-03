#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_below_corridor.py (brief 42, s5's corridors and riser wells), built from
synthetic records on the real archive ctx (seoul_plan) through the shared RowWriter and seoul_below_kit: a straight
gallery on the archive's gallery A with doors (single and double), a stair, a branch and the stage pit; a branch from
it down the archive's cable route 003 to a riser vestibule, whose well stands on production shaft 003; a three-chord
arc turning left then right, with a door, a lift opening and a closed end. Checks every finish a basement Palette
entry and every flag known, every part with a Meta, archive ids kept, no two solid parts overlapping (kit.overlaps),
every part inside its record's envelope, the walking space free of solids from the floor to DOOR_H outside the wall
zone, the mitre fills' corners on the chords' layers, the ladder slot clear and its points, signs and exit signs,
models at most about 1,000 parts; prints the parts and lights per 100 studs of corridor. Exits nonzero on a failure.
Run from the repo root:
    python3 studio/context/tests/seoul_below_corridor_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below_corridor as sc  # noqa: E402
import seoul_below_kit as kit  # noqa: E402
import seoul_plan as sp  # noqa: E402
import seoul_rows as sr  # noqa: E402

TOL = 1e-6
PART_CAP = 1000  # the contract's "at most about 1,000 parts" a model
PALETTE_OK = kit.PALETTE_OK
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)[:600]))


class Writer(sr.RowWriter):
    """The shared writer, also recording what this test reads back (model names and parents, meta ids, lights,
    signs), so the checks never read tables() cells."""

    def __init__(self):
        super().__init__()
        self.model_rows, self.meta_ids, self.light_rows, self.sign_rows = [], [], [], []

    def model(self, name, parent=0, **kw):
        i = super().model(name, parent, **kw)
        self.model_rows.append((name, parent))
        return i

    def meta(self, source_id, group, component, placement):
        i = super().meta(source_id, group, component, placement)
        if i > len(self.meta_ids):
            self.meta_ids.append(source_id)
        return i

    def light(self, part, cls, *a, **kw):
        self.light_rows.append((part, cls))
        return super().light(part, cls, *a, **kw)

    def sign(self, part, face, text, font, colour, style=sr.SIGN_PLATE):
        self.sign_rows.append((part, text, style))
        return super().sign(part, face, text, font, colour, style)

    def top(self, model):
        """The top-level model holding `model` (a door leaf's sub-model sits under its corridor segment)."""
        while self.model_rows[model - 1][1] != 0:
            model = self.model_rows[model - 1][1]
        return model


# ---------------------------------------------------------------------------------------------------- the records
objs, consts, _ = sp.load_archive()
ctx = sp.Ctx(objs, consts)
d = sc.dims(ctx, kit)
H = kit.house()
Z = ctx.z(-6.0)                     # L1's finished floor (contract "The area")
W = ctx.studs(4.2)                  # the archive's gallery route width
HC = ctx.studs(4.2)                 # a gallery's clear height
route = ctx.role("underground_route")[0]
ga, gb = ctx.outline(route)[0], ctx.outline(route)[-1]
shaft = ctx.box(ctx.role("production_shaft")[2])
(sx, sy, _), (sw, sd, _), _ = shaft
BX = sx + 1.0                       # the branch's axis, by the cable route 003 (within half its width)
GS = BX - ga[0]                     # its opening's s on the gallery
DOOR = H["DOOR_W_SINGLE"]
DOUBLE = H["DOOR_W_DOUBLE"]
ROOM_T = H["WALL_T"]
VEST_W, VEST_D = 20.0, 16.0
WELL_DOOR = 5.0                     # the vestibule's door into the well, inside the well's clear side
well_cy = sy                        # the well centred on the shaft
vest_cy = well_cy + sw / 2 + d.t + ROOM_T + VEST_W / 2
branch_a = (BX, ga[1] - W / 2 - d.t)
branch_b = (BX, vest_cy + VEST_W / 2 + ROOM_T)

gallery = dict(name="GalleryA", **{"class": "primary"}, level="L1", a=list(ga), b=list(gb), width=W, z=Z, h=HC,
               openings=[
                   dict(side="A", s=0.0, width=12.0, height=H["DOOR_H"], to="StagePit"),
                   dict(side="B", s=0.0, width=W, height=H["DOOR_H"], to="NeedlePodium"),
                   dict(side="R", s=40.0, width=DOOR, height=H["DOOR_H"], to="StoreRoom1"),
                   dict(side="R", s=100.0, width=DOUBLE, height=H["DOOR_H"], to="Workshop"),
                   dict(side="L", s=60.0, width=DOUBLE, height=H["DOOR_H"], to="StairE1"),
                   dict(side="R", s=GS, width=W, height=H["DOOR_H"], to="BranchT03"),
               ])
gallery["openings"][1]["s"] = math.dist(ga, gb)
branch = dict(name="BranchT03", **{"class": "aisle"}, level="L1", a=list(branch_a), b=list(branch_b), width=W, z=Z,
              h=HC, openings=[dict(side="A", s=0.0, width=W, height=H["DOOR_H"], to="GalleryA"),
                              dict(side="B", s=abs(branch_b[1] - branch_a[1]), width=W, height=H["DOOR_H"],
                                   to="T03Vestibule")])
vest = dict(name="T03Vestibule", kind="vestibule", level="L1", cx=BX, cy=vest_cy, yaw=-90.0, w=VEST_W, d=VEST_D, z=Z,
            h=HC, doors=[dict(side="u-", s=0.0, width=DOOR, to="BranchT03"),
                         dict(side="u+", s=sx - BX, width=WELL_DOOR, to="T03Well")], omit=[])
riser = dict(compound="T03", well=dict(cx=sx, cy=well_cy, yaw=-90.0, w=sw, d=sd, z0=Z, z1=0.0), vestibule=vest)

ARC_L = 60.0
p0 = (1500.0, -320.0)
p1 = (p0[0] + ARC_L, p0[1])
p2 = (p1[0] + ARC_L * math.cos(math.radians(20)), p1[1] + ARC_L * math.sin(math.radians(20)))
p3 = (p2[0] + ARC_L * math.cos(math.radians(5)), p2[1] + ARC_L * math.sin(math.radians(5)))
arc = [
    dict(name="ArcN1", **{"class": "primary"}, level="L1", a=list(p0), b=list(p1), width=W, z=Z, h=HC,
         openings=[dict(side="A", s=0.0, width=W, height=H["DOOR_H"], to="ConcourseStairN"),
                   dict(side="L", s=20.0, width=DOOR, height=H["DOOR_H"], to="CrewRoom")]),
    dict(name="ArcN2", **{"class": "primary"}, level="L1", a=list(p1), b=list(p2), width=W, z=Z, h=HC,
         openings=[dict(side="R", s=30.0, width=DOUBLE, height=H["DOOR_H"], to="GoodsLift")]),
    dict(name="ArcN3", **{"class": "primary"}, level="L1", a=list(p2), b=list(p3), width=W, z=Z, h=HC, openings=[]),
]
layout = dict(Corridors=[gallery, branch] + arc, Risers=[riser],
              Rooms=[dict(name="StoreRoom1"), dict(name="Workshop"), dict(name="CrewRoom")],
              Stairs=[dict(name="StairE1"), dict(name="ConcourseStairN")])

# ---------------------------------------------------------------------------------------------------- build
w = Writer()
sc.build(ctx, layout, w, kit)
N = w.count()
rows = [w.part(i) for i in range(1, N + 1)]
chords = sc.chords(layout, d)


def records_of(model):
    return sc.model_record(w.model_rows[w.top(model) - 1][0])


by_record = {}
for i, row in enumerate(rows, 1):
    by_record.setdefault(records_of(row[13]), []).append(i)

# ---------------------------------------------------------------------------------------------------- finishes and ids
bad = [(i, r[10]) for i, r in enumerate(rows, 1) if not (r[10].startswith(sr.FINISH_PALETTE)
                                                          and r[10][len(sr.FINISH_PALETTE):] in PALETTE_OK)]
check("every finish a basement Palette entry", not bad, bad[:5])
check("every flag known", all(set(r[12]) <= set(sr.FLAGS) for r in rows))
check("every part has a Meta", all(r[11] > 0 for r in rows))
ids = set(w.meta_ids)
for want in ("basement.service_tunnel_wall.001", "basement.service_tunnel_wall.002",
             "basement.service_tunnel_floor.001", "basement.buried_cable_route.003", "basement.production_shaft.003"):
    check("archive id kept: %s" % want, want in ids)
house_ids = [i for i in ids if not i.startswith(sc.GROUP + ".")]
check("every other id is house.basement.<role>.<nnn>", all(i.startswith("house.basement.") for i in house_ids),
      house_ids[:5])

# ---------------------------------------------------------------------------------------------------- overlaps
WALL_FINISHES = (kit.FIN["wall"], kit.FIN["wall_dark"])


def proud(row):
    """A board course standing RECESS proud of both faces of one of the kit's banded walls (this module's t, or a
    room's WALL_T): kit.wall's bands as built, which become flush tones (contract "The kit as built")."""
    return row[0] == sr.SHAPE_BOX and row[10] in WALL_FINISHES and any(
        abs(row[5] - (t + 2 * H["RECESS"])) < TOL for t in (d.t, ROOM_T))


ov = kit.overlaps(rows)
courses = [(i, j, x) for i, j, x in ov if x <= H["RECESS"] + TOL and (proud(rows[i - 1]) or proud(rows[j - 1]))]
other = [o for o in ov if o not in courses]
check("no two solid parts overlap (but proud board courses)", not other,
      [(i, j, round(x, 3), rows[i - 1][0], records_of(rows[i - 1][13]), records_of(rows[j - 1][13]))
       for i, j, x in other[:8]])


def group(i):
    """A part's space: its record, or the well's or the vestibule fit's own model."""
    name = w.model_rows[w.top(rows[i - 1][13]) - 1][0]
    rec = sc.model_record(name)
    return rec if rec in chords else name


pairs = {}
for i, j, _ in courses:
    pairs.setdefault(tuple(sorted((group(i), group(j)))), []).append((i, j))
arcs = {n for n in chords if n.startswith("Arc")}
within = [k for k in pairs if k[0] == k[1] or (k[0] in arcs and k[1] in arcs)]
check("proud-course contacts only where two spaces butt (none within a space, none across a mitre)", not within,
      within)
print("INFO %d contacts where a proud board course (RECESS %.2f) meets a butting wall or slab, excluded from the "
      "overlap check (kit.wall's bands as built, flush once they become tones): %s"
      % (len(courses), H["RECESS"], ", ".join("%s/%s %d" % (k[0], k[1], len(v)) for k, v in sorted(pairs.items()))))

# ---------------------------------------------------------------------------------------------------- envelopes
outside = []
for name, ch in chords.items():
    envs = [sc.envelope(ch, d)]  # and a mitre fill's other half, in the next chord's
    envs += [sc.envelope(o, d) for o in chords.values() if o.mitred("A") and math.dist(o.a, ch.b) < sc.JOIN_TOL]
    for i in by_record.get(name, []):
        if not all(any(sc.contains(env, p) for env in envs) for p in w.corners(i)):
            outside.append((name, i, rows[i - 1][0]))
check("every corridor part inside its envelope", not outside, outside[:6])


def frame_local(cx, cy, yaw, p):
    dx, dy = p[0] - cx, p[1] - cy
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return (dx * c + dy * s, -dx * s + dy * c, p[2])


def inside_box(q, box):
    return (box[0] - TOL <= q[0] <= box[1] + TOL and box[2] - TOL <= q[1] <= box[3] + TOL
            and box[4] - TOL <= q[2] <= box[5] + TOL)


wl = riser["well"]
renv = sc.riser_envelope(riser, d)
well_parts = [i for i in by_record[vest["name"]] if w.model_rows[w.top(rows[i - 1][13]) - 1][0].endswith("well")]
bad = [i for i in well_parts if not all(inside_box(frame_local(wl["cx"], wl["cy"], wl["yaw"], p), renv)
                                        for p in w.corners(i))]
check("every well part inside the well's envelope", well_parts and not bad, bad[:5])
reach = ROOM_T + max(H["CASING_D"], H["RECESS"])
venv = (-VEST_W / 2 - reach, VEST_W / 2 + reach, -VEST_D / 2 - reach, VEST_D / 2 + reach,
        Z - H["FINISH_T"] - H["SLAB_T"], Z + HC + H["FINISH_T"] + H["SLAB_T"])
room_parts = [i for i in by_record[vest["name"]] if i not in well_parts]
bad = [i for i in room_parts if not all(inside_box(frame_local(vest["cx"], vest["cy"], vest["yaw"], p), venv)
                                        for p in w.corners(i))]
check("every vestibule part inside the room's envelope", room_parts and not bad, bad[:5])
fit = [i for i in room_parts if w.model_rows[w.top(rows[i - 1][13]) - 1][0].endswith("fit")]
fenv = (-VEST_W / 2, VEST_W / 2, -VEST_D / 2, VEST_D / 2, Z, Z + HC)
bad = [i for i in fit if not all(inside_box(frame_local(vest["cx"], vest["cy"], vest["yaw"], p), fenv)
                                 for p in w.corners(i))]
check("the vestibule's fit (cabinet, junction box, conduits, sign) inside its clear room", fit and not bad, bad[:5])

# ---------------------------------------------------------------------------------------------------- the walking space
blocking = []
for name, ch in chords.items():
    u0, u1, v0, v1, z0, z1 = sc.clear_box(ch, d)
    for i in by_record.get(name, []):
        if sr.FLAG_DECOR in rows[i - 1][12]:
            continue
        q = [(*ch.local(p[:2]), p[2]) for p in w.corners(i)]
        lo = [min(p[k] for p in q) for k in range(3)]
        hi = [max(p[k] for p in q) for k in range(3)]
        if lo[0] < u1 - TOL and hi[0] > u0 + TOL and lo[1] < v1 - TOL and hi[1] > v0 + TOL and \
                lo[2] < z1 - TOL and hi[2] > z0 + TOL:
            blocking.append((name, i, rows[i - 1][0], [round(x, 2) for x in lo + hi]))
check("the clear width free of solids from floor to DOOR_H outside the %.2f-stud wall zone" % d.wall_zone,
      not blocking, blocking[:6])

# ---------------------------------------------------------------------------------------------------- the mitres
n1, n2 = chords["ArcN1"], chords["ArcN2"]
check("arc chords mitred both ways (left 20, right 15)",
      n1.end["B"] == sc.END_MITRE and abs(n1.theta["B"] - 20) < 1e-6 and abs(chords["ArcN2"].theta["B"] + 15) < 1e-6)
wedges = [i for i in by_record["ArcN1"] + by_record["ArcN2"] if rows[i - 1][0] == sr.SHAPE_WEDGE]
boxes = [i for i in by_record["ArcN1"] + by_record["ArcN2"] + by_record["ArcN3"] if rows[i - 1][0] == sr.SHAPE_BOX]


def key(p):
    return (round(p[0], 4), round(p[1], 4), round(p[2], 4))


box_pts = {key(p) for i in boxes for p in w.corners(i)}
unmatched = []
for i in wedges:
    pts = {key(p) for p in w.corners(i)}
    if len(pts & box_pts) < 4:  # each fill shares its outer edge and its inner edge (top and bottom) with a layer
        unmatched.append(i)
check("every mitre fill meets its chords' layers corner to corner (%d wedges)" % len(wedges),
      wedges and not unmatched, unmatched[:5])

# the right-wedge solver: its corners are the asked triangle at both heights
tw = sr.RowWriter()
tm = tw.model("T")
tri = ((10.0, 5.0), (13.0, 9.0), (6.0, 8.0))  # a right angle at the first: (3, 4) . (-4, 3) = 0
sc.right_wedge(tw, tri[0], tri[1], tri[2], 1.0, 3.0, finish="P:Concrete", meta=0, flags="", model=tm)
got = {key(p) for p in tw.corners(1)}
want = {key((x, y, z)) for (x, y) in tri for z in (1.0, 3.0)}
check("right_wedge fills the asked plan triangle", got == want, (sorted(got), sorted(want)))

# ---------------------------------------------------------------------------------------------------- the riser
slot = sc.ladder_slot(riser, d)
ls = ((slot["x"], slot["y"]))
lq = frame_local(wl["cx"], wl["cy"], wl["yaw"], (ls[0], ls[1], 0.0))
check("ladder slot on the far wall's inner face, facing into the well",
      abs(abs(lq[0]) - wl["w"] / 2) < TOL or abs(abs(lq[1]) - wl["d"] / 2) < TOL, (lq, slot))
n = (math.cos(math.radians(slot["yaw"])), math.sin(math.radians(slot["yaw"])))
al = (-n[1], n[0])
in_slot = []
for i in well_parts:
    if sr.FLAG_DECOR in rows[i - 1][12]:
        continue
    for p in w.corners(i):
        rel = (p[0] - slot["x"], p[1] - slot["y"])
        a, b = rel[0] * n[0] + rel[1] * n[1], rel[0] * al[0] + rel[1] * al[1]
        in_depth = H["RECESS"] + TOL < a < slot["depth"] - TOL
        if in_depth and abs(b) < slot["width"] / 2 - TOL and slot["z0"] + TOL < p[2] < slot["z1"] - TOL:
            in_slot.append(i)
            break
check("the ladder slot is clear of solid parts (past the wall's proud courses)", not in_slot, in_slot[:5])
lp = sc.ladder_points(ctx, riser, d)
pitch = ctx.studs(sc.LADDER_PITCH_M)
check("ladder points: two stiles foot to top, rungs a pitch apart",
      lp["stile_a"][0][2] == wl["z0"] and lp["stile_a"][1][2] == wl["z1"] and len(lp["rungs"]) > 0
      and all(abs(lp["rungs"][k + 1][0][2] - lp["rungs"][k][0][2] - pitch) < TOL for k in range(len(lp["rungs"]) - 1)))

# ---------------------------------------------------------------------------------------------------- signs and models
texts = [t for _, t, _ in w.sign_rows]
for want in ("무대", "STAGE", "바늘", "NEEDLE", "T03 구역", "COMPOUND T03", "콘코스", "CONCOURSE", "승강기", "LIFT",
             "소화전", "FIRE HOSE", "소화기", "EXTINGUISHER"):
    check("a sign reads %s" % want, want in texts)
check("an exit sign over the stair opening", any(s == sc.SIGN_EXIT for _, _, s in w.sign_rows))
check("no middle dot in any sign", all(sr.MIDDLE_DOT not in t for t in texts))
counts = {}
for r in rows:
    counts[r[13]] = counts.get(r[13], 0) + 1
check("every model at most about %d parts" % PART_CAP, max(counts.values()) <= PART_CAP, max(counts.values()))
check("the gallery split into %d segment models" % math.ceil(math.dist(ga, gb) / d.segment_len),
      sum(1 for nm, par in w.model_rows if par == 0 and nm.startswith("GalleryA" + sc.MODEL_SEP))
      == math.ceil(math.dist(ga, gb) / d.segment_len))
check("walk lights are HwaWalkDown", any(c == sr.LIGHT_KIT + sc.LIGHT_KIND for _, c in w.light_rows))

# ---------------------------------------------------------------------------------------------------- rates
length = sum(ch.L for ch in chords.values())
cor_parts = sum(len(by_record.get(nm, [])) for nm in chords)
part_model = {i: rows[i - 1][13] for i in range(1, N + 1)}
cor_lights = sum(1 for p, _ in w.light_rows if records_of(part_model[p]) in chords)
print("corridors: %.0f studs, %d parts, %d lights: %.0f parts and %.1f lights per 100 studs (%.2f and %.3f a stud)"
      % (length, cor_parts, cor_lights, 100 * cor_parts / length, 100 * cor_lights / length, cor_parts / length,
         cor_lights / length))
M = ctx.M_PER_STUD
print("corridors per metre: %.1f parts and %.3f lights" % (cor_parts / (length * M), cor_lights / (length * M)))
print("riser T03 (well, vestibule, fit): %d parts, %d lights"
      % (len(by_record[vest["name"]]), sum(1 for p, _ in w.light_rows if records_of(part_model[p]) == vest["name"])))
print("wall zone %.2f studs; all: %d parts, %d lights, %d signs, %d models" % (d.wall_zone, N, len(w.light_rows),
                                                                               len(w.sign_rows), len(w.model_rows)))
print("ALL PASS" if all(results) else "FAILED %d of %d" % (results.count(False), len(results)))
sys.exit(0 if all(results) else 1)
