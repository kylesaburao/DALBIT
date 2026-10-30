# 5d audio candidates (Roblox audio library)

Candidate sounds for phase 5d, found by web research only (no Studio tool was called). Every id below was checked against the toolbox details API: it resolves, is published and is free (`fiatProduct.isFree`, `published`, `purchasable` all true for all 165 distinct ids). Nothing was auditioned: fit is judged from the library's names, descriptions, albums and durations. Rows marked "contents not auditioned" are recordings whose only description is the title.

## Method

Search used `https://apis.roblox.com/toolbox-service/v2/assets:search?searchCategoryType=Audio&query=...&maxPageSize=50` (works unauthenticated; paged with `pageToken`), which returns id, title, artist, creator and duration. Details and exact names came from `https://apis.roblox.com/toolbox-service/v1/items/details?assetIds=...` (unauthenticated, batches of 40), which adds album, genre, tags, the Pro Sound Effects description and the verified-creator flag. `https://economy.roblox.com/v2/assets/<id>/details` also works and was used to check the in-use ids. The v1 `marketplace` search returns ids only. Results were filtered to four library creators: ProSoundEffects (user 7462895450), DistrokidOfficial (7135127272, the DistroKid tracks and field recordings Roblox distributes), APMOfficial (7462718749) and Roblox's own account. A search for "Monstercat" returned only user uploads (no official Monstercat creator), and no Roblox-owned uploads turned up for these categories. Every user upload (unknown licence) was dropped, including all human footstep results. Durations are the API's rounded whole seconds; the Pro Sound Effects text gives one decimal where I quote it. The "Fit" column mentions Pro Sound Effects text where it exists; for DistroKid music it is judged from the title, album and genre tag only. All 19 ids from Kit.Sound named in the brief still resolve.

## Findings to read first

- Footsteps are a gap: the licensed set has only robot, animal and one group-on-metal-stairs recording. See section 5.
- There is no true automatic sliding glass door; section 4a lists stand-ins.
- Pro Sound Effects "Restaurant Kitchen 1" (9112863057) and "2" (9112863088) are mislabeled surgery-lab ambiences. Do not use them.
- Pro Sound Effects and APM are Roblox-held catalogue; DistroKid tracks are artist-distributed and could in principle be withdrawn by the artist. Seven of the ten in-use music ids are DistroKid, so prefer the PSE/APM alt when durability matters.
- Several tracks share a title across artists (for example "Moonlight Lounge", "Empty Jazz Bar"); the creator column and the id are what matter.
- Mellowment (98 s), Are You Hip? (70 s) and Club Techno (83 s), all in use, are under the 2-minute target.
- Pro Sound Effects names often exist twice with different durations and ids (mono/stereo or alternate cuts); the ids here are the specific ones checked.
- The 'Human Sound Recorder' items and the sleep-ambience tracks are DistroKid distribution rather than Pro Sound Effects; they resolve and are free in the library, but only the title tells what they are.

## 1a. Music: hall DJ (deep house, lounge house)

In use first, then spares from the same Deep House Lounge albums and one APM house cue.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 125586394550795 | Deep Hotel Lobby | DistroKid (Deep House Vibe Lab) | 134 | Kit.Sound MusicDj. Deep house lobby groove. | in use, resolves |
| 76317451904114 | Lofi Jazz House | DistroKid (GG7 Records) | 255 | Kit.Sound MusicDj alt. Jazz-house, warmer. | in use, alt, resolves |
| 127155481513585 | Late Night Groove II (Deep House) | DistroKid (Dj Osas) | 217 | Deep house; also the Lower alt, so it can bridge floors. | resolves |
| 129946272187651 | Smooth Horizon | DistroKid (Aura Veraz) | 191 | Aura Veraz, Deep House Lounge album; smooth, same family as Deep Hotel Lobby. | resolves |
| 136675939357510 | Afterhours Vibe | DistroKid (Aura Veraz) | 180 | Same album; after-hours tone. | resolves |
| 139724367928996 | Urban Chill | DistroKid (Aura Veraz) | 145 | Same album; shorter filler. | resolves |
| 102043756780351 | Serenity Bay | DistroKid (Chillout Lounge Music) | 255 | Chillout Lounge Music, Cabana House; long (4+ min) lounge-house. | resolves |
| 1835490471 | House In The Sky | APM Music (After In Paris) | 133 | APM nu-jazz/house cue; title suits a tower in the sky. Genre tag is house. | resolves |

## 1b. Music: dining (mellow, quiet instrumental)

