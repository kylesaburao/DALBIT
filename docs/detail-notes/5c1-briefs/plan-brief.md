# Phase 5c1 plan writer brief (from BA2): the ECLIPSE layout in render_plan.py

You are the plan writer for BA2, the phase 5c1 builder (ECLIPSE detail refinement) of Dalbit. The repo is /Users/kyle/Desktop/k-bbq-roblox. You are the only writer of plans/render_plan.py right now.

## Scope
Edit ONLY:
- plans/render_plan.py;
- the re-rendered plans/sky-junction-c3.svg and .png;
- studio/build/Plan.luau, via plans/export_luau.py;
- new crops under docs/detail-captures/plan/.

Don't touch Studio, the Build modules, Kit, the README or other docs. Don't commit.

## Read first
- docs/prompts/08-detail-refinement.md: §2 items 6, 8 (ECLIPSE), 9 (ECLIPSE door), 10, and §3.
- docs/prompts/08b-detail-catalogue.md §D.
- plans/render_plan.py: the constants block (CLUB_*, DANCE, VIP_*, SERVICE_*, DJ_*, VESTIBULE, COAT_CHECK, SECURITY_PODIUM, ECLIPSE_STRIP_*); lower_plan() (the night-club section); the reg()/target() model; the clearance and walk checks; export rules (every module-level UPPERCASE numeric/tuple constant is exported to Plan.luau, so lowercase helpers stay lowercase; round() float noise).
- docs/TOOLING.md (render pipeline, commands).
- The layout survey /private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox/837e7afd-e3d5-4aec-8566-ca77fcd1d430/scratchpad/5c/layout/layout.md: crop pixel mapping, how to render crops with headless Chrome (PIL is not installed), WALK_STEP grid pitfalls.

## The ECLIPSE geometry today (plan coords)
- The club is x 146..237 (INT_X wall; glass at PLATE−GLASS_IN = 237), y 82..237 (partition PARTITION_Y + PARTITION_T = 82; north glass at 237). Lower ceiling Z_LOWER_CEIL 16, floor ±0, pit −2.
- DANCE pit rim (176,134,214,206); PIT_RAILS open at the west (y 164–176, the entry axis CLUB_AXIS_Y 170), north and south (x 189–201).
- DJ_PLATFORM (223,150,237,190), DJ_CLUB console (223,158,227,182), DJ_CLUB_SPEAKERS at both platform ends.
- VIP_LEDGE (166,82,206,126), +1; VIP_RAILS on its W, E and N; VIP_GAP (186,192) at y 126; VIP booths x 174–190 and 190–206 at y 82–98, backs on the partition.
- VESTIBULE (146,156,164,184); the flush door is on INT_X at y 166–174; COAT_CHECK (148,178,160,181); SECURITY_PODIUM (149,159,153,162).
- SERVICE_BAR (155,194,158,224), SERVICE_BACK (146,192,149,226), 7 SERVICE_STOOLS on its east side.
- SPEAK_DOOR x 150–156 on the partition (the UMBRA bookcase; its leaf swings into ECLIPSE: keep it and its walk target clear).
- Columns C2 (220,120) and C3 (220,220), COL_R 8; furniture must be at least CLEAR_COLUMN 6 from their faces.
- ECLIPSE_STRIP_X 178..210 at pitch 4, flush under the ceiling.
- The 7 ECLIPSE sound points (Build.luau Systems.Sound): the DJ platform centre, the 4 DANCE corners, the VIP_LEDGE centre, and the SERVICE_BAR centre.

## Add (new named constants; every derived value derived, every literal with a reason comment)
Draw everything new on the lower plan in the club's style. reg() every floor-standing piece. Add a target() for every new seat group: one target per seated side (or per group, as the plan does elsewhere), at the plan's usual offset. Keep every existing target and route. Clearances: aisles ≥ CLEAR_AISLE, primary routes ≥ CLEAR_PRIMARY where they are primary today (vestibule → pit entry axis, pit → DJ front, the service bar route), columns ≥ CLEAR_COLUMN. Keep positions on the 0.5 grid so exact-6 aisles pass the flood fill.

1. **High-top tables on the pit's upper rim** (club floor around the pit):
   - round, counter height, with bar stools at BAR_SEAT_Z;
   - 2–4 stools each, by space;
   - name them, e.g. CLUB_HIGHTOP_R, CLUB_HIGHTOPS = ((x, y, stools), …).
   Aim for about 8–10, grouped as a real club would:
   - a row north of the pit between the pit's north rail and the north lounge, around the pit's north opening;
   - some in the open floor west and south-west of the pit (between the west wall, the vestibule, the VIP rail and the pit);
   - one or two in the SE corner east of the VIP rail (x 207–233, y 82–106), clear of C2.
   Footprint = table radius + stool reach (compute it from STOOL_HALF and a stool gap).
2. **Leaning ledges with a foot rail:**
   - (a) the pit's rim rails become leaning ledges: a ledge on top of each PIT_RAILS segment, with a foot rail on the club-floor side. Add the ledge depth and the foot-rail offset as constants and register their footprint outside the rail;
   - (b) wall ledges along the west wall (INT_X) south of the vestibule, clear of SPEAK_DOOR's swing and target, and wherever else a wall run is free (e.g. the vestibule's outer east wall, north and south of the inner door). Standing only, no stools.
