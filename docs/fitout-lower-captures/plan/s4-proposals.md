BA2 phase 4 §4 proposals and questions for the user: 11 numbered items, each with options, a recommendation and reasons.

Preconditions pass: HEAD 6a7a1ba, clean tree, 16 of 16 scripts match their mirrors, Building 5552 / 164796100, ServerStorage holds only DalbitBuild. Nothing has been written to the place.

Answers already received and not repeated below:
- ECLIPSE strips: strips plus a white-only loop motion script now.
- Bookcases: a working swing now, opened by a ProximityPrompt and closing behind you.
How I'd build them is in items 3 and 8.

Plan draft: render_plan.py is edited in the repo. The repo's SVG, PNG and Plan.luau are untouched until the answers come back.
- Step 1 promoted every lower-floor literal I touch to a named constant. The SVG came out byte-identical, the checks identical, and Plan only gains names.
- Step 2 made the changes below. Checks then: column clearance 900 pairs / 0 below 6; main 102/102; lower 46/46 (4 new targets).

Plan crops are in /Users/kyle/Desktop/k-bbq-roblox/docs/fitout-lower-captures/plan/:
- 00-lower-before.png
- 01-lower-proposed.png
- 02-communal-north-rooms.png
- 03-eclipse-umbra.png
- 04-glass-bar-lounge.png

1. PART BUDGET. Estimates are the kit's per-call counts times the instance counts.

| Zone | Parts | Props |
|---|---|---|
| Bar (glass bar) | 36 | 73 |
| Communal | 79 | 88 |
| BarLounge | 70 | 20 |
| Rooms (8 tables with hoods, screens) | 364 | 88 |
| HwaCoves | 16 | 0 |
| Eclipse (strips, DJ, VIP booths, service bar, coat check) | 80 | 71 |
| Umbra (panel joints, bar, armchairs, booths, 2 bookcases) | 206 | 133 |
| Total | about 851 | about 473 |

The phase total is about 1,325 parts, which takes the Building to about 6,870 parts and about 6,880 snapshot lines.
- (a) The full prop tier (F11 "rich props", as in phase 3), target ≤ 1,450. REC: it keeps phase 3's prop density downstairs, with a 10% margin like phase 3's.
- (b) A lean tier, about 1,180 (no UMBRA panel joints, half the bottles), target ≤ 1,250.

2. PLAN CHANGES. Every one passes both checks; crop 01 shows them together.
- 2a F19, the communal counter (crop 02). The 8 ember rings become one ember trench, TRENCH_W 2, on the counter's centreline, TRENCH_INSET 2 from each end, under a brass-edged grate, with downdraft only. The counter stays COMMUNAL (44,181)-(124,188), with 16 stools per side centred at STOOL_PITCH 5.
- 2b m4, VIP booth 2 overhangs the ledge by 2 (crop 03).
  - (a) Booths side by side at x 174 and 190, so the east booth ends on the ledge's east edge (206). REC: it moves one booth by 2 and keeps booth 1 where it is (Fable's re-review suggested 172 and 190, which would move both). With no gaps between the booths, or between the east booth and the rail, there are no 2-wide slots to get stuck in. An 8-wide walkway stays on the west side of the ledge.
  - (b) Widen the ledge east to 208 and keep the booth at 192. Its checks pass too, because rails aren't column-checked. But the east rail would then stand 2.8 from column C2's face (4.8 today), pinching the floor east of the ledge.
- 2c North private room 4: its table is 3.2 from the room's west wall.
  - (a) Keep. REC: the 3.2 is at the table's unseated west end, and no standard names that gap. Both seated sides are reached past the east end, at 6.0 to B3. No position gives 6 to both the wall and B3, because the room is too short between its west wall and the column for a table plus two 6s.
  - (b) Move the wall between rooms 3 and 4 west. That narrows room 3 below the 22 that the re-review widened it to.
- 2d Bars get a standard counter depth and room behind them for a bartender. Three new width-6 targets are added behind the counters, because staff roleplay is the game.
  - Glass bar counter: BAR_DEPTH 3 (was 5), BAR_END 8 from the side glass line, so 7.2 clear at each end. The 9 stools become 7. Inside the bar, 12.9 still stays clear from the door to the stools.
  - UMBRA bar: 3 deep. Its back-bar sits against the partition, with a 10 aisle.
  - ECLIPSE service bar: 3 deep. Its back-bar sits against the wall, with a 6 aisle.
  - All back-bars are BACK_BAR_D 3 deep.
