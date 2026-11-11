#!/usr/bin/env python3
"""The stadium site's shared frame (seoul_landscape): the district's and the house's values it reads, the design
values (D), the finishes, layers and piece kinds, the Site (the archive's outlines and the district-facing values),
the Out writer (chunked part rows, the tops and solids the checks read, the pieces, openings and paths), the locks
(docs/ops/gates.md "Structural lock": Fam, the part families Out writes; FAMILY_FLAGS, the flags each family's parts
carry, LOCKED for all; EDITABLE_FINISHES, the light finishes, which need none; required_flags(family, finish); Out
refuses a part without them, ValueError naming the family, finish and missing flags), the
shared path and pad builders, and the service heads' fit to the other owners: the road's last leg's band ending short
of a head (dead_end_bands), the roof's overhangs (eave_strip) and the door's face and span (door_face, door_rect,
door_span, span_blocker, head_door_point). Pure
Python 3. The design and its levels are seoul_landscape.py's docstring.
"""
import math
import re
import runpy
import sys
from pathlib import Path
from types import MappingProxyType

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the site's sibling modules
from seoul_landscape_geom import (  # noqa: E402
    BAND_EPS, MIN_PIECE, band_yrange, box_poly, ccw, clip_all, clip_fit, convex_parts, dist_poly_poly, grow_box,
    in_poly, overlap, poly_center, strip_reach,
)

SP = runpy.run_path(str(HERE / "seoul_plan.py"), run_name="notmain")     # the plan core (ctx, CHUNK, the landmarks)
ROWS = SP["ROWS"]                                                       # seoul_rows (the shared row writer)
DP = runpy.run_path(str(HERE / "district_plan.py"), run_name="notmain")  # the district: levels, paving, street pieces

G = DP["G"]
DPL = DP["DETAIL_PLACES"]
STREET = DP["STREET"]
ROAD_Z = G["road_z"]
MAX_PART = G["max_part"]
JOINT = DPL["joint_w"]               # a paving joint (the house's 0.1 between 8 x 8 tiles)
GRID = DPL["joint_step"]             # the house's 8-stud tile grid
BAND = DPL["band_w"]                 # a band of the darker paving
BAND_EVERY = DPL["band_every"]       # every second grid line a band
CHUNK = SP["CHUNK"]
KIT_NUMBER = re.compile(r"[\d.eE+\-*/() ]+")


def kit_detail(name, seen=()):
    """A Kit.Detail number from Kit's text: a plain `NAME = n,` entry or `Kit.Detail.NAME = <arithmetic on others>`."""
    text = DP["kit_text"]()
    m = re.search(r"^\t" + name + r" = (-?[\d.]+),", text, re.M)
    if m:
        return float(m.group(1))
    m = re.search(r"^Kit\.Detail\." + name + r" = ([^\n]+?)\s*(?:--.*)?$", text, re.M)
    if m is None or name in seen:
        raise ValueError(f"seoul_landscape: Kit.Detail.{name} isn't a number Kit's text gives")
    expr = re.sub(r"Kit\.Detail\.(\w+)", lambda k: repr(kit_detail(k.group(1), seen + (name,))), m.group(1))
    if not KIT_NUMBER.fullmatch(expr):
        raise ValueError(f"seoul_landscape: Kit.Detail.{name} = {expr} isn't arithmetic")
    return float(eval(expr))   # numbers and operators only (checked above)


SET = kit_detail("COPLANAR_SET")     # an overlay's step over what it covers
BRASS_W = kit_detail("BRASS_LINE")   # a brass line's width in the paving (the district's axis line)
DOOR_H = DP["plan_scalar"]("DOOR_H")


def L(n):
    """The top of overlay layer n: n coplanar steps over the paving."""
    return n * SET


# Finishes (answer 20: existing swatches only; the district's paving: Stone slabs, Paving bands, Concrete joints)
P = ROWS["FINISH_PALETTE"]
F_SLAB, F_BAND, F_BED, F_DARK = P + "Stone", P + "Paving", P + "Concrete", P + "BlackStone"
F_BRASS, F_LAWN, F_YARD, F_YARD_BED = P + "Brass", P + "Lawn", P + "Concrete", P + "Charcoal"
F_MARK, F_GLASS, F_BRONZE, F_GLOW, F_INK = P + "Ceramic", P + "Glass", P + "Fin", P + "Glow", P + "Hood"
FLAG_S, FLAG_D, FLAG_N = ROWS["FLAG_STRUCTURAL"], ROWS["FLAG_DECOR"], ROWS["FLAG_NO_SHADOW"]
SIGN_FONT = "LabelFont"              # Kit.Display's in-world display face
FACE_RIGHT, FACE_LEFT, FACE_FRONT, FACE_BACK = "Right", "Left", "Front", "Back"   # Enum.NormalId: local +X, -X,
# -Z (plan yaw + 90), +Z (plan yaw - 90)
DOOR_SOUND = "Flush"                 # Kit.Sound.Doors key
PAVILION_LIGHT = ROWS["LIGHT_KIT"] + "ShopDown"   # Kit.Light.ShopDown: the pavilion's ceiling light


