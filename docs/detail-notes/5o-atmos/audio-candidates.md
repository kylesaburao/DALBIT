# 5o audio candidates (Roblox audio library): atmosphere

Candidate sounds for phase 5o's atmosphere (a 2100 Seoul street district at the base of the megatower, a lift ride, an open-air sky garden), found by web research only (no Studio tool was called). The method is the one in `docs/detail-notes/5d/audio-candidates.md`, section "Method": toolbox-service v2 search for ids, titles, artists and durations, and the v1 `items/details` API for exact names, descriptions and the free/published flags, both unauthenticated. Results were filtered to the four library creators (ProSoundEffects 7462895450, DistrokidOfficial 7135127272, APMOfficial 7462718749, Roblox) and no user upload is listed. Every id below was checked against the details API: it resolves, is published, purchasable and free (`fiatProduct.isFree`, `published`, `purchasable` all true). Nothing was auditioned: fit is judged from the library's description, title, album and duration. Durations are the API's rounded whole seconds; where the Pro Sound Effects text gives a decimal I quote it. Roblox's own account turned up no recordings for these categories.

## Findings to read first

- Pedestrian crossing signal (category 5) is a gap. Nothing in the licensed set is a walk signal, Korean or Japanese. Every search (pedestrian, crosswalk, crossing signal, walk signal, Shibuya, traffic signal) returns only DistroKid songs with those words in the title. The rows in section 5 are stand-ins; the Japanese "cuckoo" signal is best imitated with the single Cuckoo Clock call, a mechanical clock, so test it before committing. The cleanest route is the 0.8 s Scanner Beeps tone repeated by a script, or the slow console beep loop at low volume.
- Wind (category 7) has nothing recorded at altitude and nothing perfectly steady. Every Pro Sound Effects wind is a gusting recording (desert, Barstow). The in-use Kit.Sound.Assets.Wind (9114057128) is still the best fit and its 92 s length is the least repetitive. "Howling Wind" (81404060588532, DistroKid Human Sound Recorder, 147 s) sounds like storm by title; avoid it for a steady rooftop.
- Electric car loop (category 6): there is no electric-car or tyre-roll loop. The Pro Sound Effects "Electric Car Pass By" files are 2 to 6 s one-shots. The in-use air taxi hum (Kit.Sound.Assets.TaxiHum, TaxiHumAlt) is the closest steady electric hum. The other rows are steady interior hums or rolling-wheel loops used as stand-ins.
- Street traffic, ground level (category 3): the in-use Traffic (Japanese Traffic 3, 9112798079) is a hotel 5th-floor perspective with a distant train, a car start and a helicopter, so it reads as above the street, not at it. For a ground-level bed use Las Vegas Traffic 2 (sparse vehicles) or Distant City Traffic 3 (quiet wash). Neither is an electric-vehicle recording, and "Distant City Traffic" is a Los Angeles hilltop recording with wind and birds in it. Many of the longer traffic files (Freeway, Chicago, New York, Traffic Ca, Chinese Traffic) have horns or a busy road and were left out.
- Pedestrian crowd outdoors (category 4): the walla ids already in Kit.Sound.Assets are all indoor (WallaDining, WallaUmbra, BarWalla), so none fits outdoors. The Street Crowd files say "Spanish" in the description, so words may be audible; the Gas Town and Theater Crowd (Tokyo, Japanese walla) rows are less likely to carry clear English. None is Korean.
- Lift ride hum (category 1): there is no clean modern lift motor loop. The real lift recordings (Elevator Carolco, New York City 150 West End Avenue, Elevator Door Open Close) carry door, bell, creak and voice events and are not loop-tagged; the Freight Elevator files are clunky. The steady hums (Shuttle Craft Interior, Ventilator, Command Room Tone) loop cleanly but are not lifts, which is fine for a quiet scenery lift.
- Same-name traps: "Crickets Night 1" exists as 9112764546 (Westwood, distant freeway, plain crickets, 36 s) and as 9112765304 (Heavy Activity, 56 s, dense); the heavy one is not gentle. "Water Fountain 1" and "2" exist as Huntington Park (outdoor, close, birds in some) and as Caesar's Palace Forum (9120557629, 9120557693, crowd voices): use only the Huntington Park ids. "Elevator Door Open Close 1" has several ids with different contents (a waiting-outside loop, a ride with voices). Check the id, not the name.
- "Elevator Hums" (104371597193539, DistroKid, Calirar) and "Elevators Humming" (71239326404172, DistroKid, In Between) are music tracks (dance and R&B genre tags, 260 s and 324 s), not lift recordings. "Night Insects Orchestra" (APM, 1836177533 and its short edits) is from the GRM Laboratory album, an experimental piece, not a field recording. None of these three is listed as a candidate.
- Pro Sound Effects "Restaurant Kitchen 1" and "2" (9112863057, 9112863088) are still the mislabelled surgery-lab ambiences from the 5d file; they show up in lift hum searches and must not be used.
- Chimes: the Pro Sound Effects "Elevator Bell Synth Chimes" files are a "group of tones, up and down", so they are a soft multi-tone chime, which fits two-tone. A true single ding is the APM "Musical Doorbell (d)" or the synth ding.
- Ids already in use under Kit.Sound.Assets are marked "in use" and are reused where they fit: LiftDing, LobbyHum, Wind, Gusts, Traffic, TaxiHum, TaxiHumAlt, Water. All of them resolve and are free.

