# The hall booth's gear, remodelled (brief 61 item 94): proposal

cdj-designer, 2026-11-11. Design only. The research behind it is in `cdj-research.md` (beside this file), and the
panel it matches is in `djui2/project/`.

## Today

- **Where.** `PropZones.Main.Hall` (`studio/build/Build/init.luau` about line 4613) builds `Props.djGear` centred on
  `Plan.DJ_CONSOLE`:
  - the console is x 58 to 78, y 10 to 15;
  - its top is `Plan.Z_MAIN + DJ_PLINTH + COUNTER_Z`, which is 4.6 over the main floor;
  - the DJ stands at `DJ_SPOT` (68, 7), on the south side, facing north to the hall.
- **What it is: six parts.**
  - Two decks: a `Hood` block 3.2 x 2.6 x 0.3 with a `Stainless` platter disc of radius 1.
  - A `Hood` mixer 2 x 2.6 x 0.4 with one brass fader strip.
  - The whole row is 9 studs wide.
- **Shared code.** `Props.mixer` and `D.DECK_D` are shared with ECLIPSE's `Club.djGear`, which asserts the mixer's
  top. `Props.deck` and `Props.djGear` are hall-only.

## Proposal

### Ownership: a separate hall constructor

- A new hall-only constructor, `Build/HallGear.luau` (`HallGear.layout()` pure, `HallGear.build(m, x, y, z)`),
  replaces `Props.djGear` and `Props.deck` in `PropZones.Main.Hall`. Those two are retired, since nothing else calls
  them.
- `Props.mixer`, `D.DECK_*`, `D.MIXER_*` and everything ECLIPSE reads stay byte-identical.
- So ECLIPSE's deck stays as item 60 says. No club or Hanmadang stage, fixture or movement input changes, and the
  movement-data procedure doesn't apply.
- Every dimension is a new `Kit.HallGear` value, derived and never copied:
  - each unit's real size in mm (from the spec sheets in `cdj-research.md`);
  - `Scale`;
  - `StudsPerMetre`, derived from the avatar height, which README section 2 gives as 5.5 studs, and an assumed
    1.75 m adult.

### Scale

- **1 stud is about 0.32 m**, so real gear would be about 3.4 studs across the row: too small to read from the hall.
  ECLIPSE's gear is drawn at about 2x real.
