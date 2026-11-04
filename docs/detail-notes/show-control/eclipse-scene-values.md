# ECLIPSE's scene values: a proposal for Kit.ClubLife.Show

A proposal for b1 to apply to `Kit.ClubLife.Show` (`studio/build/Kit.luau`), drafted for b2 (brief 41) at
`a359fe21`. It gives every scene of the catalogue its heads row (`ShowTypes.SceneSpec`), its planner fit
(`ShowTypes.SceneFit`), the scenes list and the transition window. No colour: the palette is frozen, and scenes
write colour nil (the venue's own). Kit is b1's to edit; this file changes no code.

## What b1 changes

- **Hoist ORBIT and HAMMER.** Move the existing `Orbit` and `Hammer` tables, unchanged, into two locals
  (`SHOW_ORBIT`, `SHOW_HAMMER`) just above `Kit.ClubLife.Show = table.freeze({`, and set `Orbit = SHOW_ORBIT` and
  `Hammer = SHOW_HAMMER` in the table. The ORBIT, HAMMER and MACHINE rows then read their knobs from them instead
  of copying the numbers.
- **Scenes**: all 17 ids, Baseline first (replacing `{ "Baseline" }`).
- **Fits**: Baseline, Orbit and Hammer keep Kit's values. The other 14 are added from the catalogue.
- **Specs** (new): one row per scene for the 16 scenes other than BASELINE.
- **TransitionBeats** (new): half a bar, `Kit.ClubLife.BarBeats / 2`.
- **Planner.PresetRevision**: set to 2. Kit's comment says it goes up by one on each change to the scene values,
  and the rows are such a change.

The adapter (`studio/club/client/EclipseShow.luau`) needs these changes before the new values do anything. That
is code work, outside this proposal:

- `scenesOf`'s `byName` table knows only Baseline, Orbit and Hammer. With the 17-scene list, `config` returns
  `InvalidInput` on the first other name. Build `byName` from every `ShowNames.SceneId` field.
- `ShowKit` needs the `Specs` and `TransitionBeats` fields.
- `config` turns each `Specs` row into a `SceneSpec`:
  - each name is a ShowNames field name: `ShowNames.Pattern[row.Pattern]`, `ShowNames.Grouping[...]`,
    `ShowNames.Envelope[...]` and `ShowNames.Transition[...]` for Entry and Exit;
  - `zoneId` is `EclipseShowNames.Zone.Pit` (`"pit"`), as for ORBIT and HAMMER today;
  - `mirror` is HAMMER's plane from `hammerOf` (the pit's middle line along its length, tolerances from
    `Hammer.CenterToleranceMeters` and `Hammer.MaximumMismatchMeters` over `MetersPerStud`) for each `MirrorPairs`
    row (MACHINE, HAMMER), nil for the others;
  - `rare` is the scene's `Fits[name].Rare`, so the catalogue's rarity is written once;
  - `extras` comes from the "Family extras" section below, nil until b2 fills it.
  `config` passes the specs as `ShowConfig.specs` and `TransitionBeats` as `ShowConfig.transitionBeats`.

## What each value controls

The catalogue's fields come verbatim from `studio/club/tests/show/fixtures/scenespecs.luau` (generated from
archive `examples/presets.json`, revision 1). Kit writes them as ShowNames field names: `"HoldFan"` for `hold_fan`,
`"MirrorPairs"` for `mirror_pairs`, `"DarkTravel"` for `dark_travel`.