## 1. Lift car ride hum

Smooth, quiet, loopable; about 8 to 10 s of ride is played, so any of these can be started at an offset.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9119131979 | Shuttle Craft Mid Size Interior 1 (SFX) | Pro Sound Effects | 36 | Constant slow cruise, airy roar, tonal hum, 36.0 s. A steady cabin hum with no events; best loop. | resolves; contents not auditioned |
| 9120406603 | Ventilator Deep Rumble Airy Churn And Tone 1 (SFX) | Pro Sound Effects | 36 | Deep rumble with airy churn and tone, 36.0 s; a duct or shaft hum. | resolves; contents not auditioned |
| 9125446564 | Command Room Tone Deep Air Conditioning Hum  (SFX) | Pro Sound Effects | 35 | Deep air-conditioning hum, resonant, light machine whine, 34.6 s. | in use (Kit.Sound LobbyHum), resolves |
| 9112812234 | Landing Craft Interior 2 (SFX) | Pro Sound Effects | 36 | Air-cushion craft interior, constant hum and hiss, loop, 36.0 s; louder and hissier than the shuttle. | resolves; contents not auditioned |
| 9125710803 | New York City 150 West End Avenue Elevator B (SFX) | Pro Sound Effects | 47 | Real lift: interior run, high-speed cable, bell, doors, early morning, 46.9 s. Has a bell and door events, so cut to the ride section. | resolves; contents not auditioned |
| 9114304416 | Elevator Door Open Close 1 (SFX) | Pro Sound Effects | 31 | Lift riding, door open and close, distant activity, 31.0 s; real cabin but not a loop and has door events. | resolves; contents not auditioned |

## 2. Lift arrival chime

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9114302479 | Elevator Bell Synth Chimes 11 (SFX) | Pro Sound Effects | 3 | Synth chimes, group of tones up and down, 2.9 s; a soft multi-tone chime with no door noise. | in use (Kit.Sound LiftDing), resolves |
| 9114302628 | Elevator Bell Synth Chimes 12 (SFX) | Pro Sound Effects | 3 | Same family, 2.8 s. | resolves; contents not auditioned |
| 9114301515 | Elevator Bell Synth Chimes 2 (SFX) | Pro Sound Effects | 2 | Same family, 2.4 s; shortest. | resolves; contents not auditioned |
| 9114302200 | Elevator Bell Synth Chimes 4 (SFX) | Pro Sound Effects | 3 | Same family, 3.0 s; the alt for a second lift so neighbours differ. | resolves; contents not auditioned |
| 1840084286 | Musical Doorbell (d) | APM Music (Juice Music, Logos Links Stings and Musical FX) | 3 | "Single door chime", 3 s; a single soft ding. | resolves; contents not auditioned |
| 9126073318 | Synth Sparkle Tone High Pitch Bell Tone Ding (SFX) | Pro Sound Effects | 2 | High-pitched synth bell ding, UI style, 1.6 s; brighter and more sci-fi. | resolves; contents not auditioned |