Mellowment and Are You Hip? are both under 2 minutes (98 s, 70 s). The rest are 2+ min restaurant-jazz and soft-piano tracks, all instrumental by title and album.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 1842214884 | Mellowment | APM Music (KPM 1000 LP Series) | 98 | Kit.Sound MusicDining. Light flutes, KPM easy listening. Under 2 min. | in use, resolves |
| 1842340224 | Are You Hip? | APM Music (KPM 1000 LP Series) | 70 | Kit.Sound MusicDining alt. Light bossa-nova piano trio. Under 2 min. | in use, alt, resolves |
| 122197983100024 | Quiet Jazz for Restaurant Nights | DistroKid (ARVO Ambient Field) | 263 | ARVO Ambient Field, Restaurant Jazz Background album; 4+ min, quiet. | resolves |
| 134524664210033 | Table for Two | DistroKid (ARVO Ambient Field) | 165 | Same album; 2.75 min. | resolves |
| 138384476501129 | Background Jazz Near the Window | DistroKid (ARVO Ambient Field) | 178 | Same album; 3 min. | resolves |
| 92767386663402 | Sophisticated Piano Music – Restaurant Background | DistroKid (Midnight Audio) | 134 | Midnight Audio, Dinner Lounge elegant piano; very quiet. | resolves |
| 101941652182131 | Fine Dining Music – Refined Moments | DistroKid (Midnight Audio) | 123 | Midnight Audio, Candlelight Dining soft piano. | resolves |
| 1837629598 | Waiting | APM Music (Richard Brown) | 122 | APM minimalism/ambient cue (Richard Brown); most 'quiet future' of the set. | resolves |

## 1c. Music: HWA lower floor (slow, deep lounge, moonlight)

Several tracks titled Moonlight Lounge exist from different artists; ids differ, check the creator column before swapping.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 110831173378858 | Moonlight Lounge | DistroKid (NOIR TOM JAZZ) | 210 | Kit.Sound MusicLower. NOIR TOM JAZZ saxophone lounge. | in use, resolves |
| 127155481513585 | Late Night Groove II (Deep House) | DistroKid (Dj Osas) | 217 | Kit.Sound MusicLower alt. Deep house, groovier. | in use, alt, resolves |
| 80000517899797 | Moonlight Lounge Romance | DistroKid (Lounge Music Serenity) | 234 | Lounge Music Serenity, Late Night Lounge Music album; 3.9 min. | resolves |
| 130241461433062 | Moonlight Lounge | DistroKid (Cozy Jazz Relaxation) | 216 | Cozy Jazz Relaxation; jazz Moonlight Lounge. | resolves |
| 80001685221451 | Moonlight Whisper Lounge | DistroKid (Diana Jonews) | 354 | Diana Jonews, Golden Hour Dreams; 5.9 min, longest slow one. | resolves |
| 97960149395138 | The Space Between Breaths | DistroKid (Nym.o) | 177 | Nym.o downtempo/electronica; more future than jazz. | resolves |
| 119722312754654 | A Place Without Time | DistroKid (Nym.o) | 225 | Same album; 3.75 min. | resolves |
| 114017097350400 | Last Train Home (Electronica Chillout Relax) | DistroKid (Love Sleep Repeat) | 175 | Love Sleep Repeat, Futuristic Electronica Downtempo; slow and deep. | resolves |

## 1d. Music: ECLIPSE club (techno, tech house, long mixes)

All DistroKid tracks are 3.5 to 6 min. Club Techno (APM) is only 83 s.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 132406979286759 | Modern Techno Instrumental Mix | DistroKid (Oro Loco) | 228 | Kit.Sound MusicEclipse. Melodic techno, instrumental. | in use, resolves |
| 1840697773 | Club Techno | APM Music (KPM Main Series) | 83 | Kit.Sound MusicEclipse alt. APM, short (83 s). | in use, alt, resolves |
| 81363891323914 | Dark Techno | DistroKid (Oro Loco) | 368 | Oro Loco, same album as the in-use track; 6+ min dark techno. | resolves |
| 130686419149176 | Club Music 2026 Dark House | DistroKid (Oro Loco) | 304 | Same album; 5 min dark house. | resolves |
| 137371629954964 | Dark Techno Deep House | DistroKid (Oro Loco) | 379 | Same album; 6+ min deep house/techno. | resolves |
| 95955214052101 | Deep Focus Futuristic Minimal Techno | DistroKid (Love Sleep Repeat) | 220 | Love Sleep Repeat, Ultra Deep Focus Minimal Techno; futuristic, restrained. | resolves |
| 80225919436233 | Deep House Techno Pulse | DistroKid (Deep House Sanctuary) | 300 | Deep House Sanctuary; 5 min deep house techno pulse. | resolves |
| 1842711893 | Mongo | APM Music (Lemoncake) | 179 | APM Minimal Detroit Techno album (tech-house/techno). | resolves |
| 130496277125353 | Packet Loss Mitigation | DistroKid (Deskflow) | 230 | Deskflow, deep melodic techno; steady, tower-appropriate title. | resolves |

