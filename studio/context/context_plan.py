#!/usr/bin/env python3
"""Phase 5a context plan: the skyline ring, Dalbit's own tower and the air-taxi routes.

Usage: context_plan.py [OUT.svg] [ContextPlan.luau]
Source of truth for every context value (proposal stage). It prints the checks
(sun corridor, gap to the facade, taxi clearance, part estimate) and writes a
top-down sketch with each opening's sightlines.
Plan frame as in plans/render_plan.py: x east, y north, z above the lower finished
floor (the datum). Building values are read from studio/build/Plan.luau.
"""
import math
import re
import sys
from pathlib import Path

PLAN_LUAU = Path(__file__).resolve().parent.parent / "build" / "Plan.luau"


def plan_scalars():
    out = {}
    for m in re.finditer(r"^\t([A-Z_0-9]+) = (-?[0-9.]+),$", PLAN_LUAU.read_text(), re.M):
        out[m.group(1)] = float(m.group(2))
    return out


P = plan_scalars()
PLATE = P["PLATE"]
Z_MAIN = P["Z_MAIN"]
Z_LOWER = P["Z_LOWER"]
EYE_Z = Z_MAIN + P["AVATAR_H"]          # a standing avatar's eye on the main floor, roughly
PORTAL_X = (P["INT_X"], P["PORTAL_X1"])

# Scale (inferred; the README states none): R15 ~5.5 studs ~1.65 m, so 1 stud ~0.3 m.
M_PER_STUD = 0.3
ALTITUDE_M = 600                         # README section 1: the junction is ~600 m up
GROUND_Z = -ALTITUDE_M / M_PER_STUD      # every tower starts here, far below the haze

# Haze, measured 2026-10-28 from captures 00a-00d (frozen Atmosphere): massing reads at
# about half contrast at 280 studs, ghosts by 680, is nearly gone at 1,380.
FADE_READ = 500
FADE_GHOST = 1000
FADE_GONE = 1400

# Sun, read from Lighting:GetSunDirection() at the frozen ClockTime/latitude (world
# -0.966, 0.089, 0.242; world +Z is plan south). Plan vector toward the sun:
SUN = (-0.9662, -0.2420)
SUN_ELEV = math.degrees(math.asin(0.0888))

# Towers: name, centre x, y, width (x), depth (y), top z, tier, design (a DESIGNS key).
#   tier near / mid / far names the ring the tower stands in (the sketch and the checks); every
#   tower takes TIER's detail. The twins' design keeps the approved junction
#   floors: junctions / greens = z of each junction and of the green ones; bridge = partner tower
#   and bridge z.
TOWERS = [
    # north-west: left of the north portal view and north dining's view
    dict(name="NW", c=(-260, 640), s=(220, 220), top=1400, tier="near", design="hanji_lantern"),
    # north-east twins, lit on their west faces by the sun: north portal end and east wing
    dict(name="NE-a", c=(490, 600), s=(200, 200), top=1900, tier="near", design="dancheong_frame",
         junctions=[-60, 520], greens=[520], bridge=("NE-b", [-60, 520])),
    dict(name="NE-b", c=(790, 600), s=(200, 200), top=1500, tier="near", design="dancheong_frame",
         junctions=[-60, 520], greens=[]),
    # east, the east wing's view
    dict(name="E", c=(790, 20), s=(260, 220), top=1100, tier="near", design="jade_pagoda"),
    # south-east: left of the south portal and hall views
    dict(name="SE", c=(420, -470), s=(240, 240), top=1600, tier="near", design="dragon_garden"),
    # south-west: right of the hall view, clear of the sun corridor
    dict(name="SW", c=(-210, -520), s=(220, 220), top=900, tier="near", design="lotus_star"),
    # far tier: framed in the portal axis gaps
    dict(name="N-far", c=(180, 1250), s=(260, 260), top=2200, tier="far", design="sky_park"),
    dict(name="S-far", c=(90, -1150), s=(280, 280), top=2400, tier="far", design="conservatory_ring"),
    # mid tier: a west silhouette either side of the sun, one in the east
    dict(name="ESE-mid", c=(1050, -420), s=(240, 240), top=1500, tier="mid", design="bamboo_prism"),
    dict(name="WNW-mid", c=(-720, 560), s=(240, 240), top=1700, tier="mid", design="ink_stone"),
    dict(name="WSW-mid", c=(-640, -720), s=(240, 240), top=1300, tier="mid", design="garden_breaks"),
]

