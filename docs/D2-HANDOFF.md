# d2 handoff

## Live state (2026-11-09, written before compaction): read this first

**Who and how.** This session is d2, a Moonlight director running beside d1 (about 9 h in; d1 owns builders b1 and b2,
their branches and worktrees, TestPlace and TestPlace2, and the sections of DIRECTOR-HANDOFF.md about its work).
- **f5** (session `k-bbq-roblox-f5`, address `uds:/tmp/cc-socks/51383.sock`; reply to the `from=` of its messages)
  manages both directors:
  - it owns every `rojo serve`, the main auto-pull and the test checkouts;
  - it serialises merges to main, MOONLIGHT write turns and show-data regenerations across d1 and d2.
- d2 never starts or stops Rojo and never moves a checkout. It messages f5 before any merge to main, MOONLIGHT write or
  serve change, and sends f5 a short status at each step end and before going idle.
- d2 asks the user questions directly (AskUserQuestion, recommended option first, plain words, no ASCII art).
- Images reach the user by `open <path>` (Preview) plus the full path in chat; there is no SendUserFile tool here.
- d2's worktree: `../k-bbq-roblox-d2` (branches d2-56-brief, merged, and d2-handoff). Never `git switch` in the main
  checkout `../k-bbq-roblox`: Rojo serves it.

**Places.** MOONLIGHT (104997607967276) on Rojo 34872, served from main by f5. Writes go only through f5;
read-only calls and captures are allowed unless f5 holds them (it held them once for d1's Play run, then lifted the
hold).
- d2's test place: TestPlace3 (placeId 115358272845375), Rojo 34875 from `../k-bbq-roblox-testplace3`, at main d26cd4e8.
  f5 serves and moves it on request.
- TestPlace and TestPlace2 are d1's.

**The task (the user, through f5): brief 56, the stadium walls** (`docs/prompts/56-stadium-walls.md`, on main
25c60bc3; read it in full, items 1 to 33). The user: the walls feel "too thin and weak ... just metal slits and glass
walls", and should "support the design of the roof rather than the 2 components being seemingly visually disjoint".
- **Interview done (answers 1 to 11).**
  - The wall carries the roof: 60 forked oak piers, 4 by 10. The fork branches cross into a diamond lattice and land in
    bronze shoes under the roof's mouth edge beams.
  - Oak louvres between the piers, and a deep oak ring beam (4 by 12) at DRUM_TOP 67, capped in the roof's shingles.
  - The entrance arch is redone in oak. The inner glass wall gets oak piers and frames, and the towers' base rings
    match.
  - Lighting: foot wash, light lines, an uplight per fork, and a Tower-white show line on each fork.
  - About +10,000 to 14,000 parts.
- **Director's calls:** items 12 to 19, and items 30 to 32 (budgets, show-data order, README).
- **Corrections from the real grid:** items 19a to 19c.
  - About 44 piers at grade; the rest stand over the tower joints.
  - Over the joints, the proposal is piers and louvres standing on the tower ring's beam from 40 to 67, with no forks.
  - Piers straddle the glass lines.
- **Still to settle with the user on w1's survey render:** items 19b (over the joints) and 19c (the radial depth).
- Captures of today's stadium are local only, in `docs/stadium-walls-captures/` (git-ignored). The four sent to the user:
  - 08: the roof as a floating disc over a fence of fins;
  - 03: the plain wall from the plaza;
  - 05: inside, the roof's oak lattice;
  - 07: the drum meeting NEEDLE's finned base ring.

**Builder w1** (a `builder` subagent of this session, name `w1`, area file `docs/builders/w1.md`).
- Running brief 56 item 33, the offline survey only: no build, no Studio writes, no held files.
  - Worktree `../k-bbq-roblox-w1`, branch w1-56-survey from main.
  - Deliverables:
    - the pier table by bearing;
    - the fork landings on the edge beam;
    - the radial extents;
    - the branch section;
    - part counts;
    - plan and elevation renders of one mouth and one joint, in `docs/stadium-walls-captures/`;
    - TestPlace3's Seoul build state against MOONLIGHT's (studio-reader, read-only);
    - the build's file list, free or held.
- Last told: d1's clearances (below). A subagent can't survive this session's end. If w1 is gone after compaction, start
  a new `builder` named w1 from `docs/builders/w1.md` and the brief, and check origin/w1-56-survey for pushed survey work
  first.

