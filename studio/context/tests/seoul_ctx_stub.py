"""A stand-in for s1's Seoul plan core (seoul_plan.py's ctx and seoul_rows.py's writer), so s2's stadium section
modules run and test offline before the core lands. Not a suite: section tests import it. It mirrors the interface s1
announced (brief 42 "The plan core"; rows schema v3; the row CFrame composition), and is dropped for the real ctx once
the core merges into `seoul`.

ctx (answer 39 item 1: archive metres, x east, y north, z up; plan studs):
    ctx.objects            {archive id: object record} from the archive's chunks
    ctx.by_role(role)      the archive objects with that role, in id order
    ctx.xy(x_m, y_m)       plan (x, y) studs: (CENTRE_X + y / M, CENTRE_Y - x / M)
    ctx.z(m), ctx.studs(m) studs (z above the street)
    ctx.yaw(deg)           an archive angle (CCW from archive +x) as a plan yaw (CCW from plan +x)
    ctx.rows()             a new RowWriter
RowWriter (rows schema v3; indices 1-based into the section's own lists):
    model(name, parent=0, stream="atomic", attrs=None, tags=None, pivot_attr="", pivot=None) -> index
    meta(source_id, group, component, placement) -> index (de-duplicated)
    box / wedge / cyl / ball(cx, cy, cz, sx, sy, sz, yaw=0, pitch=0, roll=0, finish, meta=0, flags="", model) -> index
    name(part, name), tag(part, tag), light(part, cls, face, rng, angle, brightness, colour, shadows, enabled),
    sign(part, face, text, font, colour), attach(part, name, ox, oy, oz)
    tables() -> {"Models", "Parts", "Meta", "Lights", "PartNames", "PartTags", "Signs", "Attachments"}
corners(row) -> the part's 8 (box) or 6 (wedge) corner points in plan studs (z above the street), by the builder's
composition: Size = (sx, sz, sy); CFrame = at Kit.world(cx, cy, cz) * Kit.yaw(yaw) * Angles(0, 0, pitch) *
Angles(roll, 0, 0); Kit.world maps plan (x, y, z) to world (x, z, -y); a WedgePart's full-height face is at local +Z,
its slope falling to local -Z. Cylinder and ball rows give their bounding box's corners.
"""
import json
import math
import os
import runpy

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
REPO = os.path.dirname(os.path.dirname(CONTEXT))
CHUNKS = os.path.join(REPO, "docs", "detail-notes", "seoul", "archive", "geometry", "chunks")
CP = runpy.run_path(os.path.join(CONTEXT, "context_plan.py"), run_name="notmain")
M = CP["M_PER_STUD"]
CENTRE_X, CENTRE_Y = 1700.0, -200.0  # answer 39 item 1: the DJ platform's centre in plan studs
ARCHIVE_TO_PLAN_YAW = -90.0          # archive +y (north) maps to plan +x (east): a quarter turn clockwise

SHAPES = ("box", "wedge", "cyl", "ball")
FLAG_LETTERS = set("dsnS")