# Signature towers (the user, 2026-10-28: "more architectural variation for each of the exterior
# towers ... the magnus opus for a given developer", "asian influence", and "Please ensure they
# are not direct replicas"; designs in docs/context-notes.md). One entry per design. Plan sizes
# are shares of the slot's half sides and heights shares of the slot top (above the datum)
# unless marked as studs, so the slots stay the source of truth. target = the tower's part count
# for the estimate: the mean over 20 seeds of an offline count of Context.tower (each part
# constructor counted once; the seeds move only the lit floors and the trees), rounded to 10.
PLAIN_MULLION = 8   # studs: mullion spacing on a plain curtain wall (the Jade Pagoda's podium, the far slabs)
DESIGNS = dict(
    # NW: a Korean craft-paper house. Faces step in at three paper-fold creases and lean between
    # them; brass seams; a square hanji lantern crown.
    hanji_lantern=dict(
        target=1590, glass="SilverGlass",
        # folds: (share of the height from the ground to the lantern base, half side just below,
        # just above); the first and last entries are the ends
        profile=[(0, 0.92, 0.92), (0.45, 0.84, 0.78), (0.7, 0.7, 0.62), (0.88, 0.54, 0.47),
                 (1, 0.42, 0.42)],
        chamfer=0.16,                 # chamfer leg, share of the current half side
        chamfer_floors=10,            # the chamfer glass is one plate per this many floors
        seam=2, crease=1.5,           # studs: brass seam width, crease band height
        # lantern (studs, size and core as shares): height, cap, half side over the shaft top,
        # frame and lattice bar sections, lattice bars per face, translucent shell, cap overhang
        lantern=dict(h=150, cap=14, size=1.15, frame=3, bar=1.2, lattice=3, core=0.6, eave=4),
    ),
    # NE twins: an engineering house shows its frame in dancheong red.
    dancheong_frame=dict(
        target=1560, frame="FrameRed",   # the twins' mean: NE-a carries the bridges
        box=0.88,                     # the glass box's half side
        # column side (share of the slot side) at the ground and the top; every stage keeps the ground
        # stage's centre line, so each belt steps the outer face in by half the narrowing
        col=0.12, col_top=0.07,
        belt=240, belt_h=40,          # studs: belt spacing (on multiples of it from the datum) and depth
        chord=3, brace=2.5, roof=4,   # studs: truss chord and V-brace sections, roof slab
        gongpo=dict(n=3, step=2.5, h=4),      # bracket blocks per corner, each this much wider each side, and tall
        frame_top=0.25,               # the columns rise this share of the slot side above the roof
        ring=dict(h=8, lip=4, lip_h=1.5),     # studs: ring beam height, eave lip overhang and thickness
        # junction floors (studs): deck overhang past the box; columns in from the box face, their
        # radius; the inner room in from the box face
        junction=dict(out=2, col_in=14, col_r=8, room_in=26),
    ),
    # E: a southern trading house. Pagoda tiers that diminish and turn; upturned eaves.
    jade_pagoda=dict(
        target=1190, glass="JadeGlass",
        base=0.94, base_top=-200,     # podium: shares of the slot halves, up to this z (studs)
        tiers=6, rise=0.85,           # each tier this share of the one below's height
        tier=0.86, narrow=0.8,        # first tier's half side (share of the slot's smaller half); each next tier's share
        yaws=[0, 45],                 # degrees, tier by tier in turn
        plates=5, flare=2,            # plates per tier, each this many studs wider each side than the one below
        rib=16, rib_w=1.5, rib_out=0.5,       # studs: flaring rib spacing, section, offset off the slab line
        mullion=PLAIN_MULLION,        # studs: podium mullion spacing
        # studs: eave slab, overhang; upturned corner wedge length, width, rise, reach past the
        # corner; a bracket under the eave at each rib, width and depth
        eave=dict(h=3, out=6, corner=16, corner_w=3, rise=7, tip=4, bracket_w=3, bracket_h=5),
        finial=dict(h=60, discs=[0.5, 0.36, 0.24, 0.14], disc_h=0.12, rod=2),  # studs; disc radii as shares of the top tier's half side, disc height as a share of h
    ),
    # SE: a green conglomerate's twisting dragon. The twist turns to a mid-height knot, then back.
    dragon_garden=dict(
        target=1300,
        side=0.7, side_top=0.6,       # half side at the ground and the crown base: turned 45 degrees it stays in the slot
        twist_from=-600, twist=60,    # z (studs) where the twist starts; degrees at the knot
        knot=0.5, knot_h=80,          # knot floor: share of the twisting height; height (studs)
        gardens=[-300, 140, 880, 1180], garden_h=40,   # open garden breaks: z, height (studs); more below (DESIGNS)
        deck=4, core=0.45, knot_core=0.3, cols=3, col_r=3,   # garden deck (studs), glass core shares, columns per side and radius
        trees=2, knot_trees=3, tree=[14, 22],          # trees per side, canopy sizes (studs)
        helix=5, spine=3,             # corner spines: floors per straight run, section (studs)
        # open frame: height, ring levels, further turn (degrees), top half side share, sections (the
        # posts slimmer than the ring beams by more than the joints gate's quarter, so a post landing on a
        # ring reads as its own member, not the ring turning)
        crown=dict(h=160, levels=4, twist=-40, narrow=0.8, beam=3, post=2),
    ),
    # SW: a Kuala Lumpur house. An octagram becoming a sixteen-pointed star; a lotus cap.
    lotus_star=dict(
        target=1750,
        side=0.62,                    # each square's half side: turned 45 degrees its corners reach 0.88 of the slot half
        setbacks=[0.3, 0.55, 0.75], scales=[1, 0.9, 0.8, 0.7],   # tier tops (shares of the top) and tier sizes
        morph=0.62,                   # above this share of the top the star has sixteen points
        yaws8=[0, 45], yaws16=[0, 22.5, 45, 67.5],   # degrees: the squares of each plan
        fin=dict(w=2, d=6), mullion=32,              # studs: star-point fin section; mullion spacing on the exposed faces
        cap=dict(h=60, discs=[0.95, 0.8, 0.6, 0.38], disc_h=0.12),  # stepped cap: height (studs), disc radii (shares of the top half side), disc height (share)
        petal=dict(n=8, size=30, t=1.2, tilt=[50, 25], z=[0, 6], r=0.8),  # two rings: per ring, square side, thickness (studs), tilt (degrees), foot z over the cap base, foot radius share
    ),
    # ESE: a bank's bamboo. Triangular culms at stepped heights, culm-cut tops, proud node rings.
    bamboo_prism=dict(
        target=930,
        side=0.9,
        culms=[0.55, 0.85, 1.0, 0.7],  # culm tops per face (N, S, E, W), shares of the top
        # each culm's cut, the top `h` studs of the culm: the triangle corner it steps toward (1
        # centre, 2 and 3 the face ends) in `steps` steps; corner anchors read as a slanted cut
        cuts=[dict(anchor=2, steps=6, h=150), dict(anchor=3, steps=5, h=120),
              dict(anchor=2, steps=6, h=180), dict(anchor=3, steps=5, h=110)],
        # node rings: spacing, height, lip proud of the slab-edge line (studs), a pale finish
        # against the dark glass
        node=80, node_h=8, node_lip=3, node_finish="Oak",
        groove=24,                    # studs: vertical groove spacing
    ),
    # WNW: a stone-and-ink house. Leaning limestone piers like brush strokes; an inkstone cap.
    ink_stone=dict(
        target=1560,
        side=0.84, chamfer=0.14,
        taper_from=0.8, steps=3, step_in=0.07,   # the top steps in from this share of the top, each step this share
        mullion=16,                   # studs
        # piers: face (N, S, E, W), place along it (-1..1), width at the base (share of the slot
        # side), top (share of the top), lean at the top (studs; out positive, in no more than
        # pier_gap so a pier never meets the glass), ending ("flick", "taper" or square)
        piers=[dict(face=1, at=-0.86, w=0.18, top=0.84, lean=16, ending="flick"),
               dict(face=1, at=0.2, w=0.12, top=0.46, lean=-5, ending="taper"),
               dict(face=2, at=0.8, w=0.18, top=0.72, lean=12, ending="square"),
               dict(face=2, at=-0.35, w=0.13, top=0.6, lean=18, ending="flick"),
               dict(face=3, at=0.86, w=0.14, top=0.4, lean=-5, ending="taper"),
               dict(face=3, at=-0.1, w=0.2, top=0.9, lean=20, ending="flick"),
               dict(face=4, at=-0.8, w=0.16, top=0.64, lean=10, ending="square"),
               dict(face=4, at=0.3, w=0.12, top=0.54, lean=-4, ending="taper")],
        pier_d=16, pier_stages=3, pier_thin=0.4,   # studs deep; stages, each thinner, to this share at the top
        pier_gap=5,                   # studs: the dark gap between a pier's foot and the glass
        tie=160, tie_w=3, end_h=40,   # studs: bronze tie spacing and section; height of a pier's end
        cap=dict(h=16, over=4, rim=0.2, well=5, ink=1, slot=10, slot_face=1),   # studs: height, overhang, well depth, ink layer, slot width; rim as a share; the slot's face
    ),
    # WSW: a Singapore green developer. Three sky-forest breaks, each opening another face.
    garden_breaks=dict(
        target=1080,
        side=0.9,
        breaks=[dict(z=200, face=3), dict(z=520, face=1), dict(z=840, face=4)],  # z (studs) and the open face (N, S, E, W)
        break_h=60, notch=0.42,       # break height (studs); notch depth, share of the side
        deck=4, cols=4, col_r=3, trees=3, tree=[26, 34],   # studs, columns and trees along the open face
        louvre=dict(step=12, w=1, d=4),                    # studs: bronze louvres
        crown=dict(h=100, core=0.4, cols=3, trees=3, tree=[22, 30], roof=3),
    ),
    # N-far: a resort house. Two slabs, each with its own crown, joined by a rice-terrace bridge.
    # Far-tier towers: setbacks = (share of the tower's top, size share from there up); crown kind
    # "frame" (posts and rings round a core: height, core share, post section), "slope" (a wedge
    # roof rising toward plan direction rise) or "stepped" (caps, each a share of the one below).
    sky_park=dict(
        target=2390,
        # slabs: centre offset (shares of the slot halves), half sizes (shares), top (share)
        slabs=[dict(x=-0.72, y=0, w=0.24, d=0.75, top=1.0, setbacks=[[0.72, 0.85], [0.88, 0.68]],
                    crown=dict(kind="frame", h=90, core=0.6, post=4)),
               dict(x=0.72, y=0, w=0.24, d=0.75, top=0.78, setbacks=[[0.82, 0.8]],
                    crown=dict(kind="slope", h=60, rise=[1, 0]))],
        mullion=PLAIN_MULLION, cap=3,   # studs: mullion spacing, setback caps
        # rice terraces from the taller slab down. z: the highest terrace's top (studs), low in the
        # tower so the portal views read the terraces inside the haze (at the tower's height the
        # far slant range is past FADE_GONE); drop per terrace, half width (share of the slot
        # half), solid depth under each (studs; more than the drop, so the soffit steps without
        # gaps), retaining edge section and height, water channel and hedge widths, trees per
        # terrace, canopy sizes, canopy centre height and canopy height (shares of its size)
        terraces=dict(n=6, z=500, drop=5, w=0.62, depth=24, edge=1.5, edge_h=2.5, water=4, hedge=2.5,
                      trees=[2, 1, 2, 1, 2, 1], tree=[14, 20], canopy_z=0.6, canopy_h=0.7),
    ),
    # S-far: a Chongqing-style group. Three towers with their own crowns and a conservatory ring.
    conservatory_ring=dict(
        target=3280,
        # towers: centre offset (shares of the slot halves), half side (share), top (share)
        towers=[dict(x=-0.62, y=0.62, s=0.2, top=1.0, setbacks=[[0.7, 0.85], [0.86, 0.7]],
                     crown=dict(kind="frame", h=110, core=0.6, post=4)),
                dict(x=0.62, y=0.62, s=0.18, top=0.8, setbacks=[[0.8, 0.8]],
                     crown=dict(kind="stepped", h=60, steps=[0.85, 0.7, 0.55])),
                dict(x=0.62, y=-0.62, s=0.2, top=0.66, setbacks=[[0.8, 0.82]],
                     crown=dict(kind="slope", h=50, rise=[0, 1]))],
        mullion=PLAIN_MULLION, cap=3,   # studs: mullion spacing, setback caps
        # z: the halls' floor (studs), low in the towers so the portal views read the ring inside
        # the haze (at the towers' height the far slant range is past FADE_GONE); half side as a
        # share; studs: hall width, height, deck, roof, eave, floor planting, lit ceiling, bronze
        # ribs (spacing, section; both faces), roof lawn, roof shrubs (spacing, size); the planting
        # strip's width and a shrub's height as shares of the hall width and the shrub size
        ring=dict(z=360, half=0.62, w=48, h=64, deck=4, roof=4, eave=3, plant=3, glow=0.6, rib=20, rib_w=1.5,
                  lawn=0.6, shrub=30, shrub_w=8, plant_w=0.5, shrub_h=0.7),
    ),
)
# Dragon Garden's open garden breaks continue below the lowest placed one down to the ground, at
# the spacing of the top pair (the design's garden every 15 floors).
_dg = DESIGNS["dragon_garden"]
_every = _dg["gardens"][-1] - _dg["gardens"][-2]
_dg["gardens"] = list(range(_dg["gardens"][0] - _every, int(GROUND_Z), -_every))[::-1] + _dg["gardens"]