| Kit field | SceneSpec field | What it controls | Source |
|---|---|---|---|
| Pattern | pattern | the head motion; Scenes maps it to its PatternFamily | catalogue |
| Grouping | grouping | how the 12 Aim heads group (Groupings.form) | catalogue |
| PeriodBeats | periodBeats | the geometry period in beats (a hold's, a march's step, a breath's) | catalogue; ORBIT `SHOW_ORBIT.PeriodBeats`, HAMMER `SHOW_HAMMER.HoldBeats` |
| Envelope | envelope | the intensity shape (Envelopes) | catalogue |
| Floor, Peak | floor, peak | the envelope's levels, shares of the calibrated maximum (under `HardMax`) | catalogue; ORBIT and HAMMER from their Kit tables |
| ActiveShare | activeShare | the share of heads lit, a stable subset per cue | catalogue for REST (3 of 12), NOCTURNE (5) and VOID (2); 1 elsewhere (answer 17) |
| Entry, Exit | entry, exit | the transition words at each cue boundary (Transitions) | catalogue |
| DurationBeats | durationBeats | the catalogue's nominal length: data only (a cue spans its phrase, answer 17), except CONVERGENCE, whose shrink runs over it | catalogue |
| (Fits.Rare) | rare | limited by `Planner.RareBudget` | catalogue, written once in Fits |
| (adapter) | zoneId | the zone the pattern plays over | `EclipseShowNames.Zone.Pit` |
| SpreadShare | spreadShare | the share of the pit's half size (16 by 33 studs) the pattern spans | ECLIPSE's knob; ORBIT `SHOW_ORBIT.RadiusShare`, HAMMER and MACHINE `SHOW_HAMMER.SpreadShare` |
| Groups | groups | the count neighbor_groups, spatial_banks and radial_sectors cut; the others ignore it (1 there) | ECLIPSE's knob |
| PulseEvery | pulseEvery | the pulsing envelopes' subdivision in beats, before the flash cap slows it | ECLIPSE's knob; HAMMER `SHOW_HAMMER.Every` |
| PulseWidth | pulseWidth | a pulse's width in beats; impact's decay constant | ECLIPSE's knob; HAMMER `SHOW_HAMMER.Width` |
| (adapter) | mirror | the plane mirror_pairs pairs across | `hammerOf`'s plane |
| (Family extras) | extras | family-specific numbers | b2 fills |

Values Kit already names, which the rows reference instead of copying:
- `Orbit.PeriodBeats`, `Floor`, `Peak` and `RadiusShare` in ORBIT's row;
- `Hammer.HoldBeats`, `Floor`, `Peak`, `SpreadShare`, `Every` and `Width` in HAMMER's row, and `SpreadShare` in
  MACHINE's;
- `Fits.Baseline`, `Fits.Orbit` and `Fits.Hammer`, kept as they are;
- `Kit.ClubLife.BarBeats` in TransitionBeats;
- `Hammer.CenterToleranceMeters`, `Hammer.MaximumMismatchMeters` and `MetersPerStud` in the mirror plane, through
  the adapter.

One behaviour change for b1 to know about: with a spec, ORBIT's light is Envelopes' `breathing` over its
PeriodBeats (32 beats), and OrbitFamily sets `breathBeats = periodBeats` too. `Orbit.BreathBeats` (16) stays for
the path without a spec only. The spec also gives ORBIT and HAMMER their catalogue transition words (morph, and
dark_travel into HAMMER) in place of the default crossfade.

Pulse knobs that apply to every scene:
- **PulseEvery is 1 beat for every pulsing scene.** ECLIPSE's tempos are 120 to 151 bpm, so a beat lasts 0.40 to
  0.50 s. `Kit.Detail.FLASH_MAX_RATE` is 3 a second, so a half-beat pulse (4 to 5 a second) would be doubled back
  to 1 beat by `Comfort.subdivision` anyway. A whole beat (2.0 to 2.5 a second) is the densest pulse that plays as
  written: the energy lean, as close to the cap as the cap allows.
- **Scenes whose envelope doesn't pulse** (steady, breathing, rising, falling) carry the tests' 1 and 0.22 (docs/12's
  paired-pulse example). Those envelopes ignore them. The values pass `Envelopes.valid`, and they are where to start
  if the envelope changes.

## The knobs per scene

| Scene | SpreadShare | Groups | PulseEvery | PulseWidth | Mirror | Reason |
|---|---|---|---|---|---|---|
| REST | 0.5 | 1 | 1 | 0.22 | no | three held beams resting in the pit's middle half: quiet, not reaching the rail |
| NOCTURNE | 0.7 | 1 | 1 | 0.22 | no | the tests' spread: five sparse arcs wide enough to read as drift across the floor |
| ORBIT | `SHOW_ORBIT.RadiusShare` (0.6) | 1 | 1 | 0.22 | no | today's ORBIT circle, unchanged |
| TIDAL | 0.85 | 2 | 1 | 0.22 | no | a broad wave over almost the whole pit; Tide reads only each head's slot, so Groups changes nothing with every head lit, and 2 cuts the pit's two halves along its length (6 and 6) |
| HYPNOSIS | 0.6 | 4 | 1 | 0.5 | no | four banks of 3 along the pit's length, neighbouring banks swinging against each other: a denser counter-swing than two banks; a soft half-beat pulse on every beat |
| MACHINE | `SHOW_HAMMER.SpreadShare` (0.8) | 1 | 1 | 0.5 | pit plane | HAMMER's reach, so the two mirror scenes match; the sides take turns each beat with a half-beat stab between moves (the march holds the floor while it moves) |
| HAMMER | `SHOW_HAMMER.SpreadShare` (0.8) | 1 | `SHOW_HAMMER.Every` (1) | `SHOW_HAMMER.Width` (0.22) | pit plane | today's HAMMER, unchanged |
| FRACTURE | 0.9 | 4 | 1 | 0.22 | no | four shards of 3 round the pit (6 groups would be pairs, which read as HAMMER); a wide, broken fan; sharp hits on the events, never closer than a beat |
| CONVERGENCE | 0.35 | 1 | 1 | 0.22 | no | the widest start whose spiral runs without being lowered at the fastest tempo: measured, 0.4 is lowered at 151 bpm, and 0.5 or more at 120 bpm too |
| VOID | 0.3 | 1 | 1 | 0.22 | no | two near-dark beams held close to the pit's centre |
| BLOOM | 0.95 | 4 | 1 | 0.5 | no | four sectors of 3 (one outer head, one inner and one flood each); the crown opens almost to the rim; a soft pulse on every beat |
| IGNITION | 0.9 | 1 | 1 | 0.25 | no | the widest fan whose rim beams still meet the floor within Throw (a forced sweep over all ten tracks: 0.9 has no fallback, 0.95 has 1,744); a quarter-beat decay, sharp on each beat |
| SUPERNOVA | 0.85 | 4 | 1 | 0.35 | no | the crown as near the rim as its beams still meet the floor within Throw (the same sweep: 0.85 has no fallback, 0.9 has 4,755), over four sectors of 3; a longer decay than IGNITION's, so the crown stays bright between hits |
| AFTERGLOW | 0.7 | 1 | 1 | 0.22 | no | TIDAL's wave, narrower, settling after the peak |
| COUNTERPOINT | 0.8 | 1 | 1 | 0.22 | no | wider than ORBIT's 0.6, so the two orbit scenes read apart; 0.85 was lowered on half the heads at both tempos measured |
| FINALE | 0.9 | 4 | 1 | 0.22 | no | BLOOM's four sectors, a little narrower, under the falling light |

"Lowered" means the family's own rate check slowed or shrank the motion, and every frame carried reason
`Downgraded` (I12). In the table it marks a spread the heads' caps can't follow.

## Fits

`Energy` and `Fluidity` are the catalogue's `feature_center` and `Rare` is its `rare`, as
`studio/club/tests/show/scenerules.luau`'s `FITS` table uses them. Baseline keeps Kit's 0.6 and 0.6; that test uses
0.5 and 0.5 for its own runs.

| Scene | Energy | Fluidity | Rare |
|---|---|---|---|
| BASELINE | 0.6 (Kit's) | 0.6 (Kit's) | false |
| REST | 0.08 | 0.9 | false |
| NOCTURNE | 0.18 | 0.95 | false |
| ORBIT | 0.4 (Kit's) | 0.95 (Kit's) | false |
| TIDAL | 0.5 | 0.9 | false |
| HYPNOSIS | 0.55 | 0.65 | false |
| MACHINE | 0.78 | 0.25 | false |
| HAMMER | 0.9 (Kit's) | 0.12 (Kit's) | false |
| FRACTURE | 0.8 | 0.3 | false |
| CONVERGENCE | 0.65 | 0.45 | false |
| VOID | 0.08 | 0.7 | false |
| BLOOM | 0.92 | 0.85 | false |
| IGNITION | 0.98 | 0.35 | false |
| SUPERNOVA | 1 | 0.5 | true |
| AFTERGLOW | 0.35 | 0.95 | false |
| COUNTERPOINT | 0.65 | 0.7 | false |
| FINALE | 0.55 | 0.8 | false |

## Transition window

`TransitionBeats = Kit.ClubLife.BarBeats / 2` (2 beats), each boundary's window in beats:
- Half a bar keeps each change on the bar's grid, and a dark_travel move gets 0.79 s to cross in the dark at
  151 bpm.
- A shorter window would rush those moves. A longer one would blur the club's tight changes.
- The core clips a window to half the shorter neighbouring cue, so IGNITION's 4 beats keep 2 either side.
- The value is the core's own default (`Transitions.DEFAULT_BEATS`), but Kit derives it from the bar, so a change
  is ECLIPSE's to make in Kit.

## Family extras (b2 fills)

> **Placeholder.** At `a359fe21` no PatternFamily exports an extras key (`SceneSpec.extras` is read by none), so
> every row's `Extras` is nil. When a family exports its names, b2 adds them here, per scene, keyed by the names
> that family's module exports, with a reason each. The adapter passes them through as `SceneSpec.extras`.

| Scene | Extras key | Value | Reason |
|---|---|---|---|
| (b2 fills) | | | |

## How the values were checked

I wrote a checker as an untracked test under `studio/club/tests/show/` and ran it through
`studio/gates/luau_bundle.py ... kit studio/npc/tests/kit.luau` on the real Plan and Kit. Then I removed it (a
copy is in the helper's scratchpad, not committed). It loaded the block below with `SHOW_ORBIT` and `SHOW_HAMMER`
bound to Kit's `Orbit` and `Hammer`. It turned each row into a SceneSpec as the adapter would (ShowNames lookups,
the pit zone, `hammerOf`'s plane for MirrorPairs, rare from Fits), and found:

- every catalogue field equals the fixture's row;
- `Scenes.valid` passes for all 16;
- `Groupings.form` on `EclipseManifest.build(Plan, Kit)` forms each asked grouping with no reason:
  - 12 Aim heads, the pit's half size 16 by 33 studs (long along z, so the mirror plane's normal is x);
  - mirror_pairs: 7 and 5 (two heads on the plane stay solo);
  - neighbor_groups, radial_sectors and HYPNOSIS's spatial_banks: 3 each in 4 groups;
  - TIDAL's banks: 6 and 6;
- the lit counts: REST 3, NOCTURNE 5, VOID 2, and 12 elsewhere;
- `EclipseShow.config` for a TrackData track, given these scenes, fits, specs and TransitionBeats, compiles through
  `ShowCore.new` for all ten logged ECLIPSE tracks;
- `evaluateForced` of every scene on every logged track (song time 10 to 170 s in 0.37 s steps, the flash cap
  `Kit.Detail.FLASH_MAX_RATE`, no reduced motion) gives no reason on any head.

## The block

Paste at `Kit.ClubLife.Show` (`studio/build/Kit.luau`). The two locals go just above `Kit.ClubLife.Show =
table.freeze({`, holding today's `Orbit` and `Hammer` tables unchanged. The fields go inside the table:
- `Scenes` and `Fits` replace today's;
- `Orbit = SHOW_ORBIT` and `Hammer = SHOW_HAMMER` replace the inline tables;
- `Specs` and `TransitionBeats` are new;
- `Planner.PresetRevision` becomes 2.

```lua
local SHOW_ORBIT = table.freeze({ PeriodBeats = 32, RadiusShare = 0.6, Floor = 0.3, Peak = 0.5, BreathBeats = 16 })
local SHOW_HAMMER = table.freeze({
	HoldBeats = 8,
	SpreadShare = 0.8,
	CenterToleranceMeters = 1e-5,
	MaximumMismatchMeters = 2,
	Floor = 0.12,
	Peak = 0.95,
	Every = 1,
	Width = 0.22,
})

-- inside Kit.ClubLife.Show = table.freeze({ ... }):
	Orbit = SHOW_ORBIT,
	Hammer = SHOW_HAMMER,
	-- the scenes the core may pick per phrase, by their Show/ShowNames.SceneId field names: every scene of the
	-- catalogue and Baseline, today's look
	Scenes = table.freeze({
		"Baseline", "Rest", "Nocturne", "Orbit", "Tidal", "Hypnosis", "Machine", "Hammer", "Fracture", "Convergence",
		"Void", "Bloom", "Ignition", "Supernova", "Afterglow", "Counterpoint", "Finale",
	}),
	-- each scene's fit for the per-phrase planner, by ShowNames.SceneId field name: Energy and Fluidity 0..1 (the
	-- archive's presets.json feature centres; Baseline, today's scan, sits mid on both), Rare limited by the plan's
	-- rare budget and the catalogue's rarity (SceneSpec.rare reads it)
	Fits = table.freeze({
		Baseline = table.freeze({ Energy = 0.6, Fluidity = 0.6, Rare = false }),
		Rest = table.freeze({ Energy = 0.08, Fluidity = 0.9, Rare = false }),
		Nocturne = table.freeze({ Energy = 0.18, Fluidity = 0.95, Rare = false }),
		Orbit = table.freeze({ Energy = 0.4, Fluidity = 0.95, Rare = false }),
		Tidal = table.freeze({ Energy = 0.5, Fluidity = 0.9, Rare = false }),
		Hypnosis = table.freeze({ Energy = 0.55, Fluidity = 0.65, Rare = false }),
		Machine = table.freeze({ Energy = 0.78, Fluidity = 0.25, Rare = false }),
		Hammer = table.freeze({ Energy = 0.9, Fluidity = 0.12, Rare = false }),
		Fracture = table.freeze({ Energy = 0.8, Fluidity = 0.3, Rare = false }),
		Convergence = table.freeze({ Energy = 0.65, Fluidity = 0.45, Rare = false }),
		Void = table.freeze({ Energy = 0.08, Fluidity = 0.7, Rare = false }),
		Bloom = table.freeze({ Energy = 0.92, Fluidity = 0.85, Rare = false }),
		Ignition = table.freeze({ Energy = 0.98, Fluidity = 0.35, Rare = false }),
		Supernova = table.freeze({ Energy = 1, Fluidity = 0.5, Rare = true }),
		Afterglow = table.freeze({ Energy = 0.35, Fluidity = 0.95, Rare = false }),
		Counterpoint = table.freeze({ Energy = 0.65, Fluidity = 0.7, Rare = false }),
		Finale = table.freeze({ Energy = 0.55, Fluidity = 0.8, Rare = false }),
	}),
	-- each scene's heads row (Show/ShowTypes.SceneSpec), by ShowNames.SceneId field name, every name a ShowNames field
	-- name (Pattern, Grouping, Envelope, Transition): the catalogue's row (archive examples/presets.json, through
	-- studio/club/tests/show/fixtures/scenespecs.luau; ActiveShare the catalogue's for Rest, Nocturne and Void and 1
	-- elsewhere, brief 41 answer 17) and ECLIPSE's knobs: SpreadShare of the pit's half size, Groups for the groupings
	-- that cut groups, the pulses' PulseEvery and PulseWidth in beats. The adapter adds the pit zone to each, HAMMER's
	-- mirror plane to each MirrorPairs row, and the scene's Fits Rare
	Specs = table.freeze({
		Rest = table.freeze({
			Pattern = "Hold", Grouping = "All", PeriodBeats = 64, Envelope = "Steady", Floor = 0.12, Peak = 0.2,
			ActiveShare = 0.25, Entry = "Crossfade", Exit = "Crossfade", DurationBeats = 32,
			SpreadShare = 0.5, Groups = 1, PulseEvery = 1, PulseWidth = 0.22,
		}),
		Nocturne = table.freeze({
			Pattern = "DriftingArcs", Grouping = "Distributed", PeriodBeats = 64, Envelope = "Steady", Floor = 0.1,
			Peak = 0.25, ActiveShare = 0.4, Entry = "Crossfade", Exit = "Morph", DurationBeats = 32,
			SpreadShare = 0.7, Groups = 1, PulseEvery = 1, PulseWidth = 0.22,
		}),
		Orbit = table.freeze({
			Pattern = "Orbit", Grouping = "Distributed", PeriodBeats = SHOW_ORBIT.PeriodBeats, Envelope = "Breathing",
			Floor = SHOW_ORBIT.Floor, Peak = SHOW_ORBIT.Peak, ActiveShare = 1, Entry = "Morph", Exit = "Morph",
			DurationBeats = 32,
			SpreadShare = SHOW_ORBIT.RadiusShare, Groups = 1, PulseEvery = 1, PulseWidth = 0.22,
		}),
		Tidal = table.freeze({
			Pattern = "Tidal", Grouping = "SpatialBanks", PeriodBeats = 32, Envelope = "Breathing", Floor = 0.35,
			Peak = 0.6, ActiveShare = 1, Entry = "Morph", Exit = "Collapse", DurationBeats = 32,
			SpreadShare = 0.85, Groups = 2, PulseEvery = 1, PulseWidth = 0.22,
		}),
		Hypnosis = table.freeze({
			Pattern = "Pendulum", Grouping = "SpatialBanks", PeriodBeats = 16, Envelope = "SoftPulse", Floor = 0.3,
			Peak = 0.55, ActiveShare = 1, Entry = "Morph", Exit = "Crossfade", DurationBeats = 32,
			SpreadShare = 0.6, Groups = 4, PulseEvery = 1, PulseWidth = 0.5,
		}),
		Machine = table.freeze({
			Pattern = "MechanicalMarch", Grouping = "MirrorPairs", PeriodBeats = 8, Envelope = "Alternating",
			Floor = 0.12, Peak = 0.75, ActiveShare = 1, Entry = "DarkTravel", Exit = "Freeze", DurationBeats = 32,
			SpreadShare = SHOW_HAMMER.SpreadShare, Groups = 1, PulseEvery = 1, PulseWidth = 0.5,
		}),
		Hammer = table.freeze({
			Pattern = "HoldFan", Grouping = "MirrorPairs", PeriodBeats = SHOW_HAMMER.HoldBeats, Envelope = "PairedPulse",
			Floor = SHOW_HAMMER.Floor, Peak = SHOW_HAMMER.Peak, ActiveShare = 1, Entry = "DarkTravel", Exit = "Morph",
			DurationBeats = 32,
			SpreadShare = SHOW_HAMMER.SpreadShare, Groups = 1, PulseEvery = SHOW_HAMMER.Every,
			PulseWidth = SHOW_HAMMER.Width,
		}),
		Fracture = table.freeze({
			Pattern = "HoldFan", Grouping = "NeighborGroups", PeriodBeats = 8, Envelope = "EventPulse", Floor = 0.1,
			Peak = 0.8, ActiveShare = 1, Entry = "Crossfade", Exit = "Crossfade", DurationBeats = 32,
			SpreadShare = 0.9, Groups = 4, PulseEvery = 1, PulseWidth = 0.22,
		}),
		Convergence = table.freeze({
			Pattern = "ConvergingSpiral", Grouping = "Distributed", PeriodBeats = 16, Envelope = "Rising", Floor = 0.2,
			Peak = 0.75, ActiveShare = 1, Entry = "Collapse", Exit = "DarkTravel", DurationBeats = 32,
			SpreadShare = 0.35, Groups = 1, PulseEvery = 1, PulseWidth = 0.22,
		}),
		Void = table.freeze({
			Pattern = "Hold", Grouping = "All", PeriodBeats = 16, Envelope = "Steady", Floor = 0, Peak = 0.06,
			ActiveShare = 0.1, Entry = "LayerRemoval", Exit = "BlackoutReveal", DurationBeats = 8,
			SpreadShare = 0.3, Groups = 1, PulseEvery = 1, PulseWidth = 0.22,
		}),
		Bloom = table.freeze({
			Pattern = "BreathingCrown", Grouping = "RadialSectors", PeriodBeats = 16, Envelope = "SoftPulse",
			Floor = 0.65, Peak = 0.95, ActiveShare = 1, Entry = "Expansion", Exit = "Morph", DurationBeats = 32,
			SpreadShare = 0.95, Groups = 4, PulseEvery = 1, PulseWidth = 0.5,
		}),
		Ignition = table.freeze({
			Pattern = "HoldFan", Grouping = "All", PeriodBeats = 4, Envelope = "Impact", Floor = 0.3, Peak = 1,
			ActiveShare = 1, Entry = "BlackoutReveal", Exit = "Crossfade", DurationBeats = 4,
			SpreadShare = 0.9, Groups = 1, PulseEvery = 1, PulseWidth = 0.25,
		}),
		Supernova = table.freeze({
			Pattern = "RadialCrown", Grouping = "RadialSectors", PeriodBeats = 4, Envelope = "Impact", Floor = 0.65,
			Peak = 1, ActiveShare = 1, Entry = "BlackoutReveal", Exit = "LayerRemoval", DurationBeats = 8,
			SpreadShare = 0.85, Groups = 4, PulseEvery = 1, PulseWidth = 0.35,
		}),
		Afterglow = table.freeze({
			Pattern = "Tidal", Grouping = "Distributed", PeriodBeats = 32, Envelope = "Steady", Floor = 0.25,
			Peak = 0.45, ActiveShare = 1, Entry = "Morph", Exit = "Crossfade", DurationBeats = 32,
			SpreadShare = 0.7, Groups = 1, PulseEvery = 1, PulseWidth = 0.22,
		}),
		Counterpoint = table.freeze({
			Pattern = "Orbit", Grouping = "Distributed", PeriodBeats = 32, Envelope = "Steady", Floor = 0.25,
			Peak = 0.6, ActiveShare = 1, Entry = "Crossfade", Exit = "Crossfade", DurationBeats = 32,
			SpreadShare = 0.8, Groups = 1, PulseEvery = 1, PulseWidth = 0.22,
		}),
		Finale = table.freeze({
			Pattern = "BreathingCrown", Grouping = "RadialSectors", PeriodBeats = 32, Envelope = "Falling",
			Floor = 0.2, Peak = 0.8, ActiveShare = 1, Entry = "Expansion", Exit = "LayerRemoval", DurationBeats = 32,
			SpreadShare = 0.9, Groups = 4, PulseEvery = 1, PulseWidth = 0.22,
		}),
	}),
	-- each cue boundary's transition window in beats (Show/Transitions; the core clips it to half the shorter
	-- neighbouring cue, so IGNITION's 4 beats keep 2 either side): half a bar
	TransitionBeats = Kit.ClubLife.BarBeats / 2,
```