## 1e. Music: UMBRA speakeasy (low jazz, piano bar)

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 92315202227466 | Blue Hour Jazz | DistroKid (NOIR TOM JAZZ) | 204 | Kit.Sound MusicUmbra. NOIR TOM JAZZ sax. | in use, resolves |
| 135265275902947 | Empty Jazz Bar | DistroKid (NOIR TOM JAZZ) | 197 | Kit.Sound MusicUmbra alt. Same album. | in use, alt, resolves |
| 113278994382619 | Empty Jazz Bar | DistroKid (The Lofi Oasis) | 259 | The Lofi Oasis, Velvet Nights; same title as the alt but a different track and artist. | resolves |
| 102819340393732 | After Midnight Silence | DistroKid (NY Piano Lounge) | 173 | NY Piano Lounge, Jazz Piano Bar album; solo/trio piano. | resolves |
| 106647888476375 | Aurora | DistroKid (NY Piano Lounge) | 180 | Same album. | resolves |
| 136943334961644 | Unfinished Letter | DistroKid (NY Piano Lounge) | 208 | NY Piano Lounge, Late Night Stories piano trio; 3.5 min. | resolves |
| 123478785061928 | A Seat Near the Stage | DistroKid (NY Piano Lounge) | 203 | Same album. | resolves |
| 1841984324 | Piano Bar Jazz (b) | APM Music (KPM Main Series) | 232 | APM KPM smooth-jazz 'Piano Bar Jazz (b)'; 3.9 min. | resolves |
| 1841979451 | Piano Bar Jazz (a) | APM Music (KPM Main Series) | 150 | APM 'Piano Bar Jazz (a)'; 2.5 min. | resolves |

## 2. Grill sizzle

The two in-use loops are the only long PSE meat sizzles in the library (searches for sizzle, fry, grill, sear, cooking, bbq all return only these). One-shots can be layered on a table when meat is placed.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9114542867 | Fry Or Sizzle 1 (SFX) | Pro Sound Effects | 40 | Kit.Sound Sizzle. Butter/meat in a pan, 40 s loop. | in use, resolves |
| 9114542880 | Fry Or Sizzle 2 (SFX) | Pro Sound Effects | 32 | Kit.Sound Sizzle alt. Same session, 32 s. | in use, alt, resolves |
| 93132518920784 | Frying Halloumi Cheese (Sound) | DistroKid (Human Sound Recorder) | 72 | Human Sound Recorder field recording: frying cheese in a pan, 72 s. Contents by title only. | resolves; contents not auditioned |
| 117218568841824 | Cooking Sizzles | DistroKid (The Sloomoos) | 128 | The Sloomoos ASMR, 'Cooking Sizzles', 128 s. Contents by title only, may carry ASMR voice. | resolves; contents not auditioned |
| 9117844857 | Popping Corn 2 (SFX) | Pro Sound Effects | 20 | Popping corn over a gas stove, 20 s; crackle bed under the sizzle. | resolves |
| 9119165650 | Sizzle Short And Explosive Sear 4 (SFX) | Pro Sound Effects | 1 | One-shot hard sear (meat lands on hot grill), 1.4 s. | resolves |
| 9119166199 | Sizzle Short And Explosive Sear 8 (SFX) | Pro Sound Effects | 2 | Sear one-shot variant, 1.9 s. | resolves |
| 9119166435 | Sizzle Short And Explosive Sear 12 (SFX) | Pro Sound Effects | 1 | Sear one-shot variant, 1.3 s. | resolves |
| 9119452055 | Spatula Scraping Grill 4 (SFX) | Pro Sound Effects | 1 | Spatula scraping grill, flip/handle food, 1.4 s. | resolves |
| 9125594711 | Grill Hits Metal Spatula Impacts On Skillet  (SFX) | Pro Sound Effects | 1 | Metal spatula hits on skillet, 1.8 s (tongs on the grill). | resolves |

