# d2 handoff: the Seoul 2100 director's live state

d2 is a second director (the user started it 2026-11-02), reporting to the main director (peer session
`k-bbq-roblox-5f`, address `uds:/tmp/cc-socks/6994.sock`; reply to the `from=` of its messages; its own state is in
`docs/DIRECTOR-HANDOFF.md`). d2 runs the Seoul 2100 project, in-world 한마당 CONVERGENCE: a stadium and three
supertall towers east of the city. Brief: `docs/prompts/42-seoul-2100.md`. Answer 39 is the approved plan;
"Builders and the shared interface" is the builders' contract; the settlement sections hold d2's own calls. The
archive is copied to `docs/detail-notes/seoul/archive/`. d2 coordinates and never builds. It asks the user every
design question (AskUserQuestion, recommended option first, plain words) and records each answer in brief 42 before
relaying it. Rebase right before adding an answer: the main director numbers answers in the same list.

**Last updated:** 2026-11-02, after answers 1 to 108 (brief 42); the nine tower questions are answered (93 to 104), plus the terrace (105 to 107). Main 711dfd35; `seoul` 92ed1ed0;
TestPlace5 at 81f6bd4a, TestPlace6 at b1a3e0fb, TestPlace7 at c335db96.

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

**In flight at compaction:**
- TestPlace5 is at 81f6bd4a (towers iteration 1 plus s1's SeoulShow API); s1 runs build 4 (expect about 245,000
  parts in the place).
- b3's tower-car Play in TestPlace6 (granted by the main director). s4 holds all TestPlace6 writes until d2 tells it
  the Play is over (the main director tells d2). The main director's b1 is now a third b1.
- s2's TestPlace7 playtest: gates 8/8, riser well and the stadium's music PASS; the pylon ladder FAILS (the climb
  stops under the rest platform or at its guard bar, the top rung ends 6 studs under the cap landing, and the way down
  drops into the open riser well). s3's ladder fix is on seoul-s3-ladder; answer 92 adds a low guard rail round each
  riser well; then one climb-only re-trial in TestPlace7 from c335db96. TestPlace7's fall height gets set from ContextPlan.FALL_Z by
  name in s2's next build (it was the default -500).

## Builders (d2's subagents; the replaced ones are addressed by agent id)

