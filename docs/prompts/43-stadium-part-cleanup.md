# Brief 43: the stadium's part cleanup, and the roof lowered

Area: Seoul 2100 (Workspace.DalbitSeoul), all six sections' generators (`studio/context/seoul_*.py`, the area files
`docs/builders/s1.md` to `s5.md`). Builder: this session's b1, holding TestPlace2 (placeId `72231162201649`, Rojo port
34873, checkout `../k-bbq-roblox-testplace2`, served by the director at main a6e61592). MOONLIGHT turns come from the
director.

The user (2026-11-04): "Begin on the discussion for part merge and efficient part count, while maintaining detail."
The task it opens is s2.md item 6 (the user, 2026-11-03: "log a task to investigate part merging in stadium - it's
quite laggy to load").

## The director's measurements (offline, from the plan rows at main a6e61592)

Scripts (the director's scratch, this session only):
`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/c47dc496-a8a8-40f7-a7c3-74919c03dfb1/scratchpad/merge/analyze.py`
(merge estimate) and `hidden.py` beside it (pieces inside one other box). They estimate the counts; they aren't
gates.

- The plan rows hold 117,314 parts: Roof 49,896, Below 23,416, Towers 17,957 (lobbies, terraces, sky floors; the
  facade's ~46,600 more are derived in SeoulTowersFacade and are Persistent), Production 10,534, Stadium 9,018, Site
  6,493.
- Joining touching boxes that share finish, flags, chunk model and angle, with identical cross-sections, saves about
  2,400: Production 536 (riser_guard.bar 504), Towers 503 (lobby_glazing 422), Below 269 (rack_row 162), Site about
  260 (tower_kerb 124, lawn 120), Stadium 62, Roof 8.
- Pieces wholly inside one other opaque box (Glass, Glow and interior zones aren't containers) or duplicates: about
  1,170. Many are inside a piece of their own component (likely duplicates or overlaps: edge_line 89, exit_paving 72,
  exit_threshold 48, lobby_ring_foot 36, tower_edge 33); others are inlays (drain_slot in drainage_channel 111,
  brass_line in concourse_slab 24) that may be flush and visible.
- Together about 3,600 parts (3%). The roof's real count is detail: shingles 19,966 (each at its own angle), node
  bolts 6,044, tenons 3,022, plates 1,511, ribs 4,844, rib fill 3,207.

## The user's answers

1. **What lags:** arriving at the stadium (the user, 2026-11-04, of joining the game, arriving at the stadium, or
   opening the place in Studio).
2. **Roof node fasteners: keep all** (the user, 2026-11-04). No bolt, tenon or plate is removed.
3. **Roof shingles: keep as is** (the user, 2026-11-04). No shingle is joined or enlarged.
4. **The free cleanup: yes** (the user, 2026-11-04, rec): join touching pieces with the same finish and angle, and
   remove pieces that sit wholly inside another or are exact duplicates; no visible change; a joined piece keeps one
   archive id.
5. **Loading: cleanup only** (the user, 2026-11-04). No change to the streaming setup, the chunk models, the lift's
   arrival wait or the stream radius; no investigation of them.
6. **Going live: its own stadium rebuild now** (the user, 2026-11-04), as soon as it passes its checks, not with pass
   two. Superseded by answer 9: one rebuild with the roof (answer 7).
7. **Lower the roof** (the user, 2026-11-04: "Move the roof lower such that that the foot gap from the stadium walls is
   closer 2x", with a capture of a mouth's edge over the drum). Asked how (rec): **halve it all along**. Every point of
   the roof's edge halves its height above the drum's top (seoul_stadium_dims.DRUM_TOP, 67 studs): at a mouth's crown
   the edge beam's underside comes down from about 168 to about 117.5 (S about 50 lower), at the tower springs from
   about 120 to about 93.5; the centre (CENTRE_Z) drops by the mouth crowns' amount. The mouths' arches get a little
   flatter. Derive the new heights from DRUM_TOP and the current values; copy no literal.
   It supersedes the heights in brief 42 answers 123, 124 and 127 (springs and shoes about 120, mouths about 180,
   centre about 220). The director (2026-11-04, from b1's flag): OPEN_BAND_MIN (seoul_roof_dims, the builder's value
   for answer 124's "tall open band") scales by the same halving factor, derived, not copied. TERRACE_HEADROOM and
   RING_CLEAR stay as they are: if either fails at the new heights, that is item 3's stop.
8. **The overhead LED rings stay at the same height** (the user, 2026-11-04: "Keep the overhead LED rings the same
   height"). They stay at the archive's heights (answer 139 already); only their hangers get shorter. The PA hangs
   stay too.
9. **One rebuild for both** (the user, 2026-11-04, rec): the cleanup and the lowered roof go live in one DalbitSeoul
   rebuild.

10. **SKY GATE's spine lands in a bronze shoe on the tower's face** at the new height, as at NEEDLE and GUST (b1's
    question, the user, 2026-11-04, the rec "Shoe on the tower"; the spine's top would be 104.0, 11.9 under beam 002's
    underside 115.9). Beam 002 stays as an exposed feature above. Supersedes brief 42 answer 142.
11. **The roof edge runs straight past the exposed columns' pockets** (b1's question, the user, 2026-11-04, the rec
    "Run straight past"): at NEEDLE and SKY GATE the edge bridges each recess pocket straight along the face's slot
    line, and columns 001-004 stand in their pockets behind it.
12. **The columns and beam 002 stand proud of the roof edge** (b1's question, the user, 2026-11-04, the rec "Leave them
    standing"): their tops (about 122.5 to 126.5) stay about 15 to 20 studs above the edge's top (about 106), with
    their gap to the roof kept.

13. **Three more overhead LED rings, further out** (the user, 2026-11-04: "and add even more LED rings"; asked how many,
    the rec): six rings in all. The new ones are concentric with today's three (tertiary r about 51, secondary 67,
    primary 90, all about z 106), at about 115, 140 and 165 studs out and the same height, each hung from the spines on
    bronze hangers as answer 139's.
14. **The new rings carry what today's do** (the rec): LED strips underneath and moving-head mounts with heads (and
    their lasers if today's rings carry them), spaced as on today's rings. The heads' show wiring (the venue manifest,
    zones) is brief 44's (b2); agree the head ids and mount data with b2.
15. **Every ring three times as thick** (the user, 2026-11-04: "thicker rings"; asked how much, "3 times" over the rec
    of twice): each ring's section (width and depth) times 3, old and new, derived with a named factor; the heads
    and strips follow the rings' new undersides. Item 3's clearances (RING_CLEAR from the spines, the PA hangs, the
    pylons) apply to the new and thicker rings; a failure is item 3's stop.

16. **Two new rings, at about 114 and 138** (b1's stop at item 3, the user, 2026-11-04: "Two rings: 114 and 138", over
    the rec of three at 114, 129 and 144): five rings in all. A third new ring at about 162 failed RING_CLEAR (15.4
    against 20) and FIXTURE_CLEAR (8.6 from pylon_cap.001, 5.1 from ladder_stile.011). Refines answer 13.
17. **The production ring grows inward only** (b1's question, the user, the rec): its outer face stays where it is, so
    tripled (answer 15) it keeps its clearance to the PA (it would come 7.4 from main_array_module.009 grown evenly,
    against FIXTURE_CLEAR 10).
18. **48 moving heads on each new ring** (b1's question, the user, the rec): 96 new heads, with LED strips underneath and
    no lasers (today the production ring carries the 48 heads, the secondary LED bars, the tertiary lasers). Refines
    answer 14.

19. **The production ring grows outward, and the new rings shift out** (b1's re-measure, the user, 2026-11-04, the rec
    "Grow outward, shift new rings"): the PA hangs inside the production ring (modules at r 69.5 to 75.6), so inward
    growth (answer 17) put it 1.1 from main_array_module.009. Tripled outward only (about 87.5 to 105.0, about 12 from
    the PA); the two new rings move out to keep their spacing, to about 120 and 144, measured at the build (item 3's
    stop if they fail). Supersedes answer 17; refines answer 16's radii.
20. **The secondary ring grows down, accepting 2.6 from the PA** (b1's question, the user: "Grow down, accept 2.6", over
    the rec of growing upward): tripled downward with its outer face fixed, its underside comes 2.6 from PA module 013;
    that one clearance is accepted below FIXTURE_CLEAR (record it as the user's exception, not a changed rule).

## Items

1. **Join touching pieces** in each section's generator (the rows it emits, before seoul_plan.py writes them):
   two box rows join when they share shape "box", finish (tone suffix included), flags, chunk model and yaw, pitch
   and roll, and they meet face to face along one of their own axes (gap at most 0.01 stud) with the same size and
   position on the other two axes. Repeat until nothing joins. Never join:
   - a row any other key points at (PartNames, PartTags, PartAttrs, Lights, Attachments, Beams, Gates' carriers,
     Emitters, Signs, Interiors, TabletPlaces) or a Seat ("S");
   - across a gap: board, tile and paving seams stay (answer 4 is touching pieces only);
   - wedges, cylinders or balls.
   The joined row keeps the Meta of its first piece.
2. **Remove pieces with no visible face:** a row wholly inside one opaque box row (not Glass or Glow, not an
   Interiors part, not decor that may be hidden at runtime), or an exact duplicate of another row (same shape,
   centre, size, angles and finish). Keep any piece with a face on the container's surface unless it has the
   container's finish: a flush brass line or drain slot is visible and stays.
3. **The roof lowered and the rings (answers 7, 8, 13 to 15):** the roof (seoul_roof_dims and what reads it), the three spines and their
   springs and shoes (s3's spines, the towers' roof seats, slots and recesses in s4's seoul_towers_roof_seat and the
   facade recess), the ring hangers (shorter, rings unmoved), the dry zone (SeoulShowPlan.Roof.DryZone) and anything
   else that reads the roof's height follow. The spines and every roof member must still clear the rings, the PA
   hangs, the pylons and the drum: if they can't at the new heights, stop and report to the director with the
   numbers before changing anything else.
4. **Scope:** the plan rows only. The towers' derived facade (SeoulTowersFacade), the roof's fasteners and shingles
   (answers 2 and 3), the ribs, the streaming setup (answer 5) and pass two's FAIL lines are out of scope.
5. **Checks, once at the end:** seoul_plan.py's `--check` lists no FAIL or WARN check that doesn't fail on main a6e61592 (the
   30 open FAIL lines in `docs/detail-notes/seoul/pass-two-open.md` stay for pass two; fewer is fine); the section
   suites no worse than main; the code-quality gate with no count rising. Report the parts per section before and
   after, the joined and removed counts per component, and the roof's new heights (centre, mouth crowns, springs) and
   the least clearance from the spines to the rings.
6. **Delivery (answers 6 and 9):** its own DalbitSeoul rebuild, standing yes within this brief. A trial build in TestPlace2
   (counts, locks 0/0, 0 unanchored, the 9 LiftLobby paths), then the release request to the director, then one
   moonlight-writer turn using the runbook in `docs/detail-notes/seoul/s1-handover/tp5build/`. The expected diff
   lists every studio/build and studio/context commit on main since DalbitSeoul's last live build (main aebe847b),
   and the trial diff shows only joined and removed parts and the lowered roof, spines, hangers and tower seats. No Play
   run (the director
   asks the user if the trial shows anything unexpected). The DalbitDistrict isn't rebuilt.
7. **Rules:** never change HttpEnabled; never load code over HTTP. Code quality and the gate as `docs/ops/rules.md`
   (no working around the gate). Don't delete or rename files under Rojo-mapped paths. No captures or look rounds.
