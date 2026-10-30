# Prompt 10: preview publish (phase 5p)

Written by the director session (k-bbq-roblox-7a) for the place holder after 5c1: b2. The checklist was drafted by b1 from the repo (read-only) and edited by the director.

````text
This session does phase 5p of docs/ROADMAP.md: get the place ready for its first public release, right after 5c1. Nothing more: no new features, layout or lighting changes.

The user's words (2026-10-29): "Other than that, assume approved and build for deploy", then "I said build for deploy because I want to publish ASAP". The user's answers: 5c1, then publish (rec); **public right away** (against the rec of a private test first); clean up the build leftovers (rec). 5s, 5c2 and later phases ship afterwards as updates.

Read first: docs/BUILDER.md ("Using Roblox Studio"), docs/HANDOFF.md, this brief, docs/detail-notes/5c1.md. Ask the user before every place change (BUILDER.md); my messages relay answers, not approval. Orchestrate: surveys, scans and checks go to subagents (Sonnet for mechanical ones).

## 0. Precondition
- 5c1 is committed and pushed, and the director's 5c1 review has passed (the director tells you). `git status` clean. Studio in Edit mode, instance by placeId 104997607967276.

**Status (2026-10-29): deferred.** The user chose "Skip prep, publish now": the first release is 5c1's place as is, and this brief runs later as an update. b2's read-only survey at ee37e94, before stopping: ServerStorage holds DalbitBuild, DalbitContext, the 7 backups (Building_Phase5b, _5c1Rig, _5c1Furniture, _5c1Waves, _5c1NoWaves, _5c1Corona, _5c1Lasers) and __Rojo_SessionLock; HoldOpen nil on the 3 swing doors; Cue "Music"; StripMotion gone; 0 test attributes and 0 test models; 1 live SpawnLocation (LobbySpawn; the others sit inside the backups); StreamingEnabled on; FallenPartsDestroyHeight −500 (default); the 17 ParticleEmitters are 2 haze-machine nozzles plus the wash's 15; no print or warn in any runtime script. So items 4, 6, 7 and 10 are already met; the update needs items 2, 5, 8, 9 and the checks in §2.