class Fam:
    """The part families Out writes: its chunk models' name prefixes (a door leaf's gate model is the head's name and
    DOOR)."""
    PLAZA_SLABS, PLAZA_BANDS, PLAZA_KERB = "PlazaSlabs", "PlazaBands", "PlazaKerb"
    PLAZA_BED, PLAZA_FOOT = "PlazaBed", "PlazaFoot"
    ENTRY, EXITS, PATHS, WALKS, KERBS = "Entry", "Exits", "Paths", "Walks", "Kerbs"
    YARD, SERVICE, LAWN, DOOR = "Yard", "Service", "Lawn", "Door"


FAMILIES = tuple(v for k, v in vars(Fam).items() if not k.startswith("_"))
# The locks (docs/ops/gates.md "Structural lock"): every family's parts are locked; a part that gives light stays
# editable. The site's planting (the trees, the planters' shrubs) is its Pieces, which SeoulSite builds and leaves
# editable; its lawn is ground, walked on, and locked as paving is.
LOCKED = FLAG_S
FAMILY_FLAGS = MappingProxyType({fam: LOCKED for fam in FAMILIES})
EDITABLE_FINISHES = (F_GLOW,)        # light: editable in any family


def required_flags(family, finish):
    """The flags a part of `family` in `finish` carries at least: FAMILY_FLAGS[family], or none for an
    EDITABLE_FINISHES finish (ValueError on a family outside FAMILIES)."""
    if family not in FAMILY_FLAGS:
        raise ValueError(f"seoul_landscape: unknown part family {family!r} (Fam)")
    return "" if finish in EDITABLE_FINISHES else FAMILY_FLAGS[family]


# Piece kinds (StreetKit's constructors; SeoulNames.Site.Pieces' values, in this order)
TREE, GRATE, LAMP, BENCH, BOLLARD, BIN, PLANTER = "tree", "grate", "lamp", "bench", "bollard", "bin", "planter"
PIECE_KINDS = (TREE, GRATE, LAMP, BENCH, BOLLARD, BIN, PLANTER)
# about the parts each piece builds, for the printed estimate only (the offline Luau test counts the real ones)
PIECE_PARTS = {TREE: 60, GRATE: 5, LAMP: 11, BENCH: 15, BOLLARD: 3, BIN: 4, PLANTER: 12}
KEY_PIECES, KEY_KINDS, KEY_LOWEST = "Pieces", "PieceKinds", "Lowest"
SITE_SHARE = (12000, 25000)          # the site's aimed share of answer 39 item 6's 15,000 to 35,000 (the district
BUDGET_TOP = 35000                   # side adds the boulevard)

# The design, in studs (s1's proposal, the approved scope)
D = dict(
    plaza_r=340,          # the ring plaza's outer edge
    foot=4,               # the dark-stone foot course at the drum's foot, the brass line on its outer edge
    kerb=2,               # the dark-stone kerb ring at the plaza's edge
    kerb_arc=2 * GRID, foot_arc=GRID, band_arc=2 * GRID,   # their pieces' arcs at most
    bed_ring=30, bed_arc=30,                               # the plaza's joint bed: rings this deep, pieces this long
    tile_t=0.3,           # a slab's thickness: 9 cm stone on its bed
    min_piece=MIN_PIECE,  # a cut piece narrower than this is left out (the overlay over the cut covers it)
    border=3,             # the entry plaza's dark-stone borders, over the ring's cut courses
    collar=4,             # the dark-stone collar round each portal column
    walk=12,              # the walks along each gallery's flanks and round each tower's foundation
    primary=12, path=8,   # path widths: primary routes, other footpaths
    pad=2,                # a junction pad's reach past the paths it joins
    link=76,              # the boulevard's links run this far (a boulevard's width) off its sidewalks
    link_in=18,           # the links' legs this far in from the service road's walk
    lawn_strip=GRID,      # the lawn's tiles run east-west in strips this deep (stepped edges under the walks)
    lawn_ring=12,         # a polar ring of lawn this far past the plaza's edge, under the strips' stepped ends
    tree_r=325, tree_arc=40,   # the ring of trees in grates and its pitch along the arc
    tree_clear=12,        # a grove tree's trunk this far from any path, building or foundation at least
    tree_pitch=18,        # grove trees this far apart at least
    groves=12, grove_r=55, seed=4207,   # grove centres, their reach and the draw
    lamp_step=40, lamp_off=1.5,   # lamps along the grounds' paths and walks: this far apart, this far off the edge
    exit_band_out=2,      # each exit's threshold slab this much wider than its route each side
    threshold=6,          # the threshold slab's depth out from the drum
    bollard_off=1.5,      # an exit's bollards stand this far outside its band, near the plaza's edge
    entry_bollard=6,      # bollards across the boulevard's end, this far apart
    yard_panel=20,        # the yard's concrete pour panels
    mark=0.5, mark_in=2, bay=14, bay_d=40, bays=3,   # yard markings: line width, inset, truck bays
    booth=(8, 8, 9, 1),   # the guard booth: width, depth, height, base
    pavilion_h=14,        # a service head's walls' height
    wall=1, roof=1, door=6,   # its walls, roof and door width
    rail_h=3.5, post=0.3,   # the ramp's guard rail: its height and a post's side
    totem=(3, 1, 12, 0.6, 0.4),   # the wayfinding totem: width, depth, height, base, cap
    sign_h=0.8, sign_t=0.1, sign_gap=0.3,   # a lettered plate's height, its proud depth, the gap between rows
    glyph=1.25, stroke=0.75,   # the wordmark inlay: a glyph unit and its stroke width
    hole_tol=0.4,         # the coverage check: a gap this near a top is a joint (the polar courses' joints taper open
                          # to about 0.35 where a band's and a course's chords meet; the bed shows through, as grout)
    walk_step=4,          # the walkability flood's cell
    frame=6,              # the dark-stone kerb round each opening s5 builds a head on, the ramp's trench and the heads,
                          # and along each tower's faces over the plaza (every course cut against a tower ends under it)
    approach=16,          # a dark-stone landing this wide and deep before a door s5's head opens onto the site
    rail_step=4,          # the ramp's guard rail: a post this far apart
    kerb_step=1,          # where an owner crosses a kerb, the kerb runs in lengths this short, each cut clear of it
)
D["lawn_drop"] = D["tile_t"] + SET   # the lawn's top: a step under the paving's bed, so no joint shows grass