## 3. Crowd walla (restaurant, dining room, bar)

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9112746607 | Bar Walla Los Angeles 1 (SFX) | Pro Sound Effects | 36 | Kit.Sound BarWalla. Small crowd at a bar, glass and ice clinks, loop. | in use, resolves |
| 9112862817 | Restaurant Ambience 4 (SFX) | Pro Sound Effects | 61 | Restaurant ambience, distant silverware and glass clinks, 61 s loop; best dining bed. | resolves |
| 9112861913 | Restaurant Ambience 1 (SFX) | Pro Sound Effects | 38 | Restaurant ambience with water pour, 37.8 s loop. | resolves |
| 9112862413 | Restaurant Ambience 1 (SFX) | Pro Sound Effects | 36 | Restaurant ambience, 36 s loop. | resolves |
| 9119445699 | Spago Main Dining Room 1 (SFX) | Pro Sound Effects | 36 | Spago main dining room: plates, light walla, large reverberant room with soft hum; suits a tall hall. | resolves |
| 9117039337 | Murmur Walla 1 (SFX) | Pro Sound Effects | 50 | Murmur walla, 15 adults in a large room, 50 s. | resolves |
| 9117039598 | Murmur Walla 4 (SFX) | Pro Sound Effects | 92 | Murmur walla, subdued conversations, 92.5 s (not a loop-tagged file). | resolves |
| 9112832954 | Murmur Walla 1 (SFX) | Pro Sound Effects | 56 | Murmur walla, small group, subdued, 56 s loop. | resolves |
| 9112746282 | Bar Walla Clinking Glasses Silverware 4 (SFX) | Pro Sound Effects | 47 | Dense bar walla with glass and silverware clinks, 47 s loop; busy HWA lower bar. | resolves |
| 9116319662 | Lively Bar Walla 2 (SFX) | Pro Sound Effects | 36 | Lively bar walla (cash register, laughter, distant plates), 36 s. | resolves |
| 9112836636 | Nightclub Walla 1 (SFX) | Pro Sound Effects | 40 | Nightclub walla, loud crowd, distant band warm-up, 39.8 s loop; for ECLIPSE floor. | resolves |
| 9112796344 | Hotel Lobby 1 (SFX) | Pro Sound Effects | 32 | Hotel lobby: fountain, walla, distant elevator dings, 32 s loop; fits the hall. | resolves |
| 138376797007494 | In A Small Coffee Shop (Sound) | DistroKid (Human Sound Recorder) | 183 | Human Sound Recorder, 'In A Small Coffee Shop', 183 s; long bed. Contents by title only. | resolves; contents not auditioned |

## 4a. Doors and objects: doors, lift

No true automatic sliding glass door exists in the licensed set (the 'Sliding Glass Door' files are home patio doors, rattling). Best stand-ins are listed with that caveat.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9114303418 | Elevator Carolco Building 1 (SFX) | Pro Sound Effects | 12 | Elevator interior: bell tone, door open and close, sliding (11.5 s); best lift arrival. | resolves |
| 9114303441 | Elevator Carolco Building 2 (SFX) | Pro Sound Effects | 16 | Same session, 16.2 s. | resolves |
| 9114307769 | Elevator Waiting For It To Arrive 1 (SFX) | Pro Sound Effects | 12 | Waiting for the lift to arrive, door open/close, bell, 11.9 s. | resolves |
| 9114305596 | Elevator Doors Open Close 13 (SFX) | Pro Sound Effects | 4 | Lift doors open/close with dings and bells, 3.6 s; short and clean. | resolves |
| 9114305799 | Elevator Doors Open Close 17 (SFX) | Pro Sound Effects | 6 | Same, 5.6 s. | resolves |
| 9114302479 | Elevator Bell Synth Chimes 11 (SFX) | Pro Sound Effects | 3 | Elevator bell, synth chimes, pure ding (2.9 s); no door noise. | resolves |
| 9114302200 | Elevator Bell Synth Chimes 4 (SFX) | Pro Sound Effects | 3 | Elevator bell synth chimes, 3.0 s. | resolves |
| 9117670072 | Pneumatic Aircraft Door 2 (SFX) | Pro Sound Effects | 13 | Pneumatic door open/close, air hiss, 13 s; stand-in for an automatic door (has aircraft latch rattle). | resolves |
| 9119207863 | Sliding Metal Door 2 (SFX) | Pro Sound Effects | 8 | Sliding metal door on a roller, creaky, 8.4 s; slide-open feel but mechanical and old. | resolves |
| 9114153584 | Door Slide Open Close 1 (SFX) | Pro Sound Effects | 2 | Wood door slide open/close with a bang shut, 1.7 s; sliding screen/shoji feel. | resolves |
| 9119203830 | Sliding Glass Door 1 (SFX) | Pro Sound Effects | 1 | Sliding glass door (residential), 1.5 s; rattly, imperfect for glass. | resolves |
| 9119569390 | Stairwell Door 1 (SFX) | Pro Sound Effects | 2 | Heavy metal stairwell door, open/close, latch, 2.1 s. | resolves |
| 9114153594 | Door Slams 8 (SFX) | Pro Sound Effects | 3 | Door open/close with slam and latch, 3.0 s. | resolves |
| 9114435018 | Fire Door Latch Open And Close 9 (SFX) | Pro Sound Effects | 10 | Fire door latch open/close, reverberant, 10.2 s. | resolves |
| 9113560930 | Boxcar Door 3 (SFX) | Pro Sound Effects | 13 | Boxcar door, heavy rolling metal, 12.5 s; vault or heavy-door feel. | resolves |
| 9120838480 | Wood Door Creak 1 (SFX) | Pro Sound Effects | 12 | Wood room-door creak, 12.3 s; bookcase door base layer. | resolves |
| 9120838762 | Wood Door Creak 2 (SFX) | Pro Sound Effects | 9 | Wood room-door creak, 8.7 s. | resolves |
| 9120838740 | Wood Door Creak Squeak 1 (SFX) | Pro Sound Effects | 5 | Wood door creak and squeak, 5.0 s. | resolves |
| 9114135682 | Door Creak 1 (SFX) | Pro Sound Effects | 2 | Door creak open/close, 2.3 s. | resolves |
| 9116983420 | Motor Whir Floor Raising Lowering 6 (SFX) | Pro Sound Effects | 13 | Observatory floor raising and lowering motor, clunk into place, 13 s; mechanical secret-door layer. | resolves |