## 3. Street traffic bed at ground level

None is an electric-vehicle recording; all are loop-tagged. Low-pass in engine to soften.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9112822203 | Las Vegas Traffic 2 (SFX) | Pro Sound Effects | 39 | Across from a casino at 4 PM: sparse vehicles, distant pass-bys, pedestrian voices, birds, footsteps, 39.0 s. Closest to light ground-level traffic; voices are faint. | resolves; contents not auditioned |
| 9112798079 | Japanese Traffic 3 (SFX) | Pro Sound Effects | 56 | Tokyo, Imperial Hotel, 5th floor perspective: distant train, car start, helicopter, 56.0 s. Elevated, not at the street. | in use (Kit.Sound Traffic), resolves |
| 9112771303 | Distant City Traffic 3 (SFX) | Pro Sound Effects | 46 | Los Angeles hilltop: quiet wash of vehicles, wind, birds, leaves, 46.0 s; no pass-bys, no horns. | resolves; contents not auditioned |
| 9112821962 | Las Vegas Traffic 2 (SFX) | Pro Sound Effects | 34 | Distant vehicles passing by, fountain washing down, light pedestrian voices, 34.2 s; a plaza with water. | resolves; contents not auditioned |
| 9112797864 | Japanese Traffic 2 (SFX) | Pro Sound Effects | 56 | Same Tokyo session as Traffic 3, 56.0 s; a second take so two zones do not play one loop. | resolves; contents not auditioned |
| 9112759731 | City Night Ambience 3 (SFX) | Pro Sound Effects | 62 | Distant traffic wash, various pass-bys, brake squeal, a distant male singing, calm, 62.3 s; for night. | resolves; contents not auditioned |

## 4. Pedestrian crowd outdoors

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9112787153 | Gas Town Canada 2 (SFX) | Pro Sound Effects | 62 | Vancouver old quarter: tourists, light walla, occasional vehicle, loop, 61.7 s; outdoor street, soft. | resolves; contents not auditioned |
| 9112786687 | Gas Town Canada 2 (SFX) | Pro Sound Effects | 36 | Same description, 36.0 s take. | resolves; contents not auditioned |
| 9112879448 | Street Crowd 2 (SFX) | Pro Sound Effects | 39 | Reverberant walla, footsteps, heels, Spanish, children, distant dog, birds, mall, no traffic, loop, 38.5 s; Spanish words may be audible. | resolves; contents not auditioned |
| 9112885014 | Theater Crowd 1 (SFX) | Pro Sound Effects | 36 | Tokyo, before a kabuki performance: dense Japanese walla, close up, loop, 36.0 s; a forecourt crowd, Japanese so no English words. | resolves; contents not auditioned |
| 9112861339 | Resort Walla 3 (SFX) | Pro Sound Effects | 36 | Exterior deck: mixed tourists, light birds, metal chair scrapes on wood, loop, 36.0 s; chair scrapes are a trap on a street. | resolves; contents not auditioned |
| 9112832954 | Murmur Walla 1 (SFX) | Pro Sound Effects | 56 | Small adult group, subdued conversations, loop, 56.0 s; indoor, usable low-passed as a distant crowd. | in use (Kit.Sound WallaUmbra), resolves |

## 5. Pedestrian crossing signal