# Signature-tower finishes, approved by the user (2026-10-28) as starting values to be judged in
# the place. True shows the finish; False its fallback (SilverGlass, JadeGlass -> TowerGlass;
# FrameRed -> Kit Fin bronze).
SIGNATURE_FINISHES = dict(SilverGlass=True, JadeGlass=True, FrameRed=True)

# Openings the player looks out of (plan segment, outward bearing in degrees).
OPENINGS = [
    ("hall south glass", (0, 0), (P["INT_X"], 0), 180),
    ("portal south end", (PORTAL_X[0], 0), (PORTAL_X[1], 0), 180),
    ("portal north end", (PORTAL_X[0], PLATE), (PORTAL_X[1], PLATE), 0),
    ("north dining glass", (0, PLATE), (P["INT_X"], PLATE), 0),
    ("east wing glass", (PLATE, 0), (PLATE, PLATE), 90),
    ("west glass (sun)", (0, 0), (0, PLATE), 270),
]
FOV = 70

# Air taxis: closed loops of plan waypoints (x, y, z), craft per route, speed (studs/s).
# Never near the portal: every route keeps TAXI_CLEAR from the plate and its margin from
# every tower, and stays inside FADE_GHOST of an opening so the craft read.
TAXI_CLEAR = 300
TAXI_TOWER_MARGIN = 60
TAXI_ROUTES = [
    # through the gap north of the portal, across the north views and the far tower
    dict(name="north", craft=3, speed=55,
         pts=[(125, 560, 150), (300, 760, 180), (180, 1000, 210), (-100, 1000, 200),
              (-60, 760, 170)]),
    # round the east tower, in the east wing's view
    dict(name="east", craft=3, speed=45,
         pts=[(560, 300, 60), (1000, 280, 90), (1060, -200, 100), (640, -260, 40),
              (540, -20, 50)]),
    # below the datum between the south towers: seen looking down from the portal's south end
    dict(name="south (below the datum)", craft=2, speed=50,
         pts=[(-20, -330, -150), (220, -330, -130), (220, -850, -180), (-20, -850, -160)]),
]

# Detail of every skyline tower, from the ground to the crown (the user, 2026-10-28: "Add even
# more detail to the latest"; 2026-10-30: "The detail of all of the towers should be extended
# downwards"). Every floor line gets a slab edge, a spandrel and its share of lit floors, and
# where the outline changes, its own plate. Steps and depths in studs; fin = facade fins (step,
# depth inside the slab-edge line, width); fin2 = mullions and grooves (depth off the glass,
# width; the step is each design's); glass_in = glass line inside the slab-edge line; lit = share
# of floors with lit window panels; people = dark interior silhouettes per lit panel; cols, trees
# = junction columns per side (corners included) and trees per side, for the designs that keep
# junction floors.
TIER = dict(fin_step=16, fin_d=3, fin_w=1, fin2_d=1.5, fin2_w=0.5,
            glass_in=3, slab_out=1, spandrel=3, lit=0.25, people=2,
            cols=3, trees=4)
# Dalbit's own tower: fins, glass line and columns come from Plan (FIN_STEP, FIN_DEPTH,
# GLASS_IN, COLS) in the Luau kit; these are its context-only values.
# lobby_floors: the own tower's podium at the street, the G lobby hall's double height (phase 5o, the user's Q7);
# the Base segment starts on it and the district's Shophouse builds it round the hall.
OWN = dict(top=2000, junction_gap=600, lit=0.25, people=2,
           slab_out=-0.5, spandrel=3, trees=8, crown_h=200, mast=240, seed=1, lobby_floors=2)
JUNCTION_H = 60                          # neighbour junction floors, deck to deck
JUNCTION_DECK = 8
BRIDGE = dict(h=32, deck=6, roof=4, bay=12)   # sky bridge: clear height, deck, roof, truss bay
TAXI = dict(length=24, dia=7, pod=3, canopy=10,
            bank_max=12, bank_gain=0.6,      # roll limit (deg) and roll per unit turn rate (rad per rad/s)
            bob=1.2, bob_rate=0.4)           # slow vertical bob: studs, radians per second
