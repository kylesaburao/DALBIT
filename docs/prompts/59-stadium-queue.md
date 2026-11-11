# Brief 59: the stadium queue (director-1, 2026-11-10)

The user, 2026-11-10, picked all four queued items: the crowd fill, the fork foot, the laser clean-up and the roof
mouth. Then: "Dispatch the other work first, then interview me on the roof redesign." The roof mouth (item 4) waits
for that interview; its answers are recorded below as they come.

Every builder: never change `HttpEnabled`, never load code over HTTP. The usual rules apply (`docs/BUILDER.md`,
`docs/ops/rules.md`): focused suites while iterating, the full suite and the gate once per candidate, merge on focused
tests and the gate, one Play per batch through the director.

## Builders and places

| Builder | Test place (port) | Items | Starts from |
|---|---|---|---|
| b1 | TestPlace (34874) | 1, 2 | `docs/builders/b1.md`, `docs/builders/b3-stadium-crowd.md` |
| b2 | TestPlace2 (34873) | 4 (roof half) | `docs/builders/b2.md` (after the interview) |
| b3 | TestPlace3 (34875) | 3, then 4 (wall half) | `docs/builders/w1.md` |

## Items

1. **The stadium crowd fills fast and stands like a crowd** (brief 56 item 70; the user: "Yes, queue it"). Brief 58's
   playtest saw 48 in the stadium after about 17 minutes against 120 at Full, spread thinly over the floor. Find why
   the fill is slow and the spread thin, and fix both. ECLIPSE's crowd stays identical. The user's answers (2026-11-10):
   - **Fill in about 2 minutes** (the user: "About 2 minutes"): the stadium alone arrives at about one a second through
     its four gates, so Full (120) fills in about 2 min; ECLIPSE keeps its 0.25 a second. b1 found each body built
     synchronously on the venue's 0.2 s clock, stalling the runner; the build moves off that clock.
   - **Fill from the stage out** (the user: "Fill from the stage out"): arrivals take the spots nearest the round stage
     first, packed tight there and looser further out; a part-full crowd packs round the stage, and Full still reaches
     the back of the floor with the walk lanes kept. (Brief 46 chose "spread across the floor" over a crush; this keeps
     the full floor at Full.) Floor-spot test limits that aren't the user's answers change to fit this.
   - **Done, live in MOONLIGHT through Rojo** (4b329bfb, 2026-11-10; VenueBuilds confirmed synced). TestPlace Play (a new
     Sonnet playtest, report in b1's scratchpad `play-crowd.md`), all 7 items PASS: 0 errors; 60 at about 35 s, 90 at
     65 s, 120 at 95 s after Full (server clock), holding at 120 plus 7 DJs; no build, spawn, spot or stuck warnings;
     radii 41.7 to 194.8, median 73.3, median nearest dancer 10.9 (was 21.0); all 120 dance. The old 17-minute cause
     was not timed separately.
2. **The laser clean-up** (b1's open items in `docs/builders/b1.md`): split LaserPlan and the large Seoul production
   files before adding to them; the Edge posts and bar units (brief 51 items 48, 49); the flash gaps outside
   `FlashGuard.emitter`; the dead LaserGroups and rapid_fire code. No visible change except items 48 and 49.
   - **Bar units on all four sets** (the user, 2026-11-10: "Bars on all four sets"): brief 51 item 48's slim bar with a
     row of lenses, in today's housing finish, on the stadium's Centre posts, ECLIPSE's Booth and Walls sets (re-housed
     from today's yoke; brief 55 item 24's top flange stays) and the new Edge posts (item 49). Turns: Seoul Production
     and Building Lower/Eclipse.
   - **The bar's size** (the user, 2026-11-10: "3.0 long x 0.6 tall"): 3.0 long, 0.6 tall, 0.9 deep, 5 lenses at 0.6
     pitch, today's housing finish, the same in both venues. b1's call (for the user to overrule): the beam leaves from
     the centre lens; the other four are the same glass, unlit.
   - **Every lens stays at today's height** (the user: "Keep lenses at today's height"): each bar stands on a short stem
     on its post top, so Deck Low and every aim window stay as they are; only the housing changes.
   - Edge (item 49) is blocked offline: with Edge live the aim-window derivation fails (Rim's highest aim 53.43 against
     about 87 for light_walls and the terrace guard). b1 is investigating; Edge stays off until then.
   - **Done, live in MOONLIGHT** (2026-11-10): the code clean-up 836e1723 and the py split 9729e5d4 (no output change);
     the bars and Edge e5709416, both turns live (Seoul Production 11,660 to 11,728, BuildVersion decd224de5bf;
     Building Lower/Eclipse 5,336 to 5,346, sums 9fb1b478; backups deleted). Edge was unblocked by fixing the aim-window
     check (it measured the wall behind each rim lens; it now derives on the full live layout); the Towers Highs it
     re-derived correct live behaviour (Out 78.350, Wall 81.384, Speaker 88.265). The halo fix 09ee9bb3 removed a 1.3 s
     dark stretch on DreamySynthHouse (stadium stays-dark frames 11 to 0). MOONLIGHT Play (a new Sonnet playtest, music
     read through the AudioPlayer): every laser's lit share matches the plan within 3 points; no latch, aim or flash
     warnings.
   - The flash gaps: b1 found them closed by b2's lamp commits (8f96da80, 56e0639b); only the dead `RoomMath` code is
     left, and the dead-code branch removes it.
3. **The fork's foot connector makes physical sense** (brief 56 item 68, its spec as written there): a bronze knuckle
   shoe with a socket on the branch's own axis, on a bearing plate wholly on the pier's head within the ring beam's top,
   bolt caps in a regular pattern; the top shoes under the edge beam checked and fixed the same way.
   **Closed, already live** (b3, 2026-11-10): built in brief 56 version 2 (d5778cac feet, 42efcb8b tops, live at
   6a7f2ea7). On main 97886f0c, 84 of 84 foot and top sockets sit on their branch's axis, every plate is within the ring
   beam's top and the pier's width, and all 360 caps are square and seated. Six forks in the arrival mouth (258, 264, 270,
   276, 282, 288) bear on the ring beam with no pier head under them; item 4's wall half rebuilds them.
4. **The roof's arrival mouth is symmetric about 270** (brief 56 items 66 and 67). The roof half is b2's, the wall's arch
   re-centring and the forks' re-landing are b3's. Design by interview below; nothing starts before it.
5. **A bronze beam runs through the forks' crossings** (the user, 2026-11-10: "New roof request: run a horizontal beam
   through the cross point of the supporting beams", on a capture of the arrival mouth with a red line through every
   crossing, local `docs/59-captures/59-arrival-01.png` in b2's worktree with the line drawn on, not kept). On f99fd99e
   the 42 crossings sit at r 255.8 to 267.4, and at each mouth rise from z about 82 at the ends to 90.8 in the middle.
   The user's answers:
   - **Through every crossing** ("Through every crossing"): straight pieces from crossing to crossing, following the
     mouth's arch as the red line does, in the plane of the diagonals at each crossing; the crossing's bronze node
     plates grow to take it.
   - **All three mouths** ("All three mouths"): GUST to SKY GATE, NEEDLE to GUST and SKY GATE to NEEDLE, 42
     crossings.
   - **Bronze** ("Bronze"): the joints' and shoes' bronze, with no light; it reads as a tie, not another branch.
   - **Lands on the tower faces** ("Land on the tower faces"): past each mouth's last crossing it runs on to the tower's
     face and sits on a bronze shoe there, as the roof's return does on SKY GATE.
   - The director's calls (for the user to overrule): the section is 1.2 across the lattice by 2.4 deep, half the
     branches' 2.4 by 4.8. The forks' white strips keep their STRIP_CLEAR off each crossing, and the beam stays clear
     of the strips' lit faces, the uplights and the edge beam's line.
   - Owner: b3 (the wall's forks). Turn: Stadium, with item 4's turn if it is ready by then, or the next one.

**Items 4 and 5 done, live in MOONLIGHT** (2026-11-10). MOONLIGHT and TestPlace dropped out of Studio before the turn;
the user: "Just focus on getting everything settled assuming MOONLIGHT doesn't come back. When it does come back, I want
the deploy to run immediately." Both items were settled on main ed27c03b (seoul_plan ALL PASS, numerics --check PASS, 164
suites, gate ALL PASS) and rehearsed in TestPlace2 (every section grafted equal, two fresh Sonnet Plays passed). TestPlace3
dropped mid-rehearsal, so the MOONLIGHT brief keeps every call short. After the user restarted MOONLIGHT, b3's
moonlight-writer ran one SeoulGraft run, every apply equal:
- Stadium: 18 chunks, 16,829 parts.
- Towers: 77 units, 70,475 parts.
- Roof: 61 chunks, 55,685 parts. Its live stamp was 0950e37f's, whose pages are identical to 6a7f2ea7's.
- Production: Frame/Hangers only, 11,728 parts.

Every section's stamp now reads f85c90af14d0. The gates passed, the backups were deleted, and the place totals 396,402
parts. The MOONLIGHT Play (a fresh Sonnet run) passed every item: no errors; no roof, fork, tie or show warnings; the
arrival approach walked; music read through the AudioPlayer. The arrival captures (b2's mouth, b3's tie, local only, not
kept) were sent to the user. Look notes the user may raise later: the mouth's warm line reads as dashes from the plaza
where the fork top shoes hide it, and SKY GATE's white show line passes in front of the return's shoe.

## The roof interview (2026-11-10)

(answers recorded here as the user gives them)

- **The roof's part budget rises as needed** (the user: "Raise as needed"). b2 reports the new count; the place cap
  (about 500,000) is the only hard limit.
- **The plan the user judged** (2026-11-10): b3's top-down drawing of the mouth, two panels (today; proposed), local
  capture `scratchpad/b3/arrival-mouth-plan.png` (not kept). It shows today's edge running out to SKY GATE, the mirrored
  edge, a dashed return beam from the mirrored end to SKY GATE, and the strip between them shaded. Numbers (b2's probe on
  main): the mouth spans 227.15 to 312.85 in bearing, already symmetric in its springs and height; its plan ends at r
  262.31 at GUST and 306.82 at SKY GATE; mouth crown r 282.0. The mirrored end sits 44.5 studs short of SKY GATE's tower
  edge and 48.75 short of its face.
- **Smooth mirrored curve** (the user: "Smooth curve"): R = 262.31 + 19.69 sin(pi s) over the mouth, one arc through
  the entrance axis with no bend; the GUST half moves out by up to 4.7 studs, and GUST's forks with it.
- **The strip between the mirrored edge and SKY GATE is open sky** (the user: "Open sky"): bronze beams from SKY GATE
  cross it and carry the return beam, so the structure shows; the dry zone shrinks and rain falls there.
- **A level return beam** closes the roof from the mirrored end round to SKY GATE's tower edge, in the mouth edge's
  section; SKY GATE's roof spring stays on its face as the return's root.
- **The return's tip is a cantilever from SKY GATE with a bronze knee brace to the face below** (the user: "Cantilever
  + knee brace"): all of its support comes from the tower.
- **The warm line light runs unbroken** along the mirrored edge and on along the return beam (the user: "Yes,
  unbroken").
- **Owners:** b2 the roof, the return, SKY GATE's beams and knee brace and `seoul_towers_roof_seat` (s4's area, no
  builder this session); b3 the wall's arch re-centred to 227.15 to 312.85, piers and drops mirrored, forks re-landed on
  the new edge. b3's wall half merges first, or both together (b2 and b3's agreed order). The movement-data procedure
  applies (SeoulShowPlan is a numerics input). Turns: Stadium, Production, Towers.
