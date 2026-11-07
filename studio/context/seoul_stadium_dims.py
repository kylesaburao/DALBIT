"""The stadium shell's shared dimensions (brief 42, s2): the values more than one of s2's section modules reads, and
the values other builders' sections read through s2 (the interfaces recorded in docs/builders/s2.md). Archive metres
and archive degrees (CCW from archive +x), archive frame centred on the DJ platform; the section modules turn them into
plan studs through ctx. A value one module alone uses lives in that module.

Sources: the archive's geometry (ids named beside each value), brief 42's answers 14, 15, 18, 55 to 58, 88 to 91 and 99
and their settlements, and the agreed interfaces with s3, s4 and s5.
"""
import math

# --- the slab (site.grade_slab.001, site.concourse_slab.001, site.drainage_channel.001) ---------------------------
SLAB_TOP = 0.0            # the street and the audience floor meet at z 0 (archive datum)
SLAB_BOTTOM = -0.5        # both slabs' z_min; s5's upper level ceilings sit under it
PIT_EDGE_R = 8.25         # the slab stops on the outer face of s5's pit retaining wall (centreline 8.0, 0.5 thick)
AUDIENCE_R = 66.6         # the audience floor out to the drainage channel's inner edge
DRAIN_R0, DRAIN_R1 = 66.6, 66.9   # site.drainage_channel.001 (a grate ring flush with the floor)
CONCOURSE_R0 = 67.0       # site.concourse_slab.001's inner radius: the concourse's edge (a brass line 66.9 to 67.0)
SLAB_R = 75.0             # site.concourse_slab.001's outer radius: the slab's edge under the drum
RING_FACETS = 120         # facets of every ring at the drum's scale: a 3-degree grid, the archive fascia's arcs
RING_PHASE = 0.0          # a facet vertex at archive 0 degrees, on the fascia arcs' 3-degree grid

# --- the drum (stadium.perimeter_fascia.*, answer 15) ------------------------------------------------------------
BAY_DEG = 3.0             # one archive fascia arc per bay
GLAZING_R = 74.6          # the fascia's centreline: the drum's glazing line
GLAZING_T = 0.42          # the fascia's thickness (outer face 74.81, inner face 74.39)
FIN_R0, FIN_R1 = 74.81, 75.6   # fins stand outside the glazing; FIN_R0 is the joints' seam (s4's lobby floor from it)
FOOT_GLOW_W = 0.12        # the foot band's Glow strip in front of the fins' feet
FOOT_LIP_W = 0.15         # the stone lip in front of the strip
DRUM_TOP = 20.1           # 67 studs (answer 15)
CONCOURSE_CLEAR = 8.0     # the concourse hall's clear height (answer 18; 26.7 studs)
CONCOURSE_ROOF_TOP = 9.0  # its roof's top (30 studs)
INNER_FASCIA_R = 67.0     # the roof's inner fascia face, toward the floor: s3's wash mounts, z 8.0 to 9.0
COLUMN_R = 73.6           # stadium.perimeter_column.* (1.1 m square), raised to the concourse roof
ARCH_CROWN_Z = 13.5       # answer 55: the arch crowns over the grand entrance at about 45 studs
ARCH_SPRING_Z = 6.2       # it springs from GUST's and SKY GATE's foot rings, under the terraces' cornice (answer 99)

# --- the openings in the glazing line (archive degrees) -----------------------------------------------------------
# kind "exit": operations.exit_threshold.00n, glazed sliding pairs parked open (d2's settlement), signed 출구 EXIT n.
# kind "joint": where a tower stands against the drum (answers 88 to 91): one opening from the exit before its bearing
#   to the exit after it, its head at the concourse's clear height; the two exits inside keep their records and signs.
# kind "arrival": the 4th grand entrance (answer 14; column .017 and fascia .059 to .062 omitted), double height.
EXIT_CLEAR = 5.0          # operations.exit_route.* width_m
EXIT_HEAD = 3.6           # the doors' head; a glazed transom above to the concourse roof
GRAND_CLEAR = 14.7        # between the portal jambs' inner faces (jambs 1.7 m square at +/-8.2 m)
ARRIVAL_CANOPY_UNDER = 5.6        # the arrival canopy's underside (18.67 studs)
ARRIVAL_CANOPY_TOP = ARCH_SPRING_Z  # its top on the arch's spring line (20.67 studs)
ARRIVAL_HEAD = CONCOURSE_CLEAR     # the arrival portal is the concourse's full double height
JOINT_HEAD = CONCOURSE_CLEAR       # so is a joint (answer 89)
OPENING_FRAME = 0.3      # every opening's frame width in the glazing line: the drum glazing stops at clear / 2 + this
ENTRY_PATH_W = 8.0        # operations.public_entry_route.* width_m: the grand entrances' radial path