**d1's clearances (f5, 2026-11-09).**
1. The roof-check exception in `seoul_roof_checks.py` (brief 56 item 21) is allowed. w1's line-level diff goes to f5 first,
   f5 passes it to d1's b2, and w1 edits only after b2's OK. seoul_roof_fit.py needs no change.
2. The towers' base rings (seoul_towers_lobby*, the terrace and joint modules) are free. Ignore origin/b1-tp-cand.
3. seoul_show_runs.py and SeoulShow.luau are free. SeoulShowPlan.luau is regenerated after brief 53, never merged by hand.
4. Held until brief 53 lands on main (b2, branch origin/b2-53-fix; never build on it):
   - seoul_stadium.py, seoul_stadium_dims.py, seoul_stadium_djgear.py, seoul_stadium_djsets.py,
     seoul_stadium_floor.py and seoul_stadium_stage.py;
   - seoul_production.py, seoul_production_checks.py, seoul_production_client.py, seoul_production_emitters.py,
     seoul_production_laserrows.py and seoul_production_rigchecks.py;
   - the generated SeoulPlan*, SeoulShowPlan and SeoulNames;
   - Kit.luau, and their tests.

   Ask f5 before any edit to seoul_stadium.py, seoul_stadium_dims.py or Kit.luau. Rebase w1 onto main once 53 lands.
5. Show-data regenerating merges go in order on main: 53, then item 94, then brief 55's steps, then 56, which may slot
   between 55's steps. Ask f5 for a slot. Whoever lands second merges main and regenerates.
6. MOONLIGHT turns: 53's Stadium and Production turn first, then 56's Stadium and Towers turn (moonlight-writer, graft).

**Promised to f5.**
- The render and the survey numbers' summary when they go to the user.
- A status at each step end and before idling.

**Next, in order.**
1. Read w1's survey report, and check its numbers and renders (look at the PNGs).
2. Open the renders for the user (`open`) and ask about 19b and 19c with AskUserQuestion. Send the render paths and the
   summary to f5. Record the answers in brief 56 as numbered items with the user's words, on a d2 branch; f5 merges
   docs.
3. Release w1's build: wall modules free now; held files after 53 lands. It builds in TestPlace3 (ask f5 to move the
   checkout to w1's candidate), and the captures go to the user for the look.
4. Then the merge slot, the show-data regeneration, the Stadium and Towers MOONLIGHT turn and one Play run with a new
   playtest subagent (brief 56 item 29), all through f5.

## Historical: the 2026-11-02 d2 (Seoul 2100)

d2 is a second director (the user started it 2026-11-02), reporting to the main director (peer session
`k-bbq-roblox-5f`, address `uds:/tmp/cc-socks/6994.sock`; reply to the `from=` of its messages; its own state is in
`docs/DIRECTOR-HANDOFF.md`). d2 runs the Seoul 2100 project, in-world 한마당 CONVERGENCE: a stadium and three
supertall towers east of the city. Brief: `docs/prompts/42-seoul-2100.md`. Answer 39 is the approved plan;
"Builders and the shared interface" is the builders' contract; the settlement sections hold d2's own calls. The
archive is copied to `docs/detail-notes/seoul/archive/`. d2 coordinates and never builds. It asks the user every
design question (AskUserQuestion, recommended option first, plain words) and records each answer in brief 42 before
relaying it. Rebase right before adding an answer: the main director numbers answers in the same list.