# Overlay layers (L(n) tops)
L_FOOT, L_EXIT, L_EXIT_LINE, L_THRESHOLD, L_THRESHOLD_LINE, L_WALK, L_BORDER = 1, 2, 3, 3, 4, 3, 5
L_COLLAR, L_PAD, L_AXIS, L_INLAY, L_LETTER, L_MARK, L_BAY, L_FRAME = 1, 1, 2, 2, 3, 1, 2, 4
L_FACE = 5                # the kerb along a tower's faces; a corner piece over the next face's kerb one step over it


CLEAR_STEPS = 48                     # halvings in clear_line: its line within a hair (2^-48 of a setback) of the least


def tower_parts(footprints, part):
    """The towers' polygons of one part (seoul_plan's PART_TOWER or PART_GALLERY), CCW, in TOWER_NAMES order."""
    return [ccw(f[SP["FP_POINTS"]]) for name in SP["TOWER_NAMES"].values() for f in footprints
            if f[SP["FP_NAME"]] == name and f[SP["FP_PART"]] == part]


def clear_line(polys, run, gap):
    """The least y at which a line over run (x0, x1) stands at least gap off every polygon below it (the nearest face
    or corner, in any direction), found by halving between the polygons' top over the run and that plus gap."""
    over = [band_yrange(p, *run) for p in polys]
    lo = max((b[1] for b in over if b is not None), default=max(q[1] for p in polys for q in p))
    hi = max(lo, max(q[1] for p in polys for q in p)) + gap

    def clear(y):
        return min(dist_poly_poly(p, [(x, y) for x in run]) for p in polys) >= gap
    for _ in range(CLEAR_STEPS):
        mid = (lo + hi) / 2
        lo, hi = (lo, mid) if clear(mid) else (mid, hi)
    return hi