Gap: no walk signal exists in the licensed set. Stand-ins only.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9125359572 | Alarm Beep Slow Console Lower Pitch Constant (SFX) | Pro Sound Effects | 36 | Slow, constant, lower-pitched console beep, loop, 36.3 s; the steadiest repeating beep, a walk-signal stand-in at low volume. | resolves; contents not auditioned |
| 9118777437 | Scanner Beeps 10 (SFX) | Pro Sound Effects | 1 | Short clean digital tone, 0.8 s; repeat it from a script for a ticking walk signal. | resolves; contents not auditioned |
| 9114016549 | Cuckoo Clock 1 (SFX) | Pro Sound Effects | 2 | Single cuckoo calls with mechanical movement, 2.2 s; evokes the Japanese cuckoo crossing signal but carries clock mechanics. | resolves; contents not auditioned |
| 9113719092 | Car Alarm Chirp 4 (SFX) | Pro Sound Effects | 2 | Individual arm and disarm chirps, 2.0 s; a bright chirp, close to a pedestrian chirp but a car-lock sound. | resolves; contents not auditioned |
| 9117060349 | Nasa Transmission Beep 2 (SFX) | Pro Sound Effects | 1 | Short clean tone with light clicking, four versions, 1.0 s. | resolves; contents not auditioned |
| 1840227764 | Electronic Alarms (G) | APM Music (The Effects Machine) | 23 | Electronic alarm set, 23 s; contents unknown, likely harsher. | resolves; contents not auditioned |

## 6. Electric car motor loop (attach to moving cars)

Steady loops and the one-shots are listed together; the one-shots cannot loop cleanly.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9125548429 | Energy Pass Bys Slow Buzzing Synth Drone Hum (SFX) | Pro Sound Effects | 27 | Slow buzzing synth drone hum, 27.0 s; a soft electric hum. | in use (Kit.Sound TaxiHum), resolves |
| 9125548393 | Energy Pass Bys Slow Buzzing Synth Drone Hum (SFX) | Pro Sound Effects | 28 | Same hum, 27.9 s take; use on alternate cars. | in use (Kit.Sound TaxiHumAlt), resolves |
| 9118772867 | San Francisco Bart Train 1 (SFX) | Pro Sound Effects | 46 | Electric train interior ride at constant speed: whine, hum, ambience, wind, 46.0 s; a steady electric whine, but track and cabin ambience are in it. | resolves; contents not auditioned |
| 9112812234 | Landing Craft Interior 2 (SFX) | Pro Sound Effects | 36 | Constant hum and hiss, loop, 36.0 s; a turbine-like hum. | resolves; contents not auditioned |
| 9125955990 | Skateboard Start Constant Rolling Cu Wheels  (SFX) | Pro Sound Effects | 30 | Constant rolling of close-up wheels, 30.2 s; the closest to a tyre-roll loop, skateboard hard wheels. | resolves; contents not auditioned |
| 9114239231 | Electric Car Pass By Airy Whirring Whine 2 (SFX) | Pro Sound Effects | 6 | Electric car pass-by, airy whirring whine, slow to fast, 5.7 s; one-shot, true electric car, for a fly-by not a loop. | resolves; contents not auditioned |

## 7. High-altitude wind (open rooftop garden)

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9114057128 | Desert Wind Whistley Light Gusts 2 (SFX) | Pro Sound Effects | 92 | Whistley light gusts, 92.0 s; longest, least repetitive. | in use (Kit.Sound Wind), resolves |
| 9114057104 | Desert Wind Whistley Light Gusts 1 (SFX) | Pro Sound Effects | 37 | Same recording family, 37.4 s; second take for a second zone. | resolves; contents not auditioned |
| 9113287001 | Barstow Wind Light Blustery Low Howl 3 (SFX) | Pro Sound Effects | 27 | Light blustery low howl, 27.1 s; lower and softer than the whistling wind. | resolves; contents not auditioned |
| 9113286969 | Barstow Wind Light Blustery Low Howl 2 (SFX) | Pro Sound Effects | 37 | Same family, 37.0 s. | in use (Kit.Sound Gusts), resolves |
| 9118747853 | Rumble Ambience Interior Wind Turbo Shaft 5 (SFX) | Pro Sound Effects | 40 | Interior wind, distant semi-arctic howl, light rumble, 40.1 s; hollow shaft tone, indoors rather than rooftop. | resolves; contents not auditioned |
| 96879298241553 | Wind Moving Through Trees B | APM Music (Stephen Daniel, Transcendence) | 33 | Wind moving through trees, 33 s; a garden foliage layer, no altitude. Contents by title only. | resolves; contents not auditioned |