class RowWriter:
    def __init__(self):
        self.models, self.parts, self.metas = [], [], []
        self.lights, self.part_names, self.part_tags, self.signs, self.attachments = [], [], [], [], []
        self._meta_index = {}

    def model(self, name, parent=0, stream="atomic", attrs=None, tags=None, pivot_attr="", pivot=None):
        assert 0 <= parent <= len(self.models), "parent model must exist first"
        self.models.append({"name": name, "parent": parent, "stream": stream, "attrs": dict(attrs or {}),
                            "tags": list(tags or []), "pivotAttr": pivot_attr, "pivot": pivot})
        return len(self.models)

    def meta(self, source_id, group, component, placement):
        key = (source_id, group, component, placement)
        if key not in self._meta_index:
            self.metas.append({"sourceId": source_id, "group": group, "component": component,
                               "placement": placement})
            self._meta_index[key] = len(self.metas)
        return self._meta_index[key]

    def _part(self, shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model):
        assert shape in SHAPES
        assert finish.startswith("P:") or finish.startswith("F:"), "finish is P:<Palette> or F:<Context.Finish>"
        assert set(flags) <= FLAG_LETTERS, "unknown flag in %r" % flags
        assert 1 <= model <= len(self.models), "every part sits in a model"
        assert 0 <= meta <= len(self.metas)
        assert min(sx, sy, sz) > 0, "sizes must be positive"
        self.parts.append([shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model])
        return len(self.parts)

    def box(self, cx, cy, cz, sx, sy, sz, yaw=0.0, pitch=0.0, roll=0.0, *, finish, meta=0, flags="", model):
        return self._part("box", cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model)

    def wedge(self, cx, cy, cz, sx, sy, sz, yaw=0.0, pitch=0.0, roll=0.0, *, finish, meta=0, flags="", model):
        return self._part("wedge", cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model)

    def cyl(self, cx, cy, cz, sx, sy, sz, yaw=0.0, pitch=0.0, roll=0.0, *, finish, meta=0, flags="", model):
        return self._part("cyl", cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model)

    def ball(self, cx, cy, cz, sx, sy, sz, yaw=0.0, pitch=0.0, roll=0.0, *, finish, meta=0, flags="", model):
        return self._part("ball", cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model)

    def name(self, part, name):
        self.part_names.append({"part": part, "name": name})

    def tag(self, part, tag):
        self.part_tags.append({"part": part, "tag": tag})

    def light(self, part, cls, face, rng, angle, brightness, colour, shadows=False, enabled=True):
        self.lights.append({"part": part, "class": cls, "face": face, "range": rng, "angle": angle,
                            "brightness": brightness, "colour": colour, "shadows": shadows, "enabled": enabled})

    def sign(self, part, face, text, font, colour):
        assert "·" not in text, "no middle dot in game text"
        self.signs.append({"part": part, "face": face, "text": text, "font": font, "colour": colour})

    def attach(self, part, name, ox, oy, oz):
        self.attachments.append({"part": part, "name": name, "ox": ox, "oy": oy, "oz": oz})

    def tables(self):
        return {"Models": self.models, "Parts": self.parts, "Meta": self.metas, "Lights": self.lights,
                "PartNames": self.part_names, "PartTags": self.part_tags, "Signs": self.signs,
                "Attachments": self.attachments}


def _matmul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def _rotation(yaw, pitch, roll):
    cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    cp, sp = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
    cr, sr = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    ry = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]   # CFrame.Angles(0, yaw, 0)
    rz = [[cp, -sp, 0], [sp, cp, 0], [0, 0, 1]]   # CFrame.Angles(0, 0, pitch)
    rx = [[1, 0, 0], [0, cr, -sr], [0, sr, cr]]   # CFrame.Angles(roll, 0, 0)
    return _matmul(_matmul(ry, rz), rx)


def corners(row):
    """The part's corners in plan studs (z above the street), by the builder's composition."""
    shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll = row[:10]
    hx, hy, hz = sx / 2, sz / 2, sy / 2  # Roblox local half sizes: X = sx, Y (up) = sz, Z = sy
    if shape == "wedge":
        local = [(x, -hy, z) for x in (-hx, hx) for z in (-hz, hz)] + [(x, hy, hz) for x in (-hx, hx)]
    else:
        local = [(x, y, z) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]
    r = _rotation(yaw, pitch, roll)
    out = []
    for p in local:
        w = [sum(r[i][k] * p[k] for k in range(3)) for i in range(3)]
        out.append((cx + w[0], cy - w[2], cz + w[1]))  # world (X, Y, Z) offset back to plan (x, y, z)
    return out


class Ctx:
    def __init__(self):
        self.objects = {}
        for name in sorted(os.listdir(CHUNKS)):
            if name.endswith(".ndjson"):
                with open(os.path.join(CHUNKS, name), encoding="utf-8") as f:
                    for line in f:
                        if line.strip():
                            obj = json.loads(line)
                            self.objects[obj["id"]] = obj

    def by_role(self, role):
        return [self.objects[k] for k in sorted(self.objects) if self.objects[k]["role"] == role]

    def xy(self, x_m, y_m):
        return (CENTRE_X + y_m / M, CENTRE_Y - x_m / M)

    def z(self, m):
        return m / M

    def studs(self, m):
        return m / M

    def yaw(self, deg):
        return deg + ARCHIVE_TO_PLAN_YAW

    def rows(self):
        return RowWriter()


def ctx():
    return Ctx()