- **The director's calls on the wall half** (b3's survey, 2026-11-10; for the user to overrule): the arch springs at
  227.158 and 312.842, centred on 270; the piers under the arch mirror (252 newly dropped, 56 built piers to 55). GUST's
  terrace end screen stops its sill and glass on the arch beam's top where they meet, as the louvres do. Forks 252 and
  288, left with a 2.24-stud gap under their feet, get a bronze saddle from the arch beam's top to the ring beam, like
  the pier saddles (item 68's intent). Forks 258, 264, 270, 276 and 282 already mirror and stay.
- **The return beam lands on SKY GATE's tower edge, not along the ray** (the user, 2026-11-10: "As it can be built", on
  b2's three-panel drawing, local capture `scratchpad/b2/arrival-return-options.png`, not kept). The first drawing ran
  the return straight out along the 312.85 ray to SKY GATE's tip; a level beam there would need a 9-stud fold in the
  deck beside it. Instead the level return runs from the mirrored end (r 262.31 at 312.85) to SKY GATE's tower edge
  further round (`RETURN_LANDING_DEG` 319.5, landing r 268.64, about 32.8 studs long), and the deck stays smooth. The
  open-sky wedge runs from the return to SKY GATE's nose, crossed by three bronze beams from the face (about 29.6, 21.8
  and 17.6 studs); the tip is the cantilever with a knee brace.
- **The return lands on SKY GATE's portal column** (the user, 2026-11-10: "Option 1: land on the column", on b2's
  two-panel close-up, local capture `scratchpad/b2/skygate-column-options.png`, not kept). Implementer C found SKY
  GATE's portal column (12 studs square, street to z 126.55) at the 319.5 landing, which the smooth face line in the
  earlier drawing hid; the return would have met its face at 76 degrees off square, and two of the three beams would
  have landed on it. Instead the return (about 27.6 studs) ends on a bronze shoe on the column's face toward the
  arrival, 36 degrees off square; the column carries the root. One bronze tip beam from SKY GATE's face (about 29.4
  studs) with a knee brace below it holds the tip; the three-beam crossing is gone. b2's calls: the beams take the roof
  tower edge's 3 by 8 section, and the warm line runs on through a channel where a beam meets the return.
