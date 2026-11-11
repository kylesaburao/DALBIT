# Brief 61 item 47, phase 2: MIX and THE LINE (design for the user, through m1)

mb2, 2026-11-10. A design proposal: nothing here is built until the user answers through m1. Drafted by a Sonnet helper from the code and mb1's branches, reviewed by mb2.
mb1 branches read: `mb1-work`, `mb1-dj` (DecksHud, DecksFx), not main.

## Findings that change the outline (read first)

1. **The hall has no shared beat.** `studio/club/client/Show/TrackData.luau` holds analyses only for ECLIPSE and stadium tracks
   (keys `MusicEclipse`, `Eclipse*`, `Stadium*`). The hall's tracks (`Kit.Sound.Playlists.Dj`: MusicDj, DjSmoothHorizon,
   DjAfterhours, DjSerenityBay; `Kit.Sound.Party.Dj`: DjPartyMesmerize, DjPartyMoon) have none, and `Kit.ClubLife.Tempo` is
   ECLIPSE-only. `ClubBeat.new(deps)` (`studio/club/client/ClubBeat.luau`) is pure and per venue, so a hall source is possible
   with a second tracks table, but that table is new data.
2. **`CrowdLevel` cannot feed the hall.** It only maps a venue's resolved level to a dancer count (`studio/club/CrowdLevel.luau`),
   and the hall is no `Kit.ShowVenues` entry (eclipse and hanmadang only). The hall has no dancers, no `ClubShake` (it runs only
   where `VenueHere` says a venue) and no walla (`Kit.Sound.Walla.zones` is Dining, Hwa, Umbra). mb1's HYPE (`Decks.luau`) only
   sets `Hype_<zone>` and shakes the camera. So "the crowd cheers" is new for the hall.
3. **The DJ's ears are not the shared clock.** Clients seek their music copy only past `Kit.Sound.Sync.tolerance` (0.5 s), so
   a tap must be judged against the DJ client's own copy, not the server clock.
4. **Phase 1's DROP job is not on `mb1-work`** (no drop code beyond the DECKS pads; RISER has no sound, `DecksFx`). Landing a
   drop and MIX's drop must be one rule, owned once (see MIX files).
5. **SELECTA and HEAD CHEF are shift-count titles today** (`studio/build/Catalogue.luau` ~700: SELECTA `shifts = "Dj", at = 10`,
   HEAD CHEF `shifts = "Cook", at = 25`; GRILL MASTER is a stat title, `perfectPieces` 100). "Counts toward" needs a decision.
6. **A rating must pay nothing.** `ProfileRules.job` always adds JOB MOON, even with `ev.stat`. A stat-only event needs a new
   function in a file mb1 owns.
7. The ECLIPSE player deck is being built by mb1 (brief 61 item 44: CROSSFADE off, Hina steps aside, swaps pause while a
   player holds it). `DeckRules` has no crossfade (a NEXT is a cut, `NextLead` = `PressLead` + `NextLoad`), so MIX needs
   none on either deck.

## MIX (DJ): the ECLIPSE deck and the hall deck (a stadium player DJ is undecided)