## 4b. Doors and objects: table and bar

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9113776616 | Chair Scrape 1 (SFX) | Pro Sound Effects | 1 | Wood chair pushed on a hard floor, 1.1 s. | resolves |
| 9113776775 | Chair Scrape 3 (SFX) | Pro Sound Effects | 1 | Chair scrape variant, 1.0 s. | resolves |
| 9125580800 | Glass Of Ice Cu Pour Glass To Glass With Ice (SFX) | Pro Sound Effects | 8 | Kit.Sound glass pour (glass to glass with ice), 8.4 s. | in use, resolves |
| 9114597147 | Glass Clinks 30 (SFX) | Pro Sound Effects | 1 | Bar glass clink, slide on wood bar, 0.8 s. | resolves |
| 9114596533 | Glass Clinks 19 (SFX) | Pro Sound Effects | 1 | Bar glass clink variant, 1.5 s. | resolves |
| 9114618736 | Glass Tinks 1 (SFX) | Pro Sound Effects | 4 | Glass tink, tonal, close up, 3.6 s; ringing toast. | resolves |
| 9114619047 | Glass Tinks 6 (SFX) | Pro Sound Effects | 6 | Glass tink, tonal, 5.8 s. | resolves |
| 9114529471 | Fork On Plate 42 (SFX) | Pro Sound Effects | 1 | Fork on plate, 3.3 s. | resolves |
| 9114527458 | Fork On Plate 5 (SFX) | Pro Sound Effects | 2 | Fork on plate, 3.1 s. | resolves |
| 9117654146 | Plate China Or Ceramic 1 (SFX) | Pro Sound Effects | 1 | Ceramic plate set down, 0.7 s. | resolves |
| 9119909837 | Table Hit Silverware Rattle 3 (SFX) | Pro Sound Effects | 3 | Hand hits dining table, silverware rattle, 3.5 s. | resolves |
| 9120969740 | Wood Utensils 13 (SFX) | Pro Sound Effects | 2 | Wood and plastic utensils clatter, 2.3 s; closest chopstick-like item. | resolves |

## 5. Footsteps

Gap: the licensed set has no human footsteps. Every human-footstep search result is a user upload of game audio (Half-Life 2, CS:GO, SCP) and was excluded. Only robot, animal and one group-on-metal-stairs recording are licensed. Roblox's built-in character footsteps cannot be referenced by id. No stone/tile, carpet or grass at all.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9118250959 | Robot Footsteps On Concrete 27 (SFX) | Pro Sound Effects | 1 | Robot footsteps on concrete (1.0 s). Hard surface, mechanical. | resolves |
| 9125810703 | Robot Footsteps On Concrete Various Speeds 1 (SFX) | Pro Sound Effects | 2 | Robot footsteps on concrete, various speeds (2.3 s). | resolves |
| 9118256633 | Robot Footsteps On Concrete Turns Pivots 1 (SFX) | Pro Sound Effects | 1 | Robot footsteps on concrete, turns and pivots (1.4 s). | resolves |
| 9125817599 | Robot Footsteps On Wood Various Constant Spe (SFX) | Pro Sound Effects | 1 | Robot footsteps on wood, various speeds (0.8 s). | resolves |
| 9118261746 | Robot Footsteps On Wood Turns Pivots 5 (SFX) | Pro Sound Effects | 2 | Robot footsteps on wood, turns and pivots (2.6 s). | resolves |
| 9118243602 | Robot Footsteps Light Bi Pedal Droid 4 (SFX) | Pro Sound Effects | 4 | Light bipedal droid walking on linoleum (4.6 s); the softest option, could stand for tile. | resolves |
| 9125818616 | Robot Footsteps Walking Slowly Metal Surface (SFX) | Pro Sound Effects | 1 | Robot footsteps walking slowly on a metal surface, hollow (0.8 s). | resolves |
| 9125892505 | Sailor Running Aircraft Carrier Metal Stairs (SFX) | Pro Sound Effects | 8 | Sailor running on metal stairs, group footsteps with rattle (7.6 s); real human, reads as metal grating. | resolves |