# Detailing of the shared constructors (Context.luau), in studs unless marked as shares.
DETAIL = dict(
    # floor lines: slab-edge half height, spandrel proud of the glass line, lit panel thickness;
    # lit panels: shortest on a partly covered face (room for its people), gap past the covered
    # part, latest start and length range (shares of the half face); people: margin from the
    # panel ends, width and height ranges, outer face off the glass; the pitch a panel's ends keep on
    # the face's member grid (set below)
    floor=dict(edge=0.4, spandrel_out=0.3, lit_t=0.2, lit_min=8, lit_gap=1, lit_start=0.3,
               lit_len=[0.4, 1.4], person_margin=2, person_w=[1.2, 3], person_h=[4.5, 6.5], person_d=0.8),
    brass=dict(proud=0.1, half=0.2),       # brass lines on decks, eaves and bridges: proud, half height
    lawn=dict(inset=1.5, h=0.6),           # junction and garden lawns: in from the deck edge, height
    tree=dict(trunk=2, top=0.65, yaw=45),  # trunk section, upper canopy (share of the lower), canopy turn (degrees)
    # junction floors: column brass rings (height, proud); balustrade glass (in from the corners,
    # inside the deck edge from and to, height); rail (inside the deck edge, top); the room's lit
    # ceiling (inset, thickness) and dark core (share); tables (at -1, 0, 1 times this share of the
    # half face; half width, inside the room face, height); trees (canopy sizes, trunk centre and
    # height, canopy centre and height, upper canopy centre and height); benches (half length,
    # half depth, top; they stand on the lawn)
    junction=dict(ring_h=0.6, ring_out=0.3, glass_end=1, glass_d=[1, 1.2], glass_h=3.5, rail_d=[0.9, 1.3],
                  rail_top=3.9, ceiling_in=0.5, ceiling_h=0.6, core=0.45, table_at=0.5, table_half=3,
                  table_d=[3, 6], table_h=2.6, tree=[16, 24], trunk_z=8, trunk_h=15, canopy_z=15, canopy_h=7,
                  top_z=20.5, top_h=5, bench_half=4, bench_d=1, bench_top=2),
    mast=dict(r=3, rings=[0.35, 0.7], ring_h=1, ring_r=3.6, glow=3),   # ring heights are shares of the mast above the crown
    # crown: glass core (share of the half sides) up to the middle level (share of the height);
    # post half width and depth, ring beam height and depth, brace inset and section
    crown=dict(core=0.6, mid=0.55, post=3, post_d=6, beam=3, beam_d=4, brace_in=2, brace=1.5),
    # sky bridge: width (share of the narrower tower's depth); lit ceiling (in from the sides,
    # thickness); glass sides (in from the edge, half thickness); trusses (off the edge, chord half
    # width and height, post half section, diagonal section)
    bridge=dict(w=0.2, ceiling_in=2, ceiling_h=0.6, glass_in=1, glass=0.3, truss_out=1, chord=1, chord_h=2,
                post=0.6, diagonal=0.8),
    # open garden floors: columns this far in past their radius; tree trunk height, canopy height,
    # upper canopy rise over the lower and its height (shares of the canopy size)
    garden=dict(col_gap=1, trunk=0.6, canopy_h=0.35, top_rise=0.3, top_h=0.25),
    # air-taxi craft (shares of TAXI length, diameter or pod radius where marked): brass band
    # (thickness, wider than the body, at this share of the half body); pylon (length, height);
    # pods and pylons below the axis; pod length (share of length); pod glow (thickness, diameter
    # share of the pod radius, aft at this share of length, then further aft); nose and tail lights
    # (size, in from the ends, above the axis); canopy (height, width share of the diameter, ahead
    # at this share of length, sunk into the body); canopy frame (thickness, height, width share of
    # the diameter); tail fin (size, above the body); skid (length share, height, width)
    taxi=dict(band=0.4, band_d=0.1, band_at=0.3, pylon=[3, 0.6], drop=0.5, pod_l=0.4, glow=0.3,
              glow_dia=1.6, glow_at=0.2, glow_back=0.2, light=[0.6, 1, 1], light_in=0.1, light_z=0.6,
              canopy_h=2.2, canopy_w=0.7, canopy_at=0.12, canopy_sink=0.5, frame=[0.4, 2.4, 0.72],
              fin=[4, 3, 0.5], fin_z=0.8, skid=[0.5, 0.4, 1]),
)
# lit panel ends: on the face's member grid halved down to about twice the people's margin, so a panel one
# pitch long still holds a person, and an end lies on a member's centre line or clear of its sides
DETAIL["floor"]["lit_pitch"] = 2 * DETAIL["floor"]["person_margin"]
SEED = 20261028                         # per-tower seeds derive from it (lit floors, people, trees)

# ---- brief 34: the city screens (docs/detail-notes/b5-features-design.md item 18, the user's faces in brief 34) ----
# Each screen's frame rectangle on its tower's face, worked out from the design's own geometry (screens() below):
#   FarSouth: S-far's north-east tower's north face, seen straight out from the portal's south end;
#   FarNorth: N-far's west slab's south face, seen from the portal's north end;
#   LotusStar: SW's yaw-0 square's north face in the top band (16 points, up to the cap), the strip of it that shows
#   on the side toward the restaurant, between where the next square's slab edges cross it and its corner fin.
# The far screens span `floors` floors from the first floor line at or above `elev` degrees over a standing eye at
# the portal end they face, with `margin` studs of the face left at each end; the Lotus Star strip keeps `margin`
# from the members round it, and from the setback below and the cap above. Each stands off its face past the slab
# edges (TIER slab_out); Kit.CityScreen holds the frame and backing.
SCREEN_FAR = dict(elev=4, floors=2, margin=2)
SCREEN_LOTUS = dict(margin=0.5)
SCREEN_FACES = [
    dict(screen="FarSouth", tower="S-far", piece=("towers", 2), side=1, end_y=0),
    dict(screen="FarNorth", tower="N-far", piece=("slabs", 1), side=-1, end_y=PLATE),
    dict(screen="LotusStar", tower="SW"),
]

# ---- 5d: the city's lights through dusk and the cloud deck (DECISIONS 5d-5, 5d-14) ----
# Both run on each client only (ServerScriptService.DalbitSky publishes them on ReplicatedStorage.SkySync),
# so the context's parts and its snapshot never change. ClockTimes are the sky's (Kit.Atmosphere.Keys).
# The city's lights (docs/detail-notes/5d/time-of-day.md section 3): only Transparency changes, so an off
# panel shows its tower's own curtain wall. A floor line is a tower's lit panels and their people at one
# floor; each hashes to h in 0..1. Below on_at_start it is lit from golden hour; the rest come on at a
# ClockTime spread linearly by h across its tier's window (first..last; the own tower's is `own`), so every
# lit floor is on by the full_by key's ClockTime (blue hour; DalbitSky asserts it). Features: glows by part
# name (Context.luau), on from their ClockTime; MastGlow and the taxis' PodGlow and Light stay on (aviation
# and craft lights). panel, person: the part names Context.floorLine gives lit panels and people.
# key_step: floor bottoms closer than this are one floor line (a panel and its people share the bottom,
# up to float error; floor lines are a floor-to-floor apart).
CITY = dict(
    on_at_start=0.3,
    windows=dict(near=dict(first=17.75, last=18.35),
                 own=dict(first=17.75, last=18.35),
                 mid=dict(first=17.90, last=18.45),    # deeper in the haze, so they read later
                 far=dict(first=18.00, last=18.45)),   # the farthest ring starts later; every window ends by full_by
    full_by="Blue",
    features=dict(LanternCore=18.10, FinialGlow=18.10,   # the crowns light as the sun goes
                  RoomCeiling=18.15, BridgeCeiling=18.15, HallCeiling=18.20),
    panel="Lit", person="Person",
    key_step=0.1,
)
# The cloud deck below the junction (time-of-day.md section 5): banks of slow puffs (the engine's smoke
# texture, Kit.Detail.HAZE_TEXTURE), created on each client. grid x grid banks, each `cell` studs square,
# centred on the plate. top, base: z of the deck as seen, puffs included, so the puffs' centres stay
# size.max / 2 inside them. Puffs drift at `speed` along the wind (Kit.Atmosphere.Wind); each bank's
# rate is rate * (1 +/- rate_jitter), drawn from `seed`, so the deck is patchy and the towers' lower
# segments show between banks. Transparency runs edge -> mid -> edge over a puff's life; colours by sky
# key, interpolated by ClockTime round the day. taxi_gap: the least clearance from a taxi's lowest point (its route's
# spline as TaxiMotion flies it, less the bob, the body's radius and the skid) to the deck's top.
PARTICLE_LIFE_CAP = 20                 # seconds: Roblox ends a particle by about then whatever its Lifetime (measured in
                                       # 5d's Lighting test window: puffs set to 60 s gone by 20.8 s)
