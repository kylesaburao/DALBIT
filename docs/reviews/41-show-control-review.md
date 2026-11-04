# Brief 41 (ECLIPSE show control): phase review

Reviewer: the director's independent `reviewer` subagent, 2026-11-03. Read-only. I reviewed the code, not anyone's
conclusions.

- **Scope:** main at b954bcd0, the merge of b1-41-full 53a9b038, diffed against its first parent 2237bc3d. That is
  303 files, 663,502 insertions and 3,719 deletions. Most of the size is band CSVs, generated TrackData and
  SeoulShowPlan.
- **Spec:** `docs/prompts/41-show-control.md`, answers 1 to 26 and items 1 to 21, plus `venues.md` (v1.2.1).
- **Rules:** `docs/ops/rules.md` "Code quality".

## Verdict

**Not a clean pass.** The code is good on quality, the gates are clean and the offline suites pass (counts below).
But two of item 20's families are not live. The ROADMAP row's claim, "every ECLIPSE effect through the new show
core", overstates what landed.

1. **High:** the strobes, wash, LED walls, north glass lines, door leak and VIP inlay have no runtime writer.
2. **Medium:** Haze and Blasts ship off, and the Kit comments that justify it are no longer true.
3. **Low:** brief 42's stadium registrations rode the merge and leave live residue in MOONLIGHT. That residue is a
   dead STADIUM row in the STAFF panel and three warnings per server.
4. **Low:** ClubBlastsWire and ClubShake are bound to ECLIPSE (`VenueNames.Default`). A second venue would need copied
   scripts to get blasts or the shake (answer 23).
5. **Low:** dead and transitional paths still run live: `Show.Shadow = true` and RaveRig's untagged-rig Building scan.
6. **Low:** under a forced scene (`ShowScene`), the room's flash plan leaves out the heads' onsets.

## Findings

### 1. High: item 20's ClubRig bus families have a reader and no writer

- **The spec:** item 20 says "the strobes, wash, pars, LED walls, glass lines, door leak, VIP inlay and corona lights
  through ClubRig's bus hook". Answer 16 says each migrated effect follows each scene's catalogue row "at once".
- **What landed:** only the reader half. `studio/club/client/RaveBuses.luau:35-38` declares the fields:

  ```
  strobe: boolean?, -- nil: ClubRig uses its own
  wash: Wash?, -- nil: ClubRig uses its own
  led: { [string]: { number } }?, -- nil: ClubRig uses its own
  vip: { number }?, -- nil: ClubRig uses its own
  ```

- **Readers:** ClubRig reads these fields at `ClubRigLook.luau:77` (`room.strobe`), `ClubRigLed.luau:49,68,82`
  (`room.led`) and `ClubRigHook.luau:86` (`room.vip`).
- **Writers:** none at runtime.
  - I grepped every writer-side module for any assignment to `strobe`, `wash`, `led`, `vip` or `bus[`: RaveRigSession,
    RaveRigRoom, RaveRigLoop, RaveRigLasers, RaveRigCones, RaveShow, RaveRig.client, VenueStep and VenueShow. None
    exists.
  - The only assignments in the repo are in `studio/club/tests/rave.luau:3321-3324` and `:3404-3406`, scripted-bus
    tests.
  - `Show/RoomShow.luau:426,440-441` computes `out.strobe` and `out.wash`, but nothing copies them onto the bus.
- **What does reach the core:**
  - the pars, through the heads' cone levels (`RaveRigCones.luau:235`);
  - the corona lights, through Loop.
- **Failure scenario:** a HAMMER, BLOOM or SUPERNOVA phrase plays in ECLIPSE. The lasers and halo follow the scene's
  row. The strobes, wash colour, LED walls, glass lines, door leak and VIP tiles keep running today's phrase logic,
  in every scene.
- **No switch either:** item 20 asked for "each family behind its own Kit switch". `Kit.ClubLife.Show.Families`
  (`studio/build/Kit.luau:7850`) has no switch for these families.