## 6. Kitchen bustle

'Restaurant Kitchen 1' (9112863057) and '2' (9112863088) are mislabeled: their descriptions say surgery lab with medical devices. Do not use them as kitchen sound.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9119445701 | Spago Kitchen 2 (SFX) | Pro Sound Effects | 46 | Spago kitchen: plates and glasses clanking, staff voices, dishwasher hum, 45.9 s; best kitchen bed. | resolves |
| 9112875377 | Spago Kitchen 1 (SFX) | Pro Sound Effects | 27 | Same restaurant kitchen, loop-tagged, 27.2 s. | resolves |
| 9118152267 | Restaurant French Bistro Taxi Echo Park 2 (SFX) | Pro Sound Effects | 190 | French bistro kitchen activity with distant traffic and light staff walla, 190 s; long but has street noise. | resolves |
| 9116181147 | Kitchen Activity 1 (SFX) | Pro Sound Effects | 14 | Gas range on, pan and utensils, footsteps, 13.5 s. | resolves |
| 9117857275 | Pots And Pans 2 (SFX) | Pro Sound Effects | 10 | Pots and pans rattle, muffled clatter, 9.6 s. | resolves |
| 9117857973 | Pots And Pans 9 (SFX) | Pro Sound Effects | 11 | Pots and pans rattle, 10.5 s. | resolves |
| 9117656067 | Plates Moving Dishes 1 (SFX) | Pro Sound Effects | 7 | Plates and utensils moved around, 7.1 s. | resolves |
| 9125720578 | Pan Rattle Movement On Stove Placing On Off  (SFX) | Pro Sound Effects | 2 | Pan on stove: lid handling, scraping, clank, 2 s. | resolves |
| 9114542854 | Fry Pan Scrape Stove 1 (SFX) | Pro Sound Effects | 1 | Fry pan scrape on a stove, 1 s. | resolves |
| 110833885681589 | Boiling Pot Extractor Hood (Sound) | DistroKid (Human Sound Recorder) | 70 | Human Sound Recorder, boiling pot under an extractor hood, 70 s; hood fan bed for the grill tables. | resolves; contents not auditioned |
| 109913748252906 | Loading The Dishwasher (Sound) | DistroKid (Human Sound Recorder) | 112 | Human Sound Recorder, loading the dishwasher, 112 s; dishes clatter. | resolves; contents not auditioned |
| 86728162412128 | Dishwasher In Operation (Sound) | DistroKid (Human Sound Recorder) | 179 | Human Sound Recorder, dishwasher in operation, 179 s. | resolves; contents not auditioned |

## 7. The city at height