CLOUDS = dict(
    grid=3, cell=900,
    top=-220, base=-400,                 # under the south taxis (z -130..-180), so they glide over the tops
    size=dict(min=90, max=160),
    life=dict(min=15, max=PARTICLE_LIFE_CAP),   # seconds: within the cap, so a puff fades out rather than vanishing
    alive=45,                            # puffs alive in each bank at once: a continuous deck
    rate_jitter=0.6,
    speed=1.5,                           # studs a second
    transparency=dict(edge=1, mid=0.55),
    light_influence=1,                   # the sun lights the tops at golden hour
    # by sky key (Kit.Atmosphere.Keys), round the day; the dawn keys' to confirm in the test window
    colors=dict(Golden=[255, 226, 200], Sunset=[255, 200, 170], Blue=[140, 150, 184], Night=[64, 70, 92],
                NightEnd=[64, 70, 92],     # Night's: the night held through midnight
                Dawn=[146, 152, 186],      # Blue's, a little cooler
                Sunrise=[250, 172, 188],   # pink tops, cooler than Sunset's: its saturation, so the haze
                                           # doesn't wash them grey (Kit.Atmosphere.Keys.Sunrise)
                Noon=[236, 236, 232]),     # white tops under the high sun
    taxi_gap=30,
    seed=SEED,
)
CLOUDS["rate"] = CLOUDS["alive"] / ((CLOUDS["life"]["min"] + CLOUDS["life"]["max"]) / 2)   # puffs a second per bank
TAXI_SAMPLES = 24                       # spline samples per route segment, as TaxiMotion's SAMPLES


def catmull(p0, p1, p2, p3, t):
    """TaxiMotion's uniform Catmull-Rom point between p1 and p2."""
    return tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                        + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(p0, p1, p2, p3))


def checks_5d():
    """The city's windows cover every lit tier, and every taxi route clears the cloud deck."""
    ok = True
    lit = sorted({t["tier"] for t in TOWERS} if TIER["lit"] > 0 else set()) + (["own"] if OWN["lit"] > 0 else [])
    missing = [k for k in lit if k not in CITY["windows"]]
    bad = [k for k, w in CITY["windows"].items() if not w["first"] < w["last"]]
    good = not missing and not bad
    ok &= good
    print("\ncity lights  " + ", ".join(f"{k} {w['first']}-{w['last']}" for k, w in CITY["windows"].items())
          + f"; {CITY['on_at_start']:.0%} lit from golden hour  "
          + ("ok" if good else f"FAIL (no window: {missing}; empty: {bad})"))
    C = CLOUDS
    below = TAXI["bob"] + TAXI["dia"] / 2 + DETAIL["taxi"]["skid"][1]   # a craft's lowest point under its path
    box = (C["top"] - C["size"]["max"] / 2, C["base"] + C["size"]["max"] / 2)
    good = box[0] >= box[1]
    print(f"cloud deck   z {C['top']}..{C['base']} as seen; puff centres {box[1]:.0f}..{box[0]:.0f}  "
          + ("ok" if good else "FAIL (thinner than a puff)"))
    ok &= good
    good = C["life"]["min"] <= C["life"]["max"] <= PARTICLE_LIFE_CAP
    print(f"cloud puffs  live {C['life']['min']}-{C['life']['max']} s (cap {PARTICLE_LIFE_CAP}); "
          f"{C['rate']:.2f} a second, about {C['alive']} alive per bank  " + ("ok" if good else "FAIL (over the cap)"))
    ok &= good
    print("taxi route  lowest z  over the deck top")
    for rt in TAXI_ROUTES:
        pts, n = rt["pts"], len(rt["pts"])
        low = min(catmull(pts[(i - 1) % n], pts[i], pts[(i + 1) % n], pts[(i + 2) % n], s / TAXI_SAMPLES)[2]
                  for i in range(n) for s in range(TAXI_SAMPLES)) - below
        gap = low - C["top"]
        good = gap >= C["taxi_gap"]
        ok &= good
        print(f"{rt['name'][:10]:10} {low:8.0f}  {gap:8.0f}  {'ok' if good else 'FAIL'}")
    return ok
# ---- end 5d ----

# Part estimate: towers from their design's target (DESIGNS).
PARTS_PER_TAXI = 20
OWN_TOWER_FLOOR = Z_MAIN - Z_LOWER       # the junction's own floor-to-floor
OWN_TOWER_REPEATS = 2                    # the junction repeats once above and once below (Context.ownTower)
OWN_TOWER_JUNCTION_H = P["Z_DECK_TOP"] - P["Z_DECK_BOT"]
# the floor-lined shaft: the ground to the crown, less the plate's junction and the repeats
OWN_TOWER_SHAFT = OWN["top"] - OWN["crown_h"] - GROUND_Z - (1 + OWN_TOWER_REPEATS) * OWN_TOWER_JUNCTION_H
OWN_TOWER_SEGMENTS = 4                   # up to the next junction and beyond it, the same below
OWN_TOWER_JUNCTION_PARTS = 128            # an offline count of Context.junction with the plate's columns
OWN_TOWER_CROWN_PARTS = 41                # an offline count of Context.crown with its mast

# ---- 5o place settings (b1) ----
# Workspace.FallenPartsDestroyHeight (Build5o.settings; b1's N1): the engine removes a falling body below it, and its
# default lies far above the ground, so a player on the street would be removed. FALL_Z stands FALL_MARGIN under the
# ground, under every built part (district_plan.py checks the district's lowest).
# STADIUM_LOW_DEPTH: under the Seoul 2100 stadium's lower technical level (about 40 studs under the street, its slab
# about 42 under it, brief 42 answer 11), taken as 45 until SeoulPlan gives the real depth; derive from SeoulPlan's
# lowest depth once SeoulPlan is on main (brief 42 answer 39). FALL_MARGIN adds a two-floor margin (two floor modules).
STADIUM_LOW_DEPTH = 45
FALL_MARGIN = STADIUM_LOW_DEPTH + 2 * OWN_TOWER_FLOOR
FALL_Z = GROUND_Z - FALL_MARGIN
# ---- end 5o place settings ----

def rect(t):
    (cx, cy), (w, d) = t["c"], t["s"]
    return cx - w / 2, cy - d / 2, cx + w / 2, cy + d / 2


def box(cx, cy, rx, ry):
    return cx - rx, cy - ry, cx + rx, cy + ry