class Site:
    """What the tables and the checks read: the archive's outlines, the towers' footprints (district["footprints"]),
    the district's values and the site's frame."""

    def __init__(self, ctx, district):
        self.ctx, self.d = ctx, district
        self.cx, self.cy = ctx.root.x, ctx.root.y
        self.drum = ctx.studs(ctx.constants["stadium_outer_radius"])
        role = ctx.role
        self.galleries = tower_parts(district["footprints"], SP["PART_GALLERY"])
        self.columns = [ccw(ctx.outline(o)) for o in role("portal_column")]
        self.foundations = tower_parts(district["footprints"], SP["PART_TOWER"])   # simple CCW, convex or not
        self.tower_names = [f[SP["FP_NAME"]] for name in SP["TOWER_NAMES"].values() for f in district["footprints"]
                            if f[SP["FP_NAME"]] == name and f[SP["FP_PART"]] == SP["PART_TOWER"]]
        # each footprint as convex pieces (convex_parts), for the cuts and overlaps that take convex polygons only
        self.foundation_parts = [convex_parts(f) for f in self.foundations]
        self.solid_parts = [q for parts in self.foundation_parts for q in parts]
        # the tower north of the axis (seoul_plan.side_tower, by position, answer 109): the north promenade keeps the
        # setback off it and runs from over it
        self.north_name = SP["TOWER_NAMES"][SP["side_tower"](ctx, SP["SIDE_NORTH"])]
        # the tower east of the drum and its centre's x (seoul_plan.tower_centre, the area centroid): the north
        # promenade runs to over it
        east = SP["side_tower"](ctx, SP["SIDE_EAST"])
        self.east_name = SP["TOWER_NAMES"][east]
        self.east_x = SP["tower_centre"](ctx, east)[0]
        self.footings = [ctx.box(o) for o in role("portal_footing")]
        self.exits = list(zip(role("exit_threshold"), role("exit_route")))
        # the exits whose route lands on a tower's face (the lobby's entrance, s2's exit and s4's lobby): route id ->
        # (the tower's name, the radius where the route's width first meets it); the site paves them up to it
        self.exit_lands = {}
        for thr, route in self.exits:
            ang = self.exit_angle(thr)
            half = ctx.studs(route["geometry"]["width_m"]) / 2
            hits = [(r, name) for name, parts in zip(self.tower_names, self.foundation_parts) for poly in parts
                    for r in [strip_reach(poly, (self.cx, self.cy), (math.cos(ang), math.sin(ang)), half)]
                    if r is not None and r < D["plaza_r"]]
            if hits:
                r, name = min(hits)
                self.exit_lands[route["id"]] = (name, r)
        self.entries = role("public_entry_route")
        edge = DP["g_district_bounds"]()
        bv, sr = district["boulevard"], district["service_road"]
        self.reach = sr["half"] + sr["sidewalk"]
        self.legs = [tuple(p) for p in sr["legs"]]
        south = min(y for _, y in self.legs) - self.reach
        # the north promenade's line: the service road's north walk mirrored about the axis, further north where the
        # north tower's footprint near the promenade's run (Site.north_run) needs it to keep the setback; the site's north
        # edge mirrors the south's past it
        south_walk = min(y for _, y in self.legs) + self.reach
        sky = [ccw(f[SP["FP_POINTS"]]) for f in district["footprints"] if f[SP["FP_NAME"]] == self.north_name]
        self.north_link_x, self.north_run = self.north_line()
        mirrored = 2 * self.cy - south_walk
        self.north_extra = max(0.0, clear_line(sky, self.north_run, DP["SETBACK"]) - mirrored)
        self.north_walk = mirrored + self.north_extra
        self.sky_clear = min(dist_poly_poly(p, [(x, self.north_walk) for x in self.north_run]) for p in sky)
        self.bounds = (edge[2], south, edge[2] + G["reach"], 2 * self.cy - south + self.north_extra)
        # the ground's run east of the plate's edge under the east tower (district_plan.g_plate_east), within the site's
        # y band: the lawn, the groves and the walk round the tower's east face run on over it (None: none)
        east = DP["g_plate_east"]()
        self.east = None if east is None else (east[0], max(east[1], south), east[2], min(east[3], self.bounds[3]))
        self.walk_w = (bv[1] - bv[0]) / 2 - DP["ST"]["BV"]["half"]   # the boulevard's sidewalk
        self.end_x = district["boulevard_end_x"]
        # the district's boulevard: its roadway and end walk to the paving's end, its walks to where each ends
        # (boulevard_walk_ends); the forecourt: each walk's strip on from there to the paving's end (None: none)
        ends, w = district["boulevard_walk_ends"], self.walk_w
        x0 = self.bounds[0]
        self.boulevard = [(x0, bv[0], ends[0], bv[0] + w), (x0, bv[0] + w, self.end_x, bv[1] - w),
                          (x0, bv[1] - w, ends[1], bv[1])]
        self.forecourt = [(ends[0], bv[0], self.end_x, bv[0] + w) if ends[0] < self.end_x else None,
                          (ends[1], bv[1] - w, self.end_x, bv[1]) if ends[1] < self.end_x else None]
        self.roads = []
        last = len(self.legs) - 2
        for i, (a, b) in enumerate(zip(self.legs, self.legs[1:])):
            x0, y0, x1, y1 = min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])
            along_x = y0 == y1
            # a leg grows across by its reach; along only at a corner it shares with the next or last leg
            lo, hi = self.reach if i > 0 else 0, self.reach if i < last else 0
            ga, gb = (lo, hi) if (b[0] - a[0] if along_x else b[1] - a[1]) > 0 else (hi, lo)
            if along_x:
                self.roads.append((x0 - ga, y0 - self.reach, x1 + gb, y1 + self.reach))
            else:
                self.roads.append((x0 - self.reach, y0 - ga, x1 + self.reach, y1 + gb))
        self.slot = grow_box(SP["tower_slot"](SP["BAMBOO_PRISM"]), DP["SETBACK"])
        self.yard = tuple(district["yard"])
        self.cuts = [tuple(c) for c in district["plate_cuts"]]
        self.entry_band = box_poly((self.bounds[0] - MAX_PART, bv[0], self.cx, bv[1]))
        self.district_boxes = [*self.boulevard, *self.roads, self.slot]
        # s5's: the truck ramp's open trench (from the road's end north) and the openings it builds heads on
        self.ramp = tuple(district["ramp"])
        # s5's openings on the site (one inside the drum or another owner's outline isn't the site's)
        on_site = [o for o in district["openings"] if self.on_site(((o["x0"] + o["x1"]) / 2, (o["y0"] + o["y1"]) / 2))]
        self.shafts = [((o["x0"], o["y0"], o["x1"], o["y1"]), o["name"]) for o in on_site]
        # the openings whose head (s5's) has a door onto the site: (box, name, the face it opens to: W, S, E or N)
        self.doors = [((o["x0"], o["y0"], o["x1"], o["y1"]), o["name"], o["door"]) for o in on_site
                      if o.get("door") and o["name"] not in district["heads"]]
        # the service heads over s5's stairs (district heads): walls round each opening on the sides no other owner
        # closes, stopping a joint short of one that does (s5's opening may touch it); the door on s5's face (W when
        # none) and on s5's span along it when it gives one (door_span), else centred on the opening
        t = D["wall"]
        self.heads, self.lost_heads = [], []
        self.lost_links = []   # (name, why): each link to a tower's walk that couldn't be placed (the Site check fails)
        for name in district["heads"]:
            over = next((b for b, n in self.shafts if n == name), None)
            if over is None:   # its opening lies inside another owner's outline (a tower's footprint): no head
                print(f"WARN seoul_landscape: s5's {name} lies inside another owner's outline, so its service head "
                      "isn't built")
                self.lost_heads.append(name)
                continue
            sides = [k for k in range(4) if not self.closed(over, k)]
            grow = [t if k in sides else 0.0 for k in range(4)]   # west, south, east, north
            box = (over[0] - grow[0], over[1] - grow[1], over[2] + grow[2], over[3] + grow[3])
            cut = clip_all(((box[0] + box[2]) / 2, (box[1] + box[3]) / 2, (box[2] - box[0]) / 2,
                            (box[3] - box[1]) / 2, 0), self.galleries + self.solid_parts + self.columns, JOINT)
            box = (cut[0] - cut[2], cut[1] - cut[3], cut[0] + cut[2], cut[1] + cut[3])
            # the roof overhangs a walled side by a wall's thickness where no owner stands that near
            eaves = [k for k in sides if not self.closed(box, k)]
            src = next(o for o in on_site if o["name"] == name)
            door = src.get(OPENING_DOOR) or FACE_DEFAULT
            self.heads.append(dict(name=name, box=box, opening=over, walls=sides, eaves=eaves, door=door,
                                   span=door_span(src)))
        self.head_boxes = [h["box"] for h in self.heads]
        # what my surfaces keep off besides the owners: the ramp's long trench (cut straight along) and the small
        # boxes, s5's openings and the heads (carved round)
        self.long_blocks = [box_poly(grow_box(self.ramp, JOINT))]
        self.small_blocks = [box_poly(grow_box(b, JOINT)) for b in [b for b, _ in self.shafts] + self.head_boxes]
        self.blocks = self.long_blocks + self.small_blocks
        self.block_boxes = [self.ramp] + [b for b, _ in self.shafts] + self.head_boxes
        # the road's last leg: its band beside the roadway ends short of a service head it meets (dead_end_bands), so
        # the head's walls stand on the site
        self.roads[-1:] = dead_end_bands(self.roads[-1], self.legs[-2:], sr["half"], self.head_boxes)
        self.district_boxes = [*self.boulevard, *self.roads, self.slot]
        self.lost_doors = []   # (name, why): each head with no face its door clears the other owners on (a FAIL)
        for h in self.heads:
            self.fit_head(h)

    def fit_head(self, head):
        """Head's eaves and door face against the other owners (the roads as dead_end_bands leaves them): the roof
        overhangs only the sides where no owner stands in its overhang (eave_strip); the door on s5's span along s5's
        face when s5 gives one and it can be placed (span_blocker), else (a WARN naming the span) as when s5 gives
        none: centred (door_face) on s5's face when its door clears them, else on the walled face nearest the yard that
        does (a WARN naming the move); on s5's, with a WARN and s.lost_doors (a Site FAIL), when none does."""
        keep_off = [(n, p) for n, p in self.owners() if not in_poly(poly_center(p), box_poly(head["opening"]))]
        head["eaves"] = [k for k in head["eaves"] if not any(
            overlap(box_poly(eave_strip(head["box"], head["opening"], k)), p) for _, p in keep_off)]
        span = head["span"]
        if span is not None:
            why = span_blocker(head, keep_off)
            if why is None:
                return
            print(f"WARN seoul_landscape: {head['name']}'s door span {head['door']} {span[0]:.1f} to {span[1]:.1f} "
                  f"isn't placed ({why}): its door falls back to the centred door")
            head["span"] = None
        toward = ((self.yard[0] + self.yard[2]) / 2, (self.yard[1] + self.yard[3]) / 2)
        given = head["door"]
        face, blocker = door_face(head["box"], head["opening"], head["walls"], given, keep_off, toward)
        if face is None:
            why = f"no walled face clears the other owners for a {D['door']}-wide door ({given}: {blocker})"
            print(f"WARN seoul_landscape: {head['name']}'s door: {why}")
            self.lost_doors.append((head["name"], why))
        elif face != given:
            print(f"WARN seoul_landscape: {head['name']}'s door opens {face}, not {given}: a {D['door']}-wide door on "
                  f"its {given} face meets {blocker}")
            head["door"] = face

    def north_line(self):
        """(x, (x0, x1)): where the north promenade's path down to the north tower runs (over its north side, a
        quarter of a link east of its highest corner, the easternmost of equals, and that far inside its east end), and
        the promenade's run along x, from over that path to over the east tower's centre, each a path's half width and
        a pad past it."""
        sky = self.foundations[self.tower_names.index(self.north_name)]
        top = max(sky, key=lambda p: (p[1], p[0]))
        xw = min(top[0] + D["link"] / 4, max(p[0] for p in sky) - D["link"] / 4)
        reach = D["path"] / 2 + D["pad"]
        return xw, (xw - reach, self.east_x + reach)

    def east_x1(self, y0, y1):
        """The grounds' east edge over the band y0..y1: the ground's run east (Site.east) where the band lies within
        its y range, else the bounds'."""
        e = self.east
        return e[2] if e is not None and e[1] - BAND_EPS <= y0 and y1 <= e[3] + BAND_EPS else self.bounds[2]

    def inside(self, p, margin=0.0):
        """Whether plan point p lies on the grounds (the bounds, or the ground's run east, Site.east), at least margin
        in from their outer edges."""
        x0, y0, x1, y1 = self.bounds
        rects = [self.bounds] + ([(x0, self.east[1], self.east[2], self.east[3])] if self.east is not None else [])
        return any(r[0] + margin <= p[0] <= r[2] - margin and r[1] + margin <= p[1] <= r[3] - margin for r in rects)

    def areas(self):
        """The grounds as rects that tile them: the bounds and the ground's run east (Site.east) when there is one."""
        return [self.bounds] + ([self.east] if self.east is not None else [])

    def tower_of(self, poly):
        """The name of the tower whose footprint poly is."""
        return self.tower_names[self.foundations.index(poly)]

    def on_site(self, p):
        """Whether plan point p lies on the site: outside the drum and every other owner's outline."""
        if math.dist(p, (self.cx, self.cy)) < self.drum:
            return False
        polys = self.galleries + self.foundations + self.columns + [box_poly(b) for b in self.district_boxes]
        return not any(in_poly(p, q) for q in polys)

    def closed(self, box, side):
        """Whether another owner's outline (a gallery, foundation or column) closes side (0 west, 1 south, 2 east,
        3 north) of box within a wall's thickness."""
        x0, y0, x1, y1 = box
        t = D["wall"] + JOINT
        strip = ((x0 - t, y0, x0, y1), (x0, y0 - t, x1, y0), (x1, y0, x1 + t, y1), (x0, y1, x1, y1 + t))[side]
        return any(overlap(box_poly(strip), p, -JOINT) for p in self.galleries + self.solid_parts + self.columns)

    def at(self, ang, rad):
        return self.cx + rad * math.cos(ang), self.cy + rad * math.sin(ang)

    def angle(self, x, y):
        return math.atan2(y - self.cy, x - self.cx)

    def exit_angle(self, thr):
        return self.angle(*self.ctx.outline(thr)[0])

    def owners(self):
        """Every other owner's outline at grade: (name, convex polygon); a tower's footprint as its convex pieces."""
        out = [(f"gallery {i + 1}", p) for i, p in enumerate(self.galleries)]
        out += [(f"portal column {i + 1}", p) for i, p in enumerate(self.columns)]
        out += [(f"foundation {i + 1}", p) for i, parts in enumerate(self.foundation_parts) for p in parts]
        out += [(f"district {i + 1}", box_poly(b)) for i, b in enumerate(self.district_boxes)]
        out += [(S5 + "ramp", box_poly(self.ramp))] + [(S5 + n, box_poly(b)) for b, n in self.shafts]
        return out

    def circle_x(self, y, r, west=True):
        dy = y - self.cy
        return self.cx + (-1 if west else 1) * math.sqrt(max(0.0, r * r - dy * dy))


