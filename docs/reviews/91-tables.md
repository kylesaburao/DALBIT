# Brief 91 item 38 · Offline review

**Pass at 16c434ef5.** Both original findings are resolved. I inspected the three changed files and ran `python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_relief.luau kit` in the clean worktree at that revision. It printed `PASS data centre relief`.

1. The overview now connects Operations to the stairs via the south bridge and to the angled lobby sill via the north landing. The checks cover the entrance edges, suspension notch, core masking, short deck joints and shuttle apron.
2. The test now reads all three table sites from DataCentreKitTables and checks their field bounds and marker coordinates alongside both outlet probes.

## Original findings at 14ec7fcac..1f744d1f3

1. **Medium — The command map shows Operations disconnected.** In `studio/build/Build/DataCentreKitRelief.luau:73–76`, “for _, r in L.walkwayDecks do” and “footprint(panel.traces, p, L.stairs, ROW, LINE)” exhaust the walkway traces. The actual decks also include “A.bridges[2]” and “bridge(N.model(parent, "LobbyBridge"), stock)” in `studio/build/Build/DataCentreDecks.luau:953–955,973`. A reader following the illuminated WALKWAYS from the position marker sees no route from Operations to the lobby or stairs. The south gap between V −26.630 and −25.635 alone spans 6.1 mm at the overview scale, above the 4 mm drawing threshold. Include both built connections and check continuity at the room entrances.
2. **Low — The drawing test bypasses the actual furniture settings.** `studio/build/tests/data_centre_relief.luau:34,50` uses “2.2, 0.55, L.gallery_origin[1]” and “2, 1.1, outlet.at.u” for the panel tests. The command marker under test is at U 0 while the installed design uses U 5.8404 m. A narrower command field could invalidate the inset calculation while this check stays green. Exercise the sites from DataCentreKitTables with their own dimensions and pin positions alongside the outlet probes.

## Verified

- The requested one Operations table and two lower tables use separate instances, a shared constructor, physical plinths and one-row Kit.fitLine legends. The lower views rotate +V left and +U up as labeled, selecting west cooling supply and east power B from the network graph. No palette, lighting, gameplay or HUD changes in the range.
- From the site and room dimensions the command table leaves 1.8154 m to dispatch and 22 mm to the mullion. Lower centres are at U ±8.50, V −12.30 m with 1.85 m to the engineering reservations.
- `luau studio/build/tests/data_centre_relief.luau` passed for 123 overview rows, both outlet probes and panel bounds.
- Direct Luau invocation of data_centre lacked Kit fixtures. The header command `python3 studio/gates/luau_bundle.py studio/build/tests/data_centre.luau kit studio/npc/tests/kit.luau studio/build/Build/DataCentreNative.luau` passed staff rounds, aisle and post checks, 16 column checks across the layout with 123 rows and 1,694 cabinets, and 6- and 12-stud reachability.

No Studio or broad checks by assignment. Live CSG, actual standing readability, installed collisions and snapshot parity remain unverified.