- 2e The form rule (README §8: curves only for columns and hoods). The lower plan drew round lounge tables, armchair tables, booth tables and stools. They become squares in the drawing and the build. REC: the drawing then matches what gets built. The grill stays round, because it's a signature element.
- 2f UMBRA booths: flush to the south wall (y 5) and side by side at x 152, 168 and 184. They were 1 off the wall with 2-wide gaps between them. REC, for the same no-slot reason as 2b.
- 2g Private-room screens: an 8-wide walk-in gap, SCREEN_DOOR, centred on each table and kept inside the opening. The rest of each opening is screen, registered solid. Every seat side stays reachable.
- 2h ECLIPSE:
  - The pit's checker "lit floor" drawing is removed, because F15 makes it polished black stone with strips only.
  - The 9 N–S strips are drawn dashed over the pit's width, at ECLIPSE_STRIP_PITCH 4 (x 178–210), for the club's full depth (y 82–235).
  - A "club DJ (front)" target is added at (218.5, 170), width 6, for the walk test.
- README text follows: §6 "lit floor" becomes "polished black", and "embers and brass rings" becomes the trench.

3. (answered) Strips plus a motion script now. My build plan: a server Script template, like SeatResponse, cycles chase, strobe and pulse on the 9 strips by changing each strip's Neon Color/Transparency. It is white only, uses no Light instances, and sits outside the snapshot. The looks and timings are judged in phase 5.

4. (answered) Working bookcase swing. Item 8 has the questions this leaves open.

5. VALUES THE PLAN AND KIT LACK. Each one is derived from an existing value or new with a reason. Plan = render_plan.py, D = Kit.Detail.
- Bar counters (glass bar, UMBRA, service bar): top COUNTER_Z 3.6 (existing).
  - BAR_SEAT_Z 2.2 (plan), derived: COUNTER_Z minus the seated table-to-seat offset (TABLE_TOP_Z + TABLE_TOP_T − SEAT_Z = 1.4), so a bar stool fits a seated R15 exactly as K1 does.
  - FOOTREST_Z 1.0 (plan) = BAR_SEAT_Z − SEAT_Z, so the feet sit where they would on a chair. A brass foot rail runs along each bar front.
  - Stools: STOOL_HALF 1.1 (plan), a Seat on a post on a base, 3 parts.
- Communal counter: table height, top 2.6 (TABLE_TOP_Z + TABLE_TOP_T), with low walnut block stools at SEAT_Z 1.2 (2 parts). REC: the grill sits at lap height, like the hero table. The alternative is bar height (3.6 with 2.2 stools).
- Trench and grate: reuse the grill table's EMBER_PIT, EMBER_T, GRATE_BAR, GRATE_PITCH and GRATE_DROP. That gives 5 bars running the length, a BRASS_LINE rim, and downdraft slots TROUGH_SLOT_W 0.3 in Hood black either side of the grate.
- Back-bars: a base cabinet to COUNTER_Z, then shelves (WALL_SHELF_T 0.2 every WALL_SHELF_STEP 2) up to DOOR_H 10.
  - The backlight is an opaque, recessed Glow strip (GLOW_W 0.3, RECESS 0.15) at each shelf's back edge, replacing the brief's translucent panels; reason in 7a.
  - The panels are walnut (glass bar, UMBRA) and Black (service bar).
- Bar-lounge seats: walnut seat blocks 2.6 square (LOUNGE_SEAT_HALF 1.3), Seat at SEAT_Z, with a back BACK_T 0.5 up to LOUNGE_SOFA_H 2.4.
- Bar-lounge tables: 6 square BlackStone tops at LOUNGE_TABLE_H 1.4, using loungeTable with a finish argument (the wall-lounge reference's tiled cube table).
- Booths (UMBRA and VIP): BOOTH 16 and BOOTH_ARM 3 (plan), seat SEAT_Z with a CUSHION_T 0.5 cushion. Tables are 6 square, top 2.6.
  - BOOTH_BACK_H 4.5 (new, D): just above a seated R15's head (seat +1.2, head top about +3.3 by K1's measurements). README §12 asks for high-backed lower-floor seating.
- UMBRA armchairs: 3.2 square (ARMCHAIR_HALF 1.6), ARMCHAIR_ARM 0.4 (new, D: a 2.4 seat between arms fits an R15), back up to LOUNGE_SOFA_H 2.4, an oxblood cushion Seat at SEAT_Z. Tables are 4.8 square at 1.4.
- Screens:
  - Walnut frame: MULLION 0.3 stiles at PANEL_W 4, with head and sill rails.
  - Fabric FABRIC_T 0.1, DOOR_H high, under the shell's head panel.
  - The doorway leaf is parked behind its neighbour, LEAF_T off.