None of the PSE city beds is recorded from altitude; Japanese Traffic 3 (Tokyo hotel, 5th floor) and Urban Traffic 2 (NYC overhead, muted) are the closest. Low-pass them in-engine and layer wind for 600 m.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9112798079 | Japanese Traffic 3 (SFX) | Pro Sound Effects | 56 | Tokyo hotel 5th floor: distant train, car, helicopter, loop; best traffic bed. | resolves |
| 9112891623 | Urban Traffic 2 (SFX) | Pro Sound Effects | 54 | New York overhead perspective, diffuse and muted, distant horns, 54 s loop. | resolves |
| 9112759731 | City Night Ambience 3 (SFX) | Pro Sound Effects | 62 | City night ambience, distant traffic wash, calm, 62 s loop. | resolves |
| 9112759541 | City Night Ambience 1 (SFX) | Pro Sound Effects | 36 | City night ambience, 36 s loop. | resolves |
| 9112771906 | Distant Traffic 1 (SFX) | Pro Sound Effects | 27 | Distant freeway wash, subtle cricket chirp, 27 s loop (crickets are ground level). | resolves |
| 9112758500 | City Ambience 3 (SFX) | Pro Sound Effects | 48 | City ambience with a distant siren (US Capitol), 48 s loop. | resolves |
| 9112871933 | Siren Composite 2 (SFX) | Pro Sound Effects | 61 | Group of police cars, distant wailing, 61 s loop; far sirens (heavy if used at volume). | resolves |
| 9114057128 | Desert Wind Whistley Light Gusts 2 (SFX) | Pro Sound Effects | 92 | Kit.Sound Wind. Desert wind, light whistling gusts, 92 s. | in use, resolves |
| 9114057104 | Desert Wind Whistley Light Gusts 1 (SFX) | Pro Sound Effects | 37 | Desert wind, whistley light gusts, 37 s. | resolves |
| 9113286969 | Barstow Wind Light Blustery Low Howl 2 (SFX) | Pro Sound Effects | 37 | Barstow wind, light blustery low howl, 37 s. | resolves |
| 9113287001 | Barstow Wind Light Blustery Low Howl 3 (SFX) | Pro Sound Effects | 27 | Barstow wind variant, 27 s. | resolves |
| 81404060588532 | Howling Wind (Sound) | DistroKid (Human Sound Recorder) | 147 | Human Sound Recorder, howling wind, 147 s. Contents by title only. | resolves; contents not auditioned |
| 9118747853 | Rumble Ambience Interior Wind Turbo Shaft 5 (SFX) | Pro Sound Effects | 40 | Interior wind, distant semi-arctic howl, light rumble (a spaceship shaft tone), 40 s; tower-shaft hollowness. | resolves |
| 9114548254 | Futuristic Vehicle Pass Bys Soft Turbine 6 (SFX) | Pro Sound Effects | 8 | Futuristic vehicle pass-by, soft turbine and tonal hum, 8.2 s; air taxi fly-by. | resolves |
| 9114548338 | Futuristic Vehicle Pass Bys Soft Turbine 7 (SFX) | Pro Sound Effects | 8 | Same family, 8.4 s. | resolves |
| 9114544931 | Futuristic Vehicle Accelerating Pass Bys 3 (SFX) | Pro Sound Effects | 7 | Futuristic vehicle accelerating pass-by, 7.1 s. | resolves |
| 9125548429 | Energy Pass Bys Slow Buzzing Synth Drone Hum (SFX) | Pro Sound Effects | 27 | Slow buzzing synth drone hum, 27 s; hover loop for air taxis. | resolves |
| 9125548393 | Energy Pass Bys Slow Buzzing Synth Drone Hum (SFX) | Pro Sound Effects | 28 | Same, 27.9 s. | resolves |
| 9114502586 | Flutter Drone Constant 2 (SFX) | Pro Sound Effects | 30 | Flutter drone constant, flapping and deep hum, 29.7 s; rotor-like hover loop. | resolves |
| 9119412790 | Spaceship Hover Hollow Air Rush Drone 1 (SFX) | Pro Sound Effects | 9 | Spaceship hover, hollow air-rush drone, 9 s. | resolves |
| 9113417082 | Bell Huey Helicopter Hover Away To Distant 1 (SFX) | Pro Sound Effects | 28 | Helicopter hover away to distant, 28 s; real aircraft, not futuristic. | resolves |

## 8. Bass through a wall, fireplace, vinyl

