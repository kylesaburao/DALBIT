# d2 handoff

## Closed (2026-11-09, the user: "Begin shutdown of this session and d2"): read this first

- Briefs 58 (the rave looks) and 56 versions 1 and 2 (the stadium walls) are live in MOONLIGHT and published (v2 from
  main 6a7f2ea7: Stadium 16,482, Towers 70,594, place 396,945).
- Nothing is in flight. w1 and w2 and all their helpers have stopped; their state is in docs/builders/w1.md and w2.md.
  Neither has a test place: TestPlace3, TestPlace4 and TestPlace5 are closed. f5 stops Rojo 34872 and the auto-pull.
- Queued for a later session (DIRECTOR-HANDOFF "Next, in order"): item 5, the roof's symmetric arrival mouth with the
  arch re-centred (brief 56 items 66 and 67); item 7, the stadium crowd's slow fill and thin spread (brief 56 item 70).
- The w2 open items (looks not buildable from Roblox-made items, Lumi's lift, the CuffSlim ring) stay in w2.md.

## Live state (2026-11-09, late, written before compaction): historical

**Who and how.**
- This session is d2, a Moonlight director beside d1 (d1 owns b1 and b2, TestPlace and TestPlace2, and the roof).
- **f5** (`uds:/tmp/cc-socks/51383.sock`) coordinates. **d1** is reachable directly (`uds:/tmp/cc-socks/86364.sock`, or
  by name `d1`).
- d2 never starts or stops Rojo and never moves a checkout.
- Images reach the user by `open <path>` plus the path in chat.
- d2's worktree: `../k-bbq-roblox-d2`. Never `git switch` in `../k-bbq-roblox`.

**Lean rules (the user, through f5, 2026-11-09). These replace the older ones.**
- **Merge directly, without asking f5:** docs-only commits, and code that deletes no files and regenerates nothing.
- **Through f5:** show-data or SeoulPlan regenerations, ranges that delete and add files, project-file changes,
  MOONLIGHT turns and test-place checkout moves. f5 runs a size check after each.
- **No more MOONLIGHT holds or lift messages.** Builders stay in test places.
- **Talk to d1 directly** for b1 and b2 reviews and overlaps.
- **No step-end status to f5.** Message f5 only when you need something from it.
- **Heavy runs** (BUILDER.md "Heavy runs"):
  - while iterating, only the suites for the files touched;
  - the gate once per candidate, with which_suites' list;
  - the full suite only when which_suites prints FULL_ONLY (run_suites takes a machine-wide lock itself);
  - seoul_plan --check, proofs and golden runs once, on the final candidate;
  - after a rebase, regenerate and rerun only freshness, --check and own suites;
  - one Play per candidate; the Sonnet look judge once per look set; no re-verifying another agent's result.
- **Interview rule:** when designing, ask at least 3 rounds of questions (the user). "Elaborate" means discuss in chat.

**Live and published (the user published, 2026-11-09).**
- **Brief 58, the rave looks.** RaveLookData has 8 crowd looks and the 7 stadium DJs (Dain, the headliner, in white
  leather). The LightLine Part garments use Kit.Palette.LedWhite. Both venues' Crowd.Looks point at RaveLookData;
  Kit.ClubLife.RaveShare is 1/3 of ECLIPSE's regular pit. SeoulLookData is deleted. Merged at a6685412.
  - The in-place captures (w2, local): `../k-bbq-roblox-w2/docs/rave-looks-captures/live-*.png`.
  - The playtest saw the stadium crowd fill slowly (48 after about 17 min against 120 at Full) and spread thinly. That
    is outside brief 58 (the crowd's movement is d1's area). It was offered to the user for the queue; no answer yet.
- **Brief 56 version 1, the stadium walls.** Merged at 0c0dba04. The MOONLIGHT turn grafted Stadium (8,477 to 13,566
  parts), Towers (64,277 to 67,728) and Roof (56,545 to 56,534); the place is at 391,163. The error-check Play was clean
  (report: w1's scratchpad play-56.md). It holds:
  - the oak piers, oak base, set-back louvres, ring beam, joint beams and oak arch;
  - the forks, with slotted shoes so the roof's warm line runs unbroken;
  - the 6 fork show runs, which still tint to the show's accent until version 2's item 53;
  - the inner wall (30 piers) and the towers' oak base rings;
  - b2's roof changes: 14 uplights per mouth beam, one per clear window.

**Version 2 is LIVE in MOONLIGHT (2026-11-09) from main 6a7f2ea7.** Stadium 16,482, Towers 70,594, place 396,945;
gates pass and the Play is clean (white lines in the show, breathing 0.25 to 0.60 outside events). The user published
it (2026-11-09). Nothing of d2's is in flight; TestPlace3 is free. Its history follows.

**Version 2, started 2026-11-09 after the compaction** (the user: "You need to be compacted first before starting v2").
- d1, b1 and b2 have shut down. A re-review of b2's area (StadiumStrips, SeoulRoom) goes to a fresh `reviewer` that
  works from `docs/builders/b2.md`.
- w1-56-strips fc9b89f7 has items 53, 57 and 69. It was reviewed for b2: no breaks, one must-fix (SeoulRoom owns the
  wall/sector split, so export it) and three nits. w1 is fixing them, then it merges with the rest of version 2.
- Item 69: the lines breathe from dusk outside events; with an event on but no music, they breathe too.
- Item 70 (the crowd fill) is queued, not in version 2. The spec is
brief 56's answers 47 to 65 and item 68. 49 to 61 replace 47 and 48 where they differ.
- The material pass:
  - a fluted Charcoal base with lit grooves, and a chasing light band at the concourse roof line;
  - dark bronze louvres, each with a lit inner edge;
  - every show line Tower white only;
  - piers in charcoal below the band and oak above;
  - the ring beam's line and the arch made show lines; slow breathing between shows;
  - the inner wall pulsing for the crowd, and the tower rings matching;
  - the warm washes and bronze nodes kept.
- Item 68: knuckle shoes socketed on the branch's axis, plates wholly on the pier, regular bolt caps; the top shoes
  checked too.
- w1's state is in `docs/builders/w1.md`: w1-56-lines (40 new runs' wiring) and w1-56-knuckle (item 68, in progress).
- The two StadiumStrips changes are written up in `docs/detail-notes/56-stadium-walls/stadiumstrips-requests.md`:
  breathing (item 57) and the white-only deps.white set (item 53).
  - d1's ruling: **w1 makes both on its branch, and b2 reviews the diff only**, sent through d1.
  - Build on current main, keeping brief 57's ring code in StadiumStrips, and rebase after b2's lamp part B.
  - w1 proposes the Kit Breath values, and d2 checks them against "slow breathing".
- Then one TestPlace3 build and a few dusk captures with the show running (f5 moves the checkout), the merge request
  (a show-data slot), the Stadium and Towers turn, and one Play.

**Deferred, in the work queue** (DIRECTOR-HANDOFF "Next, in order"):
- Item 5: the roof's arrival mouth made symmetric, with brief 56 items 66 and 67 (the arch re-centred on 227.15 and
  312.85). The user: "DONT DO THIS ROOF REDESIGN YET", "IT IS IN A LATER SESSON". d1's queue; b2's area.
- Item 6: the fork foot connector, brief 56 item 68. It is in version 2.

**Builders (subagents of this session; they don't survive its end).**
- **w1** (the stadium walls, TestPlace3; area file `docs/builders/w1.md`) is parking version 2.
  - TestPlace3 is at f7b465ea, the version 1 trial with a full Seoul build.
- **w2** (the rave looks, TestPlace4 and TestPlace5; area file `docs/builders/w2.md`) is done and idle. TestPlace4 is at
  b9870f79.
- After compaction, a builder that's gone restarts as a new `builder` with the same name from its area file.

**Next.**
1. When the user asks for version 2, restart or resume w1 on it from w1.md and brief 56.
2. Ask the user whether the stadium crowd's slow fill and thin spread go in the queue.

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
