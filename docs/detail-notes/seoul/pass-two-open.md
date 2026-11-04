# Seoul 2100 pass two: the open check results

Logged at close-up (2026-11-04) from the first-pass delivery on main aebe847b, so they survive the session's scratch.
Each line is quoted from the logs, cut to 220 characters. See `docs/DIRECTOR-HANDOFF.md` for owners and next steps.

## The plan's FAIL lines (`seoul_plan.py` on b1-roof-ship d11077bd = main's pages)

```
FAIL Production: one for one: primary_hanger, 3 archive objects, each built once
FAIL Production: every built id once: duplicated rigging.primary_hanger.001
FAIL Production: rows: every archive object of the 40 roles (1529, less 65 unbuilt: answer 137's beams and any truss the roof's spines stand for) carries its id in Meta, or as a spot in Spots.Counters (10 point objects, 
FAIL Towers: Needle: the recess's soffit stands RECESS_ROOF_GAP 3.0 over the roof's spring band wherever the band meets it (band top 134.313; soffit z by facet {1: 137.313, 22: 137.313}): 1 short [('rigging.portal_column
FAIL Towers: SkyGate: the recess fill (878 parts) and the roof seat's (137) never fill one cell: 1 overlapping pairs [(16600, 17821)]
FAIL Towers: SkyGate spine shoe house.skyscrapers.roofseat_shoe.007: meets 1 Towers rows [16600] and the facade rule at 0 facet heights []
FAIL Towers: Gust shoes seat on {'spine': 'facade'} (springs off the outline by {'spine': 0.226}, each shoe reaching back inside it); ['edge_l', 'edge_r'] on neither a member's face nor the (stepped) facade
FAIL Towers: roof envelope house.roof.spine.081 (spine): meets 1 Towers rows [16600] and the facade rule at 0 facet heights [] (touching allowed)
FAIL Towers: Needle slot: lit glass under every roof edge sample on the glass (0 without, 98 at a shoe, 14 where its straight runs cut a corner off SLOT_W; 32 edge spans in front of a rig member and 12 where a spine pass
FAIL Towers: SkyGate slot: lit glass under every roof edge sample on the glass (1 without, 48 at a shoe, 0 where its straight runs cut a corner off SLOT_W; 232 edge spans in front of a rig member and 0 where a spine pass
FAIL Roof: roof spines: 224 interpenetrations among 3786 spine parts and the roof's other 46110 (Gust 1 spine_flange / row 23643 0.0345; Gust 1 spine_flange / row 23643 0.0368; Gust 2 spine_flange / row 23643 0.0368; Gus
FAIL Roof: every rib piece end off a station touches a member or another lattice part within JOINT_TOL (3216 ends, 5 at the crown hub's clearance; 8 loose: [2266, 7025, 8255, 8256, 8663, 8664, 13121, 13122])
FAIL Roof: every node plate square to S's normal at its crossing, at least RIB_H and COPLANAR_SET under S (1511 plates, at most 41.037 lower; off: [11704])
FAIL Roof: no deck part into another, a lattice part under S or a member's stand-in beyond 0.010 outside misfit boards (1702: [((1, 22451, 0.01734832262150121), (1951.7, -198.1)), ((1, 22701, 0.20000000000027285), (1951.
FAIL Roof: roof skin on S: every part between 0.40 and 1.30 over S (the boards' line and skin_up, 0.08 tolerance): 281 off, the least -5.653, the most 6.665; 0.4, 39.1 and 99.6 studs from the nearest mouth spring, at lea
FAIL Roof: roof skin closes the outline: 25 of 240613 samples 1 apart uncovered (more than 0.5 inside the outline, 0.05 from a part): (1473.7, -409.3), (1510.7, -402.3), (1511.7, -407.3), (1511.7, -402.3), (1512.7, -402.
FAIL Roof: roof skin head joints: the widest opens 3.026 studs (at most 0.1)
FAIL Roof: roof skin: no coplanar overlap among its 22468 parts (4 pairs, the first [(3646, 3710, 0.035298531511216424), (3709, 3710, 0.03443651036650408), (3857, 3924, 0.018394145197817124), (3923, 3924, 0.0178984803642
FAIL Roof: roof skin: no part in another past 0.01 studs (575 pairs, the deepest 0.200, the first [(2620, 2678, 0.027108675132922144), (2858, 2919, 0.02360995392541554), (2982, 3046, 0.04253512405057336), (3646, 3709, 0.
FAIL Roof: roof edges: 9 interpenetrations over 0.01 (first [(711, 13621, 0.010589719853498991), (713, 13621, 0.010589716318634146), (757, 40180, 0.20000000000004547)])
FAIL Roof: roof clear of the towers (Towers rows, the slot): least 0.082 studs (seoul_roof_skin row 39545 to Towers row 17823; at least 2), 366 pairs closer
FAIL Roof: roof clear of the towers at the seats (touching allowed): 233 touching pairs, deepest overlap 3.0000 studs (seoul_roof_edges row 49402 to Towers row 16750; at most 0.01), 82 past it
FAIL Roof: roof clear of the primary hangers (touching allowed): 63 touching pairs, deepest overlap 1.2000 studs (seoul_roof_spines row 803 to Production row 6092; at most 0.01), 40 past it
FAIL Roof: roof outside Needle: least 0.001 studs outside its outline (seoul_roof_spines row 1; at most 0.01 in), off the seats least 1.859 studs (seoul_roof_skin row 46015) (the slot 2)
FAIL Roof: roof outside Gust: least 0.001 studs outside its outline (seoul_roof_spines row 1258; at most 0.01 in), off the seats least 1.755 studs (seoul_roof_skin row 39199) (the slot 2)
FAIL Roof: roof outside SkyGate: least -4.590 studs outside its outline (seoul_roof_spines row 2517; at most 0.01 in), off the seats least 1.867 studs (seoul_roof_skin row 44096) (the slot 2)
FAIL Roof: roof coplanar faces: 24 offending pairs among 43099 box and wedge rows (6797 cylinders and balls skipped; tolerance 0.01): seoul_roof_deck x seoul_roof_skin 20, seoul_roof_skin x seoul_roof_skin 4; e.g. rows 2
FAIL Roof: roof interpenetration: 5105 offending pairs among 43099 box and wedge rows (6797 cylinders and balls skipped; tolerance 0.01): seoul_roof_deck x seoul_roof_ribs 2147, seoul_roof_deck x seoul_roof_skin 1553, se
FAIL Roof: roof height at mouth Needle-Gust's crown: built top 182.36 (S 180; 179.00 to 182.30)
FAILED
```