- ECLIPSE strips: section GLOW_W 0.3 × DIFFUSER_T 0.1, flush under the ceiling at 16. That leaves 18 clear over the pit floor and 15 over the VIP ledge.
- The VIP rail strip and the service-bar edge use the same section: the strip on the rail's top edge, and on the service bar's front top edge in place of brass.
- HWA coves (F21): a Charcoal fascia, COVE_DROP 1 (new, D) × COVE_D 1.5 (new, D), along the open floor's walls at the ceiling, with a Glow strip hidden behind it. The runs:
  - the bar-lounge wall's west face
  - the south wall east of the bar
  - the north room fronts' head panels
  - the west room fronts' head panels
- DJ (ECLIPSE):
  - Plinth DJ_PLINTH 1 over DJ_PLATFORM.
  - Console DJ_CLUB as a Black block COUNTER_Z high, with a white edge strip on its pit face. REC: no brass in the club, F15 and F16.
  - Speakers SPEAKER_H 12, Black.
  - DJ gear props.
- Vestibule: the coat-check counter and the security podium as Black blocks COUNTER_Z high. The plan's drawn rects stay.
- Bookcase:
  - A leaf filling the 6 × DOOR_H opening, its depth the wall thickness less LEAF_T.
  - Shelves WALL_SHELF_T every WALL_SHELF_STEP, holding books (props) in existing palette tones.
  - SWING_TIME 1 (new, D: snappier than TWEEN_TIME 2.5's hood drift) and AUTO_CLOSE 4 s (new, D).
- Strip motion: STRIP_STEP 0.08 s (chase step), with the strobe, pulse and mode durations as new D values. All are named, and judged in phase 5.

6. PALETTE / FINISH ENTRIES. Both are frozen, so each entry needs the user's approval.
- 6a Oxblood: Fabric 92,32,34. New palette entry, for UMBRA booth and armchair upholstery (F18).
- 6b LedWhite: Neon 222,228,236. New palette entry, cool white, for the ECLIPSE strips, the VIP rail strip and the service-bar edge (F14, F16). The only Neon is the warm Glow and Embers, so this one can't be avoided. The strips hang flush under the ceiling as exposed Neon. README §9 allows Neon only recessed, so they rely on F14's club-only exception, deliberately.
- 6c Pit floor, polished black (F15). Black is matte SmoothPlastic.
  - (a) New palette entry PolishedBlack: Marble 24,24,26, Reflectance 0.25, for the pit Floor and Step. REC: it reads as stone and reflects the strips.
  - (b) Reuse Water (Glass 20,22,24, Reflectance 0.3) as a Finish only. Glass material on a dance floor gives glass footstep sounds and a glassy look.
- 6d Finish UmbraWall: Charcoal → Walnut (existing palette) for F18's panelling, plus vertical panel joints every PANEL_W 4 as SEAM_W strips one Kit.tone darker. This changes the shell's UMBRA wall lines (traced).
- 6e Finish entries for opaque bottles in the glass bar: BarSoju and BarBrown, the SojuGlass and BrownGlass colours without their transparency (L1's ShaftCore precedent). The reason is in 7a. UMBRA and ECLIPSE bottles are not behind glass, so they keep the transparent entries.
- 6f Finish entry Screen = the existing cabana Fabric (232,224,208, T 0.15), for F20's translucent cream screens. No new colour. One view puts a screen behind Glass: from inside the glass bar, looking north-west, the west room 1 screen (x 36, y 44–68) is seen through the bar's glass. From there its fabric will vanish while its frames stay. I'll judge it in the captures.
- 6g Lower-floor chairs, stools and seat blocks in Walnut (existing), via a finish argument on Furniture.chair (now Oak only). Private-room chairs become walnut, per README §12.

7. WHAT DOESN'T WORK IN 3D, and how I'd handle it.
- 7a The glass bar is Glass on three sides, and Roblox doesn't draw a transparent part behind Glass. From the walkway, every T 0.3 bottle and F13's translucent back-bar panels would vanish. Fix: opaque bottles (6e) and opaque recessed Glow strips instead of translucent panels.
- 7b Private-room hoods. grillTable hangs its hood from a raft, but the rooms have no raft and a 16 ceiling. F19's "nothing overhead" was said for the communal counter only.
  - (a) Hood on a rod from the ceiling (HOOD_Z 8.2–12.2, rod to 16). REC: it's the hero table (README §11), it doubles as the room's pendant in phase 5, and the seating response drops it 0.8.
  - (b) Downdraft only, like the communal trench.
  - (c) No hood.
- 7c ECLIPSE strips seen from HWA. The flush door (x 144) and the inner door (x 164) are both on the club axis (y 170) and parked open. So from the bar lounge you look straight down the axis at the strips over the pit, now flashing with the motion script. F14 says invisible from HWA.
  - (a) Give the flush door the same prompt swing as the bookcases, closing behind you. REC: it reuses item 4's mechanism and keeps F14, and the gates run with it open, like the bookcases.
  - (b) Accept it for now and leave doors to 6b.
  - (c) A dog-leg vestibule (inner door off-axis, as in the concentric reference). This is a plan change to a passed shell.
- 7d Screens are fixtures now. "Glowing when occupied" is a light and a seating response, so that's phase 5/6.
- 7e Bookcase swing. Both leaves swing into UMBRA and park open flat against its face at 180°. That follows P3, where a 90° leaf narrowed the club lane, and a 2-thick leaf at 90° would leave only 4 beside it in the 6-wide door.
  - The parked leaves are in the plan as solids: UMBRA_DOOR_LEAF (146, 33)-(148, 39), hinged north of the bar-lounge opening, and SPEAK_DOOR_LEAF (156, 78)-(162, 80), hinged east of the ECLIPSE opening. A west hinge there would swing into the bar-lounge wall.
  - Both checks pass with them: the inside target (150, 30) at width 6 is reached.
  - The bar-lounge leaf's half-disc sweep (x 146–152, y 27–39) is clear of the armchairs (from y 39.6) and booths (y ≤ 21). The ECLIPSE leaf's sweep (x 156–162, y 74–80) is clear of the UMBRA back-bar (x ≥ 168).
  - The leaf turns CanCollide off while it moves, so it never shoves a player.
  - The shell's two walk-through hidden-door panels are replaced by the leaves (traced shell change).
- 7f Nothing stands in the pit. Furniture nearest the rim: VIP rail 6.8, DJ platform 9, service-bar stools 13.9. Pit risers and VIP riser unchanged.
- 7g The low ceiling against the new tall pieces:
  - back-bars, bookcases and screens stop at DOOR_H 10
  - coves 15–16
  - hood rods 12.2–16
  - DJ speakers 1–13
  - strips flush at 16
  No clashes.
- 7h Stools and seats are Seats, and character_navigation seats the avatar in any Seat it brushes. Walk-test legs are planned to pass the stools on the far side of the aisles.

8. QUESTIONS LEFT BY THE BOOKCASE ANSWER.
- 8a Which face shows the bookcase?
  - (a) The outside faces, HWA and ECLIPSE, as the disguise you discover, with a walnut panel on the UMBRA side. REC.
  - (b) Both faces.
- 8b The ECLIPSE-side bookcase in an all-black room (F15).
  - (a) Black shelving with dark spines. REC, so the club stays all black.
  - (b) Walnut, like the HWA one.
- 8c Mechanism: a ProximityPrompt on each face, a tween to 180° open (7e), AUTO_CLOSE after 4 s with nobody in the doorway.
  - The pathfinding gate runs with both open.
  - The walk test goes through the prompts.

9. ZONES, FOLDERS AND ORDER. New zones under Lower: Bar, Communal, BarLounge, Rooms, HwaCoves, Eclipse, Umbra, with props in a Props folder per zone. They're named clear of the shell's Lower children (GlassBar, PrivateRooms, DancePit, VipLedge, Walls, Ceilings, *Floor), because Kit.folder asserts on a Model clash and silently reuses a Folder.
- Build order: systems → those zones in order → props, with a snapshot per step against unparented expectations.
- Shell lines that change, all traced:
  - the pit Floor and Step finish (6c)
  - the UMBRA wall pieces' finish (6d)
  - the two hidden-door panels, replaced by the bookcase leaves (7e)
  - the flush door leaf, if 7c (a). Open, it returns to its parked 180° position.
- Phase 3's zone checksums must not change, and Build.slice must still equal 489 / 546628619.

10. SEAT RESPONSE AND LIGHTS. The 8 private-room tables get SeatResponse (hood drop) and lights = false (phase 5). No new Light instances anywhere.

11. INFORMATION, no question.
- The lower-plan literals I touch are now named constants. Positions the plan computes are exported as tuples, so Build reads them rather than re-deriving them: BAR_STOOLS, COMMUNAL_STOOLS, UMBRA_STOOLS, SERVICE_STOOLS, NORTH/WEST_SCREEN_DOORS, ECLIPSE_STRIP_X/Y, the two door leaves. Plan.luau gains about 50 names; I checked the draft export.
- F21 against the shell: it already matches, with a BlackStone 16 × 16 floor, banded Charcoal walls and a Charcoal ceiling. The coves are the only addition.
- clearances.luau: the probes "west room 1 screen opening" and "north room 2 screen opening" will read the 8 walk-in gap once the screens are built. They will be rewritten against SCREEN_DOOR, with one per room, plus probes for the new aisles, the bar ends and the parked leaves.
- Each private room's parked doorway leaf goes on the room side. On the corridor side it would take the 12-wide north-rooms lane from 12.4 to 12.0, the navmesh's known failure width.
- TOOLING's expected check output becomes 900 / 0, 102 / 102, 46 / 46 at record time.
