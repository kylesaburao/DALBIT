"""The stadium roof's named values (brief 42, answers 119 to 131, 137 to 139; b1's section `Roof`). Plan studs (0.3 m a
stud), z in studs above the street, degrees where named. Every value a roof module reads lives here; the peers' values
(the drum, the rig, the towers) are read through their own modules by seoul_roof.py, never copied here.

The layers (seoul_roof_geom's surface S is the deck line):
    S             the deck line: the top of every structural member (spines, edge beams, ribs, the tower edge). The
                  design heights DESIGN_CENTRE_Z and DESIGN_CROWN_Z are S's; seoul_roof lowers them by EDGE_RISE_SHARE.
    above S       the skin: DECK_T of boards, then the shingles (SHINGLE_T, lapped SHINGLE_LAP), raised tiles
                  RAISED_PROUD more; its top is S + skin_up().
    below S       every member hangs from S by its own depth: a rib RIB_H, a spine its section's height (the truss's
                  envelope plus SPINE_CLAD each side), a mouth's edge beam EDGE_H, the tower edge TOWER_EDGE_H; the
                  edge light line hangs under the edge beam (EDGE_LIGHT_T).
Swatch names are Kit.Palette's (the "P:" rows prefix, seoul_rows.FINISH_PALETTE); every one exists in
studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau. Light kinds are Kit.Light's (the rows' "kit:" class).
"""
from typing import NamedTuple, Sequence

# --- heights (answer 124's design shell, lowered by brief 43's answer 7 in seoul_roof: heights) ---------------------
# The design springs stand at s3's radial trusses' centre (seoul_production.rig_envelopes) less half a spine's depth.
DESIGN_CENTRE_Z = 220.0   # the design S over the stage, at the plan root
DESIGN_CROWN_Z = 180.0    # the design S at each mouth's crown (its mid bearing between two towers)
EDGE_RISE_SHARE = 0.5     # answer 7 ("halve it all along"): every point of the edge's underside (S less EDGE_H) rises
                          # over the drum's top (seoul_stadium_dims.DRUM_TOP) by this share of its design rise; the
                          # centre drops by the mouths' crowns' amount
CROWN_POWER = 2.0         # S falls from the centre as (r / edge radius) ** CROWN_POWER: 2 keeps the crown smooth
MOUTH_ARCH_POWER = 0.5    # each mouth's arch rises as (sin(pi s) + MOUTH_ARCH_EASE) ** MOUTH_ARCH_POWER, rescaled to
                          # the crown (seoul_roof_geom's A): below 1 springs it steeply
MOUTH_ARCH_EASE = 0.01    # the arch's offset under that power: its slope at the springs stays finite (S has no
                          # crease where the smoothing meets them)
SPINE_EASE = 24.0         # a spine's centre eases from its spring's height onto S's line over this much plan length
SPINE_CLAD = 0.6          # the spines' oak cladding round the truss's steel section, each side (answer 123)

# --- the plan outline ------------------------------------------------------------------------------------------------
MOUTH_SWELL = 30.0        # each mouth's edge reaches this far past the drum's fins (finR) at its crown (answer 129)
DRY_MARGIN = 8.0          # the mouths' edges stay at least this far outside the fins' outer radius (dry under the roof)
# brief 59 item 4 (the user): the arrival mouth is mirrored about the entry axis (seoul_stadium_dims.ARRIVAL), and a
# level return in the mouth edge's section runs from its end to the next tower's edge (SKY GATE's), landing mid-way
# along the stretch of that edge running BEAM_GAP off the exposed rig member face that faces the mouth's end (SKY GATE's
# portal column, seoul_roof_geom.landing); the strip between them is open sky

# --- the surface's evaluation (seoul_roof_geom) ----------------------------------------------------------------------
SMOOTH_MAX_DEG = 180.0    # the angular smoothing's half-width at the centre, falling to 0 at the nearest edge
SMOOTH_GRID = 3600        # samples of the edge's coefficient round the turn (0.1 degree)
OUTLINE_BAND = 16.0       # near the outline the window opens with the distance in from it, up to this many studs of arc
                          # (brief 46 item 14: the steps and springs of the outline spread, the outline stays put)