Bass through a wall: no recording of muffled club music is certain. The APM cue below is the best guess by its description. Otherwise apply a low-pass EQ to the club music or use a pulsing sub drone.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 1840384444 | The Next Door Party | APM Music (KPM Main Series) | 66 | APM 'The Next Door Party' (KPM, 'I wish they'd turn that down'), 66 s; probably muffled party music. Unheard. | resolves; contents not auditioned |
| 9119806932 | Synth Drone Deep Pulsing Sub Rumble Fast 1 (SFX) | Pro Sound Effects | 14 | Deep pulsing sub rumble, fast, constant, 13.5 s; stand-in for felt bass. | resolves |
| 9119806923 | Synth Drone Deep Pulsing Sub Rumble Fast 2 (SFX) | Pro Sound Effects | 22 | Same, 22.3 s. | resolves |
| 9126138243 | Treasure Pulse Constant Deep Slow Throbbing  (SFX) | Pro Sound Effects | 27 | Deep slow throbbing hum with gritty drone, 27 s. | resolves |
| 9112780193 | Fireplace Constant Burning Flame 1 (SFX) | Pro Sound Effects | 36 | Fireplace, crackly constant burning flame, 36 s loop. | resolves |
| 9112780462 | Fireplace Constant Burning Flame 4 (SFX) | Pro Sound Effects | 43 | Fireplace burning, 42.8 s loop. | resolves |
| 9112780438 | Fireplace Constant Burning Flame 2 (SFX) | Pro Sound Effects | 36 | Fireplace burning, 36 s loop. | resolves |
| 106732541402818 | Fireplace Sounds (Sleep & Relaxation), Pt. 26 | DistroKid (Velvet Fire) | 120 | Velvet Fire, fireplace sounds, 120 s; longer, fewer repeats. Sibling parts Pt. 02 to Pt. 35 exist. | resolves; contents not auditioned |
| 1847366261 | Shellac Record Noise | APM Music (N/A) | 92 | APM 'Shellac Record Noise', 92 s; 78 rpm surface noise. | resolves; contents not auditioned |
| 1844574598 | Plattenrauschen Tief | APM Music (Stephan Liebold) | 65 | APM 'Plattenrauschen Tief' (record noise, low), 65 s. | resolves; contents not auditioned |
| 1844613721 | Plattenrauschen Hoch | APM Music (Stephan Liebold) | 63 | APM 'Plattenrauschen Hoch' (record noise, high), 63 s. | resolves; contents not auditioned |
| 9119658385 | Stylus Surface Noise 2 (SFX) | Pro Sound Effects | 6 | Stylus surface noise on a scratched 33 rpm record, 6 s; short, loop with care. | resolves |
| 9120430654 | Vinyl Record Player 1 (SFX) | Pro Sound Effects | 7 | Vinyl record player: needle down, ticks and pops, 7.1 s. | resolves |

## 9. Weather

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9112857443 | Rain On Window 2 (SFX) | Pro Sound Effects | 36 | Rain on window, medium misty, 36 s loop. | resolves |
| 9112856881 | Rain On Window 1 (SFX) | Pro Sound Effects | 46 | Rain on window, medium heavy, 46 s loop. | resolves |
| 9112858540 | Rain Through Nearly Closed Window 1 (SFX) | Pro Sound Effects | 46 | Rain through a nearly closed window, distant, constant, 46 s loop; best quiet interior bed. | resolves |
| 9112852239 | Rain Continuous Drizzle 2 (SFX) | Pro Sound Effects | 45 | Light continuous drizzle heard from indoors, 45.4 s loop. | resolves |
| 123345495413197 | Strong Rain On Window (Sound) | DistroKid (Human Sound Recorder) | 92 | Human Sound Recorder, strong rain on a window, 92 s. Contents by title only. | resolves; contents not auditioned |
| 127772839300432 | Soft Rain on Window for Deep Sleep and Relaxation | DistroKid (Body Smirks Relaxation & Sleep) | 155 | Soft rain on window, 155 s (sleep-ambience track; pure rain by title). | resolves; contents not auditioned |
| 9120020741 | Thunder Light Rain 1 (SFX) | Pro Sound Effects | 53 | Distant thunder rumble with light rain outside, 53.5 s. | resolves |
| 9120020768 | Thunder Light Rain 2 (SFX) | Pro Sound Effects | 98 | Same, 97.7 s. | resolves |
| 9120018411 | Thunder Distant Rumble 1 (SFX) | Pro Sound Effects | 81 | Distant rolling thunder with light rain, 80.9 s. | resolves |
| 9120018695 | Thunder Distant Rumble 2 (SFX) | Pro Sound Effects | 136 | Distant rolling thunder, light rain, 135.7 s. | resolves |
| 9120018172 | Thunder Distant Boom Thud Rapid Hits 20 (SFX) | Pro Sound Effects | 5 | Distant boom/thud, long decay, 4.5 s; one-shot rumble. | resolves |

## 0. Other Kit.Sound items (verified to resolve)

Kept as listed in the brief; not part of the nine requested categories.

| Asset id | Exact name | Creator / library (artist) | Dur (s) | Fit | Status |
|---|---|---|---|---|---|
| 9125446564 | Command Room Tone Deep Air Conditioning Hum  (SFX) | Pro Sound Effects | 35 | Kit.Sound LobbyHum. Deep air-conditioning room tone, 34.6 s. | in use, resolves |
| 9125446543 | Command Room Tone Deep Air Conditioning Hum  (SFX) | Pro Sound Effects | 18 | Kit.Sound UmbraTone. Same tone, shorter take, 18 s. | in use, resolves |
| 9119647236 | Stream Small River 1 (SFX) | Pro Sound Effects | 27 | Kit.Sound Water. Small river stream, 27 s. | in use, resolves |
| 9116248034 | Leaf Movement 3 (SFX) | Pro Sound Effects | 22 | Kit.Sound Leaves. Soft leaf rustle, 21.6 s. | in use, resolves |
