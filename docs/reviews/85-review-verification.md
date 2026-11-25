# Brief 85 review: verification and spec fidelity

Reviewer: Fable reviewer 3 of 3 (verification scope), 2026-11-25. Read-only.
Code: `lasers-85` at 4ff37e394 (worktree `k-bbq-roblox-lasers/85`). The Played tree 0eb986b00 differs from it only in
`Kit.luau` (the two flags) and `docs/builders/lasers.md` (`git diff --stat 4ff37e394 0eb986b00`).
Spec: `docs/prompts/85-coordinated-firing.md` items 1 to 25 (main's copy; the worktree's stops at item 21) and
`docs/detail-notes/85-coordinated-firing/`. Paths below are relative to the worktree unless they start with `docs/`.

## Verdict

Not ready. The offline suites are green. They prove the pattern data, the resolved frames, the laser engine's output
and most lamp renderers fed by hand. Nothing runs those joined, with the flags on, through the rig glue, and the Play
recipes that were meant to cover that join are partly wrong about the game. Of the
six open Play failures, two are recipe faults, shown from code and the Play's own output (findings 1, 2); one is an
ECLIPSE design gap that no test could see (finding 3); and three cannot be attributed by the recipes as written (the
two `aims_still` failures, finding 5, and `black_beat`, finding 6). The "setting stayed false" observation is a
misreading (finding 4). The recipes that passed assert very little (finding 7), and the glue that joins the slot to
the rigs has no flags-on offline test (finding 8).

## Findings

### High

**1. `eclipse_landing` failed on the recipe, not the engine: the pool census is not venue-scoped.**
`studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau:227-241` (`poolsNow`) counts pool parts in
`Workspace.StadiumCones`, the stadium's folder, whatever venue is sampled; `:421` puts that in `census.pools`.
`PlayKitRecipeCoordRules.luau:462` then sets `drawn = census.pools > 0` and applies the stadium rule
`s.pools + s.lights > s.cones` (`:474`). For ECLIPSE `cones` is always 0 (`PlayKitRecipeCoordClient.luau:364`,
`cones = if fx.ecl then 0 else heads`). The Play's text, "0 pools and 12 lights for 0 heads lit with a pool", is
produced only by that branch, so the stadium's pool parts were in the client's Workspace while ECLIPSE was sampled.
12 landing lights for ECLIPSE's 12 heads is what the spec asks. The ECLIPSE rule (`owned == lights`) was never
evaluated, so ECLIPSE's landing light is unjudged, not failed.
Direction: scope the pool census to the sampled venue; rejudge before touching LandingRig.

**2. `hanmadang_runway.lasers_after_rows` could never run: the window ends before the lasers open.**
RUNWAY's lasers open on bar 5 (`studio/club/client/Show/Coord/Patterns/Runway.luau:51`, spec `patterns.py` runway
`b0=4+...`). The committed stadium case is `startS = 1.241, endS = 16.011` (`PlayKitRecipeCoordData.luau:90`), 1.846 s
a bar, so bar 5 starts at 8.63 s. `windowOf` caps the window at `seekS + MaxWindowS` = 8.0 s
(`PlayKitRecipesCoord.luau:94`, `:329-332`). The Play's "no lasers lit in 1.2 to 8 s" is the expected result of a
correct engine. ECLIPSE passes with 0.68 s to spare (bar 5 at 7.32 s). "Stadium RUNWAY lasers dark" in the director's
leads is therefore unsupported.
Direction: derive each case's window from the pattern's own stage times; give every case the offline window check
that only the landing case has (`studio/club/tests/show/coord_landing_window.luau`).