def turned_reach(h, yaw, corner=0):
    """Plan half extents (x, y) of a square of half side h turned by yaw degrees, with its
    corners pushed out by `corner` along their diagonals."""
    r = h * math.sqrt(2) + corner
    xs = [abs(math.cos(math.radians(yaw + 45 + 90 * q))) * r for q in range(4)]
    ys = [abs(math.sin(math.radians(yaw + 45 + 90 * q))) * r for q in range(4)]
    return max(xs), max(ys)


def extents(t):
    """Plan rects (x0, y0, x1, y1) that hold everything the tower's design builds, where it
    reaches past its slot; the checks use these. Studio builds are compared against them."""
    D, T = DESIGNS[t["design"]], TIER
    (cx, cy), hx, hy = t["c"], t["s"][0] / 2, t["s"][1] / 2
    s, so, design = min(hx, hy), T["slab_out"], t["design"]
    if design == "hanji_lantern":
        h = s * max(max(q[1], q[2]) for q in D["profile"]) + so
        lantern = D["lantern"]
        h = max(h, s * D["profile"][-1][1] * lantern["size"] + lantern["eave"])
        return [box(cx, cy, h, h)]
    if design == "dancheong_frame":
        r = hx + D["gongpo"]["n"] * D["gongpo"]["step"]
        out = [box(cx, cy, r, r)]
        if "bridge" in t:
            o = BY[t["bridge"][0]]
            B = DETAIL["bridge"]                             # Context.bridge: deck width, truss outside it
            w = min(t["s"][1], o["s"][1]) * B["w"] / 2 + (B["truss_out"] + B["chord"])
            out.append((min(cx, o["c"][0]), cy - w, max(cx, o["c"][0]), cy + w))
        return out
    if design == "jade_pagoda":
        rx, ry = hx * D["base"], hy * D["base"]
        for i in range(D["tiers"]):
            he = s * D["tier"] * D["narrow"] ** i + (D["plates"] - 1) * D["flare"] + D["eave"]["out"]
            yaw = D["yaws"][i % len(D["yaws"])]
            ex, ey = turned_reach(he, yaw, D["eave"]["tip"])
            rx, ry = max(rx, ex), max(ry, ey)
        return [box(cx, cy, rx, ry)]
    if design == "dragon_garden":
        r = (s * max(D["side"], D["side_top"]) + so + D["spine"]) * math.sqrt(2)   # any turn
        return [box(cx, cy, r, r)]
    if design == "lotus_star":
        h = s * D["side"] * D["scales"][0]
        r = h * math.sqrt(2) + D["fin"]["d"]
        petal = D["petal"]
        ht = s * D["side"] * D["scales"][-1]
        r = max(r, ht * petal["r"] + petal["size"] * math.sqrt(2) * math.sin(math.radians(max(petal["tilt"]))))
        return [box(cx, cy, r, r)]
    if design == "bamboo_prism":
        r = s * D["side"] + max(so, D["node_lip"])
        return [box(cx, cy, r, r)]
    if design == "ink_stone":
        h = s * D["side"]
        r = h + so
        for pr in D["piers"]:
            r = max(r, h - T["glass_in"] + D["pier_gap"] + D["pier_d"] + max(pr["lean"], 0), abs(pr["at"]) * h + s * pr["w"])
        return [box(cx, cy, r, r)]
    if design == "garden_breaks":
        r = s * D["side"] + max(so, D["louvre"]["d"] - T["glass_in"])
        return [box(cx, cy, r, r)]
    if design == "sky_park":
        out = [box(cx + q["x"] * hx, cy + q["y"] * hy, q["w"] * hx + so, q["d"] * hy + so) for q in D["slabs"]]
        return out + [box(cx, cy, hx, D["terraces"]["w"] * hy)]
    if design == "conservatory_ring":
        out = [box(cx + q["x"] * hx, cy + q["y"] * hy, q["s"] * hx + so, q["s"] * hx + so) for q in D["towers"]]
        ring = D["ring"]
        r = ring["half"] * hx + ring["w"] / 2 + max(ring["eave"], ring["rib_w"])
        return out + [box(cx, cy, r, r)]
    raise KeyError(design)


def rect_dist(px, py, r):
    x0, y0, x1, y1 = r
    dx = max(x0 - px, 0, px - x1)
    dy = max(y0 - py, 0, py - y1)
    return math.hypot(dx, dy)


def rect_rect_gap(a, b):
    dx = max(b[0] - a[2], a[0] - b[2], 0)
    dy = max(b[1] - a[3], a[1] - b[3], 0)
    return math.hypot(dx, dy)


def seg_rect_dist(a, b, r, n=60):
    return min(rect_dist(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n, r)
               for i in range(n + 1))


PLATE_R = (0, 0, PLATE, PLATE)
CENTRE = (PLATE / 2, PLATE / 2)
BY = {t["name"]: t for t in TOWERS}


def floor_at(share, top):
    """Context's floor-line snap: share of top, down to a whole floor."""
    return math.floor(share * top / OWN_TOWER_FLOOR) * OWN_TOWER_FLOOR


def far_screen(f):
    """A far screen's frame on one slab of a slab-tower design (Context.slabTower): the piece's face on `side`
    (+1 north, -1 south) below its first setback (and, for the Horizon Conservatory, below its ring of halls)."""
    t = BY[f["tower"]]
    D = DESIGNS[t["design"]]
    kind, i = f["piece"]
    q = D[kind][i - 1]
    hx, hy = t["s"][0] / 2, t["s"][1] / 2
    cx, cy = t["c"][0] + q["x"] * hx, t["c"][1] + q["y"] * hy
    if kind == "towers":                     # the conservatory's square towers: half side s of the tower's half x
        px, py = q["s"] * hx, q["s"] * hx
    else:                                    # the sky park's slabs: half width w, half depth d
        px, py = q["w"] * hx, q["d"] * hy
    y = cy + f["side"] * py
    m = SCREEN_FAR["margin"]
    z0 = math.ceil((EYE_Z + abs(y - f["end_y"]) * math.tan(math.radians(SCREEN_FAR["elev"]))) / OWN_TOWER_FLOOR) \
        * OWN_TOWER_FLOOR
    z1 = z0 + SCREEN_FAR["floors"] * OWN_TOWER_FLOOR
    ceiling = floor_at(q["setbacks"][0][0], floor_at(q["top"], t["top"]))
    if "ring" in D:
        ceiling = min(ceiling, D["ring"]["z"])
    assert z1 < ceiling, f"{f['screen']}: the screen reaches the setback or the ring"
    return dict(x=[cx - px + m, cx + px - m], y=y, n=f["side"], z=[z0, z1])


def lotus_screen(f):
    """The Lotus Star strip (Context's lotus_star): the yaw-0 square's north face in the band from the last setback
    to the cap, scale scales[-1], where the 16-point star turns its next square yaws16[1] off it. That square's face
    crosses the north face clear * h from the centre (as Context's floor lines measure it) and its slab edge stands
    slab_out proud of it; the strip's back stands slab_out off the face, so its inner end clears that slab edge at
    clear * h + slab_out / sin(turn) - slab_out / tan(turn). Its outer end clears the corner fin (fin.w wide on the
    corner's diagonal), whose side meets the strip's back h + slab_out - fin.w / sqrt(2) from the centre."""
    t = BY[f["tower"]]
    D = DESIGNS[t["design"]]
    T = TIER
    h = min(t["s"]) / 2 * D["side"] * D["scales"][-1]
    lo = floor_at(D["setbacks"][-1], t["top"])
    assert floor_at(D["morph"], t["top"]) <= lo, "LotusStar: the top band is not the 16-point star"
    turn = math.radians(D["yaws16"][1])
    clear = math.tan(math.radians(45) - turn / 2)
    out = T["slab_out"]
    m = SCREEN_LOTUS["margin"]
    a0 = clear * h + out / math.sin(turn) - out / math.tan(turn) + m
    a1 = h + out - D["fin"]["w"] / math.sqrt(2) - m
    assert a1 > a0, "LotusStar: no room on the face"
    side = 1 if t["c"][0] < CENTRE[0] else -1    # the end toward the restaurant
    xs = sorted([t["c"][0] + side * a0, t["c"][0] + side * a1])
    return dict(x=xs, y=t["c"][1] + h, n=1, z=[lo + m, t["top"] - D["cap"]["h"] - m])