## Suites that failed after the swap (b5's run on aebe847b)

```
FAIL context/tests/seoul_landscape_geom_test.py (exit 1)
     FAIL coverage: every public helper of seoul_landscape_geom has a test here (missing ['fit_all'])
     checks per helper: rect_pts 5, ccw 6, convex_hull 7, edges 6, overlap 11, clip 11, clip_all 4, carve 8, carve_all 3, cut_round 7, removed_part 5, halves 4, clip_fit 8, disc_span 8, disc_clear 7, dist_pt_rect 6, on_s
     1 FAILED
FAIL context/tests/seoul_plan_check.py (timed out after 1800 s)
FAIL context/tests/seoul_production_plan.py (timed out after 1800 s)
     seoul_below_corridor: WARN Level 2 A: no room over the opening to 'HV switch room' for its sign
     seoul_below_corridor: WARN Level 2 A: no room for a blade sign at u 118.4
     seoul_below_corridor: WARN Level 2 A: no room over the opening to 'Transformer room 1' for its sign
     seoul_below_corridor: WARN Level 2 A: no room over the opening to 'Transformer room 2' for its sign
     seoul_below_corridor: WARN Level 2 A: no room for a blade sign at u 102.4
     seoul_below_corridor: WARN Level 2 A: no room for a blade sign at u 1.1
     seoul_below_corridor: WARN Goods lift passage L2: no room for a blade sign at u 1.1
     seoul_below_corridor: WARN Goods lift passage L2: no room for a blade sign at u 277.9
FAIL context/tests/seoul_roof_deck_test.py (exit 1)
     PENDING seoul_roof_deck: build(w, shell, dims) carries no spine curves (the deck's edges at the spines need each spine's width); the deck is not written
     WARN seoul_roof_deck: runs 112, boards 2885, boxes 3190, wedges 632, boards split for S's curve 548, misfits 338, slices under COPLANAR_SET left out 4250, boards with no cover in their window 0; 338 misfit boards (S
     INFO WARN deck layer: 489 parts of misfit boards past it: [(319, 0.163, (1948.6, -162.8)), (348, 0.035, (1955.4, -161.9)), (349, 0.043, (1955.4, -161.9)), (380, 0.043, (1955.7, -159.1)), (381, 0.028, (1956.7, -156.7
     INFO WARN deck cover: 38 points not covered within BOARD_MIN of misfit boards ([(1638.0, 46.0), (1638.0, 48.0), (1642.0, 34.0), (1642.0, 56.0), (1642.0, 58.0), (1642.0, 60.0), (1642.0, 62.0), (1644.0, 42.0), (1644.0
     FAIL no deck part into another, a lattice part under S or a member's stand-in beyond 0.010 outside misfit boards (1702: [((1, 22451, 0.01734832262150121), (1951.7, -198.1)), ((1, 22701, 0.20000000000027285), (1951.7
     INFO WARN deck volumes: 1186 meetings and 0 coplanar overlaps at misfit boards ([((320, 4105, 0.05007171575289249), (1933.9, -156.8)), ((348, 22717, 0.20000000000004547), (1956.0, -160.7)), ((348, 22718, 0.200000000
     INFO WARN deck volumes: 1836 meetings with lattice parts standing over S (component, depth, deck part's plan point: [('rib', 0.2, (1948.1, -198.6)), ('rib_fill', 0.2, (1948.1, -198.6)), ('rib', 0.156, (1940.8, -198.
     INFO roof deck: 3822 parts (deck_board_cut 632, deck_board 3190); runs 112, boards 2885, boxes 3190, wedges 632, boards split for S's curve 548, misfits 338, slices under COPLANAR_SET left out 4250, boards with no c
FAIL context/tests/seoul_roof_ribs_test.py (exit 1)
     PENDING seoul_roof_ribs: build(w, shell, dims) carries no spine curves (the ribs' ends at the spines need each spine's width); the lattice is not written
     WARN seoul_roof_ribs: ribs 221, pieces 4844, fills 3207, nodes 1511, node parts 10577, nodes left out 12, fills left out 7, pieces under COPLANAR_SET left out 109, crossings outside a rib's run 49, conflicts left 0,
     INFO roof lattice counts: ribs 221, pieces 4844, fills 3207, nodes 1511, node parts 10577, nodes left out 12, fills left out 7, pieces under COPLANAR_SET left out 109, crossings outside a rib's run 49, conflicts lef
     FAIL every rib piece end off a station touches a member or another lattice part within JOINT_TOL (3216 ends, 5 at the crown hub's clearance; 8 loose: [2266, 7025, 8255, 8256, 8663, 8664, 13121, 13122])
     FAIL every node plate square to S's normal at its crossing, at least RIB_H and COPLANAR_SET under S (1511 plates, at most 41.037 lower; off: [11704])
     INFO roof lattice: 18628 parts (rib 4844, rib_fill 3207, node_plate 1511, node_bolt 6044, node_tenon 3022)
FAIL context/tests/seoul_roof_skin_test.py (exit 1)
     WARN seoul_roof_ribs: ribs 221, pieces 4844, fills 3207, nodes 1511, node parts 10577, nodes left out 12, fills left out 7, pieces under COPLANAR_SET left out 109, crossings outside a rib's run 49, conflicts left 0,
     WARN seoul_roof_deck: runs 112, boards 2885, boxes 3190, wedges 632, boards split for S's curve 548, misfits 338, slices under COPLANAR_SET left out 4250, boards with no cover in their window 0; 338 misfit boards (S
     roof skin: the tables hold the layout's parts in order (shingle 19966 of 19966, shingle_end 1128 of 1128, raised_tile 1277 of 1277, spine_cap 97 of 97, crown_cap 1 of 1)
     FAIL roof skin on S: every part between 0.40 and 1.30 over S (the boards' line and skin_up, 0.08 tolerance): 281 off, the least -5.653, the most 6.665; 0.4, 39.1 and 99.6 studs from the nearest mouth spring, at leas
     FAIL roof skin closes the outline: 25 of 240613 samples 1 apart uncovered (more than 0.5 inside the outline, 0.05 from a part): (1473.7, -409.3), (1510.7, -402.3), (1511.7, -407.3), (1511.7, -402.3), (1512.7, -402.3
     FAIL roof skin head joints: the widest opens 3.026 studs (at most 0.1)
     FAIL roof skin: no coplanar overlap among its 22468 parts (4 pairs, the first [(3646, 3710, 0.035298531511216424), (3709, 3710, 0.03443651036650408), (3857, 3924, 0.018394145197817124), (3923, 3924, 0.01789848036423
     FAIL roof skin: no part in another past 0.01 studs (575 pairs, the deepest 0.200, the first [(2620, 2678, 0.027108675132922144), (2858, 2919, 0.02360995392541554), (2982, 3046, 0.04253512405057336), (3646, 3709, 0.1
     roof skin raised tiles: 1277 on 9617 whole cells (0.1328, one in 7 is 0.1429, within 0.1 of it)
```