SURF_PAVE, SURF_OVER, SURF_LAWN = "pave", "overlay", "lawn"
S5 = "s5 "   # the prefix of s5's outlines among the owners (Site.owners)
# a plate opening's door keys (s5's head record): the face (W, S, E or N; "" for none) and the door's span along that
# face in plan studs (plan y on a W or E face, plan x on an S or N one; from < to, both 0 for none)
OPENING_DOOR, OPENING_DOOR_FROM, OPENING_DOOR_TO = "door", "door_from", "door_to"
FACE_DEFAULT = "W"   # a head's door face when s5 gives none


class Out:
    """The row writer with chunk models by family (Fam), every part checked against its family's flags as it is
    written (check), and what the checks read: the tops, pieces, openings and paths."""

    def __init__(self, ctx):
        self.w = ctx.rows()
        self.models = {}
        self.surfaces = []    # (rect, family): every walkable or planted top
        self.bases = []       # rects of the solid pieces that close the site from below (beds, lawn, solid overlays)
        self.pieces = []
        self.paths = []       # (name, width, class, a, b, top)
        self.blocks = []      # polygons a path is cut round (Site.blocks)
        self.frames = []      # (owner name, side, rect): the kerbs round the ramp, s5's openings and the heads

    def model(self, family):
        cur = self.models.get(family)
        if cur is None or cur[1] >= CHUNK:
            n = 1 if cur is None else cur[2] + 1
            cur = [self.w.model(f"{family}{n}"), 0, n]
            self.models[family] = cur
        cur[1] += 1
        return cur[0]

    @staticmethod
    def check(family, finish, flags):
        """Refuses a part of `family` in `finish` without the flags required_flags gives (the locks)."""
        missing = [f for f in required_flags(family, finish) if f not in flags]
        if len(missing) > 0:
            raise ValueError(f"seoul_landscape: a {family} part in {finish} has flags {flags!r}, without "
                             f"{''.join(missing)!r} (FAMILY_FLAGS; docs/ops/gates.md \"Structural lock\")")

    def box(self, r, z0, z1, finish, family, meta, flags=LOCKED, surface=None, base=False):
        self.check(family, finish, flags)
        cx, cy, hu, hv, yaw = r
        i = self.w.box(cx, cy, (z0 + z1) / 2, 2 * hu, 2 * hv, z1 - z0, yaw, finish=finish, meta=meta, flags=flags,
                       model=self.model(family))
        if surface is not None:
            self.surfaces.append((r, surface))
        if base:
            self.bases.append(r)
        return i

    def leaf(self, model, cx, cy, cz, sx, sy, sz, finish, meta, flags=LOCKED):
        """A door's leaf (Fam.DOOR) into its gate model, yaw 0."""
        self.check(Fam.DOOR, finish, flags)
        return self.w.box(cx, cy, cz, sx, sy, sz, 0, finish=finish, meta=meta, flags=flags, model=model)

    def piece(self, kind, x, y, z, yaw, seed=0):
        self.pieces.append([PIECE_KINDS.index(kind) + 1, x, y, z, yaw, seed])