def screens():
    """ContextPlan.SCREENS: per screen its BuildNames key, its tower, its frame's outer edges along plan x (x) and
    in height (z), the face's plan y and outward sign n (+1 north), and how far past the face the frame's back stands
    (out: the slab edges' reach)."""
    out = []
    for f in SCREEN_FACES:
        r = far_screen(f) if "piece" in f else lotus_screen(f)
        out.append(dict(screen=f["screen"], tower=f["tower"], x=[round(v, 3) for v in r["x"]], y=round(r["y"], 3),
                        n=r["n"], z=r["z"], out=TIER["slab_out"]))
    return out


def checks():
    ok = True
    print(f"scale {M_PER_STUD} m/stud; ground z {GROUND_Z:.0f}; sun bearing "
          f"{math.degrees(math.atan2(SUN[0], SUN[1])) % 360:.1f} deg, elevation {SUN_ELEV:.1f} deg")
    half_diag = PLATE / math.sqrt(2)
    print("\ntower      gap-to-plate  sun-corridor (margin)  bearing  tier  design (extent past the slot)")
    for t in TOWERS:
        ext = extents(t)
        gap = min(rect_rect_gap(PLATE_R, r) for r in ext)
        # clear when every extent rect lies behind the plate centre (along the sun) or wholly
        # to one side of the corridor (half width half_diag); margin = the nearest side gap
        corridor_ok, margin = True, math.inf
        for r in ext:
            corners = [(x, y) for x in (r[0], r[2]) for y in (r[1], r[3])]
            along = [(x - CENTRE[0]) * SUN[0] + (y - CENTRE[1]) * SUN[1] for x, y in corners]
            across = [(x - CENTRE[0]) * SUN[1] - (y - CENTRE[1]) * SUN[0] for x, y in corners]
            if max(along) <= 0:
                continue
            side = max(min(across) - half_diag, -max(across) - half_diag)
            margin = min(margin, side)
            corridor_ok &= side >= 0
        ok &= corridor_ok
        vx, vy = t["c"][0] - CENTRE[0], t["c"][1] - CENTRE[1]
        brg = math.degrees(math.atan2(vx, vy)) % 360
        sr = rect(t)
        past = max(max(sr[0] - r[0], sr[1] - r[1], r[2] - sr[2], r[3] - sr[3]) for r in ext)
        print(f"{t['name']:9} {gap:8.0f}     {'clear' if corridor_ok else 'IN SUN':>8} "
              f"({'behind' if margin == math.inf else f'{margin:4.0f}':>6})  {brg:6.0f}   {t['tier']:4}  "
              f"{t['design']} ({max(past, 0):.0f})")
    print("\ntaxi route  length  lap(s)  min to plate  min to tower")
    for rt in TAXI_ROUTES:
        pts = rt["pts"]
        segs = list(zip(pts, pts[1:] + pts[:1]))
        length = sum(math.dist(a, b) for a, b in segs)
        dplate = min(seg_rect_dist(a, b, PLATE_R) for a, b in segs)
        dtower = min(seg_rect_dist(a, b, r) for a, b in segs for t in TOWERS for r in extents(t))
        good = dplate >= TAXI_CLEAR and dtower >= TAXI_TOWER_MARGIN
        ok &= good
        print(f"{rt['name'][:10]:10} {length:6.0f}  {length / rt['speed']:5.0f}  {dplate:8.0f}"
              f"      {dtower:6.0f}  {'ok' if good else 'FAIL'}")
    ok &= checks_5d()   # 5d: the city's lights and the cloud deck
    print("\nscreen      tower   x               face y    z            width x height")
    for r in screens():
        print(f"{r['screen']:11} {r['tower']:6} {r['x'][0]:7.1f} {r['x'][1]:7.1f}  {r['y']:8.1f}  "
              f"{r['z'][0]:5.1f} {r['z'][1]:5.1f}  {r['x'][1] - r['x'][0]:.1f} x {r['z'][1] - r['z'][0]:.1f}")
    total = 0
    for t in TOWERS:
        t["parts"] = DESIGNS[t["design"]]["target"]
        total += t["parts"]
    floors = int(OWN_TOWER_SHAFT / OWN_TOWER_FLOOR)
    lines = floors * (2 if OWN["spandrel"] > 0 else 1)          # slab edge and spandrel
    fins = 4 * int(PLATE / P["FIN_STEP"]) * OWN_TOWER_SEGMENTS
    lit = int(floors * OWN["lit"]) * 4 * (1 + OWN["people"])      # a panel and its people per face
    own = lines + fins + lit + OWN_TOWER_REPEATS * OWN_TOWER_JUNCTION_PARTS + OWN_TOWER_CROWN_PARTS
    taxis = sum(rt["craft"] for rt in TAXI_ROUTES) * PARTS_PER_TAXI
    per = ", ".join(f"{t['name']} {t['parts']}" for t in TOWERS)
    print(f"\nparts: skyline {total} ({per})")
    print(f"       own tower ~{own} ({floors} floors of slab edges and spandrels, {fins} fins at the "
          f"junction's FIN_STEP, {lit} lit panels and people, two junctions, the crown); taxis {taxis}; "
          f"total ~{total + own + taxis}")
    print("\nchecks", "PASS" if ok else "FAIL")
    return ok


# --- sketch -------------------------------------------------------------------------
S = 0.85           # px per stud
OX, OY = 1330, 1340   # plan (0, 0) on the sheet (sheet y grows down)


def sx(x):
    return OX + x * S


def sy(y):
    return OY - y * S


