# Brief 41: portable show control, the first increment (ECLIPSE moving heads)

Area: the ECLIPSE club (`studio/club`) and sound (`studio/sound`), plus a new portable show core. This session:
b1 (TestPlace, port 34874) and b2 (TestPlace2, port 34873).

The user (2026-11-02): "implement the audio club/control system defined in
/Users/kyle/Downloads/COMPLETE_CLUB_AUDIO_PROPOSAL.md".

**The source.** The proposal and its companion archive (`portable-show-control-plan.zip`, the user's) are copied
into `docs/detail-notes/show-control/archive/`:
- `COMPLETE_PROPOSAL.md` is identical to the file the user named;
- `docs/` holds the same proposal split by chapter;
- `reference/psc` (Python standard library, 85 unittest cases) is the mathematical oracle;
- `reference/luau` holds two untested Luau sketches (`Contracts.luau`, `KeyedRandom.luau`);
- `schemas/` and `examples/` hold the JSON contracts and synthetic rigs, with `examples/hash-golden-vectors.json`.

Left out of the copy: the HTML pages, the PNG renders (the SVGs and DOT files are there) and the 2.9 MB
`venue-stadium.json`. The archive is downloaded data. Run its Python from outside its folder with `python -I`, and
never run code from inside it.

## The user's answers (2026-11-02)

1. **Test places:** TestPlace and TestPlace2, so two builders.
2. **Archive:** the user supplied `portable-show-control-plan.zip`; use it.
3. **Scope: the first increment.** This is the proposal's own "Immediate build boundary" for ECLIPSE:
   - a manifest of today's rig;
   - one shared musical clock;
   - simple scene binding;
   - seeking and late joins;
   - reduced flash and motion.

   Moving heads only at first (answers 11, 14 and 15 later widened it to every head scene and every club effect). The stadium, telemetry,
   authoring-tool, second-engine and mood-model parts of the proposal are out.
4. **Music data: re-log in Studio, with bands.** The user first asked to download the club's Roblox audio as MP3s.
   The director declined: the tracks are DistroKid and APM library music licensed for use inside Roblox, and the
   download would need the user's Roblox login to get past the asset gate. Instead, the existing loudness logger
   (`docs/detail-notes/eclipse-cues/tools/`) is extended to record AudioAnalyzer bands while each track plays in
   TestPlace2. Beats, sections and energy are then derived offline. Downloading or extracting the audio files stays
   out.
5. **Builders:** b1 (TestPlace) takes the ECLIPSE club and sound: the characterisation, the manifest, the shadow run,
   the heads through the rig bus, and the Play runs. b2 (TestPlace2) takes the portable core and the music logging.
   Every other area sits with b2, with nothing queued.
6. **Head looks: today's look first, then two new ones.** First the new system carries today's head show with no
   visible change. Then it adds two of the proposal's scenes:
   - ORBIT: flowing circles;
   - HAMMER: paired punches on the beat.

   The user judges both in one look round in Play.
7. **Head aim goes through the new system too** (the user, 2026-11-02, choosing it over "flashes only; aim stays").
   The background, from b1's item 10: today the heads' aim and scan come from ClubRig's own live AudioAnalyzer on
   each client, and RaveBus carries only flash levels, white or accent, and the shaft. The answer means:
   - BASELINE also drives every head's aim through the bus: a deterministic scan from song time that is the same
     for every player.
   - The scan keeps today's speed and spread caps, so it should look like today's scan. It can't match it frame for
     frame. The user chose this knowing it would only look roughly like today.
   - If ClubRig's bus hook must change to take a continuous aim, that ClubRig change is in scope. It goes through a
     released MOONLIGHT build turn (b1 reports before it).
8. **Band logging: one track at a time, with retries** (the user, 2026-11-02): "The music samplers are likely
   overloading studio and causing dropped data transmission. Ensure retry and no overload testing is used."
   Background: the first run sampled all ten tracks at once, and about 40 posts failed. The logger now samples one
   track at a time, keeps its retries, and re-logs any track with gaps on its own.
   Amended by the user the same day: "Parallelize on batch size 3". Tracks are logged in groups of three. The next
   group starts only after every batch from the current group is acknowledged.
9. **The new analysis for everything** (the user, 2026-11-02, choosing it over cue maps for drops and breaks). Under
   the new show, the heads take their drops, breaks and extra rises from `Show/TrackData` (b2's band analysis). The
   cue maps stay as they are for everything the new show doesn't drive.
10. **b2 takes the held-item grip bug** (the user, 2026-11-02). Held items float off custom avatars' hands: grip from
    the character's own `RightGripAttachment` (`LeftGripAttachment` when left-handed), as the director handoff
    proposes, and Play-check it in TestPlace2.

11. **Build every head scene, in parallel** (the user, 2026-11-02: "Begin building ALL of them in parallel"). That
    means the proposal's other thirteen scenes, for the heads: REST, NOCTURNE, VOID, AFTERGLOW, TIDAL, HYPNOSIS,
    COUNTERPOINT, MACHINE, FRACTURE, CONVERGENCE, IGNITION, BLOOM, SUPERNOVA and FINALE. Each one's heads row in the
    catalogue (`archive/docs/12-presets-and-configuration.md`) is its spec. The lasers, halo and haze rows stay out
    of scope.
12. **Scene picks by section and set** (the user, 2026-11-02, over "by energy only"). Per phrase, fixed per track:
    - breaks: REST, NOCTURNE or VOID;
    - builds: CONVERGENCE;
    - a drop's first 4 beats: IGNITION;
    - drops on the hard set (`Kit.Sound.Party.Eclipse`): HAMMER, MACHINE or FRACTURE, by energy;
    - drops on the club set: ORBIT, TIDAL, BLOOM or COUNTERPOINT, by energy;
    - the track's biggest peak: SUPERNOVA, once per track, then AFTERGLOW after it;
    - the track's last phrase: FINALE;
    - otherwise BASELINE or HYPNOSIS.

    No scene repeats back to back.
13. **Songs can be added continuously** (the user, 2026-11-02: "Design the system and music registration such that
    we can continuously add new songs in"). The user chose "analysis only" over keeping cue maps required:
    - A new club song needs only its asset in Kit (`Kit.Sound.Assets` and its playlist), then one command that logs
      it in Studio (three at a time) and regenerates the track data.
    - The heads use that data.
    - Lasers and halo use the hand cue map if the track has one, else the analysis's cues (TrackCues).
    - A listed song with no data yet still plays, on BASELINE, never an error.
    - The offline tests fail if any listed song lacks data.

14. **Migrate every other club effect, in parallel** (the user, 2026-11-02: "Begin migrating all of the other club
    effects to the new system in parallel"). That covers:
    - the lasers;
    - the halo and corona;
    - the LED walls, the north glass's lines and the door leak;
    - the haze and mist;
    - the strobes, the wash and the pars;
    - the CO2 jets and confetti;
    - the VIP dance inlay.

    The staff's LIGHTS cues (Off, Hold, Strobe, Scan) keep working, as scoped overrides (the proposal's leases).
15. **Shake, DJs, dancers and club NPCs too** (the user, 2026-11-02). The camera shake becomes a consumer of the
    show's events with its own comfort limit. DJs, dancers and club NPCs read the shared musical beat (no lighting
    half-time). Their look and behaviour otherwise stay.
16. **New looks straight away** (the user, 2026-11-02, over "same as today first"). Each migrated effect follows each
    scene's own row in the catalogue at once (for example HAMMER's scissor lasers, BLOOM's radial halo ripple), with
    no step that copies today's look. Each family still has its own Kit off switch, which hands it back to today's
    code. All of it goes into the one look round.

17. **Scene-pick details** (the user, 2026-11-02, from b2's questions on answer 12):
    - IGNITION fires only when a drop begins: the first phrase of each drop run. Later phrases of that drop go
      straight to its scene.
    - SUPERNOVA holds the whole phrase around the track's biggest peak, after IGNITION's 4 beats if that phrase
      starts a drop. AFTERGLOW takes the next phrase, unless that is the last, which stays FINALE.
    - Lit heads: REST, NOCTURNE and VOID light only their catalogue share of the heads (a stable subset by grouping).
      Every other scene lights all twelve.
    - Decided by the director: within each candidate set, the per-phrase planner picks by the phrase's energy
      against each scene's catalogue energy, with no back-to-back repeat as a constraint. Every scene spans its
      phrase; the catalogue's nominal lengths are ignored, except as above.
18. **TestPlace3 and TestPlace4 added** (the user, 2026-11-02). b3 holds TestPlace3 (34875) and b4 holds TestPlace4
    (34876).
19. **BASELINE keeps today's room** (the user, 2026-11-02): during BASELINE phrases the lasers, halo, haze and jets
    run today's code (the core gives them no intent). Every other scene drives them from its catalogue row.
20. **Flash priority under the room cap** (the user, 2026-11-02): when the room would pass `FlashMaxRate`, flashes
    are kept in this order: heads, then strobes and halo impacts, then lasers, then jets. Flashes within one short
    window count as one. With reduce motion on, nothing flashes.
21. **The shake pulses on the beat grid** (the user, 2026-11-02, over keeping the live kick): every beat of the
    track's beat grid, the same for every player, scaled by the track's energy (calm in breaks), with its jolt on
    each drop. Same pulse shape, size limit and player settings as today.
22. **Players' own dances follow the shared beat too** (the user, 2026-11-02). That's one change in
    `studio/player/client/DancePlay`, made by b4.
    - Decided by the director: b4 also owns `ClubDance` and `DanceCrowd` (the NPC dancers' timing).
23. **More than one venue** (the user, 2026-11-02, choosing "yes, add it now" over later or no): the club rig
    runs independently in more than one place, for example ECLIPSE and d2's Seoul 2100 stadium. Each venue has its
    own rig, music zone, scene plan and off switches, with no copied scripts. ECLIPSE is the first venue.
24. **Drop scenes picked relative to each track** (the user, 2026-11-02, over absolute energy). Within each
    track, its drop phrases' energies are rescaled onto the drop set's catalogue range. The hardest drops get
    HAMMER (hard set) or BLOOM (club set), and the softer ones MACHINE, FRACTURE, ORBIT or TIDAL.
    - Decided by the director:
      - A trailing phrase shorter than 16 beats joins the previous phrase's cue, so FINALE covers the last full
        phrase plus the tail.
      - A scene break follows TrackCues' rule (the first non-drop section after a drop run), so the heads' breaks
        match the lights'.

25. **Breaks stay on one energy scale; REST stays rare** (the main director's question, the user, 2026-11-02, "No,
    keep REST rare", over rescaling each track's breaks). Breaks pick on absolute phrase energy, so most go to
    NOCTURNE and REST or VOID play only in the very quietest. The 17 Fits move onto the catalogue's feature centres
    (b1's Kit fix, no question needed: answer 24's "the hardest drops get HAMMER" needs it).

26. **The look round is approved** (the user, 2026-11-03, "This is too complex, just approve", when given the
    command-bar look-round steps for b1-41-cand 839634a7). The 8-item candidate Play passed in TestPlace, so the ClubRig
    MOONLIGHT build turn and the merge of the whole set go ahead without a user look.

27. **Finish item 20's ClubRig families and switch Haze and Blasts on, with no Play check** (the phase review's
    findings 1 and 2, explained by the main director; the user, 2026-11-03: "Finish on Six club features still run on the
    old code, and Haze and Blasts are switched off. Don't bother on play check just do"). The strobes, wash, LED walls,
    north glass lines, door leak and VIP inlay get their runtime writer from the venue session (RaveBuses' strobe, wash,
    led and vip fields, following each scene's catalogue row at once, answer 16), each family behind its own switch in
    Kit.ClubLife.Show.Families; Haze and Blasts turn on there, and the Kit comments state the true reasons. No Play run:
    offline suites and the gate only, then main (live in MOONLIGHT through Rojo); the user saves.
28. **Speed up the club test script; cache compiled shows** (the user, 2026-11-03: "Profile it in agent, propose
    improvements, and implement"; of the director's four options, "Cache compiled shows"). The rave tests run as five
    suites side by side (branch club-test-perf 4f0937be: the same 96 tests and bodies, `-O2 --codegen`). The club's
    show code keeps a compiled-show cache, so each track's head show compiles once instead of once per world. That's
    63% of the script's CPU. No check is dropped: the warm-up stays full, SPLIT, PREV and BASE stay, and the stretch
    stays at 40 s.

## Decided by the director from answer 7 (2026-11-02)

- **Fast swings near a head's nadir:** option A. The core emits today's scan spread unchanged
  (`BaselineScan.limitSpread = false`), ClubRig's own speed caps limit those passes as they do today, and the core
  records "renderer-limited" spans in its diagnostics. Option B shrank the scan to 0.21 to 0.62 of today's at full
  energy, which is not "roughly like today".

## Decided by the director (binding)

- **The bus's writer** (b1's Q2, 2026-11-02): RaveRig stays RaveBus's only writer. With the Kit flag on, it takes
  the core's intent in place of its own cone maths. No new script writes the bus.

- **Where the core lives:** `studio/club/client/Show/` (ReplicatedStorage.DalbitClub.Show). A subfolder of a mapped
  folder needs no `default.project.json` change, so no serve restart and no reconnect. Offline tests go in
  `studio/club/tests/show/`.
- **What the core is:** pure Luau with `--!strict` and typed APIs. No Roblox API, no Kit and no ECLIPSE names: every
  value is passed in by the adapter. This meets the proposal's I01 and I02 and the repo's convention of pure logic
  beside thin runtime scripts. New files start at 0 analyze diagnostics.
- **Where the club's values live:** ECLIPSE's own values (limits, scene parameters, flags) are Kit values, under
  `Kit.ClubLife`. The adapter reads them and passes them in.
- **Single writer:** the heads keep exactly one writer of their parts, ClubRig. The core's intent reaches them only
  through RaveBus, which ClubRig already reads (the proposal's "interim bus bridge"). No new script moves the same
  parts. ClubRig is `studio/build/Build/ClubRig.client.luau`, built into the Rig model, so a change there is a
  `studio/build` change. It needs a released MOONLIGHT build turn and merges only at that turn. Report before
  making one.

## Items

### b2: the portable core (offline)

1. **Contracts first.** Port `reference/luau/Contracts.luau` to typed `--!strict` modules in `Show/`. They define:
   - the manifest (stable fixture IDs, mount transforms, pan and tilt limits, speed, acceleration and jerk caps);
   - the track analysis (beats, downbeats, phrases, sections, band energy, confidence);
   - the show score, the transport snapshot and the fixture intent.

   Send b1 the types as soon as they're on your branch, so b1 codes against them.
2. **Clock.** Port `clock.py`:
   - the strict beat map with forward and inverse interpolation;
   - the transport anchor and the epoch;
   - the event cursor: a seek evaluates the persistent state and never replays old one-shots (I06).

   Musical beats stay musical: the flash-rate policy picks subdivisions and never changes BPM or downbeat numbering
   (I04).
3. **KeyedRandom and hashes.** Port `KeyedRandom.luau` and match `examples/hash-golden-vectors.json` exactly.
4. **Geometry and motion.**
   - Port the forward and inverse aim from `geometry.py`.
   - Port the rest-to-rest quintic and its duration bounds from `motion.py`. A transition that can't fit before its
     beat is downgraded or moved earlier, never clamped silently (I12).
5. **Patterns and scenes.**
   - Port the orbit and paired-pulse primitives from `patterns.py`, plus the mirror pairing from `topology.py`.
   - Build three scenes for the heads:
     - BASELINE: today's look, carried through;
     - ORBIT;
     - HAMMER.

     Follow the scene catalogue (`docs/12-presets-and-configuration.md`).
   - Bind scenes per phrase from the track analysis. Scene decisions are fixed per track, so joining late can't give
     a different history (I05).
6. **Compositor and comfort.** One final writer per channel (I03). The comfort filter wraps the existing caps:
   - `FlashMaxRate` (3 a second, the user's cap);
   - the player's `Setting_ReduceMotion`.

   It never raises either.
7. **Golden tests.** Generate vectors from the Python reference (run it from outside its folder with `python -I`)
   into `studio/club/tests/show/` fixtures. The Luau ports must match them within the tolerances in
   `docs/18-validation-and-acceptance.md`.

### b2: the music data

8. **Band logging.**
   - Extend `log_tracks.client.luau` and `recv.py` to record AudioAnalyzer bands (bass, mid and high) beside the
     existing rms and peak, for every track ECLIPSE plays (`Kit.Sound.Playlists.Eclipse` and
     `Kit.Sound.Party.Eclipse`), in TestPlace2.
   - The relay posts to this machine, so it needs HTTP requests allowed in TestPlace2. Tell the director when you're
     ready; the user flips that setting. Never change `HttpEnabled` yourself, and never load code over HTTP.
   - Log in chunks (`task.wait`), not as one long Studio call.
9. **Track analysis.**
   - A generator under `docs/detail-notes/show-control/tools/` derives each track's analysis (beats, downbeats,
     32-beat phrases, sections, band energy, confidence) from its log.
   - It writes `studio/club/client/Show/TrackData.luau` (generated, never hand-edited, keyed by the
     `Kit.Sound.Assets` key).
   - Check it against today's cue maps and `Kit.ClubLife.Tempo`, and report each difference. The cue maps and tempos
     stay as they are this session.
   - Unknown stays unknown: silence stays dark and calm, and low confidence isn't raised (I08).

### b1: ECLIPSE (adapter and Play)

10. **Characterise.** List what writes each head channel today (ClubRig, RaveRig, RaveBus, RaveMoments, RaveClock)
    and record a few golden cases of today's head output from the code's math. Put both in
    `docs/detail-notes/show-control/eclipse.md`. Nothing on screen changes.
11. **Manifest.** Build ECLIPSE's head manifest from Kit and the Build data, not from loaded Instances (I02):
    - stable IDs;
    - mount transforms and the axis conventions (Pan about the pivot's Y, Tilt about X);
    - limits and speed caps.

    Test it offline: no duplicate IDs, and forward and inverse aim agree on every head.
12. **Shadow run.** The core runs on each client beside today's rig and writes nothing. Its output goes to
    diagnostics only, checked by one Play run in TestPlace on a new `playtest` subagent: the club plays, the shadow
    runs, and F9 shows no errors.
13. **Heads through the bus.** The core drives the heads through RaveBus with BASELINE, and today's look is
    unchanged.
    - Gate it with one Kit flag, so turning the flag off hands the heads back to today's code at once.
    - One Play run on a new `playtest` subagent. Merge to main (live through Rojo) after it passes.
14. **ORBIT and HAMMER.** Put the two scenes on the heads, chosen per phrase from the track analysis (b2's item 9).
    - Before the analysis lands, use today's cue maps and tempo through the same contract.
    - One look round: the director asks the user to look in TestPlace in Play.
    - Merge to main only after the user's yes.

### Every head scene (answers 11 and 12)

15. **b2: the scenes in the core.** Build the thirteen head scenes in `Show/` from the shared motion patterns in the
    catalogue:
    - hold;
    - drifting arcs;
    - tidal waves;
    - pendulum;
    - mechanical march;
    - hold fan (HAMMER's);
    - converging spiral;
    - breathing and radial crowns.

    Build them from the shared illumination envelopes too: steady, breathing, soft pulse, alternating, paired pulse,
    event pulse, rising, impact and falling.

    Groupings come from the manifest (mirror pairs, neighbour groups, spatial banks, radial sectors), with an explicit
    fallback when a group can't be formed (I12). Each scene's entry and exit (crossfade, morph, dark travel,
    collapse, blackout reveal, layer removal, expansion) fit inside the heads' limits, or downgrade.

    Then extend ScenePlan to answer 12's rule. The comfort filter still caps IGNITION and SUPERNOVA's impacts at
    `FlashMaxRate`, and under reduce motion only lowers them. Offline tests for each scene:
    - deterministic;
    - within the manifest's limits;
    - the plan for every ECLIPSE track follows answer 12.

    Use implementers in parallel, one per pattern family.
16. **b1: wire them in and one look round.** The adapter runs every scene through RaveRig, as for ORBIT and HAMMER.
    - Add a scene-forcing attribute that only the adapter reads (named in Kit), so the look round can show each scene
      on demand. The director gives the user the one command-bar line that sets it.
    - One Play run on a new `playtest`.
    - Then one look round with the user, covering all sixteen scenes together (this replaces item 14's separate
      round).
    - Merge to main only after the user's yes.

### Adding songs (answer 13)

17. **b2: one registration path.**
    - The logger takes the keys to log (only songs without data, by default), in groups of three.
    - `track_analysis.py` regenerates `TrackData` for every listed key, and the existing tracks' output stays
      byte-identical.
    - Write one command that runs both, with recv.py.
    - Rewrite `docs/ops/adding-music.md` as that short path. Tempo and the cue map become optional: when a track has
      no `Kit.ClubLife.Tempo` value, the analysis's own tempo is used, and Kit's assert allows that.
    - The offline test checks every ECLIPSE list key against TrackData, from live Kit.
18. **b1: the fallbacks.**
    - ClubCues and the laser and halo paths take TrackCues when a track has no hand cue map.
    - Any listed track without TrackData runs BASELINE on the default energy, with a single warning.
    - Show it with a Play run on one track temporarily given no data.

### Every other club effect (answers 14 to 16)

19. **b2: the core generators**, from the catalogue rows and the archive's solver docs (`08-laser-solvers.md`,
    `09-architectural-and-pixel-fields.md`, `10-atmosphere-and-special-effects.md`,
    `11-composition-budgets-and-constraints.md`). Each family is a pure generator per scene row, deterministic in song
    time:
    - lasers: every laser look the sixteen scenes name, with the projector relationships (identical, mirrored,
      counterphase, inverted, independent);
    - architecture: every halo, corona and LED field the scenes name, as a sampled ring or strip field;
    - atmosphere: the density presets (clear, velvet, veil, pressure, pulse clouds, residual, impact plume, fade
      out) on the archive's scalar model;
    - events: jets and confetti on the scene's permissions (selected peak, event peak), with no replay on seek (I06);
    - one semantic event stream (phrase, section, scene, peak, energy) and the canonical beat, for the shake, DJs,
      dancers and NPCs.

    The aggregate flash guard keeps the whole room within `FlashMaxRate`. Colours use only the frozen palette's
    existing ECLIPSE colours. Offline tests per family.
20. **b1: the ECLIPSE wiring**, one family at a time behind its own Kit switch, each with a single writer:
    - the lasers and the halo loop through RaveRig;
    - the haze through RaveHaze;
    - the jets and confetti through ClubBlasts;
    - the strobes, wash, pars, LED walls, glass lines, door leak, VIP inlay and corona lights through ClubRig's
      bus hook. These need ClubRig changes, so they go into the same MOONLIGHT build turn as the headDown hook,
      released by the director with the full expected diff.
    - the staff LIGHTS cues as scoped overrides;
    - the shake (ClubShake), the DJs, the dancers and the club NPCs reading the shared beat and events.

    One Play run on a new `playtest` once the families are in. The look round then covers the whole room per scene.
    Merge to main only after the user's yes.

### Maximum practical parallelization (the user, 2026-11-02)

The user: "Implement under maximum practical parallelization". Two offline builders join (the b6 precedent, a
builder with no test place). Each builder may run up to eight subagents (the user raised the cap from five, 2026-11-02). Play runs share the two test places, one
Play at a time per place, booked through the director. MOONLIGHT writes stay serial. Each file has one owner:

| Builder | Place | Items | Owns this brief |
|---|---|---|---|
| b1 | TestPlace | 13, 14, 16, 18, 20 (lights) | the adapter (`Eclipse*`), `RaveRig*`, `RaveShow`, `RaveHeadCues`, `RaveHaze`, `ClubBlasts*`, `ClubLights*`, `ClubCues`, ClubRig's hook and the build turn, the look round |
| b2 | TestPlace2 | 15, 17 | the head scenes and `ScenePlan` in `Show/`, the logger and `track_analysis.py`, `docs/ops/adding-music.md` |
| b3 | TestPlace3 | 19 (core generators) | new `Show/` modules for lasers, architecture, atmosphere, events and the semantic stream |
| b4 | TestPlace4 | 20 (shake, DJs, dancers, NPCs) | `ClubShake`, `ShakeMath`, `ClubLife*`, `DanceBeats`, `DanceTempo`, `DanceBounce`, `DjGear*`, `DjPlan`, `B2B`, `CueClock`, `ClubDance`, `DanceCrowd`, and DancePlay's one beat change |

Shared core types (`ShowTypes`, `ShowNames`) stay b2's: others ask b2 for changes.

### More than one venue (answer 23)

21. **One generic venue runner** instead of ECLIPSE-only wiring.
    - **Declaring a venue:** each venue is declared once in Kit, in a venues table keyed by venue id. A venue's entry
      holds its rig model, music zone, values and family switches. ECLIPSE's current `Kit.ClubLife.Show` values
      become its entry, and the existing names keep reading them.
    - **Finding rigs:** each rig model carries its venue id (attribute or tag). The client runner finds rigs as they
      stream in and drops them on removal; there are no WaitForChild chains across the place.
    - **Per venue:** each venue gets its own manifest (from Plan/Kit build data, as `EclipseManifest` does), bus,
      ShowCore, scene plan and track source. The core stays venue-neutral.
    - **The rig scripts:** RaveRig and ClubRig become one copy of each script per rig, reading only their own
      venue's bus. ClubRig's change goes into the same MOONLIGHT build turn.
    - **Server systems:** the server-side DJs, dancers and NPCs run per venue on that venue's music.
    - **Owners:** b1 owns the runner, the venue table and the rig scripts. b4 owns the per-venue server consumers.
      b2 adds any venue type to ShowTypes. d2's stadium registers through this API and does not copy the scripts.
    - **Order:** b1 sends the venue contract to all builders and d2 first, and the in-flight family branches adopt
      it.
    - **Proof:** an offline test with two synthetic venues at once (different rigs, tracks and scenes, no shared
      state). One Play check that ECLIPSE runs unchanged as venue one.

## Rules for this brief

- Palette and Lighting are frozen: ask the director before any colour change. Today's cone choices
  (`Kit.ClubLife` Cones `Aim = false`, `Mirror = false`) stay.
- No deletes or renames of mapped files. To retire code, stop requiring it.
- `HttpEnabled`: the playtest running the band logger in TestPlace2 may turn it on for that run and must turn it off
  before its report (the user, 2026-11-02: "Permit the agent to turn on/off HTTP"). Nobody changes it anywhere
  else, and nothing loads code over HTTP.
- The code-quality gate holds; no gate tampering of any kind (CLAUDE.md).
- No FPS or frame-time checks. Play only where it adds value, each run on a new `playtest` subagent. No captures
  unless the director asks.
- b1 and b2 message each other as soon as a type, a constant or a finding changes the other's work.
- Out of scope this session: the stadium, telemetry, authoring-tool, second-engine and mood-model parts of the
  proposal. Every ECLIPSE effect and beat consumer is in scope (answers 14 and 15).