def house_meta(o, role, placement):
    return o.w.meta(f"house.site.{role}.001", "site", role, placement)


def path(o, name, a, b, width, cls, top=0.0, family=Fam.PATHS, bed_lip=None):
    """A paved path from a to b, `width` wide, its top at `top`: Stone tiles on the 8 grid (at most 8 across) with a
    Paving band at every second line, on a Concrete bed; each piece cut round o.blocks where it meets one, in pieces
    whose cuts lie within the kerb round the block (D frame), which covers them (clip_fit). bed_lip, a direction (x, y),
    widens the bed by one JOINT to the path's side that direction points to, so the bed runs under the joint there.
    Returns its rect."""
    ln = math.hypot(b[0] - a[0], b[1] - a[1])
    if ln < D["min_piece"]:
        return None
    meta = house_meta(o, "path", name)
    ux, uy = (b[0] - a[0]) / ln, (b[1] - a[1]) / ln
    yaw = math.degrees(math.atan2(uy, ux))
    tt = D["tile_t"]
    fam = SURF_PAVE if top == 0 else SURF_OVER

    def lay(r, z0, finish, surface, base=False):
        for q in clip_fit(r, o.blocks, 0.0, D["frame"]):
            o.box(q, z0, top if surface is not None else top - tt, finish, family, meta, surface=surface, base=base)
    rect = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, ln / 2, width / 2, yaw)
    bed = rect
    if bed_lip is not None:
        side = 1 if bed_lip[0] * -uy + bed_lip[1] * ux > 0 else -1
        shift = side * JOINT / 2
        bed = (rect[0] - uy * shift, rect[1] + ux * shift, ln / 2, (width + JOINT) / 2, yaw)
    lay(bed, ROAD_Z if top == 0 else -tt, F_BED, None, base=True)   # an overlay's bed stands on the paving
    n_across = math.ceil(width / GRID)
    tw = (width - (n_across - 1) * JOINT) / n_across
    k, s0 = 0, 0.0
    while s0 < ln - JOINT:
        s1 = min(ln, (k + 1) * GRID)
        is_band = (k + 1) % BAND_EVERY == 0 and s1 < ln
        e0 = s0 if k == 0 else s0 + (BAND / 2 if k % BAND_EVERY == 0 else JOINT / 2)
        e1 = s1 if s1 >= ln else s1 - (BAND / 2 if is_band else JOINT / 2)
        if e1 - e0 >= D["min_piece"]:
            m = (e0 + e1) / 2
            for j in range(n_across):
                v = -width / 2 + tw / 2 + j * (tw + JOINT)
                lay((a[0] + ux * m - uy * v, a[1] + uy * m + ux * v, (e1 - e0) / 2, tw / 2, yaw), top - tt, F_SLAB, fam)
        if is_band:
            lay((a[0] + ux * s1, a[1] + uy * s1, BAND / 2, width / 2, yaw), top - tt, F_BAND, fam)
        s0, k = s1, k + 1
    o.paths.append((name, width, cls, a, b, top))
    return rect