Each keeps `docs/builders/sN.md`, runs up to 3 implementers at once (d2's session caps at 20 subagents), and is
replaced at 400k subagent_tokens by the overlapped trial (`docs/builders/README.md`): the old one winds down and
writes its file, a new one ramps up read-only, then d2 says "take over" with the file's sha and tells the others the
new id.

- **s1** (name `s1`; TestPlace5): the core (`seoul_plan.py`, rows schema v3, SeoulRows/SeoulRowsRead, SeoulShow, the
  per-section split under 700 KB pages, the Build5o `seoul` kind), the Site (plaza, grounds, yard, entry plaza with the
  inlaid wordmark and totem) and the district side (Dalbit-daero extended, the three-way at Saebyeok-gil, the T east of
  the Bamboo Prism, Hanmadang-gil onto s5's truck ramp, check I). `seoul` is at 92ed1ed0 or later. In progress:
  `footprints(ctx)` with s4 so roads and paths re-derive round the v2 towers; the SeoulShow API on `seoul` after its
  full suite.
- **s2** (agent id `a82f3e0c38b6f1254`; TestPlace7; file main 0f1f1a82): the stadium shell, 9,344 parts on `seoul`.
  In progress: answer 80 (d), the glass wall opening round the three concourse stair heads, with a walkability check
  over all six heads (implementer running); the arrival lobby's walnut slat ceiling (seoul_stadium_lobby.py on
  seoul-s2-lobby, implementer running); then the tower joints (answers 88 to 91: openings
  spanning to the exits' outer edges, about ±17 degrees, about 147 studs, fins carried over, the rig's columns free
  inside), waiting on s4's centres.
- **s3** (agent id `a00a0c8adb6e42d6d`; no place; file main dfc5f563): production and the show data, 9,986 parts on
  `seoul`; SeoulManifest (in b1-41-int), the hanmadang Kit.ShowVenues entry (seoul-s3-kit fb548592, landing with
  b1's set), SeoulLookData (seoul-s3-looks 2ebb8df8, with b4 for final review), the sound (seoul-s3-lua 58d36c6a;
  reaches `seoul` after b3's Kit.Sound.Placed is on main). It has sent s4 the rig envelopes for answer 90. Waiting
  on: s1's SeoulShow API on `seoul` (to drop a cast and a copied lookup), s4's 15 v2 tower runs
  ("house.<TowerKey>.<role>.NNN") and s4's collar box.
- **s4** (agent id `a97a801a3a0352ffd`; TestPlace6; file main 0604c9e0): the towers. Iteration 1 is on `seoul`
  (92ed1ed0). Iteration 2 is being built behind a per-tower switch: the parametric loft, frame runs, crowns, sky
  floors, foot rings, the new centres against the drum and `footprints(ctx)`. Its next TestPlace6 candidate merges
  b3's type fix 61e52998 (s4-trial 5a91395b).
- **s5** (name `s5`; no place): the two technical levels (corridors A to D, stage pit and spiral, five lifts, crew and
  show control rooms, stores, dock and truck ramp, plant level). In progress: the integration step (seoul_below.py,
  SeoulPlan.Below.LiftFields, SeoulBelow.luau) and the kit fix-up; then the merge to `seoul` so s1 builds Below in
  TestPlace5, where b3's second Play (the lifts below) runs. Then the re-layout round the v2 towers (podium stairs and
  service lifts into the lobbies, show control under NEEDLE, the dock and ramp clear of NEEDLE's foot).
- **The towers v2 analyst** (agent id `af49b0dd252493983`, general-purpose, read only): its file is
  `docs/detail-notes/seoul/towers-v2-analysis.md`, current to answer 91. The user asked that it be kept current with
  every tower answer ("Make sure you continue to notify the v2 design agent on our discussion").

## Towers iteration 2 (the user's current design focus)

Reference: `docs/detail-notes/seoul/towers-v2-reference.png` (the user's draft image). Answers 69 to 91:
- same heights, about twice as wide;
- GUST a 1.3:1 chamfered box twisting 90 degrees anticlockwise with a stepped top;
- SKY GATE the curved slab, its hollow face toward the stadium, the open frame on the stadium side with a planted
  ledge, and the pod sky floor at the frame's foot (700 m, storey 175);
- NEEDLE near-round with 24 sides, the glass point from its 800 m sky floor with 4 or 5 tiers, two broad bands each
  way and the lit V;
- few bold lit lines (15 show runs) with the unlit members dropped; lit floors stay about a quarter; warm finned foot
  rings; fuller sky-floor bars and lounges;
- the towers stand against the drum (base face at the fins, r 252 studs), lobbies shared with the concourse, the
  rig's column pairs inside the lobbies with the trusses leaving the towers' drum faces, and the exits beside each
  tower opening into its lobby.

**Questions still to put to the user**, from the analyst's file (each with its recommendation there):
1. A planted roof on each foot ring (players can't walk on it).
2. The entrance arch (answer 55) springs from the two framing towers' foot rings, since the galleries are gone.
3. A corridor-sized slot through each tower raft so s5's corridors end under the lobbies.
4. GUST's face diagonals wind the same way as the twist (no crossings).
5. NEEDLE: a bright node at each top crossing, the 800 m band as a lit ring, a lit tip.
6. SKY GATE: a third lit line on the sail's long edge; warm ribs under the beam.
7. GUST's stepped top: in the image the step reads side by side from the boulevard, with the outer half taller.
   Answer 81's "the half toward the boulevard" runs it front to back. A correction to confirm.
8. SKY GATE's flare: the image's crown is about 0.6 of the foot (foot about 306 studs, waist and crown about 190),
   not answer 83's 15% flare on a straight body.
9. NEEDLE's taper: the image is about 0.79 of the foot at half height against the archive's 0.6. Confirm.

Also from the analyst: the trial checks (12, in the file) and an estimate of about 55,500 parts for the three towers.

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

- **The stadium show's drop cues** (b3's analysis, via the main director): StadiumCelestialDance, StadiumLegendaryHardstyle,
  StadiumRave and StadiumUndergroundRave have no detected drop section; a stadium show needs a fallback cue for them
  (or a check of the analysis's drop threshold).
- **Sky bars' switch-on** (answer 31, the food and bars area): tag each bar's tablet places and order points from the
  anchors in SeoulPlan, then add the place's Kit.Food.Menu.PlaceNames words, MenuData's item lists, BarPlaces, one
  Kit.Bars.Places entry per bar (post, pickup, groups) and bartenders in Kit.Npc.Staff.
- SeoulManifest goes into venues.luau's MANIFESTS map before hanmadang goes live.

## Next

1. Relay b3's Play end to s4 (TestPlace6 writes resume); get s1's build 4 report and s3's ladder fix.
2. Put the nine tower questions above to the user in rounds of up to four, record the answers, and send them to s4 and
   the analyst.
3. Keep the builders at their caps (the user: "continue expediting"): s5's Below to `seoul`, then TestPlace5 with the
   whole project; s4's v2 trial in TestPlace6; s2's (d) fix and joints in TestPlace7.
4. Before any merge to main other than docs, tell the main director the branch, sha and paths. At the end the user
   takes one look; then the main director decides on a MOONLIGHT turn.
