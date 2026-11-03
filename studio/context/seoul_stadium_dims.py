"""The stadium shell's shared dimensions (brief 42, s2): the values more than one of s2's section modules reads, and
the values other builders' sections read through s2 (the interfaces recorded in docs/builders/s2.md). Archive metres
and archive degrees (CCW from archive +x), archive frame centred on the DJ platform; the section modules turn them into
plan studs through ctx. A value one module alone uses lives in that module.

Sources: the archive's geometry (ids named beside each value), brief 42's answers 14, 15, 18, 55 to 58 and their
settlements, and the agreed interfaces with s3, s4 and s5.
"""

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
FIN_R0, FIN_R1 = 74.81, 75.6   # fins stand outside the glazing (s4's galleries start at FIN_R0)
DRUM_TOP = 20.1           # 67 studs (answer 15)
CONCOURSE_CLEAR = 8.0     # the concourse hall's clear height (answer 18; 26.7 studs)
CONCOURSE_ROOF_TOP = 9.0  # its roof's top (30 studs)
INNER_FASCIA_R = 67.0     # the roof's inner fascia face, toward the floor: s3's wash mounts, z 8.0 to 9.0
COLUMN_R = 73.6           # stadium.perimeter_column.* (1.1 m square), raised to the concourse roof
ARCH_CROWN_Z = 13.5       # answer 55: the arch crowns over the grand entrance at about 45 studs
ARCH_SPRING_Z = 6.2       # it springs at the framing galleries, at their roof top (s4: 20.67 studs)

# --- the openings in the glazing line (archive degrees) -----------------------------------------------------------
# kind "exit": operations.exit_threshold.00n, glazed sliding pairs parked open (d2's settlement), signed 출구 EXIT n.
# kind "gallery": a tower gallery's end (s4): the opening between the portal jambs' inner faces, to s4's ceiling.
# kind "arrival": the 4th grand entrance (answer 14; column .017 and fascia .059 to .062 omitted), double height.
EXIT_CLEAR = 5.0          # operations.exit_route.* width_m
EXIT_HEAD = 3.6           # the doors' head; a glazed transom above to the concourse roof
GRAND_CLEAR = 14.7        # between the portal jambs' inner faces (jambs 1.7 m square at +/-8.2 m)
GALLERY_HEAD = 5.6        # s4's gallery ceiling (18.67 studs)
GALLERY_ROOF_TOP = 6.2    # s4's gallery roof top (20.67 studs); the fins over a gallery stand on it
GALLERY_WALL_INNER = 8.379        # s4's gallery glass, inner face from the axis (27.93 studs)
GALLERY_WALL_OUTER = 8.5  # s4's gallery side walls' outer line from the axis
ARRIVAL_HEAD = CONCOURSE_CLEAR     # the arrival portal is the concourse's full double height
OPENING_FRAME = 0.3      # every opening's frame width in the glazing line: the drum glazing stops at clear / 2 + this
ENTRY_PATH_W = 8.0        # operations.public_entry_route.* width_m: the grand entrances' radial path


def exit_deg(n):
    """Exit n's centre (archive degrees): operations.exit_threshold.00n at 15 + 30(n - 1)."""
    return 15.0 + 30.0 * (n - 1)


GALLERIES = (("GalleryA", 90.0, "operations.public_entry_route.001"),
             ("GalleryB", 330.0, "operations.public_entry_route.002"),
             ("GalleryC", 210.0, "operations.public_entry_route.003"))
ARRIVAL = ("Arrival", 270.0, "house.stadium.arrival_portal.001")
EXITS = tuple(("Exit%02d" % n, exit_deg(n), "operations.exit_threshold.%03d" % n) for n in range(1, 13))

# --- the DJ platform (stage.*) -------------------------------------------------------------------------------------
STAGE_R = 12.0            # stage.stage_base.001
STAGE_TOP = 2.5           # the deck's top (the archive's stage top)
DECK_BOTTOM = 2.2         # the deck slab's underside (s5's shaft and stair stop under it)
STAGE_FACETS = 60         # 6-degree facets: each station's 36 degrees is six
PARAPET_INNER_R = 11.56  # stage.parapet.001: centreline 11.78, 0.44 thick
OPENINGS_INSIDE_R = 7.0   # s5's lift head and spiral opening stay inside this radius (the DJs' walkway outside it)