def pad(o, x, y, along, across, yaw, name):
    """A dark-stone junction pad over where paths meet (an overlay)."""
    o.box((x, y, along / 2, across / 2, yaw), -D["tile_t"], L(L_PAD), F_DARK, Fam.PATHS,
          house_meta(o, "path_pad", name), surface=SURF_OVER)


FACE_OUT = {"W": (-1, 0), "S": (0, -1), "E": (1, 0), "N": (0, 1)}   # a face's outward direction in plan


def door_point(box, face, out):
    """The point `out` past the middle of box's face (W, S, E or N)."""
    x0, y0, x1, y1 = box
    dx, dy = FACE_OUT[face]
    cx = x1 + out if dx > 0 else x0 - out if dx < 0 else (x0 + x1) / 2
    cy = y1 + out if dy > 0 else y0 - out if dy < 0 else (y0 + y1) / 2
    return cx, cy


FACE_SIDE = {"W": 0, "S": 1, "E": 2, "N": 3}   # a door's face to its wall side (Site.closed's numbering)


def eave_strip(box, opening, side):
    """(x0, y0, x1, y1): the roof's overhang past box on side (FACE_SIDE's numbering), a wall's thickness out, along
    the opening (the overhang's corners are the roof's clip's, against an owner beside the next side)."""
    x0, y0, x1, y1 = box
    ox0, oy0, ox1, oy1 = opening
    t = D["wall"]
    return ((x0 - t, oy0, x0, oy1), (ox0, y0 - t, ox1, y0), (x1, oy0, x1 + t, oy1), (ox0, y1, ox1, y1 + t))[side]


def door_rect(box, opening, face, span=None):
    """(x0, y0, x1, y1): a head's door on `face` (as walls_round lays it: on span (from, to) along the face when
    given, else D door wide, centred on the opening along the face) through its wall from the opening out over the
    kerb round the head (D frame past the head's box)."""
    x0, y0, x1, y1 = box
    ox0, oy0, ox1, oy1 = opening
    f = D["frame"]
    a, b = door_gap(opening, face, span)
    return {"W": (x0 - f, a, ox0, b), "S": (a, y0 - f, b, oy0), "E": (ox1, a, x1 + f, b),
            "N": (a, oy1, b, y1 + f)}[face]


