# b2: the portable show core and the music logging (brief 41), plus every unqueued area

b2's durable state (docs/builders/README.md). Started 2026-11-02 for brief 41. Last session's state (MOON and the
profile, rate limits, player, sound, club, lifts, sky, streets, display, gates, build and context) and its open items
are in `docs/builders/history/b2-history-moon.md`.

## The area (this session)
- **The portable show core**: `studio/club/client/Show/` (ReplicatedStorage.DalbitClub.Show), pure `--!strict` Luau,
  no Roblox API, no Kit, no ECLIPSE names; offline tests in `studio/club/tests/show/`. Brief 41 items 1 to 7 and 15
  (every head scene, ScenePlan's rule). b2 owns the head scenes, `ScenePlan`/`SceneRules`, and the shared types
  `ShowTypes` and `ShowNames` (b1, b3 and b4 ask b2 for type changes). b3 owns the room generators' new `Show/`
  modules (`Room*`, `Lasers`, `ArchFields`, `Atmosphere`, `FlashGuard` and so on; brief 41 item 19).
- **The music logging**: `docs/detail-notes/eclipse-cues/tools/` (band logging, item 8) and the track-analysis
  generator under `docs/detail-notes/show-control/tools/`, writing `Show/TrackData.luau` (item 9), and the one
  song-registration path (item 17: `register_songs.py`, `docs/ops/adding-music.md`). b3 is generalising it to every venue
  zone (brief 42) under b2's conditions (Kit.ShowVenues the one source, ECLIPSE byte-identical); b2 reviews it.
- **Every other area, nothing queued**: food, NPCs, player, lifts, sky, streets, display, build and context, gates.
- Peers: b1 (TestPlace, 34874) owns the ECLIPSE adapter (`Eclipse*`, `RaveRig*`, `RaveShow`, the Kit values in
  `Kit.ClubLife.Show`), the venue contract (item 21) and the look round (item 16); b3 (offline) the room generators;
  b4 (offline) the beat consumers (shake, DJs, dancers, NPCs).
- Test place: TestPlace2 (placeId 72231162201649, Rojo 34873). Its checkout `../k-bbq-roblox-testplace2` is moved only
  by the director.

## Worktrees and branches
- `../k-bbq-roblox-b2-41-show`, branch `41-show` (edc29b3b and later): the core's integration branch, merged into
  main with b1's items 12 and 13 after b1's item 13 Play run. Sub-branches merged into it: `41-show-goldens`, `-clock`,
  `-aim`, `-fx`, `-scenes`, `-track`, `-rate`, `-scantest`, `-optA`, `-cues`, and `41-bands` (worktrees
  `../k-bbq-roblox-b2-41-<name>`).
- `../k-bbq-roblox-b2-grip`, branch `b2-grip` (pushed): the held-item grip fix (answer 10), merged to main after its
  two Play runs in TestPlace2.

- `../k-bbq-roblox-b2-41-sc`, branch `41-sc` (pushed, **74b9314e**): item 15's integration branch, held off main until
  the user's look round (the director: MOONLIGHT runs the heads on the core, so the new scenes go live only with item
  16's yes, together with b1's integration branch, which already merges 41-sc). Sub-branches merged into it:
  `41-sc-frame`, `-hold`, `-tide`, `-march`, `-crown`, `-plan`, `-trans`, `-onsets`, `-extras`, `-expose`, `-kitdoc`,
  `-reach` (worktrees `../k-bbq-roblox-b2-41-sc-<name>`), all done. Full suite and gate green on a359fe21 (256 passed);
  new files recorded at 0 by downward `--rebaseline` (f3b8cc06, 65cf1690); show suites 38/38 after.
- `../k-bbq-roblox-b1-41-fits`, branch `b1-41-fits` (8e74b9cf): b1's Kit-values task done by b2 (answer 25), handed
  back; b1 merged it into b1-41-int and owns `Kit.ClubLife.Show` and `EclipseShow.config` again.
- `../k-bbq-roblox-b2-42-regdocs`, branch `b2-42-regdocs` (49aded99): doc edits for b3's venue-wide registration path,
  for b3 to merge into b3-42-reg.
- `../k-bbq-roblox-b2-41-reg`, branch `41-reg`: item 17, on main at 31532378.

## Done (brief 41, b2's items 1 to 9 and the follow-ups)
- The portable core in `studio/club/client/Show/` (ShowTypes, ShowNames, BeatMap, Transport, EventCursor,
  KeyedRandom, Vec, Aim, Motion, Assignment, Mirror, Manifest, Patterns, Compositor, Comfort, Energy, PathRate,
  BaselineScan, Orbit, Hammer, ScenePlan, ShowCore, TrackData, TrackCodec, TrackCues); 18 offline suites in
  `studio/club/tests/show/`; every Show file at 0 in the code-quality baseline. Goldens from the archive's Python
  (`docs/detail-notes/show-control/tools/goldens.py`).