OUTLINE_SLOPE = 2.0       # the window's half-width, studs of arc per stud in from the outline
NORMAL_STEP = 0.25        # the central-difference step of the surface's gradient
EDGE_SAMPLES = 48         # points per mouth when an edge or outline is sampled

# --- members (answers 121, 123, 125; w across, h deep, studs) --------------------------------------------------------
RIB_W, RIB_H = 1.6, 3.2           # the oak lattice ribs, both families
EDGE_W, EDGE_H = 4.0, 12.0        # each mouth's deep oak-clad edge beam
TOWER_EDGE_W, TOWER_EDGE_H = 3.0, 8.0   # the oak edge along each tower's face, across the slot from the glass
EDGE_LIGHT_W, EDGE_LIGHT_T = 0.6, 0.2   # the warm light line under each mouth's edge beam

# --- the lattice (answer 121): two families of straight plan lines fanning from a focus behind each tower ----------
FAN_FOCUS_BACK = 120.0    # the fan's focus stands this far behind each tower's spine spring, along the spine's line
RIB_PITCH = 8.0           # neighbouring ribs of one family are this far apart at FAN_REF_DIST from their focus
FAN_REF_DIST = 360.0
FAN_MAX_RIBS = 400        # a family never holds more ribs than this (a guard, far over any real fan)

# --- the nodes (answer 121): dark bronze steel, brass bolt caps, through-tenon ends ----------------------------------
NODE_W, NODE_T = 2.6, 0.5         # the bronze node plate: square side, thickness (under the ribs' crossing)
NODE_BOLTS = 4                    # brass bolt caps per node
BOLT_CAP_D, BOLT_CAP_H = 0.4, 0.2
TENON_PROUD = 0.6                 # a rib's through-tenon end stands this far past the member it passes
HUB_CLEAR = 6.0                   # every rib end stays this far (plan) off the root, outside the spines' crown
                                  # hub (seoul_roof_spines checks its hub fits inside it)

# --- the skin (answers 122, 128, 138) --------------------------------------------------------------------------------
DECK_T = 0.4              # the boards on the ribs
SHINGLE_T = 0.2           # a shingle's thickness
SHINGLE_LAP = 0.3         # each course laps the one below by this
COURSE_DIV = 4            # shingle courses per rib bay along each family (the seams follow the ribs)
RAISED_PROUD = 0.4        # a raised tile stands this far proud of its course
TILE_MOD, TILE_A, TILE_B = 7, 1, 3   # the even scatter: cell (i, j) is raised when (i TILE_A + j TILE_B) % TILE_MOD
                                     # is 0, one in TILE_MOD on a sheared lattice (answer 128)

# --- swatches (Kit.Palette names; answers 121, 125, 138) -------------------------------------------------------------
OAK = "Oak"               # ribs, spines' and edge beams' cladding, the tower edge
BRONZE = "Fin"            # the dark bronze steel: nodes, the spines' steel, shoes
BRASS = "Brass"           # bolt caps
SKIN = "Stainless"        # the shingles and raised tiles (answer 138)
GLOW = "Glow"             # the mouths' warm light lines, the only glow (answer 138)
UPLIGHT_KIND = "GardenUplight"   # Kit.Light's warm upward spot for the oak underside (answer 126)
UPLIGHT_PITCH = 24.0      # one uplight about this often along the spines and edge beams