- **Direction:** decide with the user whether this half of item 20 is still owed, and correct the ROADMAP 6f row
  either way.

### 2. Medium: Haze and Blasts ship off, and the Kit comments give reasons that are no longer true

`studio/build/Kit.luau:7846-7850`:

```
-- Heads on. Haze: the haze and mist (studio/club/client/RoomHaze.luau), off until the venue session feeds it its
-- RoomShow (with it on and no room show, the drop's own puffs stand down while the live ClubRig ignores the field).
-- Blasts: the CO2 jets and confetti (studio/club/client/RoomBlasts.luau, wired by ClubBlastsWire), off until the
-- room's event generator, scene source and flash guard are wired in, since with none the wire runs today's peaks
Families = table.freeze({ Lasers = true, Loop = true, Haze = false, Blasts = false }),
```

Both conditions are now met:
- **Haze:** the venue session feeds RoomHaze its frame.
  - `RaveRigSession.luau:184-193` builds RoomHaze, and `:526-531` fills it each frame through `VenueStep.haze`.
  - The live ClubRig reads the field (`ClubRigHaze.luau:55`, `room.haze`). The MOONLIGHT rig's ClubRig script ends
    at line 169 as on main; I read lines 150 to 169 in Studio.
- **Blasts:** the wire takes the session's `blastsSource()` (`ClubBlastsWire.client.luau:65-72`). Its own header
  (`:12-13`) says that source carries "the session's compiled rooms' events, its heads' scenes and the room flash
  guard".

I found no recorded user decision to ship either family off. I searched DECISIONS.md, the director handoff, ROADMAP
and the brief.

- **Failure scenario:** in every scene, the haze, mist, CO2 jets and confetti show today's look. That goes against
  answer 16 ("no step that copies today's look"). A later reader of Kit will believe the families can't be turned on
  yet.
- **Direction:** the user decides whether the two switches go on. Either way, the comment should state the actual
  reason.

### 3. Low: brief 42's stadium registrations rode the merge and aren't quiet in MOONLIGHT

The merge brought in b3-42-reg, b4-42-venue and seoul-s3-kit:
- the `Hanmadang` sound zone;
- `Kit.Sound.Placed.Hanmadang`;
- `Kit.Sound.Staff.zones` gaining `"Hanmadang"` (`Kit.luau:1111`; three zones at 2237bc3d);
- `Kit.Sound.Party.Hanmadang`;
- the `hanmadang` venue's `Crowd` and `Djs`.

MOONLIGHT has no stadium. I searched it in Studio and found only the ModuleScripts SeoulManifest, SeoulShowPlan and
SeoulLookData. That leaves this residue on every live server:
- **Boot warning 1:** `VenueStage.start(hanmadang)` warns once at boot ("can't make a venue ... has no Names").
  - The chain: `ClubLifeVenues.luau:103-106` starts the entry because it carries `Crowd`. `ClubLifeVenue.luau:92-95`
    then rejects it because it has no `Names`, and `VenueStage.luau:408-410` warns.
  - venues.md's dormant-venue section promises a warning from the client runner only.
- **Boot warning 2:** `PlacedZones.watch` (`studio/sound/PlacedZones.luau:84-89`) warns 60 s after start
  (`Kit.Sound.PlacedWait`): "Hanmadang: no placed music player has appeared yet; still looking". It keeps a
  CollectionService connection for the server's life.
- **Dead STAFF row:** the STAFF panel's MUSIC section builds a row for every `MusicZones` entry
  (`studio/sky/client/PanelMusic.luau:79-90`). The stadium's row reads `List_Hanmadang`, which is never published,
  so staff see an empty STADIUM section. A `/music stadium skip` warns through `Playlists.zoneFor` (`:147-151`).
- **Event warning:** an event turning on takes every `Kit.Sound.Party` zone (`studio/sky/StaffRules.luau:265-268`).
  `enforce` then calls `setList("Hanmadang", ...)`, which warns once ("setList skipped: no playlist started").
  - That happens whether a staff member starts the event or an event night starts it automatically.
  - In a place that does have the stadium, the house event also replaces the stadium's list. The Playlists header
    (`Playlists.luau:33-35`) says the house event never reaches a placed zone.
