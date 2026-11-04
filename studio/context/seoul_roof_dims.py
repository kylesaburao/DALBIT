"""The stadium roof's named values (brief 42, answers 119 to 131, 137 to 139; b1's section `Roof`). Plan studs (0.3 m a
stud), z in studs above the street, degrees where named. Every value a roof module reads lives here; the peers' values
(the drum, the rig, the towers) are read through their own modules by seoul_roof.py, never copied here.

The layers (seoul_roof_geom's surface S is the deck line):
    S             the deck line: the top of every structural member (spines, edge beams, ribs, the tower edge). The
                  heights CENTRE_Z and MOUTH_CROWN_Z are S's.
    above S       the skin: DECK_T of boards, then the shingles (SHINGLE_T, lapped SHINGLE_LAP), raised tiles
                  RAISED_PROUD more; its top is S + skin_up().
    below S       every member hangs from S by its own depth: a rib RIB_H, a spine its section's height (the truss's
                  envelope plus SPINE_CLAD each side), a mouth's edge beam EDGE_H, the tower edge TOWER_EDGE_H; the
                  edge light line hangs under the edge beam (EDGE_LIGHT_T).
Swatch names are Kit.Palette's (the "P:" rows prefix, seoul_rows.FINISH_PALETTE); every one exists in
studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau. Light kinds are Kit.Light's (the rows' "kit:" class).
"""

# --- heights (answer 124; the springs' height is s3's: the radial trusses' centre, seoul_production.rig_envelopes) ---
CENTRE_Z = 220.0          # S over the stage, at the plan root
MOUTH_CROWN_Z = 180.0     # S at each mouth's crown (its mid bearing between two towers)
CROWN_POWER = 2.0         # S falls from the centre as (r / edge radius) ** CROWN_POWER: 2 keeps the crown smooth
MOUTH_ARCH_POWER = 0.5    # each mouth's arch rises as (sin(pi s) + MOUTH_ARCH_EASE) ** MOUTH_ARCH_POWER, rescaled to
                          # the crown (seoul_roof_geom's A): below 1 springs it steeply
MOUTH_ARCH_EASE = 0.01    # the arch's offset under that power: its slope at the springs stays finite (S has no
                          # crease where the smoothing meets them)
SPINE_EASE = 24.0         # a spine's centre eases from its spring's height onto S's line over this much plan length
SPINE_CLAD = 0.6          # the spines' oak cladding round the truss's steel section, each side (answer 123)

# --- the plan outline ------------------------------------------------------------------------------------------------
MOUTH_SWELL = 30.0        # each mouth's edge reaches this far past the drum's fins (finR) at its crown (answer 129)
SLOT_W = 2.0              # PROVISIONAL until seoul_towers_roof_seat.SLOT_W: b3's lit glass slot, 2.0 studs from the
                          # tower's outline (b1's message of 2026-11-03); the roof's edge stops this short of the facade
DRY_MARGIN = 8.0          # the mouths' edges stay at least this far outside the fins' outer radius (dry under the roof)

# --- the surface's evaluation (seoul_roof_geom) ----------------------------------------------------------------------
SMOOTH_MAX_DEG = 180.0    # the angular smoothing's half-width at the centre, falling to 0 at the nearest edge
SMOOTH_GRID = 3600        # samples of the edge's coefficient round the turn (0.1 degree)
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
SHOE_RIM = 0.6            # PROVISIONAL shoe (until seoul_towers_roof_seat.shoes): the end section plus this each side
SHOE_IN = 3.0             # and this far into the tower behind the face
# answer 137: the collecting beams at NEEDLE and GUST go with the trusses' tower ends (s3's task); the fit leaves them
# out while rig_envelopes still holds them. SKY GATE's beam 002 stays, exposed, and the springs keep BEAM_GAP off it.
DROPPED_RIG = ("rigging.portal_collecting_beam.001", "rigging.portal_collecting_beam.003")
# answer 142: SKY GATE's spine bears on exposed beam 002 through its bronze shoe: its spring is where the spine's axis
# meets the beam's face toward the stadium, at the truss's centre height when the spine's depth plus SHOE_MARGIN each
# side fits the beam's band, else at the beam's mid-height. SHOE_MARGIN is b3's (seoul_towers_roof_seat).
SEAT_BEAM_TOWER = "SkyGate"
# the archive's radial truss chords' role (seoul_production.Role.CHORD), read through ctx so s3's rig, which reads the
# roof's springs and spines, is never called by them
ARCHIVE_CHORD = "radial_truss_chord"
SEAT_BEAM = "rigging.portal_collecting_beam.002"
SHOE_MARGIN = 1.0
BEAM_GAP = 2.0            # every spring's end and shoe stay this clear of the rig's remaining members (beam 002),
                          # and the roof this clear of the exposed members at the towers' glass (s3's Exposed)

# --- the fit's clearances (seoul_roof_fit) -------------------------------------------------------------------------
OPEN_BAND_MIN = 40.0      # the open band between the drum's fin crown and the roof's underside, at least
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

# --- the part budget (answers 130 and 145: full detail, about 48,000 to 50,000 parts with the oak deck boards) --------
BUDGET_MIN, BUDGET_MAX = 40000, 52000
PARTS_PER_NODE = 1 + NODE_BOLTS + 2      # the plate, its bolt caps, two tenon ends


def skin_up():
    """The skin's top above S: the boards, a shingle and its lap, a raised tile's rise."""
    return DECK_T + SHINGLE_T + SHINGLE_LAP + RAISED_PROUD