def door_gap(opening, face, span=None):
    """(from, to): a head's door along its face (plan y on W or E, plan x on S or N): span when given, else D door
    wide, centred on the opening."""
    if span is not None:
        return span
    lo, hi = face_range(opening, face)
    return (lo + hi - D["door"]) / 2, (lo + hi + D["door"]) / 2


def face_range(opening, face):
    """(lo, hi): the opening's extent along face (plan y on W or E, plan x on S or N)."""
    ox0, oy0, ox1, oy1 = opening
    return (oy0, oy1) if face in ("W", "E") else (ox0, ox1)


def door_span(o):
    """s5's door span (from, to) along its face from plate opening o (OPENING_DOOR_FROM, OPENING_DOOR_TO), or None
    when it gives none (absent, or both 0); a span that isn't from < to is none too, with a WARN."""
    a, b = o.get(OPENING_DOOR_FROM) or 0.0, o.get(OPENING_DOOR_TO) or 0.0
    if b > a:
        return float(a), float(b)
    if (a, b) != (0.0, 0.0):
        print(f"WARN seoul_landscape: {o.get('name')}'s door span {a} to {b} isn't from < to, so its door is centred")
    return None


def span_blocker(head, keep_off):
    """Why head's door can't stand on its span (head["span"]) on its face (head["door"]), or None when it can: the
    face is walled, the span lies along the opening's side, and its door_rect keeps a joint off every (name, polygon)
    in keep_off."""
    face, (a, b) = head["door"], head["span"]
    if FACE_SIDE[face] not in head["walls"]:
        return f"its {face} side has no wall"
    lo, hi = face_range(head["opening"], face)
    if a < lo or b > hi:
        return f"past the opening's side {lo:.1f} to {hi:.1f}"
    rect = door_rect(head["box"], head["opening"], face, head["span"])
    hit = next((name for name, p in keep_off if overlap(box_poly(rect), p, JOINT)), None)
    return None if hit is None else f"it meets {hit}"


def head_door_point(head, out):
    """The point `out` past the middle of head's door (door_point on its face, at its span's middle when it has one).
    """
    x, y = door_point(head["box"], head["door"], out)
    if head.get("span") is None:
        return x, y
    m = (head["span"][0] + head["span"][1]) / 2
    return (x, m) if head["door"] in ("W", "E") else (m, y)


def door_face(box, opening, sides, given, keep_off, toward):
    """(face, the owner that sent the door off `given`, or None): the face (W, S, E or N) a head's door opens on.
    `given` (s5's) when its door_rect keeps a joint off every (name, polygon) in keep_off, else the first walled side
    (sides, FACE_SIDE's numbering) whose door does, the one facing `toward` (the yard's middle) most first; face None
    when none does."""
    centre = ((opening[0] + opening[2]) / 2, (opening[1] + opening[3]) / 2)
    to = (toward[0] - centre[0], toward[1] - centre[1])
    others = sorted((f for f in FACE_SIDE if f != given and FACE_SIDE[f] in sides),
                    key=lambda f: -(FACE_OUT[f][0] * to[0] + FACE_OUT[f][1] * to[1]))
    blocker = None
    for face in [given] + others:
        hit = next((name for name, p in keep_off if overlap(box_poly(door_rect(box, opening, face)), p, JOINT)), None)
        if hit is None:
            return face, blocker
        if face == given:
            blocker = hit
    return None, blocker


def dead_end_bands(road, leg, half, heads):
    """The road's last leg's box `road` (its line over leg (a, b), its dead end at b, the roadway `half` wide about the
    line) as boxes: [road], or, where a service head's box (heads) comes within a joint of the band outside the
    roadway on one side, that band on its own, ending two joints short of the head (a joint off its box, which the
    lawn's keep-outs grow by a joint, so their rows meet flush), and the rest of the road whole. A head that meets
    the roadway itself, or would leave less than a min_piece of the band, is left to the cuts, with a WARN."""
    a, b = leg
    k = 0 if a[1] == b[1] else 1                 # the coordinate along the leg, j across it
    j = 1 - k
    sign = 1 if b[k] > a[k] else -1
    line = a[j]
    rest = list(road)
    roadway = list(road)
    roadway[j], roadway[j + 2] = line - half, line + half
    bands = []
    for side in (-1, 1):
        band = list(road)
        if side > 0:
            band[j] = line + half
        else:
            band[j + 2] = line - half
        near = [h for h in heads if overlap(box_poly(band), box_poly(h), JOINT)]
        if not near:
            continue
        if any(overlap(box_poly(roadway), box_poly(h), 0.0) for h in near):
            print(f"WARN seoul_landscape: a service head {near} meets the service road's roadway {roadway}, so the "
                  "road's band stays whole and the head is cut against it")
            continue
        end = min(h[k] for h in near) if sign > 0 else max(h[k + 2] for h in near)
        end -= sign * 2 * JOINT
        start = band[k] if sign > 0 else band[k + 2]
        if (end - start) * sign < MIN_PIECE:
            print(f"WARN seoul_landscape: a service head {near} lies across the service road's band {band}, so the "
                  "band stays whole and the head is cut against it")
            continue
        band[k + 2 if sign > 0 else k] = end
        bands.append(tuple(band))
        if side > 0:
            rest[j + 2] = line + half
        else:
            rest[j] = line - half
    return [tuple(rest), *bands] if bands else [road]