**Where it runs.** Two decks, one rule set (`MixRules`), each with its own beat and crowd source:
- **ECLIPSE** (mb1's ECLIPSE chip, post `DJ_CLUB`): the beat comes from the existing ECLIPSE analyses in `TrackData.luau`
  through `ClubBeat` (no new data); the CROWD meter reads the club's crowd level (`CrowdLevel`, `Kit.ShowVenues` eclipse),
  and the reaction is the club's own: the dancers cheer and `ClubShake` fires. This path needs nothing that waits on a test
  place.
- **Hall** (chip HALL DJ, `WorkConfig` chips `id = "HallDj"`, `deck = "Dj"`, post `DJ_CONSOLE`, Plan.luau 417): the beat needs
  hall analyses (finding 1, question 1) and the CROWD meter is MIX's own (below).
Only while a player holds a deck; with none, nothing changes.

**What the DJ sees (new strip under mb1's DECKS plate; UI words upper case).** A beat ring pulsing on the DJ's local copy of
the zone's music; MIX appears when the playing track has an upcoming target phrase. Rows: TAP (big button, also a key), a
row of 8 pips (green ON, amber CLOSE, grey MISS) and the offset in ms (EARLY or LATE), then a DROP cue ring that closes on
the moment to press the existing RISER pad, a CROWD bar, and SET 1/4 to 4/4. Taps and the DROP are never refused.

**The target phrase.** `ClubBeat.phrases(track)` gives phrase starts in song seconds (32 beats, `Kit.ClubLife.PhraseBeats`).
Target = the last phrase start t_d at least one bar before the NEXT pick time (`length - DeckRules NextLead`; `DeckRules.plan`
already computes the pick). A track too short or with no such phrase has no MIX window (it plays, scores 0).

**Tap accuracy.** Period P = 60 / track.bpm (`ClubBeat.Track.bpm`, from the hall analysis). Offset of a tap = DJ copy's
TimePosition at the press minus the nearest grid beat (`ClubBeat.beats(track, s)`, `ClubBeat.timeAt`). Taps count in the 8
beats (2 bars) before t_d - `Decks.PadSeconds`. Windows (proposed): ON <= 0.12 P, CLOSE <= 0.25 P (at 120 bpm: 60 and
125 ms), else MISS. The client reports { track key, track start, offsets in ms }; the server only checks plausibility (one
report per track start, at most 8 offsets, each within +-P) because the result earns looks and titles, not MOON.

**The DROP.** RISER lasts `PadSeconds` (4 s), so the press that lands the drop is at t_d - 4 s. Error = press minus that
moment on the same local clock. CLEAN <= 0.25 P, NEAR <= 0.5 P, else MISSED (the riser still plays; "just plays quieter"). On
CLEAN, mb1's HYPE shake fires on its own (same attribute and gap as a HYPE press).

**CROWD meter.** At ECLIPSE it shows the club's `CrowdLevel` and a CLEAN drop nudges the dancers' cheer; in the hall (new; no
CrowdLevel there) it is MIX's own: 0 to 1, per player, kept by `MixRules`: +0.34 per CLEAN drop, +0.17 per NEAR, +0.17 per
track with 6 of 8 taps CLOSE or better, easing down 0.05 per second otherwise (never below 0). It drives the reaction below and the
CROWD bar.

**Track points and set rating.** A track scores 0 to 3: taps 1 (6 of 8 CLOSE or better) plus drop 2 (CLEAN) or 1 (NEAR). A set is 4
consecutive tracks on the deck. GOOD SET >= 5 of 12, GREAT SET >= 8, LEGENDARY SET = 12 (every tap row and drop perfect).
A track the DJ did not mix (shuffle, staff skip) scores 0. Fewer than 4 at clock-out: not rated.

**Toasts (existing toast owner to be checked).** GOOD: to the DJ only. GREAT and LEGENDARY: to everyone whose sound zone is the
deck's (ECLIPSE or the hall's Dj), "<NAME> PLAYED A GREAT SET" / "... A LEGENDARY SET" (name upper case; zone gating mechanism to be checked, mb1's
DecksHud gates the shake the same way).

**HEADLINER (new title, Catalogue).** 10 GREAT SETs (a LEGENDARY counts). New stat `greatSets` in `Kit.Profile.Counters`.

**What the crowd and NPCs do (new).** On a CLEAN drop the camera shake; on GREAT or LEGENDARY, hall NPC parties seated near
`DJ_FRONT` (Plan.luau 418, "DJ (front)") raise a glass (NPC toast animation: to be checked; no applause animation exists in
`Kit.Npc.Anim`; `CheersToAll` is the player emote). No new sound, no new asset.

**Weekly goal PLAY A GOOD SET.** A goal in mb2's retention goal catalog (item 45), 1 set rated GOOD or better, drawn only when
the HALL DJ chip is usable (role lock, item 35). Reads the set-rated event.

**Must not change (flag for director-1).** `Kit.Sound.Playlists`/`Party` lists, `Kit.ClubLife.Tempo`/`Cues`, ECLIPSE and
stadium show plans, cue maps, repertoire, the movement data. Only one step touches the show-data tooling: analysing the hall
tracks. Recommended route keeps `TrackData.luau` byte-identical: the generator
(`docs/detail-notes/show-control/tools/track_analysis.py`, which derives its keys from `Kit.ShowVenues` lists) gets a second
list and a second output file, and its `VENUE_KEYS` test (`studio/club/tests/show/venuekeys.luau`) is untouched. The procedure
in `docs/detail-notes/45-precomputed-shows/README.md` is not triggered, but director-1 should confirm the generator change.

**Files, new (owner mb2):** `studio/services/ReplicatedStorage/DalbitMix/{MixRules,MixConfig,MixNames}.luau` (windows, scoring,
set rating, crowd; MixConfig derives P and lead from ClubBeat and `Kit.Sound.Sync`, no copied literals except the proposed
fractions); `.../ServerScriptService/DalbitMix/{Mix.server,MixSession,MixBeat}.luau` (report check, set state, hall
ClubBeat source); `studio/player/client/MixHud.luau` (the strip); `HallTrackData.luau` (generated, in
`studio/club/client/Show/`); hall band logs in a new folder under `docs/detail-notes/61/`; offline tests per module; the goal
entry in the retention catalog.
**Files, existing:** mb1: `DalbitWork/Decks.luau` (publish track-change and pad-fired events to MixSession, HYPE trigger),
`DecksHud.client.luau` (a slot for the strip), `WorkNames`/`WorkConfig` (a MIX word and request), `DalbitProfile/ProfileRules`
(stat-only seam), `Kit.Profile.Counters`, `Catalogue.luau` (HEADLINER). Club/sound owner (director-1's builders; the area map in
`docs/builders/README.md` is stale, to be checked): `track_analysis.py`, read-only use of `ClubBeat`, `MusicState`, `Transport`.
Phase 1's DROP job (mb1) should call `MixRules` for "landed" rather than its own test.

**Depends on mb1's port:** `Decks`, `DecksHud`, `DeckRules.plan`, the Request wire, the shift counters and ProfileRules seam, the
shift's DROP job. Not startable before `mb1-work` lands. Startable now: the hall band logs, generator change, `MixRules`.

**Questions (recommended first).**
1. Hall beat source (ECLIPSE already has its analyses): analyse the 6 hall tracks once (needs one TestPlace2 band-log run) into
   `HallTrackData`, with MIX at ECLIPSE shipping first; or hand-set bpm and first beat per hall track (offline); or MIX at
   ECLIPSE only, the hall deck without MIX.
2. CROWD meter: ECLIPSE shows the club's `CrowdLevel` and the hall keeps MIX's own meter; or MIX's own meter on both decks for
   one look; or no meter in the hall.
3. Windows: ON 0.12 P, CLOSE 0.25 P, drop CLEAN 0.25 P, NEAR 0.5 P; or looser/tighter?
4. Set thresholds: GOOD 5, GREAT 8, LEGENDARY 12 of 12; or others?
5. SELECTA: unchanged (10 DJ shifts), HEADLINER separate; or sets also count toward SELECTA?
6. Hall reaction: shake plus raised glasses only; or add a hall walla/cheer sound (new library asset, `Kit.Sound.Walla` entry)?
7. A partial set at clock-out is not rated; or rated by its tracks so far?

## THE LINE (chef)

**Authority.** All timing is measured on the server (prompt hold begin/end, the FRY to FLIP gap, a ring phase that is a pure
function of server time), so a client cannot fake a PERFECT dish. Steps keep `Kit` methods in `WorkConfig.Cook.Methods`.

**Per station: timed step, sweet spot, display (a ring or bar over the station, words upper case).**
- Range, Stew (`Burner`): SIMMER. Existing hold is 3 s (`Cook.Holds.Simmer`). Ring fills; green 3.0 to 3.8 s, amber to 5 s,
  red after. Release before 3 s cancels silently. Mark: green PERFECT, amber GOOD, red PLAIN (still completes).
- Range, Egg STEAM and Tea BREW: same hold ring (hold lengths are new values, to be checked).
- Griddle, Fry (`GreaseLip`): FRY starts the clock; FLIP is judged by `GrillPiece.stage` (pure, takes a cfg) on a synthetic
  one-side piece with its own class table (not `Kit.Food.Grill.Classes`, so no food Kit change); times from the dish's kitchen
  class seconds (`Kit.Food.Kitchen.Classes`, to be checked). The bar uses the grill's colours: raw, browning, DONE (PERFECT),
  burnt. Browning end or early char is GOOD; raw or burnt PLAIN.
- Butcher block, Griddle, plated steps PLATE: a closing ring that cycles; tap in its green band (PERFECT) or amber (GOOD).
  Cold ASSEMBLE and Rice SCOOP use the same ring.
- SLICE, ADD, LADLE, FRY, WHISK stay plain taps (no mark). Method with no timed step cannot exist: each method has one.
Station parts are found by name (`Cook.Stations`: ButcherBlock, Burner, GreaseLip, FridgeDisplay). Plan keys: `KITCHEN`
(Plan.luau 635), `KITCHEN_ISLAND` (640), `KITCHEN_PASS` (641); the ticket rail has no Plan key (README "Open kitchen": ticket
rail and printer, H2; part name to be checked).

**Scoring per dish.** Each timed step scores PERFECT 2, GOOD 1, PLAIN 0. PERFECT dish = every timed step PERFECT; GOOD = none PLAIN;
else PLAIN. The mark is kept on the ticket's payload under a new key (the pattern of `Bar.LookKey = "workLook"`) so it survives
to the table. PLAIN goes out unchanged. NPC cooks' dishes carry no mark.

**The glint at the table.** When Food lays the tray of a PERFECT dish, a small client-side sparkle shows over it for a few
seconds (no Build change; an attribute on the dish model read by a client script). No glint exists today.

**HEAD CHEF counting.** A PERFECT dish finishing its Cook job counts stat `perfectDishes` through the same `ProfileRules.job`
event the Cook already pays (JOB MOON unchanged; `Verb.Cook` has no stat today). The stat rides only on a perfect finish, so no
stat-only seam is needed here and nothing extra is paid.

**Weekly goal COOK 3 PERFECT DISHES.** A retention-catalog goal on the same event; drawn only with the COOK chip usable.

**ORDER RUSH.** `Kitchen.rail(k)` (`studio/npc/Kitchen.luau`) lists tickets still on the rail. At 6 or more, one chime (existing
`Pass.Bell = "LiftDing"`) and a RUSH light over the rail; off at 3 or fewer. A look only: no timer, no penalty, no MOON. Light is
made at runtime and found by the rail's name (no Build change, to be checked).

**Files, new (owner mb2):** `.../ReplicatedStorage/DalbitLine/{LineRules,LineConfig,LineNames}.luau`;
`.../ServerScriptService/DalbitLine/{Line.server,LineSteps,LineRush}.luau`; `studio/player/client/LineHud.luau` (rings,
bars, RUSH light, glint); offline tests; the goal entry.
**Files, existing:** mb1: `DalbitWork/JobPress.luau` (a step seam: hold begin and end, FLIP time, finish carrying the mark),
`JobOffers`/`JobRules.offers` (hold shown as a ring), `WorkConfig` (read only), `DalbitProfile` stat seam, `Kit.Profile.Counters`,
`Catalogue.luau` (HEAD CHEF). Food owner (to be checked): `DalbitFood/FoodLay.luau` or `FoodTray.luau` (glint attribute on lay).
Read only: `GrillPiece`, `Kitchen`, `Kit.Food`.

**Depends on mb1's port:** JobPress, JobOffers, the Cook chip and PASS card, the shift event and profile seam. Startable now:
`LineRules` (pure), its tests, `LineRush` (reads Kitchen only).

**Questions (recommended first).**
1. Timing measured server-side as above; or client-measured (simpler, forgeable)?
2. Dish grade: all timed steps PERFECT; or by point total?
3. HEAD CHEF: keep 25 cook shifts OR add 40 PERFECT dishes (an either-or earn form, mb1 adds it); or perfect dishes only; or unchanged with a new title?
4. SIMMER green 3.0 to 3.8 s and FLIP in the grill's DONE stage; or looser bands?
5. RUSH: on at 6, off at 3, reuse LiftDing; or on and off at 6?
6. Glint: client sparkle a few seconds; or a Build prop (a MOONLIGHT turn)?
