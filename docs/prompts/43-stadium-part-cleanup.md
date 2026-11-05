# Brief 43: the stadium's part cleanup (no visible change)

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
   two.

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
3. **Scope:** the plan rows only. The towers' derived facade (SeoulTowersFacade), the roof's fasteners and shingles
   (answers 2 and 3), the ribs, the streaming setup (answer 5) and pass two's FAIL lines are out of scope.
4. **Checks, once at the end:** seoul_plan.py's `--check` lists no FAIL or WARN line that main a6e61592 doesn't (the
   30 open FAIL lines in `docs/detail-notes/seoul/pass-two-open.md` stay for pass two; fewer is fine); the section
   suites no worse than main; the code-quality gate with no count rising. Report the parts per section before and
   after, and the joined and removed counts per component.
5. **Delivery (answer 6):** its own DalbitSeoul rebuild, standing yes within this brief. A trial build in TestPlace2
   (counts, locks 0/0, 0 unanchored, the 9 LiftLobby paths), then the release request to the director, then one
   moonlight-writer turn using the runbook in `docs/detail-notes/seoul/s1-handover/tp5build/`. The expected diff
   lists every studio/build and studio/context commit on main since DalbitSeoul's last live build (main aebe847b),
   and the trial diff shows only joined and removed parts. No Play run: nothing behaves differently (the director
   asks the user if the trial shows anything unexpected). The DalbitDistrict isn't rebuilt.
6. **Rules:** never change HttpEnabled; never load code over HTTP. Code quality and the gate as `docs/ops/rules.md`
   (no working around the gate). Don't delete or rename files under Rojo-mapped paths. No captures or look rounds.