- **Nothing breaks:** ECLIPSE runs unaffected. b1.md's "warns once and stays idle" holds for the crowd.
- **Direction:** the director's handoff acknowledges FALL_Z riding the turn, but not these. Record them as brief 42's
  open items, or gate the stadium's registrations on the place having a stadium.

### 4. Low: blasts and shake are ECLIPSE-only scripts (answer 23, "no copied scripts")

- **The binding:**
  - `ClubBlastsWire.client.luau:54` reads `Kit.ClubLife.Show`, and `:77` reads
    `VenueShows.of(VenueNames.Default)`.
  - `ClubShake.client.luau:205` reads `ClubBeatPlace.source(VenueNames.Default)`.
- **Contract gap:** venues.md section 4 makes every per-venue part a rig-session part. The blasts and the shake sit
  outside the session, and venues.md doesn't list them.
- **Failure scenario:** a second venue that turns `Blasts` or `Beat.Shake` on gets nothing, unless someone copies
  these scripts per venue.
- **Direction:** add them to venues.md's v1.3 list, or make them per-venue consumers.

### 5. Low: dead and transitional paths still run live

- **Shadow:** `Kit.luau:7814` sets `Shadow = true`, but `EclipseShadow.client.luau:31` returns at once while
  `Heads` is on. The setting is dead configuration.
- **Building scan:** RaveRig's untagged-rig path (`RaveRig.client.luau:203-232`) is only needed "until the build turn
  tags the ECLIPSE rig". The build turn is done.
  - `Build/init.luau:3656-3657` sets `ShowVenue` and adds the tag, and the live Rig carries `ShowVenue = "eclipse"`.
  - The path still walks `GetDescendants()` of the whole Building once on every client, then runs `ClubFixtures.rigOf`
    on every streamed-in descendant.
- **Direction:** retire both by stopping their use, not by deleting files.

### 6. Low: a forced scene's room flash plan leaves out the heads' onsets

- **The code:** `VenueTrack.luau:32-33` says a forced room's flash plan is "the guard's for that score (lasers,
  architecture and events; no heads' onsets, as the heads under a forced scene are never gated)". The heads still
  pass the comfort filter (`ShowCore.luau:215-232` evaluates with `comfort`).
- **The gap:** answer 20's room-wide `FlashMaxRate` budget doesn't count the heads while `ShowScene` is set.
- **Failure scenario:** under a forced HAMMER, the heads and a flashing laser look (fan or lattice) can together pass
  3 flashes a second.
- **Reach:** only the look-round hook sets this (a LocalPlayer attribute from the command bar), and only for that
  player.
- **Direction:** note it beside ForceScene in Kit, or feed the heads' forced onsets to the guard (b1's open item
  already names the ShowCore API this needs).

## The checks asked for

### (a) The numbered items