**Last updated:** 2026-11-02, at the close-out (the user: "Please start to close up and let work up right now run to
natural completion. The next director will pick up"). Brief 42 runs to answer 112; `seoul` 3a8ba67c.
**The main director absorbs this work** (the user, 2026-11-02, asked whether "the next director" meant the main director:
"absorb"; the main director confirmed with the user that it absorbs brief 42 in its next session, not this one); no new
d2 is started, and no place moves until then. All five area files are on main: s1 ce4966ee and 41964701, s2 7b45fe38, s3 30a41b6b, s4 19e7fd94, s5 c6536b49.
Suite results to rerun before relying on them: s3's seoul-s3-main ead077e5 (full suite) and s4's s4-lobby b55e47ed,
s4-sky 437bb616 and s4-loft e8e5a928 (`--only seoul --only lifts`). No question waits on the user. The builders are finishing their running implementers and writing their area files
(`docs/builders/s1.md` to `s5.md`); read those for the latest branches, shas and candidates.

## Places (d2's only)

| Place | placeId | Rojo | Checkout (detached at) | Builder | Built there |
|---|---|---|---|---|---|
| TestPlace2 | 72231162201649 | 34873 | ../k-bbq-roblox-testplace2 (b3-42-tp2 0245cedc = s5 06bf26d2 + b3-42-below; HttpEnabled false, no exception) | s5 | Below built (61,353 Seoul parts, no towers); b3's below-street lift Play running, s5 writes held |
| TestPlace4 | 132261704591630 | 34876 | ../k-bbq-roblox-testplace4 (seoul-s3-tp4 32861523) | s3 | production trials; ladders PASS at e2406753; answer 108 well-guard re-trial |
| TestPlace8 | 101926913549033 | 34880 | ../k-bbq-roblox-testplace8 (main cabe4e5c; testplace.project.json) | s4 | nothing yet; towers v2 lobbies, terraces and sky floors |
| TestPlace3 | 115358272845375 | 34875 | ../k-bbq-roblox-testplace3 (s4-v2t2 ffcb5ace, v2 shells and 12 lines) | s4 | towers v2 trial 1 built (46,619 parts, captures in s4's worktree), trial 2 building; towers v2 trials (the user: "Use the new testplace handed to you for expediting tower v2") |
| TestPlace5 | 87187194299516 | 34877 | ../k-bbq-roblox-testplace5 (seoul-s1 81f6bd4a) | s1 | district rebuilt (boulevard, Hanmadang-gil, plate cut), Site, Stadium, Production: 204,468 parts; build 4 adds the towers |
| TestPlace6 | 108603495422362 | 34878 | ../k-bbq-roblox-testplace6 (s4-trial 5a91395b, fall height -2085) | s2 | the towers, iteration 1 (41,115 parts); s2 tower-joint trials (the user moved it from s4) |
| TestPlace7 | 111075347620240 | 34879 | ../k-bbq-roblox-testplace7 (s2-trial cb12280e, trial only) | s2 | Stadium plus Production with the stadium's AudioPlayer: 19,348 parts |

The main director serves all seven and alone moves their checkouts. Before asking for a move, d2 checks itself:
the checkout HEAD is an ancestor of the sha, `git diff --name-status --diff-filter=DR <HEAD> <sha>` is empty over the
whole tree, and no `*.project.json` changed (this caught s3's first TestPlace7 candidate, which would have deleted
s2's files). TestPlace7's later moves must descend from cb12280e. A trial needs only the seoul suites and
`seoul_plan.py --check`; the full suite gates merges into `seoul`. Studio caches `require` in Edit, so builds run from
a fresh clone of DalbitBuild and DalbitContext. d2 never touches a serve, MOONLIGHT or TestPlace to TestPlace4, never
changes HttpEnabled, never saves. Every Play run is a new Sonnet `playtest`.

**Pipelining (the user, 2026-11-02): "focus on pipelining to at least get implementation not blocked by play testing".** Every builder trials in its own place, runs each Play as a background Sonnet playtest, and never holds an implementer for a Play result. s4's second v2 strand has TestPlace8 (the user opened it).

**At the close-out:** no test-place move is pending and no Play is running. Candidates the builders cut while
finishing are in their area files; the next director checks each (ancestor, DR-empty, no project.json) and asks the
main director to move the place.
- TestPlace2: b3's below-street lift Play PASSED (every stop, both ways). The user's "-0" on StageLift's display is b3's
  offline fix: b3-42-tp2 9ba186e4 is the next base for TestPlace2, and b3-42 00e2cfd1 is held for Seoul's turn; the
  user wants no recheck Play. The PODIUM landings sit 0.5 above the district
  Ground (s5 makes them flush in its v2 re-layout).
- TestPlace3: v2 trial 1 (shells) built with captures in s4's worktree
  (`../k-bbq-roblox-seoul-s4-v2/docs/seoul-v2-captures/`, local); trial 2 (12 lines) built, all 12 runs tagged right.
  Trial 3 (crowns, 17 runs, the answer 109 swap) is s4's next candidate, and it gets the capture set against the
  reference.
- TestPlace4: ladders PASS; answer 108's open-bar guard FAILED (walk-ins climb it), so answer 111 changed it to a
  fluted panel. Its re-trial waits on s3's candidate.
- TestPlace6: s2's tower-joint trial waits on s4's swapped placement (s4-loft e8e5a928) merged into s2's joint branch.
- TestPlace7: answer 80 (d) stair-head walk PASS; the walnut ceiling built.
- TestPlace5: holds everything except Below at 81f6bd4a; s1's site-only candidate (site on the v2 swapped footprints)
  is next.
- TestPlace8: nothing built; s4's lobby, terrace and sky-floor strand goes there (needs main merged in to descend
  from cabe4e5c).

## Areas and their files (builders are ephemeral; the next director starts its own from these files)

Each area's builder ran up to 3 implementers; its state is in its area file, written at the close-out. The overlapped
400k replacement isn't started at a close-out (`docs/builders/README.md`).
- **Core, Site and district** (`docs/builders/s1.md`; TestPlace5): `seoul_plan.py` and the per-section split, rows
  schema v3, SeoulRows/SeoulShow, the Build5o `seoul` kind, the Site, the district roads. Footprints protocol
  (`ctx.footprints()`): roads, yard and promenade derive from the towers by position; check I. Every section is built
  before any check runs (3a8ba67c). Open: the site on the swapped footprints (Hanmadang-gil's south leg about y -836,
  the T with about 8 studs spare), the site-only TestPlace5 candidate; the truck-ramp WARN must turn FAIL again once
  s5's real ramp data is in.
- **Stadium shell** (`docs/builders/s2.md`; TestPlace7 and TestPlace6): answer 80 (d) on seoul-s2-bay; the walnut
  ceiling; the walk check counts every section; the tower joints (seoul-s2-joint: 147-stud openings, the arch from the
  foot rings, six end screens) being moved onto the swapped placement.
- **Production and show data** (`docs/builders/s3.md`; TestPlace4): the ladder fix and well guards (answers 92, 108,
  111), the plinth and pad size-order fix, the perimeter monitors off the stair wells, gallery crowd entrances,
  `seoul_show_runs.py` (TOWER_RUNS, now 17 runs) and `rig_envelopes(ctx)`. Merges main into `seoul` once b1-41-full
  (with seoul-s3-kit) is on main; nobody waits for it.
- **Towers** (`docs/builders/s4.md`; TestPlace3 and TestPlace8): v2 placement and footprints (s4-loft e8e5a928, swapped,
  clipped to the drum's outer line), lines (s4-v2t2), crowns (s4-v2t3 603b7744), lobby, sky floors; next the
  terraces (answers 96 to 98, 104 to 107) and the 3층 테라스 TERRACE lift row (b3's interface at 39644be5).
- **Technical levels below** (`docs/builders/s5.md`; TestPlace2): Below integrated (20,951 parts), the fix pass for
  junction overlaps, the structure work, and the v2 re-layout on seoul-s5-v2 (raft slots, stairs and service lifts
  into the lobbies, show control under NEEDLE, the ramp and dock clear of NEEDLE). Its first merge into `seoul` waits
  on the fix pass.
- **Towers v2 analysis** (read only): `docs/detail-notes/seoul/towers-v2-analysis.md`, current to answer 104, with
  the trial checks (16).

## Towers iteration 2

Reference: `docs/detail-notes/seoul/towers-v2-reference.png`. Answers 69 to 110 settle it; none is open. Highlights:
twice as wide (69); GUST twisting 90 degrees, its step side by side with the outer half taller (81, 93); SKY GATE
narrowing 306 / 190 / 190 with its frame lit round both mouths (94, 110); NEEDLE fuller (95); against the drum with
shared lobbies, carrying the rig, exits into the lobbies (88 to 91); walkable planted terraces on the foot rings with a
stair and a 3층 lift stop (96 to 98, 104 to 107); the arch from the foot rings (99); raft slots (100); lit-line details
(101 to 103); **GUST and SKY GATE swapped to match the image: GUST north, SKY GATE south (109)**. 17 show runs; the foot
rings, NEEDLE's 800 m band, node plates, ribs and tip are steady, not runs.

**Tower lines and the music** (the user asked whether they sync): the 17 runs are tagged ShowFixture with ShowVenue
"hanmadang" and ordered samples, so the show can drive them, but nothing does yet: the hanmadang venue is dormant
(SeoulManifest isn't in venues.luau's MANIFESTS) and venues.md v1.3's "lit runs outside the rig found by tag" is b1's,
not done. A sync Play with music follows both.

## With the main director's builders (through the main director)

- b1: venues.md v1.2.1 (b1-venue); v1.3 item: lit runs outside the rig found by VenueNames.Tag.Fixture. VenueNames is
  on main (aba540f6). b1-41-int carries SeoulManifest and takes b3-42-reg plus seoul-s3-kit together.
- b3: lift banks (b3-42-below 61e52998: five below-street banks, three tower banks, SeoulBanks); FALL_Z; the stadium's
  sound (Kit.Sound.Placed.Hanmadang, roll-off linear 60 to 340); 24 tracks (answer 68 dropped the silent one), final
  at b3-42-reg 6b26cb94; per-venue STAFF rows; CityLights over Workspace.DalbitSeoul.Towers (b3-42 6ad88118). Its
  second Play (the lifts below) follows s5's Below in TestPlace5.
- b4: SeoulLookData's final review; per-venue crowd and DJ fields (ArriveRate, LeaveRate, Djs.Lane, Djs.Step still to
  come); the Rotation strings switch to Kit.ShowVenueRotation at integration.
- Everything that touches studio/club, Kit.ShowVenues, Kit.Sound or studio/lifts lands with brief 41's set after the
  user's look round, or at b3's released turn. `seoul` reaches MOONLIGHT only at a turn the main director releases.

## Open items for later briefs

- **For the user's one look round** (batched nits, no change until then): between each concourse well's glass-wall
  opening (answer 80 (d)) and the next exit about 0.97 m of wall remains: two posts and a 0.73 m sliver of glass (s2).
- **Look round:** the arrival lobby's light panel hangs 25.2 studs over the floor, but its Range is 24, so its pool may not
  reach the floor (s2). The walnut ceiling is built in TestPlace7 (cb12280e). Camera from the portal, over real floor:
  world (1458, -1994, 182) looking at (1475, -1974, 200).

- **Look round:** the Korean room and ring sign words below the street (`seoul_below_base.py`, s5) for the user to
  review.
- **Questions for the user from s5's fix pass** (options in `docs/builders/s5.md`): the dock hall can't lengthen for
  its steps and trolley ramp (a rig footing sits in its depth); the Yard service stair has only 7.3 studs east of the
  ramp. Arrival270's centring waits on s3's pad fix.
- **Merge order on `seoul`** (from the area files): s3's seoul-s3-main ead077e5 (rerun the full suite first; its result
  was lost), then s2's seoul-s2-joint e42e63e4; s5's Below once SeoulPlanBelow.luau reaches 0 diagnostics (never
  rebaseline); s4's v2 after answer 112's slide; s1's seoul-s1-site2 after that.
- **The stadium show's drop cues** (b3's analysis, via the main director): StadiumCelestialDance, StadiumLegendaryHardstyle,
  StadiumRave and StadiumUndergroundRave have no detected drop section; a stadium show needs a fallback cue for them
  (or a check of the analysis's drop threshold).
- **Sky bars' switch-on** (answer 31, the food and bars area): tag each bar's tablet places and order points from the
  anchors in SeoulPlan, then add the place's Kit.Food.Menu.PlaceNames words, MenuData's item lists, BarPlaces, one
  Kit.Bars.Places entry per bar (post, pickup, groups) and bartenders in Kit.Npc.Staff.
- SeoulManifest goes into venues.luau's MANIFESTS map before hanmadang goes live.

## Next (for the main director, who absorbs d2's work)

1. Read the five area files and start builders by area for these places (TestPlace2 to 8), alongside your own.
2. Answer 112 first: s4 slides GUST and SKY GATE about 8 studs round the drum (the T conflict s1 found blocks
   seoul-s1-site2), then s1's site candidate re-derives. Then check and move each candidate the area files list: s4's trial 3 to TestPlace3 (then the capture set against the
   reference for the user), s3's answer 111 re-trial to TestPlace4, s2's joint trial to TestPlace6, s1's site to
   TestPlace5, s4's lobby strand to TestPlace8, s5's next Below to TestPlace2.
3. Keep pipelining (the user: "focus on pipelining to at least get implementation not blocked by play testing").
4. Before any merge to main other than docs, tell the main director the branch, sha and paths. At the end the user
   takes one look (the look-round items above); then the main director decides on a MOONLIGHT turn.