# --- the springs and the shoes (answer 127; b3 builds the shoes) ---------------------------------------------------
SPRING_BOX_L = 6.0        # the member end a spring's gap is measured from: this long from the roof's edge
# answer 137: the collecting beams at NEEDLE and GUST go with the trusses' tower ends (s3's task); the fit leaves them
# out while rig_envelopes still holds them. SKY GATE's beam 002 stays, exposed in front of the tower's face, under the
# roof's lowest underside less FIXTURE_CLEAR like every portal member (rig_top).
DROPPED_RIG = ("rigging.portal_collecting_beam.001", "rigging.portal_collecting_beam.003")
# brief 43 answer 10: SKY GATE's spine lands in a bronze shoe on the tower's face like the others, and the fit checks
# the recess soffit there
SEAT_BEAM_TOWER = "SkyGate"
# the archive's radial truss chords' role (seoul_production.Role.CHORD), read through ctx so s3's rig, which reads the
# roof's springs and spines, is never called by them
ARCHIVE_CHORD = "radial_truss_chord"
SHOE_MARGIN = 1.0
BEAM_GAP = 2.0            # every spring's end and shoe stay this clear of the rig's remaining members (beam 002),
                          # and the roof this clear of the exposed members at the towers' glass (s3's Exposed)

# --- the fit's clearances (seoul_roof_fit) -------------------------------------------------------------------------
DESIGN_OPEN_BAND = 40.0   # the design shell's open band between the drum's fin crown and the roof's underside
OPEN_BAND_MIN = DESIGN_OPEN_BAND * EDGE_RISE_SHARE   # that band at least, scaled with the edge (answer 7, the director)
TERRACE_HEADROOM = 40.0   # the roof's underside over a terrace's floor, at least
RING_CLEAR = 20.0         # a ring's top under the spines' underside, at least (the hangers' length)
FIXTURE_CLEAR = 10.0      # a show fixture or rig member under the roof's underside, at least
TOWER_SAMPLES = 9         # heights sampled through the roof's band when the towers' faces are checked
FIT_TOL = 1e-3            # studs

# --- envelopes (roof_envelopes) and the dry zone (dry_zone) --------------------------------------------------------
ENVELOPE_SEG = 24.0       # a member's envelope box spans at most this much of its length
SHELL_TILE = 48.0         # the shell's envelope tiles: squares this wide in plan
SHELL_TILE_MIN = 1.0      # split in quarters near a tower edge down to this (under the slot's width)
RUN_RISE = 0.5            # studs: a spine envelope run near its spring rises at most this much along its centre
RUN_STEP = 0.25           # studs: the spine's centre line is sampled this often (plan) near its spring
STREET_Z = 0.0            # the dry zone's floor: the street

# --- the part budget (answers 130 and 145: full detail with the oak deck boards; brief 50: every joint closed, about
# 57,000 at most) -----------------------------------------------------------------------------------------------------
BUDGET_MIN, BUDGET_MAX = 40000, 57000
PARTS_PER_NODE = 1 + NODE_BOLTS + 2      # the plate, its bolt caps, two tenon ends


def skin_up():
    """The skin's top above S: the boards, a shingle and its lap, a raised tile's rise."""
    return DECK_T + SHINGLE_T + SHINGLE_LAP + RAISED_PROUD


# --- the deck line and the lowest underside, shell-free (the user, "Lower the rig columns", brief 60) ----------------
# Pure arithmetic on the drum's top and the archive's truss chords, so s3's rig_envelopes reads them without calling
# seoul_roof (whose inputs read rig_envelopes back through the towers' roof seat). seoul_roof's heights use these too.
Chord = tuple[Sequence[float], Sequence[float], float, float]   # (a, b, w, h): a truss chord as ctx.beam gives it


def lowered(top: float, design_s: float) -> float:
    """S at a point of the edge from its design S (answer 7): the edge's underside (S less EDGE_H) rises over the
    drum's top by EDGE_RISE_SHARE of its design rise."""
    return top + EDGE_H + EDGE_RISE_SHARE * (design_s - EDGE_H - top)


def truss_band(chords: Sequence[Chord]) -> tuple[float, float]:
    """A radial truss's (centre z, depth) over its chords: from the lowest chord's underside to the highest's top."""
    z0 = min(min(a[2], b[2]) - h / 2 for a, b, _, h in chords)
    z1 = max(max(a[2], b[2]) + h / 2 for a, b, _, h in chords)
    return (z0 + z1) / 2, z1 - z0