| Item | Status | Evidence |
|---|---|---|
| 1-4 Contracts, clock, KeyedRandom, geometry and motion | Met | `Show/` modules; suites types, clock, hash (golden vectors), aim, motion, manifest |
| 5 Patterns, the first three scenes, per-phrase binding | Met | patterns, mirror, scenes, planner, showcore |
| 6 Compositor and comfort | Met | compositor, comfort; HardMax 1, CalmShare |
| 7 Golden tests against the Python oracle | Met | fixtures in `tests/show/fixtures` |
| 8-9 Band logging, track analysis | Met | Stadium and ECLIPSE band CSVs, `track_analysis.py`, generated `Show/TrackData.luau` |
| 10 Characterise today's rig | Met | `docs/detail-notes/show-control/eclipse.md`, `eclipse-room.md` |
| 11 Manifest | Met | eclipse_manifest |
| 12 Shadow run | Met, now dead config | finding 5 |
| 13 Heads through the bus | Met | `Show.Heads = true` (`Kit.luau:7818`); RaveRig is the bus's only writer |
| 14, 16 Every scene; ForceScene | Met | `ForceScene = "ShowScene"`; look round approved (answer 26) |
| 15 The thirteen head scenes | Met | family suites: hold, holdfan, driftingarcs, tidal, pendulum, march, spiral, crowns, envelopes, groupings, transitions, scenerules |
| 17 One registration path | Met | `register_songs.py`, `docs/ops/adding-music.md`, venuekeys, venuelists, trackdata |
| 18 Fallbacks | Met | eclipse_nodata, CueMaps/TrackCues |
| 19 The room generators | Met offline | lasers, archfields, atmosphere, roomevents, semantic, flashguard, roomshow |
| 20 The ECLIPSE wiring | **Partial** | Live: lasers and loop. Shipped off: haze and blasts (finding 2). No writer: strobes, wash, LED walls, glass lines, door leak, VIP inlay (finding 1). Live: LIGHTS Off and Strobe as leases (`RaveLevel.luau:21-30`); Hold and Scan have no writer anywhere, so nothing staff can trigger is lost. Live: shake, DJs, dancers and NPCs on the shared beat (`ShowBeat` all true) |
| 21 One venue runner | Met for ECLIPSE | VenueRigs, RaveRigSession, RaveBuses; venues, venue_wire, venuerun, venuecrowd, venuedjs; blasts and shake ECLIPSE-bound (finding 4) |

### (b) Code quality

- **`--!strict`:** every new non-test Luau file in the diff starts with it (I checked each file).
- **Baseline diff:** only downward moves. ClubRig.client went from 77 literals, 6 analyze and 31 selene warnings to 0.
  Build/init lost 1 literal, and Kit lost 1 StyLua hunk. Every new entry is at 0 on every count, with 0 `:: any`. No
  count rose.
- **Show/ core:** no Roblox API, no Kit and no ECLIPSE names. The only `eclipse` strings are the catalogue's
  architecture field name.
- **New colours:** no Color3 literal was added anywhere in the diff.
- **Middle dot:** no "·" in added code.
- **File sizes:** no new hand-written file is near 1,000 lines. The largest are EclipseShow at 777, DjPlan at 734
  (changed) and Transitions at 621. The large files are generated (TrackData, SeoulShowPlan) or Kit.
- **Not findings:**
  - `while wait() do` at `ClubLifeExtras.luau:63` is a parameter named `wait`, not the deprecated global.
  - The two `a and b or c` hits are safe.
  - `VenueStage.luau:46` types the NPC record loosely (`{ [string]: any }`), as ClubLifeState does.

### (c) The venue contract (venues.md 1.2.1)

- **Section 1:** `Kit.ShowVenues` has the documented shape. ECLIPSE's `Show`, `Rave` and `Beat` are the same tables
  as `Kit.ClubLife.Show`, `.Rave` and `.ShowBeat` (`Kit.luau:8269-8279`).
- **Section 2:** the Rig carries `ShowVenue` and the `ShowRig` tag, from Build (`init.luau:3656-3657`). In
  MOONLIGHT's Studio, the Rig's attribute `ShowVenue = "eclipse"` is present.
- **Section 3:** found by tag, with removal on untag or leaving the place. Per-rig sessions, cleaned by Scope.
- **Section 4:** `RaveBuses.of(id)` holds one bus per venue. VenueShows is the session registry, and the rig session
  is its one writer.
- **Exception:** finding 4 (blasts and shake).

### (d) The dormant venue (hanmadang)

- **Client:** quiet. `VenueRigs.idle` (`VenueRigs.luau:142-159`) starts no session for a venue with no `Rave` and
  warns once per venue, and only when a hanmadang rig exists. MOONLIGHT has none.
- **Server:** not fully quiet. See finding 3: one VenueStage warning at boot, one PlacedZones warning at 60 s, one
  setList warning on the first event, and a dead STADIUM STAFF row. None of it touches ECLIPSE.

### (e) BASELINE against today's look