Tags: [B] you do it through Studio MCP (with the user's yes for each place change); [U] only the user can, in Studio or Creator Hub. You give the user the [U] items as one short checklist.

## 1. Leftovers (survey the place first; don't rely on the docs alone)
1. [B] List the children of ServerStorage, Workspace and every other service root that holds our instances, and compare them with the README. Report anything unexpected before deleting it.
2. [B] With the user's yes: delete every ServerStorage building backup (Building_Phase5b, Building_5c1Rig, Building_5c1Furniture, Building_5c1Waves, Building_5c1NoWaves, Building_5c1Corona, and whatever the final 5c1 rebuild kept). The repo and git history can rebuild everything.
3. [B] KEEP ServerStorage.DalbitBuild (SeatResponse requires its Kit at runtime) and DalbitContext. Workspace.README stays (disabled, comment-only).
4. [B] Delete the orphan StripMotion script under ServerStorage.DalbitBuild.Build if it is still there (Rojo never deletes unmapped instances).
5. [B] Disconnect Rojo for the release (stop `rojo serve`; the user presses Disconnect), then delete ServerStorage.__Rojo_SessionLock.
6. [B] Attributes, found by scanning the place, not from the docs:
   - HoldOpen is nil on FlushDoorLeaf, Bookcase_Hwa and Bookcase_Eclipse.
   - The Rig's Cue is "Music".
   - No WashTestRest or any other *Test*/force/debug attribute anywhere.
7. [B] No test models or prototype folders anywhere (the corona level test, wash tests, *_Test, *_Prototype). No debug prints left in client or server scripts.
8. [B] README and mirror match the place after the cleanup (ServerStorage holds DalbitBuild and DalbitContext only; StripMotion gone). Checksums per TOOLING.
9. Gate: the live Workspace.Dalbit.Building count and checksum are unchanged by the cleanup (the value recorded at 5c1's commit), and the DalbitBuild and DalbitContext scripts equal their mirrors.

## 2. Runtime and world
10. [B] Exactly one SpawnLocation (LobbySpawn, the lift lobby); no stray default spawn or baseplate. StreamingEnabled on; the context models Persistent; FallenPartsDestroyHeight at the default.
11. [B] Play run with streaming on: get_console_output after a full start, with no new errors from our scripts. Classify the three known "Asset type does not match" errors for rbxassetid://203785492 with a control run in an empty baseplate; if they appear there too, they are Studio's, not ours.
12. [B] The client scripts survive streaming: the Sound_<zone> models and the club Rig stream out and back in without errors (walk away and back).
13. [B] An avatar walk from LobbySpawn: main floor, portal, east wing, down the stair, the glass bar, communal, the rooms, the bar lounge, ECLIPSE through both doors, UMBRA through both bookcases (the leg lists in SESSION-LOG §18). Each swing door opens and closes; one seat response.
14. [B] RenderCPU at the 5b zone cameras (TOOLING frame-time recipe) and inside the ECLIPSE haze, compared with 5c1's numbers.
15. [B] Studio "Start" with a local server and 2 players: both spawn, the doors replicate, both see the taxis and the club in step. This has never been checked with more than one player.
16. Stop Play; Edit mode.

## 3. The user's publish checklist ([U]; you hand it over as one list, with the answers already given filled in)
17. Save the place (File > Save), then File > Publish to Roblox (the place already has its placeId).
18. Game Settings > Avatar: R15.
19. The maturity and compliance questionnaire (required before public): answer honestly; the content that drives the label is alcohol shown (bottles, the bar, soju and whisky displays), flashing lights in ECLIPSE (capped at 3 flashes/s), and UMBRA's card table.
20. Privacy Public; max players, devices and genre as the user answered (the director relays them); description: 2–3 sentences on a Korean BBQ restaurant 600 m up a Seoul megatall in 2100, with a hidden speakeasy and a club, plus a line about flashing lights in the club.
21. Security: Allow Copying off; HTTP requests off; API services off; third-party teleports and sales off.
22. Icon (512 × 512) and thumbnails (16:9, 1920 × 1080): the director relays the user's picks; [B] take fresh 16:9 captures at set cameras if asked.
23. After publishing: join the live game, check F9 for errors and audio load or permission problems (12 Creator Store tracks), open the MicroProfiler (the first real GPU number with about 195+ shadowed lights), and walk a few zones. If heavy, Kit.Light turns shadows off by class in an update.

The user's answers (2026-10-29, to the director): **max players 30** (against the rec of 20); **PC only first** (rec), with phone and tablet after one test join on a phone; **keep the chips** on UMBRA's card table (against the rec of cards only; the card table is a 5c2 piece, so it matters for the questionnaire once 5c2 ships); **fresh captures** for the icon and thumbnails (rec): after the cleanup, [B] take 1920 × 1080 shots of the hall lantern (icon, cropped square), the north dining, UMBRA, ECLIPSE's final wash, and the skyline from the portal, one at a time, into docs/publish-captures/, and send each to the director.

Known and accepted for this release: the 5d sound defects (club music heard in the outdoor hallway; ECLIPSE's silent south-west corner; music muting when the camera sits against the floor, most noticeable on the club's dance floor), the navmesh limits (NPCs only), README §19's deferred nits.

## 4. Record and report
- Record the cleanup in SESSION-LOG and HANDOFF (and the README, §1.8). Commit your own paths and push.
- Report to "director": the leftovers found and removed, the gates with numbers, the console result, the walk, the frame times, the 2-player result, the user's checklist as handed over, and the commit hash. Then the user publishes, and the director asks the user for publish GO.
````