## 8. Water: reflecting pool, trickle or fountain

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9120557315 | Water Fountain 2 (SFX) | Pro Sound Effects | 66 | Huntington Park exterior fountain, close up: splashing, spraying, light fizzing, plopping, 66.2 s; longest and no birds listed. | resolves; contents not auditioned |
| 9120557412 | Water Fountain 1 (SFX) | Pro Sound Effects | 32 | Same park fountain: splashing, flowing, humming, birds chirping, 31.5 s; birds are a bonus by day, a flaw at night. | resolves; contents not auditioned |
| 9120557577 | Water Fountain 2 (SFX) | Pro Sound Effects | 37 | Same park fountain, flowing and humming, birds chirping, 37.0 s. | resolves; contents not auditioned |
| 9119647236 | Stream Small River 1 (SFX) | Pro Sound Effects | 27 | Hawaii small river, water flowing, 27.0 s. | in use (Kit.Sound Water), resolves |
| 9120552550 | Waterfall Steady Stream 1 (SFX) | Pro Sound Effects | 27 | Distant steady stream, water flow, 27.0 s; a soft wash with no splash. | resolves; contents not auditioned |
| 9120552418 | Waterfall Small 1 (SFX) | Pro Sound Effects | 27 | Constant small distant waterfall, liquid rushing, washing over, airy, 27.0 s; gentle bed. | resolves; contents not auditioned |

## 9. Birds by day (sparse)

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9112832297 | Mountain Birds 2 (SFX) | Pro Sound Effects | 40 | Light, distant birds, heavy air, flies, loop, 40.2 s; sparse and airy, best for a high garden. | resolves; contents not auditioned |
| 9112832288 | Mountain Birds 1 (SFX) | Pro Sound Effects | 32 | Same recording family, 31.5 s. | resolves; contents not auditioned |
| 9112742473 | Asylum Birds 1 (SFX) | Pro Sound Effects | 36 | Peaceful daytime ambience, calls, tweets, chirps, loop, 36.0 s. | resolves; contents not auditioned |
| 9112742474 | Asylum Birds 2 (SFX) | Pro Sound Effects | 36 | Same family, 36.0 s. | resolves; contents not auditioned |
| 9112750044 | Birds Quiet And Tranquil 1 (SFX) | Pro Sound Effects | 36 | Northern California, quiet and tranquil, a single medium-speed car by, loop, 36.0 s; the car is audible. | resolves; contents not auditioned |
| 9112758591 | City Birds 2 (SFX) | Pro Sound Effects | 67 | Las Vegas parking lot, daytime chirping with traffic hum, footsteps and occasional voices, 67.1 s; the only "city birds" file, not clean. | resolves; contents not auditioned |

## 10. Insects at night (gentle)

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9112835862 | Night Ambience 1 (SFX) | Pro Sound Effects | 50 | Solitary cricket, owls, occasional car by, loop, 50.4 s; sparsest and gentlest, with owls. | resolves; contents not auditioned |
| 9112835836 | Night Ambience 3 (SFX) | Pro Sound Effects | 49 | Same family, 49.5 s. | resolves; contents not auditioned |
| 9112764040 | Crickets Canyon 1 (SFX) | Pro Sound Effects | 36 | Suburban canyon night, constant chirping, breeze, distant traffic, loop, 36.0 s. | resolves; contents not auditioned |
| 9112764546 | Crickets Night 1 (SFX) | Pro Sound Effects | 36 | Westwood NJ outdoors, constant chirping, distant freeway, loop, 36.0 s. Not the dense 9112765304 of the same name. | resolves; contents not auditioned |
| 9112748018 | Birds And Cicadas 2 (SFX) | Pro Sound Effects | 46 | Distant birds and insect chirps, light wind, loop, 46.3 s; daytime cicada feel. | resolves; contents not auditioned |
| 9112757161 | Cicadas Constant 1 (SFX) | Pro Sound Effects | 56 | Heavy-activity cicadas with some bird chirps, loop, 56.0 s; dense, so low volume. | resolves; contents not auditioned |
