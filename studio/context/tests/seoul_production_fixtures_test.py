#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_fixtures.py on a mock of the Production tables (one fixture of each
family, a pylon head beside the ring head, a platform row, a sensor and a monitor, and a mount surface for each): the
Rig model (no show names: the Luau side applies them), the group models, each fixture model's name and attributes, the
heads' Pan and Tilt pivots, every light, beam and emitter dark, the beams' Kit transparencies, the lasers' beams never
under LaserMinZ (by seoul_rows' own transform), the haze emitter, the non-show tags, every part's Meta, every part
locked but the lights (built through the section's seoul_production_locks.Writer, which refuses a part without its lock
flags) and the per-model part cap, every fixture's mount part touching its mount (a hung unit at its full size, its
clamp or arms taking up the room past hang_reach), a new set's bar unit standing on its post's top (MOUNT_TOP: its
flange exactly on the top at today's projector's standing_rise, its stem meeting the flange and the housing, the housing
where bar_plan puts it, one Lens holding its beams in the centre of a row of Kit's LASER_UNIT_LENSES lenses
LASER_UNIT_PITCH apart, the row-mates holding no attachment, a stage set's lens under LaserMinZ built only when the set
is in StageSets), and the rows it refuses. Prints FAIL per failed check and one DONE line with the parts per family;
exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_production_fixtures_test.py
"""
import copy
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_rows as sr  # noqa: E402
import seoul_production_fixtures as spf  # noqa: E402
import seoul_production_locks as locks  # noqa: E402

TOL = 1e-6
LASER_MIN_Z = 30
FLOOR_Z = 2
HEAD1_Z = 90
HEAD1_SIZE = (2.8, 2.7, 3.0)
HANG_SPARE = 0.3  # studs of room past Head1's hang_reach: its clamp takes them up
LASER_UNDERSIDE = 43  # room for the laser's full height
WASH_R, WASH_AZ = 220, 1.5  # the wash mid-facet on the fascia's 3-degree facets, as the real washes are
LEDBAR_UNDERSIDE = 97
FASCIA = {"Kind": spf.MOUNT_FASCIA, "Centre": (0, 0), "R": 223, "Facet": 3}
failures = []


def check(label, ok, detail=""):
    if not ok:
        failures.append(label)
        print("FAIL %s%s" % (label, "" if detail == "" else ": " + detail))


def xyz(x, y, z):
    return {"x": x, "y": y, "z": z}


NAMES = {
    "Venue": "hanmadang",
    "Family": {"Head": "Head", "Laser": "Laser", "LedBar": "LedBar", "Haze": "Haze", "Speaker": "Speaker",
               "Wash": "Wash", "Reveal": "Reveal"},
    "Group": {"Ring": "ring", "Pylon": "pylon", "Drum": "drum", "Platform": "platform"},
}
FINISH = {"lighting": "P:Hood", "fixture_body": "P:Hood", "fixture_metal": "P:Grate", "lens": "P:LedWhite",
          "cable": "P:Stainless"}


def fixture(i, family, group, pos, yaw, tilt, size, key, source=True):
    row = {"Id": "mock.%s.%03d" % (family, i), "Family": family, "Group": group, "Sector": i, "Position": xyz(*pos),
           "Yaw": yaw, "Tilt": tilt, "Size": xyz(*size), "Mount": "mock.mount.%03d" % i, "BindingKey": key}
    if family == "Laser":  # the row's beams: the projector's own
        row.update(Fan=spf.LASER["FAN"], Rise=spf.LASER["RISE"], Reach=spf.LASER["MAX_REACH"])
    if source:
        row["SourceObjectId"] = "archive.%s.%03d" % (family, i)
    return row


def box_corners(c, s, yaw=0.0):
    rs = sr.Rows()
    return rs.corners(rs.box(c[0], c[1], c[2], s[0], s[1], s[2], yaw, finish="P:Hood", model=0))


def mounts():
    return {
        "mock.mount.001": {"Kind": spf.MOUNT_UNDERSIDE,
                           "Z": HEAD1_Z + spf.hang_reach(spf.HUNG_HEAD, HEAD1_SIZE, -90) + HANG_SPARE},
        "mock.mount.002": {"Kind": spf.MOUNT_BOX, "Corners": box_corners((0.5, 154, 40), (1.6, 1.6, 80))},
        "mock.mount.003": {"Kind": spf.MOUNT_UNDERSIDE, "Z": LASER_UNDERSIDE},
        "mock.mount.004": {"Kind": spf.MOUNT_UNDERSIDE, "Z": LEDBAR_UNDERSIDE},
        "mock.mount.005": {"Kind": spf.MOUNT_BOX, "Corners": box_corners((60, 60, 9 - 7.3 / 2), (4.2, 2.7, 7.3), 225)},
        # a hanger rod standing through the speaker's cabinet, behind its face
        "mock.mount.006": {"Kind": spf.MOUNT_BOX, "Corners": box_corners((81.1, 81.1, 72), (0.4, 0.4, 12))},
        "mock.mount.007": dict(FASCIA),
    }


def mock():
    return {
        "Names": NAMES,
        "Finish": dict(FINISH),
        "Detail": {"LaserMinZ": LASER_MIN_Z},
        "Spots": {"Floor": {"Centre": (0, 0, FLOOR_Z), "Z": FLOOR_Z}},
        "Mounts": mounts(),
        "Fixtures": [
            fixture(1, "Head", "ring", (100, 0, HEAD1_Z), 90, -90, HEAD1_SIZE, "Head1"),
            fixture(2, "Head", "pylon", (0, 150, 60), 180, -90, (2.8, 2.7, 3.0), "Head2"),
            # aimed down past the rise, so its low beams clip at LaserMinZ
            fixture(3, "Laser", "ring", (-100, 0, 40), 0, -20, (2.4, 2.9, 1.5), "Laser1"),
            fixture(4, "LedBar", "ring", (0, -100, 95), 30, -90, (7.3, 0.7, 0.6), "LedBar1"),
            fixture(5, "Haze", "pylon", (60, 60, 9), 225, 10, (4.2, 2.7, 7.3), "Haze1"),
            fixture(6, "Speaker", "pylon", (80, 80, 70), 225, -5, (6.4, 3.3, 2.1), "Speaker1"),
            fixture(7, "Wash", "drum", (WASH_R * math.cos(math.radians(WASH_AZ)),
                                        WASH_R * math.sin(math.radians(WASH_AZ)), 50), WASH_AZ + 180, -30,
                    (2.5, 1.8, 1.8), "Wash1", source=False),
            fixture(8, "Reveal", "platform", (10, 0, 5), 0, 0, (5, 1, 1), "Reveal1"),
        ],
        "Sensors": [{"Id": "mock.rig_sensor.001", "Position": (60, 0, 110)}],
        "Monitors": [{"Id": "mock.perimeter_monitor.001", "Position": (220, 10, 17)}],
    }


def col(key, name):
    return sr.FIELDS[key].index(name)


def build(tables):
    rs = locks.Writer(sr.Rows(), locks.PIECE_FIXTURES, FINISH)   # the section's writer: it refuses an unlocked part
    out = spf.rows(rs, tables)
    return rs, out, rs.decoded()


def raises(tables):
    try:
        build(tables)
    except ValueError:
        return True
    return False


def models_named(t, name):
    return [i + 1 for i, m in enumerate(t[sr.KEY_MODELS]) if m[col(sr.KEY_MODELS, "name")] == name]


def subtree(t, root):
    """root and every model under it."""
    parent = col(sr.KEY_MODELS, "parent")
    out, grew = {root}, True
    while grew:
        grew = False
        for i, m in enumerate(t[sr.KEY_MODELS]):
            if m[parent] in out and i + 1 not in out:
                out.add(i + 1)
                grew = True
    return out


def test_rig(t, out):
    rig = t[sr.KEY_MODELS][out["Rig"] - 1]
    check("Rig is named Rig at the section's top", rig[0] == spf.RIG_MODEL and rig[1] == 0, repr(rig[:2]))
    check("Rig is atomic", rig[col(sr.KEY_MODELS, "stream")] == sr.STREAM_ATOMIC)
    check("Rig carries no show attribute or tag (the Luau side applies them)",
          rig[col(sr.KEY_MODELS, "attrs")] == {} and rig[col(sr.KEY_MODELS, "tags")] == [], repr(rig[3:5]))
    kids = [m[0] for m in t[sr.KEY_MODELS] if m[1] == out["Rig"]]
    want = [NAMES["Group"][k] for k in spf.GROUP_ORDER]
    check("Rig holds one model per built group, in order", kids == want, repr(kids))


def test_fixture_models(t, out, tables):
    attrs_col = col(sr.KEY_MODELS, "attrs")
    built = [f for f in tables["Fixtures"] if f["Group"] != NAMES["Group"]["Platform"]]
    for f in built:
        found = models_named(t, f["BindingKey"])
        check("one model named %s" % f["BindingKey"], len(found) == 1, repr(found))
        if len(found) != 1:
            continue
        m = t[sr.KEY_MODELS][found[0] - 1]
        parent = t[sr.KEY_MODELS][m[1] - 1]
        check("%s sits in its group's model" % f["BindingKey"], parent[0] == f["Group"] and parent[1] == out["Rig"])
        want = {spf.ATTR_ID: f["Id"], spf.ATTR_FAMILY: f["Family"], spf.ATTR_GROUP: f["Group"],
                spf.ATTR_SECTOR: f["Sector"]}
        check("%s's attributes" % f["BindingKey"], m[attrs_col] == want, repr(m[attrs_col]))
    check("the platform row builds nothing", models_named(t, "Reveal1") == [])


def test_pivots(t, tables):
    pa, pv = col(sr.KEY_MODELS, "pivotAttr"), col(sr.KEY_MODELS, "pivot")
    for f in tables["Fixtures"]:
        if f["Family"] != NAMES["Family"]["Head"]:
            continue
        head = models_named(t, f["BindingKey"])[0]
        pans = [i + 1 for i, m in enumerate(t[sr.KEY_MODELS]) if m[1] == head and m[0] == spf.PAN_MODEL]
        check("%s has one Pan" % f["BindingKey"], len(pans) == 1)
        if len(pans) != 1:
            continue
        tilts = [i + 1 for i, m in enumerate(t[sr.KEY_MODELS]) if m[1] == pans[0] and m[0] == spf.TILT_MODEL]
        check("%s's Pan holds one Tilt" % f["BindingKey"], len(tilts) == 1)
        pan, tilt = t[sr.KEY_MODELS][pans[0] - 1], t[sr.KEY_MODELS][tilts[0] - 1]
        p = f["Position"]
        check("%s's Tilt pivot is the tilt axis" % f["BindingKey"],
              tilt[pa] == spf.PIVOT_ATTR and tilt[pv] == [p["x"], p["y"], p["z"], f["Yaw"], 0, 0], repr(tilt[pv]))
        check("%s's Pan pivot is above the tilt axis on its line" % f["BindingKey"],
              pan[pa] == spf.PIVOT_ATTR and pan[pv][:2] == [p["x"], p["y"]] and pan[pv][2] > p["z"]
              and pan[pv][3:] == [f["Yaw"], 0, 0], repr(pan[pv]))
        parts = [r for r in t[sr.KEY_PARTS] if r[col(sr.KEY_PARTS, "model")] == tilts[0]]
        check("%s's Tilt holds its lens" % f["BindingKey"], len(parts) > 0)


def test_dark(t):
    lights = t.get(sr.KEY_LIGHTS, [])
    beams = t.get(sr.KEY_BEAMS, [])
    emitters = t.get(sr.KEY_EMITTERS, [])
    check("lights built", len(lights) > 0)
    check("every light is dark", all(not l[col(sr.KEY_LIGHTS, "enabled")] for l in lights))
    check("every beam is dark", len(beams) > 0 and all(not b[col(sr.KEY_BEAMS, "enabled")] for b in beams))
    check("every emitter is dark", all(not e[col(sr.KEY_EMITTERS, "enabled")] for e in emitters))
    kinds = sorted(l[1] for l in lights)
    want = sorted(sr.LIGHT_KIT + k for k in (spf.LIGHT_HEAD, spf.LIGHT_HEAD, spf.LIGHT_LEDBAR, spf.LIGHT_WASH))
    check("one kit light per head, bar and wash", kinds == want, repr(kinds))


def attachment_plan(t, index):
    """An attachment's plan point: its offsets are along sx, along sy and up, so its Position is (ox, oz, -oy) in the
    part's Roblox space (rows.md), placed by the builder's composition."""
    _, _, ox, oy, oz = t[sr.KEY_ATTACHMENTS][index - 1]
    return sr._to_plan(t[sr.KEY_PARTS][a_part(t, index) - 1], (ox, oz, -oy))


def a_part(t, index):
    return t[sr.KEY_ATTACHMENTS][index - 1][0]


def test_lasers(t, tables):
    laser = models_named(t, "Laser1")[0]
    beams = [b for b in t[sr.KEY_BEAMS] if t[sr.KEY_PARTS][b[0] - 1][col(sr.KEY_PARTS, "model")] == laser]
    check("the laser has its beams", len(beams) == spf.LASER["BEAMS"], repr(len(beams)))
    names = [t[sr.KEY_ATTACHMENTS][b[3] - 1][1] for b in beams]
    check("its targets are Target1..n", names == ["%s%d" % (spf.ATT_TARGET, i + 1) for i in range(len(beams))])
    p = tables["Fixtures"][2]["Position"]
    lows = []
    for b in beams:
        o, e = attachment_plan(t, b[1]), attachment_plan(t, b[3])
        check("a laser beam starts at its lens face", math.dist(o, (p["x"], p["y"], p["z"])) < TOL, repr(o))
        lows.append(min(o[2], e[2]))
    check("no laser beam drops under LaserMinZ", min(lows) >= LASER_MIN_Z - TOL, repr(lows))
    check("the low beams clip at LaserMinZ", any(abs(z - LASER_MIN_Z) < TOL for z in lows), repr(lows))
    low = copy.deepcopy(mock())
    low["Fixtures"][2]["Position"]["z"] = LASER_MIN_Z - 1
    check("a laser under LaserMinZ is refused", raises(low))


def test_head_beams(t):
    head = models_named(t, "Head1")[0]
    sub = subtree(t, head)
    beams = [b for b in t[sr.KEY_BEAMS] if t[sr.KEY_PARTS][b[0] - 1][col(sr.KEY_PARTS, "model")] in sub]
    check("a head has its Core and Glow beams", len(beams) == 2)
    o, e = attachment_plan(t, beams[0][1]), attachment_plan(t, beams[0][3])
    check("a head's beam falls straight down from its lens",
          abs(o[0] - e[0]) < TOL and abs(o[1] - e[1]) < TOL and e[2] < o[2], repr((o, e)))
    kit, tc = spf._kit(), col(sr.KEY_BEAMS, "transparency")
    check("a head's Core and Glow take Kit's BEAM_T and BEAM_GLOW_T",
          [b[tc] for b in beams] == [kit["core_t"], kit["glow_t"]], repr([b[tc] for b in beams]))
    laser = models_named(t, "Laser1")[0]
    lasers = [b for b in t[sr.KEY_BEAMS] if t[sr.KEY_PARTS][b[0] - 1][col(sr.KEY_PARTS, "model")] == laser]
    check("a laser's beams take Kit's LASER_T", all(b[tc] == kit["laser_t"] for b in lasers))


def test_mounts(t, out, tables):
    names = {n[0]: n[1] for n in t[sr.KEY_PART_NAMES]}
    family_key = {v: k for k, v in NAMES["Family"].items()}
    for f in tables["Fixtures"]:
        found = models_named(t, f["BindingKey"])
        if len(found) == 0:
            continue
        surface = tables["Mounts"][f["Mount"]]
        role = spf.MOUNT_PART[(family_key[f["Family"]], surface["Kind"])]
        sub = subtree(t, found[0])
        parts = [r for i, r in enumerate(t[sr.KEY_PARTS], 1)
                 if r[col(sr.KEY_PARTS, "model")] in sub and names.get(i) == role]
        gaps = [spf.mount_gap(r, surface) for r in parts]
        check("%s's %s touches its mount" % (f["BindingKey"], role), len(parts) > 0 and max(gaps) < TOL, repr(gaps))
    head = models_named(t, "Head1")[0]
    sizes = [r for i, r in enumerate(t[sr.KEY_PARTS], 1)
             if r[col(sr.KEY_PARTS, "model")] in subtree(t, head) and names.get(i) == spf.PART["BASE"]]
    check("the ring head is built at its full size", len(sizes) == 1 and abs(
        sizes[0][col(sr.KEY_PARTS, "sx")] - spf.HEAD["BASE_L"] * HEAD1_SIZE[0]) < TOL)
    check("hang_reach knows heads and lasers only", raises_value(lambda: spf.hang_reach("Wash", HEAD1_SIZE, 0)))


def raises_value(fn):
    try:
        fn()
    except ValueError:
        return True
    return False


def test_mount_refusals():
    lost = mock()
    del lost["Mounts"]["mock.mount.001"]
    check("a fixture whose Mount has no surface is refused", raises(lost))
    low = mock()
    low["Mounts"]["mock.mount.001"]["Z"] = HEAD1_Z + spf.hang_reach(spf.HUNG_HEAD, HEAD1_SIZE, -90) - HANG_SPARE
    check("a head with too little room under its band is refused", raises(low))
    bar = mock()
    bar["Mounts"]["mock.mount.004"]["Z"] = tables_position(bar, 3)[2]
    check("an LED bar whose top passes its band is refused", raises(bar))
    wrong = mock()
    wrong["Mounts"]["mock.mount.004"] = dict(FASCIA)
    check("an LED bar on a fascia is refused", raises(wrong))


def tables_position(tables, i):
    p = tables["Fixtures"][i]["Position"]
    return p["x"], p["y"], p["z"]


def test_haze(t):
    haze = models_named(t, "Haze1")[0]
    em = t.get(sr.KEY_EMITTERS, [])
    check("one haze emitter", len(em) == 1 and em[0][1] == sr.EMITTER_HAZE, repr(em))
    part = em[0][0]
    names = {n[0]: n[1] for n in t[sr.KEY_PART_NAMES]}
    check("the emitter is on the haze's outlet",
          t[sr.KEY_PARTS][part - 1][col(sr.KEY_PARTS, "model")] == haze and names[part] == spf.PART["OUTLET"])


def test_non_show(t, out, tables):
    sensors = t[sr.KEY_MODELS][out["Sensors"] - 1]
    check("Sensors sits beside the Rig", sensors[0] == spf.SENSORS_MODEL and sensors[1] == 0)
    for p in tables["Sensors"] + tables["Monitors"]:
        found = models_named(t, p["Id"])
        check("one model for %s" % p["Id"], len(found) == 1)
        m = t[sr.KEY_MODELS][found[0] - 1]
        check("%s is in Sensors and tagged non-show" % p["Id"], m[1] == out["Sensors"] and m[4] == [spf.NON_SHOW_TAG])
    check("nothing non-show under the Rig",
          not any(spf.NON_SHOW_TAG in t[sr.KEY_MODELS][i - 1][4] for i in subtree(t, out["Rig"])))
    mon = models_named(t, tables["Monitors"][0]["Id"])[0]
    zs = [z for i, r in enumerate(t[sr.KEY_PARTS]) if r[col(sr.KEY_PARTS, "model")] == mon
          for z in (c[2] for c in sr.corners(r))]
    check("a monitor's mast stands on the floor", abs(min(zs) - FLOOR_Z) < TOL, repr(min(zs)))
    under = copy.deepcopy(mock())
    x, y, _ = under["Monitors"][0]["Position"]
    under["Monitors"][0]["Position"] = (x, y, FLOOR_Z)
    check("a monitor with no room for its mast is refused", raises(under))


def test_parts(rs, t, tables):
    meta = t[sr.KEY_META]
    by_model = {}
    for r in t[sr.KEY_PARTS]:
        by_model.setdefault(r[col(sr.KEY_PARTS, "model")], []).append(r)
    finishes = set(FINISH.values())
    check("every part's finish comes from the Finish table",
          all(r[col(sr.KEY_PARTS, "finish")] in finishes for r in t[sr.KEY_PARTS]))
    # catches a part locked that gives light, or one left editable that gives none (a housing, yoke, clamp or bolt)
    wrong = locks.misflagged(t, FINISH)
    check("every part locked but the lights (the lens finish's parts and the haze outlet)", wrong == [],
          repr(wrong[:5]))
    check("every part names its Meta", all(r[col(sr.KEY_PARTS, "meta")] > 0 for r in t[sr.KEY_PARTS]))
    check("every model within the part cap",
          all(rs.parts_in(m) <= spf.MODEL_PART_CAP for m in range(len(t[sr.KEY_MODELS]) + 1)))
    for f in tables["Fixtures"]:
        found = models_named(t, f["BindingKey"])
        if len(found) == 0:
            continue
        want = f.get("SourceObjectId", f["Id"])
        ids = {meta[r[col(sr.KEY_PARTS, "meta")] - 1][0] for m in subtree(t, found[0]) for r in by_model.get(m, [])}
        check("%s's parts carry SourceObjectId %s" % (f["BindingKey"], want), ids == {want}, repr(ids))
    names = {n[0] for n in t[sr.KEY_PART_NAMES]}
    check("every part is named", names == set(range(1, len(t[sr.KEY_PARTS]) + 1)))


POST_TOP, POST_SIDE, POST_TILT = 12, 2, 28  # a deck post's top under LaserMinZ, its section and its laser's tilt
POST_SET = "Centre"
POST_XY, POST_YAW = (-50, 50), 45  # the post's plan centre and its laser's (and its square's) yaw


PROJECTOR_SIZE = (2.4, 2.9, 1.5)  # the mock's Detail.Fixture projector, which sets the bar unit's lens height


def post_mock(stage):
    """The mock with one more laser, of a stage set, standing on a post whose top is under LaserMinZ."""
    tables = mock()
    tables["Detail"][spf.DETAIL_FIXTURE] = {spf.PROJECTOR: PROJECTOR_SIZE}
    z = POST_TOP + spf.standing_rise(PROJECTOR_SIZE, POST_TILT)
    row = fixture(9, "Laser", "ring", (*POST_XY, z), POST_YAW, POST_TILT, spf.bar_size(), "Laser2")
    row["Set"] = POST_SET
    tables["Fixtures"].append(row)
    tables["Mounts"]["mock.mount.009"] = {"Kind": spf.MOUNT_TOP, "Corners": box_corners(
        (*POST_XY, POST_TOP / 2), (POST_SIDE, POST_SIDE, POST_TOP), POST_YAW)}
    if stage:
        tables["StageSets"] = [POST_SET]
    return tables


def _bar_checks(t, names, sub, tables):
    """test_post_laser's bar unit checks: its lenses, its stem between flange and housing, its housing at bar_plan and
    its flange inside the post's top."""
    unit = spf._kit_unit(spf._kit_text())
    n, pitch = unit["lenses"], unit["pitch"]
    parts = {}
    for i in range(1, len(t[sr.KEY_PARTS]) + 1):
        if t[sr.KEY_PARTS][i - 1][col(sr.KEY_PARTS, "model")] in sub:
            parts.setdefault(names.get(i), []).append(i)
    lens, row_mates = parts.get(spf.PART["LENS"], []), parts.get(spf.PART["LENS_ROW"], [])
    held = {a[0] for a in t[sr.KEY_ATTACHMENTS]}
    check("a bar unit has one Lens and LASER_UNIT_LENSES - 1 row-mates, only the Lens holding attachments",
          len(lens) == 1 and len(row_mates) == n - 1 and lens[0] in held
          and not any(i in held for i in row_mates), repr((lens, row_mates)))

    def cs(i):
        return sr.corners(t[sr.KEY_PARTS][i - 1])

    def mid(i):
        return tuple(sum(c[k] for c in cs(i)) / len(cs(i)) for k in range(3))

    centre = mid(lens[0]) if len(lens) == 1 else (0.0, 0.0, 0.0)
    gaps = sorted(math.dist(mid(i), centre) for i in row_mates)
    want = sorted(k * pitch for k in range(1, n // 2 + 1) for _ in (-1, 1))
    check("the Lens stands in the centre of its row, the row-mates a pitch apart at its height",
          len(gaps) == len(want) and all(abs(g - w) < TOL for g, w in zip(gaps, want))
          and all(abs(mid(i)[2] - centre[2]) < TOL for i in row_mates), repr(gaps))
    one = [parts.get(spf.PART[k], []) for k in ("HOUSING", "STEM", "FLANGE")]
    if not all(len(p) == 1 for p in one):
        check("a bar unit has one housing, one stem and one flange", False, repr(one))
        return
    housing, stem, flange = (p[0] for p in one)

    def z_span(i):
        return min(c[2] for c in cs(i)), max(c[2] for c in cs(i))

    check("the stem meets the flange's top and the housing's underside",
          abs(z_span(stem)[0] - z_span(flange)[1]) < TOL and abs(z_span(stem)[1] - z_span(housing)[0]) < TOL,
          repr((z_span(flange), z_span(stem), z_span(housing))))
    row = tables["Fixtures"][-1]
    p = row["Position"]
    plan = spf.bar_plan((p["x"], p["y"], p["z"]), row["Yaw"])
    check("the housing stands where bar_plan puts it", math.dist(mid(housing)[:2], plan) < TOL,
          repr((mid(housing)[:2], plan)))
    t_yaw = math.radians(-POST_YAW)
    local = [((c[0] - POST_XY[0]) * math.cos(t_yaw) - (c[1] - POST_XY[1]) * math.sin(t_yaw),
              (c[0] - POST_XY[0]) * math.sin(t_yaw) + (c[1] - POST_XY[1]) * math.cos(t_yaw)) for c in cs(flange)]
    check("the flange lies inside its post's top, clear of its sides",
          all(abs(v) < POST_SIDE / 2 - TOL for q in local for v in q), repr(local))


def test_post_laser():
    tables = post_mock(True)
    _, _, t = build(tables)
    names = {n[0]: n[1] for n in t[sr.KEY_PART_NAMES]}
    sub = subtree(t, models_named(t, "Laser2")[0])
    surface = tables["Mounts"]["mock.mount.009"]
    role = spf.MOUNT_PART[("Laser", spf.MOUNT_TOP)]
    flange = [r for i, r in enumerate(t[sr.KEY_PARTS], 1)
              if r[col(sr.KEY_PARTS, "model")] in sub and names.get(i) == role]
    gaps = [spf.mount_gap(r, surface) for r in flange]
    check("a post laser's flange sits exactly on its post's top at standing_rise", len(flange) == 1 and max(gaps) < TOL,
          repr(gaps))
    walls = [i for i in range(1, len(t[sr.KEY_PARTS]) + 1)
             if t[sr.KEY_PARTS][i - 1][col(sr.KEY_PARTS, "model")] in sub and names.get(i) == spf.PART["WALL_PLATE"]]
    check("a post laser has no wall bracket", len(walls) == 0, repr(walls))
    _bar_checks(t, names, sub, tables)
    high = post_mock(True)
    high["Fixtures"][-1]["Position"]["z"] += 0.1
    _, _, th = build(high)
    sub_h = subtree(th, models_named(th, "Laser2")[0])
    names_h = {n[0]: n[1] for n in th[sr.KEY_PART_NAMES]}
    off = [spf.mount_gap(r, high["Mounts"]["mock.mount.009"]) for i, r in enumerate(th[sr.KEY_PARTS], 1)
           if r[col(sr.KEY_PARTS, "model")] in sub_h and names_h.get(i) == role]
    check("a post laser over its standing_rise reads as off its top", len(off) == 1 and abs(off[0] - 0.1) < TOL,
          repr(off))
    check("a stage set's lens under LaserMinZ is refused when the set isn't in StageSets", raises(post_mock(False)))


def test_refusals():
    tilted = mock()
    tilted["Fixtures"][0]["Tilt"] = -80
    check("a head not at rest straight down is refused", raises(tilted))
    dup = mock()
    dup["Fixtures"][1]["BindingKey"] = "Head1"
    check("a repeated binding key is refused", raises(dup))
    odd = mock()
    odd["Fixtures"][0]["Family"] = "Strobe"
    check("an unknown family is refused", raises(odd))


def main():
    tables = mock()
    rs, out, t = build(tables)
    test_rig(t, out)
    test_fixture_models(t, out, tables)
    test_pivots(t, tables)
    test_dark(t)
    test_lasers(t, tables)
    test_head_beams(t)
    test_haze(t)
    test_non_show(t, out, tables)
    test_parts(rs, t, tables)
    test_mounts(t, out, tables)
    test_refusals()
    test_mount_refusals()
    test_post_laser()
    counts = ", ".join("%s %s" % (k, "/".join(str(n) for n in v)) for k, v in out["PartsByFamily"].items())
    print("DONE %s seoul_production_fixtures, %d failed; parts per unit: %s"
          % ("FAIL" if failures else "PASS", len(failures), counts))
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
