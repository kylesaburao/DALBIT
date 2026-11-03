# d2 handoff: the Seoul 2100 director's live state

d2 is a second director (the user started it 2026-11-02), reporting to the main director (peer session
`k-bbq-roblox-5f`, address `uds:/tmp/cc-socks/6994.sock`; reply to the `from=` of its messages). d2 runs the Seoul
2100 project, in-world 한마당 CONVERGENCE: a stadium and three supertall towers east of the city. Brief:
`docs/prompts/42-seoul-2100.md`. Answer 39 is the approved spec; "Builders and the shared interface" is the builders'
contract. The archive is copied to `docs/detail-notes/seoul/archive/`. d2 coordinates and never builds. It asks the
user every design question (AskUserQuestion, recommended option first) and records each answer in brief 42 before
acting on it.

**Last updated:** 2026-11-02, after answers 41 to 62 (brief 42 main 9b841f75).

## Places (d2's only)

| Place | placeId | Studio id | Rojo | Checkout | Builder |
|---|---|---|---|---|---|
| TestPlace5 | 87187194299516 | 0a1a61f2-26f7-40bf-9c1c-1180cac66bc0 | 34877 | ../k-bbq-roblox-testplace5 (detached at seoul-s1 2620bf6c) | s1 |
| TestPlace6 | 108603495422362 | bdf2dd81-b003-48cf-8848-e17c777e0f07 | 34878 | ../k-bbq-roblox-testplace6 (detached at s4-trial 119edae6) | s4 |
| TestPlace7 | 111075347620240 | (find by placeId) | 34879 | ../k-bbq-roblox-testplace7 (detached at seoul-s2 b99dbdf9) | s2 |

The main director serves both and alone moves their checkouts: send it the sha, which must descend from the HEAD
with no deletes or renames. d2 never touches a serve, MOONLIGHT or TestPlace to TestPlace4, and never changes
HttpEnabled. TestPlace5 has no skyline (no Workspace.DalbitContext).

## Builders (d2's subagents, started 2026-11-02; resume each with SendMessage to its name)

- s1 (TestPlace5): the plan core `seoul_plan.py`, the site, the district side (boulevard, edge-row cut, plate cut),
  the `seoul` integration branch, the `seoul` kind in Build5o (the main director said yes), and every TestPlace5
  build.
- s2 (TestPlace7, given 2026-11-02; replaced at 400k tokens, the new s2 is addressed by its agent id, its file
  main 0f1f1a82): the stadium shell (floor, finned drum, concourse, entrances and exits, DJ platform).
- s3 (offline; replaced at 400k tokens, the new s3 is addressed by its agent id, its file main 8fbb1a60): production compounds and pylons, the rig, the fixtures as data, SeoulManifest, the Kit.ShowVenues
  entry (after b1's venue contract merges), the sound zone's points, and the crowd and DJ data for b4.
- s4 (TestPlace6; replaced at 400k tokens, the new s4 is addressed by its agent id, its file main 0604c9e0): the
  three towers; iteration 2 after the draft image is being designed (brief 42 answers 69 onward), megaframes, lobbies, sky floors and bars.
- s5 (offline): the two technical levels and the fitted back-of-house.

Each keeps `docs/builders/sN.md`. They may run up to eight subagents each. Their replacement starts at 400k
subagent_tokens (docs/builders/README.md trial). Branches: `seoul` (pushed at b98dfddd) and `seoul-sN` in
`../k-bbq-roblox-seoul-sN`. State at the last update: s4 reported that it had started (surveys, waiting for s1's
core sha); the others had not reported yet.

## Rules from the main director

- Tell the main director the branch, sha and paths before any merge to main. `studio/context` merges only at a
  MOONLIGHT turn it releases (a moonlight-writer). No deletes or renames of mapped files, no `default.project.json`
  change. Kit.luau changes go in their own section; rebase before each merge.
- The part cap is about 500,000 (MOONLIGHT 196,893). The builder replacement trigger stays at 400k tokens.
- The stadium is a second show venue: the venue contract is v1.1 (`docs/detail-notes/show-control/venues.md`,
  branch b1-venue d1baba5c): Kit.ShowVenues, RaveBuses.of(id), VenueNames ShowVenue and ShowRig. Never copy ECLIPSE's
  scripts.

## Asks out to the main director's builders (routed, awaiting results)

- b3:
  - FALL_Z to about -2085 (it gates play on the lower technical level);
  - three lift banks (it sends what a bank needs, for s4);
  - the stadium sound zone. The tracks are settled: 25 (b3's 18 plus 7 alternates; brief 42 answer 40), which b3 is
    registering;
  - per-venue STAFF rows: ECLIPSE and stadium music, crowd AUTO/OFF/LOW/NIGHT/FULL. The restaurant's CROWD row
    stays.
- b4: the crowd and DJ fields for s3's venue data (7 DJs, the headliner moving round the deck; 60/90/120 dancers).
  b4's Play run passed (the per-venue beat consumers work); it is surveying ClubLife's venue data. b3 and b4 agree in
  principle on one crowd-level attribute per venue (auto/off/low/night/full, unset = auto); b3 confirms the names.

## Since the builders started

- All five have reported. s3 and s5 have implementers running against s1's announced ctx API and a stub; s1's core
  (seoul_plan.py, the shared rows schema and writer) is still with its implementers; s2 and s4 start implementers on
  their unambiguous parts.
- Answers 41 to 62 (the main director's 49 and 50 among them) and d2's settlements are in brief 42.
- Settled with the main director's builders: b1's venues.md v1.2 (heads-only manifest, Plan and Room fields, dormant
  entry); b3 adds hanmadang's dormant Kit.ShowVenues entry on b3-42-reg, which s3 extends; b3 writes the sound zone
  row and binds the three tower banks and five lifts below; b4's Spots shape; s3 writes studio/club/SeoulLookData.luau
  for b4's review. All of it lands with brief 41's set, after the user's look round.
- Out to the main director (s4's asks): CityLights over Workspace.DalbitSeoul.Towers; DalbitSeoul in Kit.Seats.Roots;
  SkyBar keys in Kit.Food.Menu.Places. Owed through d2: s5's per-lift fields and s4's per-tower door counts for b3.

## Open items for later briefs

- **The stadium show's drop cues** (b3's analysis, via the main director): StadiumCelestialDance, StadiumLegendaryHardstyle,
  StadiumRave and StadiumUndergroundRave have no detected drop section; a stadium show needs a fallback cue for them
  (or a check of the analysis's drop threshold). b3-42-reg is final at 6b26cb94 with the 24 tracks, landing with b1's
  set.

- **Sky bars' switch-on** (answer 31, the food and bars area): tag each bar's tablet places and order points from the
  anchors in SeoulPlan, then add the place's Kit.Food.Menu.PlaceNames words, MenuData's item lists, BarPlaces, one
  Kit.Bars.Places entry per bar (post, pickup, groups) and bartenders in Kit.Npc.Staff.

## Next

Relay each builder's report and route its cross-builder needs. Pass b3's lift-bank fields to s4 and b4's fields to
s3. Ask the main director to move TestPlace5 or TestPlace6 to a `seoul` sha when s1 or s4 asks. At the end, the user
takes one look in TestPlace5; then the main director decides on a MOONLIGHT turn.