3. **Low lounge banquettes along the tinted glass**, black leather (ClubLeather), edge-lit white. Each has low round cocktail tables in front, about one per two seats. Register banquettes and tables. Segments (clamp them by the checks):
   - north glass, about x 168–212 at y up to 237. It must stay clear of C3 by CLEAR_COLUMN and leave an aisle ≥ 6 to the service bar's north end and its stools;
   - east glass south of C2, about y 84–109;
   - east glass between C2 and the DJ platform's south speaker, about y 131–150;
   - east glass between the DJ platform's north speaker and C3, about y 190–209.
   - The glass-side face is inset like the booths (MULLION_D / 2) in the build; the plan line can run to the glass.
   - Use names like CLUB_BANQUETTES = ((x0, y0, x1, y1, face), …) and CLUB_BANQUETTE_TABLES. Derive the depth from a seat depth plus a back. Use the cocktail table radius as a constant.
   - Seat pitch: SEAT_PITCH, or a club pitch with a reason.
4. **VIP:**
   - a raised counter-height table along the inside of the VIP rail's north run (both sides of VIP_GAP), looking down at the pit and the DJ, with stools on its south side: VIP_RAIL_TABLE and VIP_RAIL_STOOLS;
   - a VIP host stand beside VIP_GAP, on the ledge or just outside it, not narrowing the gap or the corridor between the VIP rail and the pit rim below 6;
   - a VIP restroom door (decor) on the partition within the ledge, west of the booths (x 166–174): VIP_RESTROOM_DOOR (x0, x1). Keep 6 clear in front;
   - the champagne wall on the partition behind and above the booths: VIP_CHAMPAGNE_WALL (x0, x1). It is wall-mounted, so it needs no reg.
5. **Vestibule:**
   - a lit ECLIPSE wordmark photo wall on a vestibule wall face (the south wall's inside face is the suggestion: PHOTO_WALL (x0, x1, face));
   - room to stand in front of it (6);
   - keep COAT_CHECK and the podium (move the podium if needed, with a reason).
6. **Service bar:** keep the bar, back-bar and stools where they are; their new detail is build-only.
7. **Overhead, for the drawing and the export only (no reg; nothing below about z 11 over a walkable floor):**
   - a black box-truss grid over the pit: CLUB_TRUSS = the perimeter rectangle (inset from DANCE so it stays over the pit) plus cross members, CLUB_TRUSS_Z (the underside), and CLUB_TRUSS_D (the depth). It hangs below the strips (z 15.9–16) on drop cables;
   - **8 moving heads**: CLUB_HEADS = ((x, y), …). Put them in the gaps between the strips (x = ECLIPSE_STRIP_X ± ECLIPSE_STRIP_PITCH/2, inside the pit), hung on two east–west cross trusses about a third in from each pit end, staggered (4 per truss on alternating gaps);
   - **strobes** firing straight down: CLUB_STROBES, about 6, on the truss's long sides over the pit;
   - **flown line arrays** at the 4 DANCE corners (the sound points), hung from the truss corners: CLUB_ARRAYS;
   - a ceiling-hung speaker pair over the VIP_LEDGE centre, and a wall speaker over the service back-bar at the SERVICE_BAR centre's y. So all 7 sound points have a visible speaker, with the DJ_CLUB_SPEAKERS at the DJ point. Don't move any sound point.
8. **DJ:**
   - an LED wall behind the DJ, standing between the DJ and the east glass, spanning DJ_CLUB's y range: CLUB_LED_WALL (x0, y0, x1, y1). It must stay inside DJ_PLATFORM;
   - laser emitters: CLUB_LASERS = (x, y) points on the DJ platform, e.g. on top of the two speakers;
   - haze machines: CLUB_HAZE = (x, y) points at the room's edges, e.g. on the DJ platform's corners, or other spots that don't block anything.
9. **Acoustic panels:** wall runs for black fabric panels, CLUB_ACOUSTIC_RUNS = ((x0, y0, x1, y1, face), …), on the west wall and the partition's north face within the club, skipping doors and the photo wall.
10. **The flush door from the HWA side:** CLUB_DOOR_PLAQUE (the y range on INT_X's west face, beside the door). The door frame glow and the violet leak need no new constants (they come from CLUB_DOOR).

## Gates
- `python3 plans/render_plan.py` (see TOOLING for the args): column clearance 0 below minimum, walkability main 102/102, and lower N/N with every new target reached. Add clearance lines (the style of "dance floor ↔ DJ booth") for the new tight spots:
  - high-tops ↔ pit ledge;
  - banquette tables ↔ high-tops;
  - VIP rail stools ↔ booths;
  - host stand ↔ VIP gap;
  - the service bar end ↔ the north banquette.
- Re-render the sheet. Run export_luau.py and confirm that Plan.luau's only changes are the new constants, plus any you deliberately changed (list them).
- Crops (headless Chrome, as in the layout survey) into docs/detail-captures/plan/:
  - 00-eclipse-before.png (from the committed SVG, `git show HEAD:plans/sky-junction-c3.svg`);
  - 01-eclipse-after.png;
  - close-ups as useful (north lounge, VIP, the west floor).
- SVG diff: only ECLIPSE changed (and any legend text).

## Report (message BA2, "main", at once if something doesn't fit, e.g. a segment that can't keep its aisle)
- the full check output;
- every new constant and its value;
- every changed constant;
- the seat counts added (high-top stools, banquette seats, VIP rail stools);
- the tightest new clearances;
- the crop paths;
- the Plan.luau diff summary (count of constants and targets).
