# gust-sky: MOONLIGHT's move into GUST's junction storey (brief 66)

Started 2026-11-12 by the director (session k-bbq-roblox) on GUST's sky floor fit-out (brief 64 item 32); the user
withdrew that the same day (brief 64 item 35) and asked for the move to be planned. The first gust-sky ran on Fable
and wrote the plan. From here a new gust-sky on Opus orchestrates the move and calls Fable design subagents for fine
physical detail (the user, 2026-11-12: "Fable is reserved for high detail or important physical design work. Opus is
suitable for orchestrator"; `.claude/agents/builder.md`). Implementers and build helpers are Opus; judges are Sonnet.

## The area

- **Owns:** the move of MOONLIGHT (the restaurant's two floors with HWA, UMBRA and ECLIPSE) into GUST's junction
  storey J (2,000 to 2,092) and its planted ring: its design, its order of work and its MOONLIGHT turns.
- **Does not own:** `tools/rs/seoul-facades` (b6's), the facade's near-view detail design (b7's), GUST's ground hall
  fit-out (gust-lobby's), b5's crates, the show fixtures, and the runtime systems whose owners the plan proposes
  (section 8) until the director confirms them.
- **Brief:** `docs/prompts/66-moonlight-move.md` (the user's words, direction and ten answers).
- **The accepted plan:** `docs/detail-notes/66/move-plan.md`, render `move-fit.svg` beside it. Read it whole before
  anything else: sections 4 (the fit), 7 (arrival and lifts), 8 (every system, with owners) and 9 (order and turns).
- **Withdrawn, kept as a record:** `docs/detail-notes/64/fitout/gust-sky/plan.md`.
- **Worktree:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-sky` (branches `gust-sky-64-plan`,
  `gust-sky-66-move`, `gust-sky-66-area`, `gust-sky-66-accepted`, all landed; nothing uncommitted).

## State (2026-11-12: the plan accepted by the user; no code, nothing built)

- **Live:** nothing of gust-sky's. MOONLIGHT 397,491 parts.
- **The accepted design, in short:** the building turns with the storey (yaw -30.928 degrees: J's long axis is 30.928
  clockwise from plan east), plate point (68, 134), the lift lobby's middle, on GUST's axis at plan
  (1460.116, 231.491), Y0 12, so its section fills 2,000 to 2,092 (lower floor 2,012, main floor 2,032). Its fins go;
  J's faces are glazed in GUST's sky-section design. The house's six lifts are GUST's one way up; the existing
  elevator hall and the player spawn are built in GUST's ground hall (a 48 x 36 box, lobby's middle on the axis,
  square to the hall). GUST's two-door bank retires. A garden court at 2,001 and the opened ring come in a later
  phase. The megatall stays as a skyline tower with a plain infill.
- **The build has not been released.** The director asks the user when it starts; it follows brief 64 item 30's turn
  (b6) and the Sky Garden's brief (no owner yet).
- **Judge record:** five rounds on the draft (6, 8, 7, 6, 5 issues; blockers in rounds 1 and 2, fixed), then one
  round on the folded-in answers (3 visible, 2 minor, fixed). Round 5's fixes and the last round's fixes were not
  re-judged.

## Who has been told what

- **b6:** the corrected frame (above); that item 30.3's sky lobby and shell are built now and retire at the move's
  turn with GUST's lift rows; that J's glazing needs a new non-Glass transparent `Kit.SeoulTowers.Finish` entry (b6
  confirmed none exists); that the ground core shell stays, sized to the 48 x 36 hall. b6 agreed: a tower with no bank
  is a simple rule change; if the ring opens, the cut, portals and guard are b6's. b6's caution on a raised floor
  finish no longer applies (no fit-out floor).
- **gust-lobby:** the box its hall must hold (48 x 36, 14 high inside, lobby's middle on the axis, square to the
  hall, core door facing where b6's lobby mouth faces), a 12 x 12 landing and 12-wide routes to the street portal,
  the stadium passage and the Below heads; that the spawn is inside it; that the wordmark and concierge are its to
  place. Exact coordinates in the hall's frame are owed to it when the build is released.
- **b7:** nothing sent yet. It needs section 5's list (the 46 post bays, panes in three tiers, mullions, kerb, head,
  post shoes and caps, brace node plates, the court's ceiling) as its design brief for the near-view detail.
- **The director:** the plan, the nine questions and their answers; the proposed owners (section 8), not yet
  confirmed.

## Open points for the next gust-sky

1. Get the director's confirmation of section 8's owners, then brief each owner with its row.
2. Step 1 (the building frame at the old place) can be designed in detail before the release: the frame's two
   conversions in Kit, the list of about 25 hand-written inverses, the table of Build-stamped attributes, the
   snapshot taken in the building's frame, and the offline tests. It changes nothing in the place.
3. Fine physical design that wants a Fable subagent: the facade's bays seen from inside and outside (with b7), the
   elevator hall's seat in b6's ground core shell, the junction infill at the old megatall, the court's stair, the
   garden court and the ring's walk.
4. Checks the plan promises for the test-place look (step 3): J's glazing both ways through the building's own
   glass, streaming at the storey, the snapshot's rows on the turned frame, an NPC party end to end, the pathfinding
   gate, the stamped attributes (fans, doors, sizzle, sounds), ECLIPSE's show through the frame.
5. Things that wait for Rust rewrites (Python is frozen): the court's stair (`render_plan.py`), the street exit
   route if it comes from `district_plan.py` (to be checked), the old site's finer tidy-up.
6. Facts kept for the ring (b6's reads in MOONLIGHT): its slab is flat at J's floor level on the chamfer faces and
   about 94% of the main faces; planted beds up to 22.6 tall and the posts stand in the strip next to J; a player can
   walk from the slab onto the sloping eave band; the band's guard is continuous, 5 high.
7. README section 33's site figure for GUST is stale ((1512, 142) against the built (1460.116, 231.491)).