**3. `eclipse_reduce_motion` "no pattern": under REDUCE MOTION ECLIPSE's rig never reaches the slot's lamps or its
attributes.** `RaveLevel.level` returns NORMAL whenever `calm` is true (`studio/club/client/RaveLevel.luau:67`), so
`scope` is nil, `drive` is NONE, and `readInput` returns nil (`RigClub.luau:763-765`). `lampsStep`, the only caller of
`CoordVenueLamps.fill` and `CoordVenue.mark` at ECLIPSE (`RigClub.luau:481-490`), runs only inside `step`, which needs
a frame (`RigSession.luau:138-148`). The rest path runs `engineIdle` alone (`RigClub.luau:875-877`). So with REDUCE
MOTION on, the rig's `CoordPattern` attribute is never written, and the heads, pars, strobes and LED get no slot
lamps: only the lasers follow the slot. The attribute is then nil or stale from the last frame before. The Play's
NOT RUN needs it nil for the whole window; why it was nil and not stale I did not establish. Had it been stale,
`Rules.calm` would have judged ClubRig's own calm show and could have passed with no slot form playing. The recipe's NOT RUN is
`Rules.calm`'s "no pattern showed" (`PlayKitRecipeCoordRules.luau:444-447`). The stadium reads the setting each frame
and marks every frame (`RigStadium.luau:505`, `:591`), which is why it differs. Cross-scope for the ECLIPSE reviewer:
the six patterns' REDUCE MOTION forms for ECLIPSE lamps are data with no renderer.
Also: under REDUCE MOTION the engine draws its own still ceiling instead of the pattern's look
(`studio/club/client/Show/Laser/LaserFrame.luau:638`, `if ctx.reduceMotion or not drawLooks(...) then drawAll(...)`),
at both venues. The spec's reduced pictures (RISER's half-closed iris, CANOPY's level sheet, CAROUSEL's whole fence)
are never drawn. INDEX item 9 says "the picture is held"; no ruling in items 1 to 25, and no row this branch adds to
`docs/DECISIONS.md` (two rows, both on the caps), accepts this difference.
Direction: decide who owns ECLIPSE under REDUCE MOTION (the slot or ClubRig) as one contract, then test it offline.

**4. `Setting_ReduceMotion` read false "before and after" because the recipe puts it back; the hook worked.**
The recipe reads the value, turns it on, samples, then restores it (`PlayKitRecipesCoord.luau:499`, `:504`, `:515`), so
any read outside the recipe sees false. It cannot reach `run()` unless the client read true: `settingTo` waits for
`read == value` on the client (`:476-478`) and the recipe returns NOT RUN "did not turn on" otherwise (`:505-508`).
The ECLIPSE NOT RUN text came from `Rules.calm`, which is after that gate, so the client attribute was true during
both samplings. The hook itself goes through the panel's own `set` (`studio/player/client/Settings.client.luau:188-201`,
`:395-404`): local attribute, then the remote. The closeout's "hanmadang's PASS is therefore unproven" does not
follow; `hanmadang_reduce_motion` is a real pass of what it asserts (no strobe edge, no strobe lit, no white). It
does not assert the reduced picture (finding 3), and its rule is as thin as the others (finding 7).
Direction: have the recipe print the client's value at sampling time in its evidence, so a reader need not infer it.

### Medium

**5. `aims_still` measures world positions, and the stadium's rings ride with the song.**
The sampler compares each lit beam's `Attachment1.WorldPosition` frame to frame
(`PlayKitRecipeCoordClient.luau:297-309`). `StadiumRings` lowers each ring's riders, "heads, lasers, LED bars and LED
strips", from the song position every frame (`studio/club/client/StadiumRings.luau:2-10`), and StadiumRig carries the
drops to the lasers. A ring-mounted laser's beam end can therefore move with the pattern's aim unchanged. I did not
prove this is the cause. `aimsStill` sums `aimMoved` over the window's samples, so "12" is 12 beam-frames, not 12
beams at once, and a continuous ride would give far more: the count fits a short event better than a steady one. The
recipe cannot tell the cases apart, and no offline test asserts that
KICK WAVE's engine output aims are constant across the phrase. The spec's rig model has no ring ride either
(finding 10).
Direction: assert aim stillness offline on `LaserEngine.evaluate`'s `dx, dy, dz` over a KICK WAVE phrase; in Play,
compare aims in the laser's own frame.