def svg():
    W, H = 3000, 2600
    b = [f'<rect width="{W}" height="{H}" fill="#f4f1ea"/>']
    for r, col, lab in ((FADE_READ, "#b9b2a4", "reads"), (FADE_GHOST, "#cdc6b8", "ghost"),
                        (FADE_GONE, "#ddd7cb", "gone")):
        b.append(f'<rect x="{sx(-r)}" y="{sy(PLATE + r)}" width="{(PLATE + 2 * r) * S}" '
                 f'height="{(PLATE + 2 * r) * S}" rx="{r * S}" fill="none" stroke="{col}" '
                 f'stroke-dasharray="10 8" stroke-width="2"/>')
        b.append(f'<text x="{sx(PLATE / 2)}" y="{sy(PLATE + r) + 22}" font-size="18" '
                 f'fill="#8a8274" text-anchor="middle">haze: {lab} ({r} from the facade)</text>')
    # sun corridor
    L = 2200
    hd = PLATE / math.sqrt(2)
    cx, cy = CENTRE
    px, py = -SUN[1], SUN[0]
    poly = [(cx + px * hd, cy + py * hd), (cx + px * hd + SUN[0] * L, cy + py * hd + SUN[1] * L),
            (cx - px * hd + SUN[0] * L, cy - py * hd + SUN[1] * L), (cx - px * hd, cy - py * hd)]
    b.append('<polygon points="' + " ".join(f"{sx(x)},{sy(y)}" for x, y in poly)
             + '" fill="#f2c27a" fill-opacity="0.35"/>')
    b.append(f'<text x="{sx(cx + SUN[0] * 1500)}" y="{sy(cy + SUN[1] * 1500) - 70}" font-size="22" '
             f'fill="#a06a20" text-anchor="middle">sun corridor (bearing 256, 5 deg up)</text>')
    # sightline cones
    for name, a, c, brg in OPENINGS:
        mx, my = (a[0] + c[0]) / 2, (a[1] + c[1]) / 2
        for side in (-1, 1):
            ang = math.radians(brg + side * FOV / 2)
            for e in (a, c):
                pass
            ex, ey = mx + math.sin(ang) * FADE_GHOST, my + math.cos(ang) * FADE_GHOST
            b.append(f'<line x1="{sx(mx)}" y1="{sy(my)}" x2="{sx(ex)}" y2="{sy(ey)}" '
                     f'stroke="#6f8fa8" stroke-width="1.5" stroke-dasharray="6 6"/>')
        tx, ty = mx + math.sin(math.radians(brg)) * 260, my + math.cos(math.radians(brg)) * 260
        b.append(f'<text x="{sx(tx)}" y="{sy(ty)}" font-size="17" fill="#45657e" '
                 f'text-anchor="middle">{name}</text>')
    # plate
    b.append(f'<rect x="{sx(0)}" y="{sy(PLATE)}" width="{PLATE * S}" height="{PLATE * S}" '
             f'fill="#3b3833"/>')
    b.append(f'<rect x="{sx(PORTAL_X[0])}" y="{sy(PLATE)}" width="{(PORTAL_X[1] - PORTAL_X[0]) * S}" '
             f'height="{PLATE * S}" fill="#7a9a5a"/>')
    b.append(f'<text x="{sx(PLATE / 2)}" y="{sy(PLATE / 2) + 6}" font-size="18" fill="#fff" '
             f'text-anchor="middle">DALBIT</text>')
    # taxi routes
    for rt, col in zip(TAXI_ROUTES, ("#c0504d", "#9b59b6", "#2e86c1")):
        pts = rt["pts"] + rt["pts"][:1]
        b.append('<polyline points="' + " ".join(f"{sx(x)},{sy(y)}" for x, y, _ in pts)
                 + f'" fill="none" stroke="{col}" stroke-width="3"/>')
        x, y, z = rt["pts"][0]
        b.append(f'<text x="{sx(x)}" y="{sy(y) - 10}" font-size="18" fill="{col}">taxi '
                 f'{rt["name"]}: {rt["craft"]} craft, {rt["speed"]} st/s, z {min(p[2] for p in rt["pts"])}'
                 f'..{max(p[2] for p in rt["pts"])}</text>')
    # bridges
    for t in TOWERS:
        if "bridge" in t:
            o = BY[t["bridge"][0]]
            b.append(f'<line x1="{sx(t["c"][0])}" y1="{sy(t["c"][1])}" x2="{sx(o["c"][0])}" '
                     f'y2="{sy(o["c"][1])}" stroke="#7a6a50" stroke-width="10"/>')
    # towers
    fills = dict(near="#6d665b", mid="#958d80", far="#b8b0a2")
    for t in TOWERS:
        for r in extents(t):
            b.append(f'<rect x="{sx(r[0])}" y="{sy(r[3])}" width="{(r[2] - r[0]) * S}" '
                     f'height="{(r[3] - r[1]) * S}" fill="none" stroke="{fills[t["tier"]]}" '
                     f'stroke-dasharray="4 4" stroke-width="1.5"/>')
        x0, y0, x1, y1 = rect(t)
        b.append(f'<rect x="{sx(x0)}" y="{sy(y1)}" width="{(x1 - x0) * S}" height="{(y1 - y0) * S}" '
                 f'fill="{fills[t["tier"]]}"/>')
        b.append(f'<text x="{sx(t["c"][0])}" y="{sy(t["c"][1]) - 4}" font-size="17" fill="#fff" '
                 f'text-anchor="middle">{t["name"]}</text>')
        b.append(f'<text x="{sx(t["c"][0])}" y="{sy(t["c"][1]) + 18}" font-size="15" fill="#fff" '
                 f'text-anchor="middle">top +{t["top"]}</text>')
    # scale bar and north
    b.append(f'<line x1="120" y1="{H - 80}" x2="{120 + 500 * S}" y2="{H - 80}" stroke="#333" stroke-width="4"/>')
    b.append(f'<text x="120" y="{H - 95}" font-size="20" fill="#333">500 studs (~150 m)</text>')
    b.append('<text x="120" y="60" font-size="30" fill="#333">Dalbit context, phase 5a proposal: '
             'top-down (plan north up)</text>')
    b.append(f'<text x="120" y="96" font-size="20" fill="#555">Towers rise from ground z {GROUND_Z:.0f} '
             f'(600 m below); tops relative to the datum. Dashed blue: {FOV} deg sightlines from each '
             f'opening, drawn to the ghost distance.</text>')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" '
            f'viewBox="0 0 {W} {H}" font-family="Helvetica, Arial">' + "".join(b) + "</svg>")


def lua(v, ind=1):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return '"' + v + '"'
    if isinstance(v, (list, tuple)):
        return "{" + ", ".join(lua(x, ind) for x in v) + "}"
    pad = "\t" * (ind + 1)
    return "{\n" + "".join(f"{pad}{k} = {lua(x, ind + 1)},\n" for k, x in v.items()) + "\t" * ind + "}"


def export_luau(out):
    towers = []
    for i, t in enumerate(TOWERS):
        d = {k: v for k, v in t.items() if k != "parts"}
        if "bridge" in d:
            d["bridge"] = dict(to=d["bridge"][0], z=d["bridge"][1])
        d["seed"] = SEED + i
        towers.append(d)
    routes = [dict(name=r["name"], craft=r["craft"], speed=r["speed"], pts=r["pts"]) for r in TAXI_ROUTES]
    designs = {k: {q: v for q, v in d.items() if q != "target"} for k, d in DESIGNS.items()}
    data = dict(GROUND_Z=GROUND_Z, FALL_MARGIN=FALL_MARGIN, FALL_Z=FALL_Z, TIER=TIER, OWN=OWN, DESIGNS=designs,
                SIGNATURE_FINISHES=SIGNATURE_FINISHES, JUNCTION_H=JUNCTION_H, JUNCTION_DECK=JUNCTION_DECK, BRIDGE=BRIDGE, TAXI=TAXI,
                DETAIL=DETAIL, TOWERS=towers, ROUTES=routes, SCREENS=screens(),
                CITY=CITY, CLOUDS=CLOUDS)   # 5d: the city's lights and the cloud deck
    lines = ["-- Generated by studio/context/context_plan.py (the source of truth for context",
             "-- values; it prints the checks and draws the sketch). Do not edit; change the script",
             "-- and re-export. Units: studs. Plan frame: x east, y north, z above the datum.",
             "return {"]
    lines += [f"\t{k} = {lua(v)}," for k, v in data.items()]
    lines.append("}")
    Path(out).write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    good = checks()
    for arg in sys.argv[1:]:
        if arg.endswith(".svg"):
            Path(arg).write_text(svg(), encoding="utf-8")
        elif arg.endswith(".luau"):
            export_luau(arg)
    sys.exit(0 if good else 1)
