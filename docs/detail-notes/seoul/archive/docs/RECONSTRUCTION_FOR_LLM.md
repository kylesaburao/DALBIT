# Reconstruction contract for a 3D-capable LLM or agent

Read `README.md`, `scene.schema.json` and then `scene.json`. If context is
limited, stream `scene.ndjson` instead. The OBJ/MTL and optional GLB are
triangle cross-checks; semantic geometry remains authoritative in scene.json.

## Objective

Reconstruct **SEOUL 2100 — THE CONVERGENCE** in a target 3D application using
ALL uniquely identified objects. Preserve geometry type, object IDs, labels,
parent groups, material names and metadata. Do not redesign the building from
screenshots or substitute a visual approximation for its metric coordinates.

## Hard constraints

- Metric, right-handed 3D coordinates: X east, Y north, Z vertical; origin
  is the CENTER of the city-grade audience floor.
- Main arena floor and concourse finished elevation: **Z=0 m**; NEVER move the
  stadium into the air or hang it between the three supertalls.
- Venue radius 75 m; inner concourse radius 67 m; one flat standing floor.
- Exactly ONE 24 m diameter DJ stage at Z=+2.5 m. Its 1.2 m outer parapet
  reaches Z=+3.7 m, with exactly TEN COUNTERS on the INSIDE face. Each station
  is spaced 36 degrees and faces radially outward.
- Eight permanent, fenced production compounds, each 8 x 10 m with a 25 m
  lattice pylon, weather-rated concert equipment and individually founded pad.
- 56 m outer-diameter supported annular show rig around Z=+32 m; three deep
  radial trusses supported on SIX independently ground-founded megacolumns.
- Three separate supertall envelopes of 1000, 900, and 800 m, tied to venue
  circulation by AT-GRADE podium galleries, but NOT used as rig support.
- Below-grade local service tunnels and a stage pit, not a 150 m suspended
  transfer deck or void beneath the arena.

## Geometry mapping

`box`: oriented cuboid. `beam`: rectangular section between XYZ endpoints.
`cylinder`: circular solid. `annulus`: hollow circular solid. `arc_wall`:
curved wall defined by centerline radius, wall thickness, z bounds, arc start
and arc sweep. `annular_sector`: curved counter/wedge defined by inner and
outer radius, angular interval, z bounds. `loft`: stitch consecutive ordered
XYZ perimeter rings (including the deliberately open-crown Tower C design).
`polyline`: semantic service/circulation/cable curve, not a solid mesh.
`point`: attachment, sensor, entrance, DJ or control node.

Please create target-native object structures (collections, folders, actors,
parts, geometry nodes, curves or meshes) while retaining all original object
IDs and tags. Do not move components to match the exploded sheet's diagrammatic
offsets; only the JSON geometry provides real world coordinates. Reconstruct
walls/curves using the full parameter sets rather than bounding boxes.

## Acceptance checks

Assert precisely: 8 `compound_plinth`; 10 `dj_counter`; 10 `dj_console`;
6 `portal_column`; 3 distinct `tower_mass`; 1 `production_annulus` of
outer radius 28 m; stage top 2.5 m; both grade slabs top 0 m. Verify no
missing physical objects and that all routed non-solid curves and point
locations remain available to the scene graph.

All structural, seismic, safety, occupancy, weather, sound, laser and fire
claims remain **unverified conceptual design intent**. Do not mistake visual
engineering detail for a certified design.