def exit_deg(n):
    """Exit n's centre (archive degrees): operations.exit_threshold.00n at 15 + 30(n - 1)."""
    return 15.0 + 30.0 * (n - 1)


def outer_apothem():
    """The foot band plinth's outer face (metres, the apothem of its RING_FACETS-gon): the drum's outer line at the
    ground, which s4's foot rings stop short of."""
    return FIN_R1 + FOOT_GLOW_W + FOOT_LIP_W


# The three joints (answers 88 and 89): key (s3 reads these entrance keys), bearing and the archive's route id there.
# Which tower stands at each follows the towers' data (seoul_stadium.joints_at: each tower's centre, nearest bearing).
GALLERIES = (("GalleryA", 90.0, "operations.public_entry_route.001"),
             ("GalleryB", 330.0, "operations.public_entry_route.002"),
             ("GalleryC", 210.0, "operations.public_entry_route.003"))
ARRIVAL = ("Arrival", 270.0, "house.stadium.arrival_portal.001")
EXITS = tuple(("Exit%02d" % n, exit_deg(n), "operations.exit_threshold.%03d" % n) for n in range(1, 13))
# A joint's exits stand half the exits' pitch either side of its bearing (answer 91); its half-angle on the glazing
# line runs to their far frames' edges, the arc (EXIT_CLEAR / 2 + OPENING_FRAME) on GLAZING_R past each exit's axis
# (17.15 degrees, about 147 studs at the seam), the same derivation as s4's seoul_towers_joint.half_angle.
JOINT_EXIT_OFFSET = (exit_deg(2) - exit_deg(1)) / 2
JOINT_HALF_DEG = JOINT_EXIT_OFFSET + math.degrees((EXIT_CLEAR / 2 + OPENING_FRAME) / GLAZING_R)

# --- the DJ platform: brief 53's podium (stage.*, the archive's stage moved in to PODIUM_R) -------------------------
# The podium is the archive's stage (stage.stage_base.001, radius ARCHIVE_STAGE_R) with its edge, parapet and counters
# moved in by PODIUM_SHIFT (the user's answer 2), carrying two DJ sets (answer 1) in place of the ten stations. The
# floor's bands and joints stay anchored on the archive's stage edge (item 12).
ARCHIVE_STAGE_R = 12.0    # stage.stage_base.001's radius_m
PODIUM_R = 10.5           # the podium's outer radius (brief 53, the user's answer 2)
PODIUM_SHIFT = PODIUM_R - ARCHIVE_STAGE_R   # every ring on the podium (parapet, reveal, counters, the DJs' stand)
FLOOR_BAND_ANCHOR_R = ARCHIVE_STAGE_R       # the floor's bands keep the archive's stage edge (brief 53 item 12)
STAGE_TOP = 2.5           # the deck's top (the archive's stage top)
DECK_BOTTOM = 2.2         # the deck slab's underside (s5's shaft and stair stop under it)
STAGE_FACETS = 60         # 6-degree facets, a vertex on each set's bearing
PARAPET_DEPTH = 0.44      # stage.parapet.001's thickness_m: its outer face is the stage's edge
PARAPET_INNER_R = PODIUM_R - PARAPET_DEPTH        # the parapet's inner face on the podium: the deck's edge
PARAPET_CENTRE_R = PODIUM_R - PARAPET_DEPTH / 2   # its centreline (the stage jets stand on it)
OPENINGS_INSIDE_R = 7.0   # s5's lift head and spiral opening stay inside this radius (the DJs' walkway outside it)

# --- brief 53's two DJ sets ----------------------------------------------------------------------------------------
FULL_TURN, HALF_TURN = 360.0, 180.0
DJ_SET_FACETS = 8         # each set spans eight of the STAGE_FACETS facets, centred on its bearing (item 17)
DJ_SET_HALF_DEG = DJ_SET_FACETS / 2 * FULL_TURN / STAGE_FACETS
DJ_SET_DJS = 4            # the whole group plays at one set (answers 3 and 5); a set holds a media player per DJ
DJ_SET_MAIN_DEG = ARRIVAL[1]          # the main set faces the arrival portal, on the boulevard's axis (answer 1)
DJ_SET_SECOND_DEG = (DJ_SET_MAIN_DEG + HALF_TURN) % FULL_TURN   # the second set, opposite
# (id, centre bearing in archive degrees), the main set first
DJ_SETS = (("house.stage.dj_set.001", DJ_SET_MAIN_DEG), ("house.stage.dj_set.002", DJ_SET_SECOND_DEG))
DJ_WALK_VIA_DEG = HALF_TURN   # the DJs walk between the sets and from the stair round this side (item 13)