- **Proposed:** plan size 2x real. Height 1.4x real, so the tops stay low enough for the hall DJ's `DjDecks` hands
  loop (the NPC HallDj's `Dj` role plays `DjDecks`, `DjHeadphone` and `DjHandsUp`, Kit `Npc` work animations). The Play capture checks the hands.

| Unit | Real (mm, W x D x H) | In studs at 2x plan, 1.4x height |
|---|---|---|
| Player (x2) | 329 x 453 x 118 (spec page) | 2.07 x 2.85 x 0.52 |
| Jog | 206 diameter | 1.30 diameter |
| Mixer | 407 x 458 x 108 (review) | Hall 2-channel width 1.60, then 2.88 x 0.48 |

- **The row:** 2.07 + 0.2 + 1.60 + 0.2 + 2.07, which is **6.1 studs** across, centred on x 68.
- **Its near edge** is `EQUIP_INSET` (0.4) in from the console's DJ edge, at y 10.4. Its far edge is at y 13.3, which
  leaves 1.7 studs to the brass-lined hall face.
- The row is narrower than today's 9 studs. The freed console top is where the headphones lie and a B2B guest stands
  (section 1 of the workflow).

### Forms: one player, built of parts

| Element | Form | Finish (house Kit, no new finish) |
|---|---|---|
| **Body** | Box with a 45-degree chamfer wedge along the near edge (the player's sloped front lip), on four 0.06 feet | `Hood` (matte black) |
| **Top plate** | Inset 0.04 from the edges, 0.03 proud | `Grate` metal (dark graphite: the metal top plate, without the brand's silver) |
| **Screen hood and screen** | At the far edge, a 1.25 x 0.70 face tilted 25 degrees toward the DJ on a wedge riser. The face is a thin part carrying the screen SurfaceGui | `Hood`. Black face. The light is the gui's, not Neon |
| **Jog** | A 1.30 base disc, a 0.02 brass rim ring 0.04 wider, a ribbed platter (the disc plus 24 shallow radial ribs as one decor union, counted as 1 part; Build already makes decor unions, for example `Fitout`'s brass rim line), and a centre-display plate 0.62 across carrying the jog gui | `Hood`, `Brass`, `Grate` |
| **Transport and pads** | Six caps in the panel's 2x3 grid left of the jog. The left column is LOAD, CUE and PLAY, so CUE sits over PLAY at the bottom-left. The right column is SYNC, LOOP 4 and LOOP 8. LOAD, CUE, PLAY and SYNC are 0.26 round caps; LOOP 4 and LOOP 8 are 0.24 square pads, as on the panel | `Hood` caps. The state rings come from the top-plate gui |
| **Tempo fader** | A 0.08 slot right of the jog, 1.1 long, and a 0.16 cap. A brass centre tick | `Grate` slot, `Hood` cap, `Brass` |
| **Browse knob** | One 0.10 knob beside the screen | `Hood` |
| **Rear** | Two jack blocks and a cable tube to the mixer (as `Club.djGear`'s tube) | `Hood`, cable as ECLIPSE's |

### Forms: the mixer (two channels, as the panel)

| Element | Form | Finish |
|---|---|---|
| **Body, chamfer, top plate** | As the player | `Hood`, `Grate` |
| **Display** | A 1.0 x 0.30 window at the far edge, with the house mark | Black face with a SurfaceGui |
| **Per channel** | HIGH, MID, LOW and FILTER knobs in the panel's 2x2 grid, each a cap and a pointer (2 parts); the HEADPHONE cue cap under them; the fader slot and cap; a meter window beside the fader, the two meters side by side in the middle (one thin face each, lit by the gui) | `Hood`, `Grate`, `Brass` pointers |
| **Master** | The crossfader slot and cap along the near edge; the HEADPHONE LEVEL knob | Same |
| **Wordmark** | 달빛 MOONLIGHT in brass on the mixer's front lip, through the house wordmark helper (`Fitout.wordmark`, the hall's existing mark) | `Brass` |

Headphones lie on the console beside player B: band, two cups and a cable, as the ECLIPSE gear's are.

### Light: SurfaceGuis only, no Neon

- README section 7 keeps LED white Neon for ECLIPSE and the stadium, and the hall is stone, oak and brass. So every
  "LED" on this gear is a self-lit SurfaceGui in `Kit.Display`'s colours: `LightInfluence` 0, as the lift displays
  and the city screens already are in the world (README "City screens").
- One gui per surface:
  - the player screen;
  - the jog centre;
  - a top-plate gui per player: the jog's on-air ring, and the rings of PLAY, CUE and the pads;
  - the mixer display;
  - the meter window per channel.
- **The flash rule** is ECLIPSE's `DjScreenLevels` rule: bars change length only, and backings never change.

### What it shows live

A new `DalbitMix` client script, `MixBooth.client`, reads `ReplicatedStorage.HallMix` (the same state the panel reads)
and draws for every player near the booth.

| Surface | Shows |
|---|---|
| **Player screen** | The 3-band scrolling waveform (16 s window, playhead a third in, beat ticks and phrase marks), the overview under it, then BPM and tempo % to one decimal and the time left, in `Kit.Display` text sizes |
| **Jog centre** | The deck letter, the time left, the cue notch and the position notch (one turn per 1.8 s while playing). An empty deck shows the house crescent |
| **Jog ring** | Lit while the deck is on air |
| **PLAY, CUE and pads** | Lit while playing, while paused on the cue, and while a loop is in |
| **Mixer meters** | Pre-fader, from the judge's deck level (never client audio) |
| **Mixer display** | Idle: the crescent and MOONLIGHT. With a player DJ: ON THE DECKS and the name, as the hall strip |
| **Moving caps (addition)** | The channel faders, crossfader, tempo caps and knob pointers move to the state on each client (local CFrames, nothing replicated). This is about 16 parts' CFrames at the state's 10 Hz, only while the booth is streamed in |

- **(Addition)** With no player DJ (the house playlist, or the NPC HallDj), the screens could show the house track's
  waveform. That needs the hall zone's track and position, which `HallMix` doesn't carry, so the client would read them
  from `SoundSync`. Without this addition the screens show the crescent and the rings rest.
- Nothing shows a rating: CLEAN, SMOOTH and ROUGH stay DJ-only (item 67).

### Part count

| Group | Parts |
|---|---|
| Each player: body, chamfer, top plate, 4 feet, screen riser and face, jog base, rim, platter, centre plate, 6 transport and pad caps, tempo slot, cap and tick, browse knob, 2 jacks, gui plane | 26 |
| Two players | 52 |
| Mixer: body, chamfer, top plate, display; 2 channels x (8 knob parts + cue + slot + cap + meter face = 12); crossfader slot and cap; HEADPHONE LEVEL (2); wordmark (`Fitout.wordmark`'s parts, about 2) | 34 |
| Cables (3 tubes) and headphones (4) | 7 |
| **Total** | **about 93 parts**, against 6 today; the part cap (about 500,000) is unaffected |

### Detail over low poly (the user's rule)

Today the gear is three boxes and two discs. The proposal gives each unit:
- a chamfered lip;
- an inset metal top plate;
- feet;
- a tilted screen;
- a three-layer jog with a brass rim and ribbed platter;
- real control caps in the panel's places;
- jacks and cables;
- the brass house mark.

The light is drawn and live, not painted. Each control the panel has, the gear has in the same arrangement (the 2x3 grid left of the jog, tempo to its right, the
2x2 knobs, HEADPHONE under them, the meters in the middle), so the booth reads as the instrument the DJ is playing.

### Owner, merge and the MOONLIGHT turn

- **Build** (`HallGear.luau`, the `Kit.HallGear` values, the `PropZones.Main.Hall` call and the part names in a
  `BuildNames` table) is `studio/build`: b6's area.
  - It merges to main only at its owner's MOONLIGHT Build turn (CLAUDE.md, `docs/ops/rules.md` "When studio/build
    merges").
  - The turn's expected diff: the `DjGear` chunk in the hall props, from 6 parts to about 93, and nothing else.
- **The live client** (`MixBooth.client` and a pure `MixBoothLayout` with offline tests) is DalbitMix, mb2's area. It
  merges code-only. It finds the gear by the tagged names and does nothing until the Build turn has landed.
- The rebuild brief lists every `studio/build` change on main since the last live build.
- Workspace.README section 5 (the hall paragraph that today says "two decks and a mixer on it") is rewritten in the
  same turn.
- No ECLIPSE, Hanmadang or stadium input changes, so director-1 isn't involved.

### Open for the user

1. **The 3-band waveform on the booth's screens.** Item 90 opened colour for the panel's waveforms only.
   Recommended: yes, the same values on the gear's screens, booth screens only.
2. **The moving caps (addition).** Recommended: yes. They are cheap, local, and make the booth read as live.
3. **Idle screens (addition).** Recommended: yes, the house track's waveform from `SoundSync` while no player DJs.
4. **Scale.** Recommended: 2x plan and 1.4x height, so the hands loop still fits. The alternative is today's
   footprint, about 2.7x.