Answer 7 records that the user accepted "roughly like today", not frame for frame. So I checked BASELINE against the
recorded rules, not for equality:
- `LimitSpread = false` (`Kit.luau:7841`) keeps today's scan spread.
- `Show.Rooms` has no BASELINE row, so the lasers, halo, haze and jets run today's code (answer 19). The Kit comment
  at `:7842-7843` and `ClubBlastsWire.client.luau:7-11` say so.
- RaveRigRoom's header keeps BASELINE at Club on `Rave_OwnLoop`, ClubRig's fan.
- The suites `club/tests/show/baselinegolden.luau` and `baselinerate.luau` pass (counts below).

### (f) The Haze and Blasts switches as they ship

Both ship false (`Kit.luau:7850`), so in every scene those families run today's code. See finding 2 for why the
recorded reasons no longer hold.

### (g) Live misbehaviour in MOONLIGHT

Nothing I found breaks ECLIPSE. The live residue is findings 3 and 5. Palette and Lighting are unchanged.

## What I verified myself

- **Offline suites:** `python3 studio/gates/run_suites.py`, run in my scratch worktree at b954bcd0
  (`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/e43cb921-125c-4226-a651-758a82075032/scratchpad/wt`),
  in the background with a log. Result: `DONE 300 passed, 1 failed`.
  - `gates/tests/code_quality_test.py` passed (ALL PASS), and so did `code_quality_crash_test.py` (14/0).
  - `show/baselinegolden.luau` passed 10/0, `show/baselinerate.luau` 13/0 and `show/rave_show.luau` 13/0.
  - The one failure is `club/tests/rave.sh`, which hit the runner's 1800 s timeout. It is not an assertion failure.
    A second `rave.luau` process (not mine) ran on the machine at the same time. b1.md records the same timeout on
    the full branch's run, so rave.sh's result on b954bcd0 is unverified by me.
- **Plan render:** `python3 plans/render_plan.py <scratch>.svg`. Both checks pass, walkability is main 151/0
  unreachable and lower 183/0, and `cmp` against `plans/sky-junction-c3.svg` is identical.
- **Plan export:** `python3 plans/export_luau.py <scratch>.luau`, 570 constants and 334 targets. `cmp` against
  `studio/build/Plan.luau` is identical.
- **Context plan:** `python3 studio/context/context_plan.py <scratch>.svg <scratch>.luau`, checks PASS. `cmp` against
  `studio/context/ContextPlan.luau` is identical.
- **Track analysis (item 17, byte-identical output):** `python3 -I
  docs/detail-notes/show-control/tools/track_analysis.py docs/detail-notes/eclipse-cues/bands`, run in the scratch
  worktree, wrote `Show/TrackData.luau` (254,547 bytes, 34 tracks). `git status` was clean afterwards, so the output
  is byte-identical to main's.
- **Baseline:** `git diff 2237bc3d b954bcd0 -- studio/gates/code_quality_baseline.json` shows only downward moves and
  new entries at 0.
- **MOONLIGHT reads, in Edit and outside Play:**
  - the Rig's attributes (`Cue = "Music"`, `ShowVenue = "eclipse"`);
  - the live ClubRig script's tail, lines 150 to 169, which match main's 169-line file;
  - no stadium instances in the place.

## What I couldn't check, and why

- **Snapshot rows, the locks gate and the joints gate:** these need `execute_luau`, which this review may not run.
  The writer reports the trial diff as empty, the rows as equal to `building.sums`, and locks and joints as PASS. I
  haven't reproduced those claims.
- **The live `ShowRig` tag:** `inspect_instance` doesn't list CollectionService tags. Build adds the tag
  (`init.luau:3657`).
- **Play behaviour:** the look of each scene, the haze puff, and the no-data warning in Play. These are outside a
  read-only review. b1.md records the 8-item Play as PASS, and answer 26 approved the look round.
- **rave.sh on b954bcd0:** it timed out under contention (above). b1.md reports 94/1 on feccacc6, with the one
  failure a fixture, and that claim stands unreproduced.
- **Golden-vector tolerances against the Python oracle:** I didn't rerun the archive's Python. The Luau golden suites
  are part of the suite run above.