**6. `black_beat` reports one summed number and has no edge guard.**
`Rules.blackBeat` (`PlayKitRecipeCoordRules.luau:374-397`) sums lasers, heads and strobes, so "12 lit" names no
family; the director's lead had to guess "12 heads or 12 lasers". The sampler stamps a sample with the audio clock
read on Heartbeat (`PlayKitRecipeCoordClient.luau:427-443`), after the rig wrote on RenderStepped from an earlier
read, and any sample with a moved aim is always recorded (`:388-389`). A lit frame computed just before the beat can
be stamped just inside it. "12 in the beat, 0 just before the downbeat" fits that and also fits a real one-frame tail;
the output cannot separate them. Offline, the resolved frame is black at both venues
(`coord_drop_heads`: "RISER's last beat is black", PASS).
Direction: report per family with the first and last lit time; then the ECLIPSE reviewer's renderer trace decides.

**7. The recipes that passed prove little: each rule passes on one fixture.**
`Rules.whiteHit` passes when one fixture of each family shows white in the beat (`PlayKitRecipeCoordRules.luau:401-435`,
`family.white(s) > 0`). `litIn` passes on one lit fixture (`:263-273`), `rises` on any increase (`:275-290`), `moves`
on two distinct signatures (`:323-335`), and `pattern` on the attribute alone. So `hanmadang_riser_burst` PASS does not
show 72 heads white, `*_carousel` PASS does not show a pointer on 8 stations, and `*_canopy` PASS does not show a sheet
of 20 or 24 beams. The recipe header says this is deliberate ("a Play reads that each layer lights, moves and
flashes"; the structure is "the pattern data's"). The result is that the spec's counts and orders are asserted on the
resolved frame only (`coord_drop_heads`: "BURST's hit lights every head at full in the white role (72 heads)") and
nowhere on anything rendered. A PASS list of nine reads stronger than it is.
Direction: either the harness below carries the counts on rendered output, or the rules take the expected count from
the pattern and the census.

**8. The renderers are tested with lamps; the glue that feeds them is not tested with the flags on.**
The lamp renderers do not read the flag, and `coord_lamps.luau` loads the real ClubRigLook, ClubRigPars, ClubRigLed,
StadiumStrobes, StadiumFixtures, RaveRigLoop, DjLight and RaveRigDj sources on mock Instances and drives them with a
lamps record (87 checks, PASS on my rerun): a strobe flashes once per fire, pars and the LED wall take level and
colour, REDUCE MOTION flashes nothing, the Off cue darkens. That is real renderer coverage.
The gap is everything between the resolved frame and that lamps record, and three renderers. The flag is read at
module load: `local CoordVenue = if Kit.ShowCoord.Pattern.Enabled then require("./CoordVenue") else nil`
(`RigClub.luau:143`, `RigStadium.luau:173`, `RaveRigCones.luau:69`, `RaveRigVenue.luau:66-67`), and
`ClubRig.client.luau:154` for the landing. Every test loads Kit with both flags false (`coord_skeleton.luau:96-97`
asserts it), so those modules have run with the slot on only in Studio. The rig-level suites say so: `RaveMock.luau`
"no pattern plays here"; `pitframe.luau` "never reached here"; `coord_drop_heads.luau:19-20` "that glue is proved by a
Play". No test requires `CoordVenue.luau` itself, `LandingRig` (320 lines) or `StadiumCones`, and none drives
ClubRigHeads' `busColours`, `land` or `landed`, RaveRigCones' head roles, StadiumStrips with slot levels, or either
laser host with a coordination frame from the resolver.
Every open ECLIPSE failure sits in that untested band: who calls `lampsStep` and when (finding 3), the heads against
a moment, the landing hand-off.

| Spec observable | Asserted by | Level |
|---|---|---|
| One song read, pattern per section, variants | coord_songgrid, coord_patternslot, coord_play_recipe (real tracks) | data |
| Orders, blocks, rings, rows | coord_orders, coord_sites, coord_venue_orders (real manifests and plan) | data |
| Each pattern's stages, levels, fires | coord_pattern_* (PhaseRule on real orders) | pattern data |
| Black beat, white hit on all heads, CAROUSEL roles | coord_drop_heads (real track, CoordResolve.frame) | resolved frame |
| Laser figures, beam counts, clearance | laser_coord_figures, coord_prep (LaserEngine output) | engine output |
| Head moves fit the caps | coord_heads, coord_venue_heads (one move from a held look) | planner |
| Landing distance, pick, budget | coord_landing (LandingLights) | pure maths |
| Strobes, pars, washes, LED wall, halo, DJ light take the lamps | coord_lamps (real renderer sources, mock Instances) | renderer, fed by hand |
| Frame to lamps to renderer in one run; heads; cones; strips; landing lights | none | none |

Direction: the harness in "Structural" below.

**9. The head-move test starts every move from an ideal pose; the Play's 0.938 s move is not reproduced.**
`coord_heads.luau:351` calls `HeadLooks.ends(looks[a], looks[b], i, fixture)` with no previous pose, and I reran it:
"one_ring <-> tight_ring in 1 beats needs 0.231 s", PASS. The runtime passes the pose the head last showed
(`CoordVenueHeads.luau:182`, `previous(s, n)`), and the Play warned "one_ring to tight_ring, 0.938 s" and went dark.
Item 17 records this move as fitting one beat lit. The previous pose is the likeliest cause of the gap, not a proven
one. `coord_venue_heads.luau:292-293` does step the real module, but for one move from a freshly held look; no test
steps it through a real track's sequence of looks and asserts that no lit move is downgraded. Cross-scope for the
stadium reviewer: the branch a head arrives on.
Direction: one offline pass per venue over a whole real track, asserting zero "made dark" warnings.

**10. The spec was checked against a static, cap-free rig, and it cannot be rerun from the repo.**
`docs/detail-notes/85-coordinated-firing/spec/patterns.py:4` is `from rig import *`; `rig.py` and `plots.py` (the
checker) are not in git. They sit in a session scratchpad that a reboot clears
(`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/src/`),
and `rig.py` reads a survey export from the same session. I read them there. Mismatches against the real rig and Kit:

| Spec assumption | Real | Where |
|---|---|---|
| Head caps 180 and 135 deg/s, 2700 deg/s^2 (`plots.py:38`; INDEX item 6) | The planner and both manifests use 540, 405 and 2700 | `SeoulShowPlan.luau:9507-9510`; `EclipseManifest.luau:253-256`; `Kit.luau:8093-8096` |
| No head tilt limit or pan and tilt kinematics; a move is a plan-angle change | Stadium TiltMin had to move to -2.403 rad; RINGS to SPIRAL needs 0.436 s (my rerun) against the checker's 0.26 s | `SeoulShowPlan.luau:9505`; `spec/check.json` kickwave/hanmadang; items 16 to 18 |
| No tilt margin | The source limit passes straight down by 47.68 degrees against a need of 47.64 (my rerun of coord_heads), on a static rig | `Kit.luau:8098` |
| Only the lowest beam checked (`zmin`) | CANOPY and HoopInner had to be rescaled under the halo and ring rig | item 20 |
| Rings fixed at built height | Rings ride with the song, carrying heads, lasers and LED | `StadiumRings.luau:2-10` |
| Stadium lowest beam 17.8 over a 16.5 clearance, static | 1.3 studs of margin with no ride in the model | `spec/check.json` carousel, kickwave, burst |
| 5 LED ring keys (s53 to s146) | 30 LedStrip runs grouped by `RingEdges`; consistent, but the spec never names the runs | `Kit.luau` ShowCoord.Orders; coord_sites "LedWalls ... (30)" |
| INDEX cites `Kit.luau:2884-2885`, `8090-8093`, `9735-9739` | Those lines now hold other values | `Kit.luau:2887-2888`, `8093-8096` |

The 1.5x itself is applied as ordered: 120 and 90 to 180 and 135, 360 and 270 to 540 and 405, 1800 to 2700
(the Kit diff). The spec paired the first speeds with the last acceleration; the build plans with the second speeds.

Counts do agree: ECLIPSE 12 lasers, 12 heads, 4 pars, 6 strobes, 8 LED elements; stadium 92 lasers (60 used), 72
heads, 24 LED bars, 24 washes (coord_orders and coord_sites, rerun).
Direction: commit the checker and its rig inputs, read caps and limits from Kit and the plan, and add the ride and
upper headroom before any further pattern work.

**11. The stadium LED "not driven" observation matches the spec's value.**
The closeout reports LedStrip001 to 005 at Transparency 0.60 during CANOPY. CANOPY holds the LED at 0.3
(`patterns.py` canopy `s_led(st,('h',0.3))`; `Canopy.luau:58` `LED_LEVEL = 0.3`), and a panel shows `LED_DIM * (1 - level)` = 0.85 x 0.7 = 0.595
(`Kit.luau:3029`). A held 0.60 is what a driven strip shows there. CANOPY is the one pattern whose LED never changes,
so it cannot show "driven or not", and no recipe reads the stadium LED (`PlayKitRecipeCoordClient.luau` header: "the
stadium's LED is not read here"). The colour 140,80,255 is `Kit.LightColorUv` (`Kit.luau:249`); whether that is the
track's first colour I did not check.
Direction: treat this lead as open, not as a fault; probe the strips in KICK WAVE or RISER, where they step.

**12. Landing with the flags off still changes today's head motion, un-Played.**
The regeneration rewrote 77 PreparedNumerics files (674,724 lines each way) for the 1.5x caps and the stadium's tilt
through straight down. Both are the user's rulings (items 10, 16), but item 11 says "no change to today's look
without a Play", and every Play ran with the flags on. The flags do not gate this data.
Direction: the director states this to the user before any landing.

### Low

13. The settings hook is created on every client in production (`Settings.client.luau:395-404`). It can only make the
    panel's own change to the player's own settings, so the risk is small, but it is test scaffolding in shipped code.
14. `coord_skeleton.luau:96-97` asserts both flags false, so the suite fails by design on `lasers-85-play`: the tree
    that was Played could not be suite-checked as a whole.
15. `coord_drop_heads.luau:124-135` `litOf` counts a layer the frame does not hold as dark, while the runtime treats an
    absent layer as "not the slot's" and lets the fixture's own show run (`CoordVenue.luau:328`, `:350`).
    RISER's black stage names every layer today, so nothing is wrong yet; the test would not catch a pattern that
    forgot one.
16. The recipe clock is the zone's AudioPlayer; ECLIPSE's rig follows ClubRig's Music through the on-air composer
    (`RigClub.luau:605-607`, `:615`). They are the same only with no DJ on air, which no recipe checks.
17. `CoordVenue.mark` is not called when ECLIPSE's session stops producing frames, so the attributes can stay stale,
    against its header ("none are written with nothing playing", `CoordVenue.luau:22-23`).
18. The Pick_ hook (`studio/sound/Sound.server.luau:33-61`) is correct as built: server-side attribute, the live
    Playlists, cleared when taken. No finding.

### Generated data (scope 4)

Consistent. `SeoulShowPlan` HeadLimits equal Kit: 9.425 rad/s = 540 deg/s, 7.069 = 405, 47.124 = 2700, TiltMin -2.403
= -(90 + 47.7) degrees. `seoul_head_limits_test.py` PASS (8 fields). `prepared_freshness.sh` (`numerics check`) PASS.
22 SharedFamilyScene files, each referenced, no dangling reference to a removed hash. Six stadium files changed by
146 lines against 42,010 for the rest. I opened one (HanmadangStadiumPlainHardstyle): one swapped shared scene and a
short table. I did not analyse why those six differ.

## What I verified myself

- 26 suites run one by one through `luau_bundle.py`: every `studio/club/tests/show/coord_*.luau` and
  `laser_coord_figures.luau`. All exit 0; 1,004 PASS lines, 0 FAIL.
- `playkit_recipe_coord_rules.luau` 14 passed; `stadium_strips_stream.luau` 16; `laser_engine_fire.luau` 28;
  `studio/player/tests/settings.luau` 28.
- `python3 studio/context/tests/seoul_head_limits_test.py` PASS; `sh studio/club/tests/prepared_freshness.sh` PASS.
- Read: the recipes, their client half, rules and data; the settings hook; the Sound hook; RigClub's input, rest and
  lamps path; RaveLevel; RigSession; CoordVenue; CoordVenueHeads; HeadLooks; LaserFrame's coordination path; the spec,
  `check.json`, and the designer's `rig.py` and `plots.py` in the old scratchpad.

## What I could not check

- Anything in Studio: no place read was needed for these findings, and none was made.
- The code-quality gate, `luau-lsp` and the full `run_suites`: not rerun; the closeout's "gate ALL PASS, 32 suites" is
  the builder's claim.
- The cause of ECLIPSE's lit fixtures in the black beat, the 0.938 s head move and the one ECLIPSE aim move: these
  need the renderer traces the other two reviewers hold.
- Whether the stadium's ring ride moved the 12 beam ends (finding 5): supported by the code's description, not
  measured.

## Structural

**The offline flags-on harness.** One suite per venue, built on what exists (`RaveMock`, `rave_runner`'s `mock.play`,
`CoordPatternSites`, the real manifests, plan and TrackData), with Kit loaded with both flags true (KitShim given an
override, so the committed Kit stays off).

- It drives the real modules end to end: RigSession with RigClub or RigStadium, RaveRigCones, ClubRig's parts
  (Heads, Look, Pars, Led), the Stadium renderers (Cones, Strobes, Strips, Fixtures, Lasers), LandingRig, and the
  laser host, over one whole real track per venue at a fixed frame step, on mock Instances.
- It reads only what a player would see on those Instances: each light's Enabled, Brightness and Colour, each beam's
  Enabled, Transparency and end, each LED part's Transparency and Colour. Never the resolved frame.
- Per beat it asserts the spec's observables, each from `patterns.py`'s own `state(venue, tick, red)` ported once as the
  oracle: which fixtures are lit, in which colour role, at which level step.
- The named assertions the Play was looking for: the black beat dark on every family, every frame; the hit white on
  every head (12 and 72), laser and strobe in the first frame of the downbeat; KICK WAVE's aims constant in each
  laser's own frame while the lit set changes each eighth; CAROUSEL's pointer on its 8 stations; RUNWAY's rows by bar
  and lasers from bar 5; CANOPY's off-beat strobe order; landing lights equal lit heads up to 64 with no pool under
  one.
- The same run with REDUCE MOTION on: zero strobe edges, zero white, no level rise faster than the 4-beat fade, and
  the reduced picture present at both venues.
- Whole-track invariants: zero "made dark" head-move warnings, beams within 24 and 40, flashes within 20 a second per
  emitter, and the rig attributes equal to the pattern playing.
- The same run with a moment, a staff Off cue and a seek in it, since those are where ownership changes hands.

**Calibrating recipes on known-good behaviour.** A recipe is a measuring tool and needs its own proof before it
judges the engine.

- Rules assert the spec's counts, not "at least one" (finding 7).
- Each rule runs first offline against the harness's Instances for the same track and window; it must PASS there and
  FAIL on a planted fault (one head left lit in the black beat). Findings 1 and 2 would have failed this.
- Each sampler is run once in Play with the flags off against today's show, where the right answer is already known
  (today's drop is white, today's strobes flash, the setting flips the calm path). A recipe that cannot read today's
  game correctly is not run against the new one.
- Windows come from the pattern's stage times, not a fixed 8 seconds, with an offline check per case as the landing
  case has.
- Evidence names the family, the fixture count and the first and last time, and the client's setting value at
  sampling, so a FAIL can be read without a guess.
- Every census and reader is scoped to the sampled venue's own rig and folders.