- Contract choices settled with b1: Mat3 row-major in CFrame order; mount-local neutral -Z, pan toward +X, tilt up;
  ECLIPSE mounts are the plan yaw, tilt [-pi/2, -5 deg], pan [-3pi, 3pi], limits the moment caps with
  BaselineScan.speedScale 1/3 (intent speed is a share of the manifest's caps); BASELINE's light from the adapter's
  BaselineSource and its aim from BaselineScan (today's Lissajous over the pit in song time, answer 7) with
  option A (limitSpread nil = no lowering; ClubRig's caps limit near-nadir swings as today); the score covers the whole
  track (a BASELINE lead cue); Energy reads the analysis' energy curve, else Section.energy.
- Answer 9: TrackCues.fromAnalysis gives {t, kind, peak} (structurally ClubCues.Cue; ShowNames.CueKind checked
  against ClubCues.KIND by a test): drops with peaks, breaks at the first non-drop section after a drop run, builds,
  rare bursts. b1 passes CueParams from Kit.ClubLife.Show.
- Item 8: the band logger (`docs/detail-notes/eclipse-cues/tools/`), three tracks at a time with a serial retrying
  relay (the user's rules in `docs/ops/adding-music.md`); clean logs in `docs/detail-notes/eclipse-cues/bands/`.
- Item 9: `docs/detail-notes/show-control/tools/track_analysis.py` writes `Show/TrackData.luau` from those logs; its
  differences from the cue maps and Kit.ClubLife.Tempo went to the director (all tempos within 0.1 BPM except
  AcidWasteland, 137.52 against 138.90).
- Answer 10, the held-item grip: ToolGrip.seat owns where an item sits: at the hand's RightGripAttachment
  (LeftGripAttachment and the left hand when LEFT-HANDED), Kit's gap ahead, no box push; today's seat only with no
  attachment. hold, holdFood and the NPC coupe pivot from the fist. Play in TestPlace2 on the user's custom avatar:
  bottle 0.12, glass 0.07, chopsticks' foot 0.01 studs from the grip, left hand 0.12.

## Done this session (brief 41 items 15 and 17; answers 11, 12, 13, 17, 23 and 24)
- Item 17 (main 31532378): the logger defaults to listed ECLIPSE songs without TrackData, three at a time with retries
  and per-track re-logs; `register_songs.py` runs recv.py and `track_analysis.py`; TrackData byte-identical; Kit's tempo
  optional, `BeatMap.meanBpm` the one fallback formula (b1 and b4 carry it in their readers); trackdata.luau checks
  every ECLIPSE key from live Kit; adding-music.md the short path with the HTTP rule (the logger playtest may toggle
  HttpEnabled in TestPlace2, off before its report).
- Item 15 (41-sc): the scene framework (SceneSpec, PatternFamily/SceneTypes, the Scenes registry, Envelopes,
  Groupings with explicit fallbacks and answer 17's active share for REST, NOCTURNE and VOID only, ShowCompile, CueFrame,
  lazy `evaluateForced`); every pattern family (hold, drifting_arcs, tidal, pendulum, mechanical_march with its moves
  capped dark, hold_fan for HAMMER, FRACTURE and IGNITION as a fan, converging_spiral, breathing_crown, radial_crown,
  orbit for ORBIT and COUNTERPOINT); ScenePlan's rule (`SceneRules`: answer 12's sets, IGNITION on each drop run's first
  phrase, SUPERNOVA then AFTERGLOW, FINALE on the last phrase with a short tail joined, drop energies rescaled per track,
  breaks from TrackCues, no back-to-back repeat, downgrades in `ShowScore.notes`); the transitions (eight entry and exit
  words, `transitionBeats`, downgrade chain, a light-ceiling `cap` hook); `HeadOnsets` for b3's flash guard;
  `Patterns.mixedNoise` (the reference's smoothNoise barely moves between knots); `Motion.scaledLimits`. No module-level
  mutable state (answer 23). Every new file at 0 in the gate.

## Next: the ClubRig build turn (after the user's look-round yes)
**Done (2026-11-03): the ClubRig turn is live** from main b954bcd0 (b1-41-full 53a9b038). The trial diff was empty, the rows equal building.sums
(55740 / 198340303, no sums commit), and the Rig has ShowVenue=eclipse and the ShowRig tag. FallenPartsDestroyHeight is -2085 (FALL_Z, Build5o.settings).
Locks and joints pass, and the backup is deleted. The context root still has main's unbuilt SkyCeiling F13-04 for the next context turn.
**Ready (2026-11-03):** `docs/detail-notes/show-control/clubrig-buildturn-draft.md` is now the ready-to-run request, assuming
main cabe4e5c, base b6f4d2de and b1-41-full 73b72103; FALL_Z (49d853f6) rides the turn with a Build5o.settings step (the
director). At the final sha, run its four refresh commands; the notes below are the draft's history.
The director's next job for b2: prepare the request for b1's ClubRig MOONLIGHT build turn (a `moonlight-writer` turn
the director releases). The draft is `docs/detail-notes/show-control/clubrig-buildturn-draft.md` (a copy of the
scratchpad's `buildturn.md`, written read-only by a helper on 2026-11-02). It holds:
- (a) the expected diff: every commit in `git log b6f4d2de..origin/main -- studio/build studio/context` (b6f4d2de the
  last live build), other builders' included; at the time main changed only Kit.luau and the SkyCeiling files there;
- (b) b1's own build changes: `Build/ClubRig.client.luau` as a facade over the `ClubRig*` parts (which live in
  `studio/club/client`, mapped to ReplicatedStorage.DalbitClub, not under the Rig), the headDown and room-field hook,
  Kit values; and from b1-41-runner: Build `init.luau`'s clubRig sets the rig attribute `RN.Venue` ("ShowVenue",
  `Kit.ShowVenues.eclipse.Id`) and the tag `RN.Tag` ("ShowRig"), `RN.Cue`/`RN.CueDefault` for literals, and
  `BuildNames.Rig.Venue`/`Rig.Tag`. b1-41-runner was behind int: merge it, never take its tree (its two-dot "D"
  entries for venuenames.luau and VenueCrowdRules.luau are artefacts of an old base);
- (c) built outputs: `Snapshot.lineOf` records only BasePart, Light and audio lines (no scripts, attributes, tags or
  hierarchy), so building.sums and context.sums are expected unchanged for b1's items; the rig's `ShowVenue`
  attribute and `ShowRig` tag need a **hand check** in the built Rig after the swap;
- (d) the gates: sibling Building_Kit build, `S.diff` trial, swap, `S.rows` against building.sums and context rows, the
  locks gate, offline `joints_mock_test.py` (docs/ops/gates.md, build.md), and the Sound-rebuild caveat.
At the turn, **re-derive (a) and (b) from the final candidate against main's head** (both will have moved: list every
studio/build and studio/context commit since b6f4d2de, the user's rule), recheck (c) for any new Build change, and run
`git diff --name-status --diff-filter=DR` on the candidate (a delete or rename under a Rojo path needs the director's
serve plan). Other ready files in the session scratchpad: `lookround.md` (b1's), `playchecklist.md` (a TestPlace Play
checklist: items 2 and 6 need b1-41-runner and b1-41-nodata in the synced commit; force line
`game.Players.LocalPlayer:SetAttribute("ShowScene","hammer")`, lower-case ids only).

## b1-41-cand review (b2, read-only, 2026-11-02)
Run the look round on b1-41-cand 1728bcfd or later (816c935c left the room on the plan under a forced scene). Open High,
fixed by cand's implementer: the beat-flash flag can stick after a Rave/Event to Club drop while a room scene holds the
lasers (RaveRigSession.luau:527 and :206-217). Lows: lower-case ShowScene ids; Kit's ForceScene comment names the
wrong reader; clear Workspace.ShowNoData before the look round.

## Peers (2026-11-02)
New b1 a389c446c53e42e2f (adapter, integration branch b1-41-cand / b1-41-full, the build turn); b3 aaaeeb973843f1ab7
(room generators, b3-42-reg: hand cue maps and tempos ECLIPSE-only, the director's call); b4 ae630e7efd9202697.

## Open items
- 41-sc to main only with b1's integration branch after the user's yes (item 16).
- CONVERGENCE runs Downgraded at about 0.71 turn speed on ECLIPSE's caps (heads near the closing ring).
- BaselineScan's `reach` (41-sc 74b9314e) caps VIP targets too, where ClubRig skips them (no change on ECLIPSE).
- `studio/club/tests/show/baselinegolden.luau` is about 780 lines: split it the next time it is touched.
- Family shape arrays (DriftingArcs' noise octaves, the march's pose set) stay constants: `extras` holds numbers only.
- `studio/club/tests/show/fixtures/trackkeys.luau` is retired (no reader), left in place; the director puts its delete
  to the user at close-out.
- TrackData: low downbeat margins (four-on-the-floor), TechnoPulse's drift choice borderline, AcidWasteland's tempo is
  its first section's.
- Under option A the exact BASELINE path passes today's caps near a head's nadir (2.67x at 15-20 deg, under 1x past
  50 deg); ClubRig's caps absorb it. Under reduce motion the core lowers spread by calmShare (moot at Normal).
- Grip: the transient hand-held copy (hold/holdFood before it becomes a Tool) wasn't measured in Play; the steel
  water bottle (the one lasting hand-held copy) wasn't in the test place. Bars' coupe fallback doesn't warn.
  LEFT-HANDED sip and bite animations may still move the right arm (one-sided animations).
- Last session's open items: `docs/builders/history/b2-history-moon.md` "Open items".