def spine_depth(truss_h: float) -> float:
    """A spine's depth: the truss's, clad in oak each side (SPINE_CLAD)."""
    return truss_h + 2 * SPINE_CLAD


def deepest(spine_depths: Sequence[float]) -> float:
    """The deepest member under S: the spines, a mouth's edge beam with its light line, the tower edge, a rib."""
    return max(list(spine_depths) + [EDGE_H + EDGE_LIGHT_T, TOWER_EDGE_H, RIB_H])


def deck_z(top: float, truss_z: float, truss_h: float) -> float:
    """A spine seat's deck line (S at its tower's edge): the truss's centre plus half the spine's depth, lowered over
    the drum's top (lowered)."""
    return lowered(top, truss_z + spine_depth(truss_h) / 2)


def lowest_underside(top: float, bands: Sequence[tuple[float, float]]) -> float:
    """The roof's lowest underside: S falls from the centre to its tower edges, so its least is the lowest seat's deck
    line (deck_z over each truss's (centre z, depth) band) less the deepest member (deepest)."""
    return min(deck_z(top, z, h) for z, h in bands) - deepest([spine_depth(h) for _, h in bands])


def rig_top(top: float, bands: Sequence[tuple[float, float]]) -> float:
    """The highest a rig member under the roof reaches: the lowest underside less FIXTURE_CLEAR."""
    return lowest_underside(top, bands) - FIXTURE_CLEAR


# --- the accepted leftovers (brief 46 item 26, the user: the roof stays as smoothed, SkyGate's step isn't softened, and
# what remains at the steps and springs is accepted) ------------------------------------------------------------------
class Accepted(NamedTuple):
    """The most offenders a check lets pass (limit), each within reach studs (plan) of a mouth spring. A check fails on
    one more, or on any farther away."""
    limit: int
    reach: float


ACCEPT_SKIN_OFF_S = Accepted(29, 66.5)          # skin plates off the surface
ACCEPT_SKIN_OVERLAPS = Accepted(65, 62.6)       # skin part into skin part
ACCEPT_DECK_SKIN = Accepted(285, 79.0)          # deck board into skin plate
ACCEPT_DECK_SKIN_COPLANAR = Accepted(3, 8.3)    # deck board and skin plate in one plane
# Boards S strays from past the share. The count is the real bound here; the reach barely limits by place. 116 of them
# lie within 116.2 of a mouth spring, and the farthest 3 are the run past the outline at the Gust to SkyGate mouth's
# crown, which sets the reach. No one distance (spring point, spring or step ray, in from the outline) holds all of them
# in a zone much smaller than this reach's. Those 3 (house.roof.deck.1.1.000.001 to .003, thin oak rows just past the
# skin's rim that show from overhead, the plaza and the mouth) are kept as they are by the user's "Keep them" (brief 46
# item 33).
ACCEPT_MISFIT_BOARDS = Accepted(119, 160.3)
# Edges x skin and ribs x skin: the 3 pairs at SkyGate's step, plates off the surface reaching into what they cross (two
# tower edge tops and a rib). Accepted under brief 46 item 26 and the director's decision of 2026-11-06 under Speed
# first, the user may overrule.
ACCEPT_EDGES_SKIN = Accepted(2, 51.5)
ACCEPT_RIBS_SKIN = Accepted(1, 50.0)
ACCEPT_JOINT_MAX = 0.508                        # studs: the widest head joint
ACCEPT_JOINT_REACH = 58.0                       # studs: a joint wider than the skin's hairline lies this near a mouth spring


def accepted(distances: Sequence[float], figure: Accepted) -> bool:
    """Whether offenders at these distances from the nearest mouth spring all fall within an accepted figure."""
    return len(distances) <= figure.limit and all(d <= figure.reach for d in distances)
