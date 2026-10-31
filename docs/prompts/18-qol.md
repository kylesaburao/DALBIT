# Prompt 18: quality of life (phase 5q)

Written by the director session (`k-bbq-roblox-5c2-bf`) from the user's interview of 2026-10-30. The user: "Elaborate out some other ideas like the QoL work being done right now". Builders: b3, b4 and b2, each after its current queue.

````text
This brief covers phase 5q: player settings, wayfinding, staff tools and general polish. Each builder does only its own items (§2).

Read first: docs/HANDOFF.md, docs/BUILDER.md (the process rules at the top), this brief, studio/Workspace.README.lua, and docs/ops/studio-mcp.md (test places for building and gating; DALBIT only for the apply step).

## 1. The user's answers (2026-10-30)
Every new UI follows the standing screen-UI rule (docs/ops/rules.md, "Screen UI"): the lift HUD's design language from the shared Kit.Display values (b3 defines them), working on phones.
1. **Player settings**: a gear button opening a settings panel. Each player's choices persist on their own client through a small DataStore-backed attribute set by the server.
   - Volume sliders for three groups: music (the DJs, the club, HWA's music), ambience (walla, rain, street, garden) and effects (lift chime and hum, grill, UI). They scale SoundGroups and never touch the zone mix's own values.
   - Reduce motion: turns off the lift camera rumble and dims ECLIPSE's strobes and fast laser flashes for that player only.
   - A mobile sprint button: an on-screen run toggle on touch devices at Kit.Player.SprintScale, hidden on keyboards.
2. **Wayfinding: directory boards** in every lift hall (G, 150, 151, 181), lit in the lift displays' style, listing each floor's venues in Korean and English. No zone toasts, minimap or player teleport (not chosen).
3. **Staff tools** in the STAFF panel (isStaff, re-checked on the server, Staff.gap rate limit; chat commands beside /sky, /rain and /tp):
   - Music controls per venue (HWA, the hall DJ, ECLIPSE): skip, pause and resume, pick a track. Server-wide, kept in step with the cue maps.
   - Crowd level: Low, Normal or Busy, scaling the NPC customer count, with the seat reserve for players intact.
   - Announcement banner: a short typed message shown to all players as an LED banner for a Kit duration, text-filtered through TextService.
   - Event mode: one button that sets night, plays party tracks in the hall and ECLIPSE, sets the crowd to Busy and fills the club; pressed again, it restores the previous state.
4. **Polish**:
   - A loading screen: the 달빛 DALBIT wordmark (no middle dot) over the night skyline while the world streams in around the spawn, fading out when it's ready (ReplicatedFirst).
   - Sit on any seat: a ProximityPrompt on every free player-usable seat (tables, booth benches with the slide, bar stools, the lobby benches, garden benches). Hidden while it's occupied or NPC-reserved; never takes a seated player's spot.
   - An emote wheel: a radial menu of the 6a and 6e custom animations suitable for players (cheers, toast, the dance moves), plus the default emotes; stops on movement.
   - Photo mode: hide all UI, a free camera bounded to a radius around the character, slow speed and FOV controls, exit on a key or button.

## 2. Who does what
- **b3**: 1 (settings, volume, reduce motion, mobile sprint), 3 (music controls, announcement banner, event mode; the crowd-level server hook comes from b4), 4 loading screen.
- **b4**: 2 (directory boards, with the lift displays), 3 crowd level (the NPC side and the panel row, with b3), 4 sit on any seat, 4 emote wheel.
- **b2**: 4 photo mode, after the ceiling art.
Coordinate shared pieces directly: Kit.Display (b3), the STAFF panel layout (b3), the seat reservations (b4).

## 3. Gates (lean)
luau-analyze clean, the offline tests passing; built and gated in your test place (TestPlace for the Building, TestPlace2 for the full world); one Sonnet Play run for your items, with captures of each new UI; then merge to main, a DALBIT glance and a SAVE POINT. Script-only items go live through Rojo. Directory boards that are part of the Building need a rebuild slot from the director.

## 4. Questions and report
Design questions go to the director as numbered questions with a recommendation. Report each item's commit and its Play result.
````

## 5. Answers after the brief (the user, 2026-10-30)
1. Event party music: ECLIPSE plays DarkTechno, DarkHouse and TechnoPulse; b3 picks 2-3 upbeat house tracks for the hall for the user to audition, ECLIPSE's set the fallback (rec). The hall's set (the user, 2026-10-30, after rejecting a first round as "childish"): **Mesmerize** and **Moon** (APM, Joshua Thomas Weller, "Analog Melodic Techno"); upscale nightlife, no cue map (the hall has no light rig).
2. Loading screen: the LED wordmark on black glass (rec).
3. The club fill (the user's own answer: "Every Dances, Extra Dancers, and more characters dressed in Rave, Clubbing attire"): every club NPC dances; extra event-only dancers; a new rave and clubbing look set (catalogue items, the Sonnet look-check). By b4 through a hook event mode calls.
4. Reduce motion also zeroes ECLIPSE's camera shake (the director's call).
5. Music controls for the hall, HWA and ECLIPSE only (the director's call).
6. A new ECLIPSE track without a cue map warns and runs on the loudness detector (the user: "In general music should have the metadata generated; if it isn't, it should fall back to the old logic").
7. The looks lean to nightlife (the user, 2026-10-30: "In general, Eclipse club NPCs should read more as Ravers and Clubbers. If that means you need to adjust the global and club ratio, do so. DALBIT is intended more for nightlife"): ECLIPSE always draws from the rave and clubbing look set; the house pool shifts to going-out evening wear; the street stays a city mix with some night-out looks. By b4 with item 3.
   Refined (the user, 2026-10-30: "Upscale Nightlife"): polished going-out wear, sleek black, tailored pieces, statement jackets, designer-feeling club looks without brands; not grungy festival wear.
8. The VIP dance spot (the user, 2026-10-30, a screenshot: "The middle standing area in the VIP section can also serve as a dancing platform for a smaller amount of NPCs"): 4-6 ClubLife dancers (rec), always, with more in event mode (rec), in the general club look (against rec: a VIP subset), on a lit floor inlay pulsing on the cue map (against rec: lighting only; a Building change). Dancers by b4, the inlay and its pulse by b3.
9. ECLIPSE hard techno (the user, 2026-10-30): all five candidates accepted (Industrial Heartbeat, Gravity Pulse Through Endless Darkness, DARK MATTER, Acid Wasteland, Hardstyle by Kosinus). ECLIPSE's normal rotation is about 70% the club set and 30% these hard tracks; event mode (staff-toggled) plays the hard set only. Each gets a cue map (b4 logs, b3 picks), the detector fallback until then. The hall's event list: Mesmerize and Moon (accepted; Use It Or Lose It and the first three were not).
   Built (b3, branch `eclipse-hard`, DECISIONS 5q-b3-5): the 70/30 is by plays (`Kit.Sound.PartyShare.Eclipse` 0.3), never a hard track right after another; `Kit.Sound.Party.Eclipse` is the one hard list, mixed into the normal nights and played alone in event mode; staff can pick each hard track. Cue maps made (b4's logs, b3's picks: `docs/detail-notes/eclipse-cues/cues.md`, `Kit.ClubLife.Cues`); the user's ear check of them is pending (`ear-check.md`).
10. Photo mode dims its disc inside lift cars (the user, rec); no gamepad entry for now.
11. Chunky Boots swapped (the user, 2026-10-30, rec): b4's look-check found a small white bracketed "K" tag on the back cuff, so all 14 wearers move to a logo-free Roblox-made black boot, found and look-checked by b4's agent. b4 also fixes the Part harness straps and restyles six daytime house looks into evening wear.
12. Event nights (the user, 2026-10-30: "every 3 nights is a event"): every third in-game night is an event night automatically, **dusk to dawn** (rec), then back to normal. **Staff override** (rec): staff can end an auto event early or start one on any night, and the three-night count runs on regardless. An **LED banner** (rec) through the announcement banner tells everyone at dusk that an event night is starting. The cadence and the banner text are in Kit; server-side, driven by the sky clock. By b3 with the CROWD/EVENT row.
13. The STAFF panel's crowd and event controls are one CROWD row (the user, 2026-10-30, a screenshot: "these should probably all be under the same section, because I assume they're mutually exclusive"): LOW, NORMAL, BUSY, EVENT, one lit at a time; EVENT turns event mode on, any other ends it and sets that level (the director's call on the details). By b3 in hud-space.
14. ECLIPSE B2B DJs (the user, 2026-10-30: "during events in eclipse, there are 3 DJs (they are doing DJ B2B). Have them constantly swap \"primary\" dj, where the other DJs either hype up or jump, and occasionally contribute to the DJ set"): in event mode the booth holds three DJs. The primary hands over **every second phrase or at a track change** (the user's own answer), on the cue map's phrase marks (the detector's beat grid without a map). The two others **hype the crowd and jump on the drops**, and now and then one steps in at the mixer or FX beside the primary (rec). **Three distinct upscale-nightlife DJ looks** (rec), each through the Sonnet look-check. Outside event mode, the usual single DJ. By b4 (ClubLife); check the booth fits three without clipping and report any Building change before making it.
15. Auto event and staff (the user, 2026-10-30, asked to clarify): an automatic event night is **locked on**; staff can't end it (against rec), so the CROWD row is disabled for that night with the reason shown. A staff-started event on a normal night **runs until staff end it** (rec), even past dawn. The cadence is **fixed** (rec): automatic events fall on nights 3, 6, 9, ... whatever staff do. Replaces item 12's "staff can end an auto event early". By b2 on auto-event.
16. More dances (the user, 2026-10-30: "Let's elaborate more dance animations, and these dance animations would see greater use during events. e.g. Hakken, other rave dance moves"). New custom animations through the 6e pipeline (studio/anim/build_anims.py; the user uploads them under the DALBIT group):
   - the hard set: Hakken, Jumpstyle (including the paired face-to-face form), the Melbourne shuffle (running man, T-step), a fist-pump stomp;
   - the club set: house jacking, cutting shapes, the Berlin sway;
   - arms and lasers: hands-up and glowstick-style liquid arm waves;
   - crowd moments: on the cue map's biggest drops, about once every 1-2 tracks and more often in event mode (rec), 50-100% of the ECLIPSE crowd (the user: "not literally everyone all the time") jumps or throws hands up together.
   The mix is music-driven (rec): hard tracks pull mostly the hard moves, club tracks the club moves, so events (the hard set) are mostly hard moves, rising on drops; each animation plays at the track's tempo. Players get the new dances in the emote wheel and the DANCE disc (rec). By b1, with b4's ClubLife hooks and the B2B DJs.
17. Kit.Finish.LiftHallMoon is removed now that the moon jar replaces it (the user, rec). By b3 on bench-moon.
18. The right-edge column (the user, 2026-10-30): **centred vertically on the screen's midpoint**; **STAFF sits directly above SETTINGS** (second from the bottom), the other discs above it; a new **EVENTS** disc at the top. By b3 in hud-space.
19. The EVENTS dialog (the user, 2026-10-30: "a new top HUD button \"Events\" which opens a dialog HUD UI showing the status of the current server, including if a current event is active, and the schedule"), for **everyone** (rec), in the lift HUD style:
   - event status: whether an event is on now, automatic or staff-started, and when it ends (dawn, or until staff end it);
   - the schedule in **in-game nights** (against rec: real time): TONIGHT, IN 2 NIGHTS, and the next few event nights;
   - server status: players in this server, the in-game time and weather, the crowd level.
   No now-playing. The disc's ring pulses gently while an event is live (the director's call; the user had no preference). The schedule follows this server's own night count (b2's per-server cadence, the director's call). By b2, on the event data from auto-event, through b3's HudText and EdgeSlot.
20. Item 16's design answers (b1's questions, 2026-10-30):
   - Tempo: each track's measured tempo stored beside its cue map; every dance, old and new, plays at it (the director's call, rec).
   - The biggest drops: b3 marks 1-2 peaks per track in the cue maps (the director's call, rec).
   - Crowd moments: the move follows the music, hard tracks jump and club tracks throw hands up; a 50-100% share each time; about once per 1-2 tracks, every peak in event mode (the director's call, rec). Kit values.
   - The mix: on a hard track about 70% hard, 20% arms, 10% club; on a club track 70% club, 20% arms, 10% hard; the hard share rises for one phrase after each drop (the director's call, rec). Kit values.
   - Paired Jumpstyle: **players too** (the user, against rec). The director's call on the mechanism: a player starting JUMPSTYLE PAIR shows a JOIN prompt to players within a few studs; whoever accepts is faced to them and synced, either can leave by moving; NPC pairs as well, mostly in event mode.
   - The old Shuffle: **kept** (the user, against rec), beside the running man and T-step.
   - Players: two new emote-wheel pages, HARD and CLUB, beside DANCES (the user, rec); the DANCE panel lists them under two headings and scrolls on small phones; in ECLIPSE a player's dance plays at the track's tempo, the speed slider scales from it.
   - Glowstick arms: **with a held glowing stick** (the user, against rec), in one of ECLIPSE's existing light colours, so the Palette is unchanged.
21. ECLIPSE rave lighting (the user, 2026-10-30: "during the \"hard music\" or events, the lasers should fire stronger, more often, do stronger faster sweeps, individually fire like in a rave, and the lights should be flashing more often. In addition, the overhead loop LEDS should also be animated with things like waves, flashes, patterns, etc (all synced to music)"):
   - **Graded** (rec): hard tracks on a normal night get a rave mode, and event mode pushes it further; club tracks keep today's show. Rave mode: stronger and faster laser sweeps, lasers firing individually in sequence, more frequent flashes, from the cue maps (drops, breaks, builds, bursts, peaks) and the tempo.
   - **The overhead loop LEDs** animated, all on the music: waves and chases round the loop on the beat, reversing on phrases; full-loop flashes and blackouts on drops and breaks; segment patterns (alternating halves, sparkle, sectors) changing each phrase; build-up ramps, a speeding chase and rising brightness landing on the drop.
   - Reduce motion (item 1) tones all of it down for that player, as for the strobes. The existing light colours only (the Palette is frozen). Kit values. By b3.
22. Event nights and the staff time controls (the user, 2026-10-30, rec: **follow the sky**): events follow the in-game sky. Holding at night on an event night keeps the event going; skipping past dawn ends it; skipping ahead through nights counts those nights, so a skip can land on the next event night; stopping the clock freezes the count. Replaces auto-event's elapsed-time night count with one driven by the sky's own night crossings. By b2 on auto-event.
23. The B2B DJs' entrance (the user, 2026-10-30, rec; ECLIPSE has no staff door): Yena and Riku come up the service lift (the staff lift the lower servers use), cross the lower lobby, enter by the club's main door (Plan.CLUB_DOOR) and walk the dance floor's south aisle to the booth; they leave the same way and are removed inside the closed service lift. By b4.
24. Early DJs (the user, 2026-10-30: "Occasionally, a DJ should already have entered earlier and is just lounging in the club waiting for the event to start"; the director's calls on the details): before a scheduled event night, each guest DJ has a Kit chance (about 40%) of arriving early, a Kit window before dusk, by the service lift route; it lounges in the VIP area (a reserved VIP seat or a ledge spot, never a player's seat) with idle and drink gestures, then walks to the booth when the event starts. Staff-started events can't be foreseen, so both DJs walk in then. By b4, using b2's event-night count.
25. Experienced clubbers, a new character class (the user, 2026-10-30: "Dark underground or clubbing nightlife outfits. Occasionally metal chain/jewellery. Occasionally black baseball caps. Occasionally Very long hair for women"):
   - where: mostly ECLIPSE, a few in UMBRA and on the street (the user's own answer, close to rec; at night on the street);
   - about a third of the ECLIPSE crowd (rec), mixed with the upscale nightlife looks;
   - more intense (rec): they favour the hard moves (hakken, the stomp; b1's set), dance closer to the booth and stay through the night;
   - occasional, subtle accents (rec): chains or jewellery on about a third, a black cap on about a quarter, very long hair on about a third of the women; Roblox-made catalogue items, or simple welded parts as 6a's apron; each look through the Sonnet look-check.
   By b4 (looks, crowd ratios), with b1 for the hard-move weighting.
26. The DJ booth entry (the user, 2026-10-30): the haze machine at the booth end nearer the club door **moves** (not removed, not clipped) to a nearby spot, such as under the console or behind the speakers, so the 2-stud gap is free; the extra DJs sidestep in through it. A small Building change and rebuild. There is no south aisle and no service-lift car: the DJs appear at Life's ServiceLift pickup out of every player's sight and walk the navmesh route to the booth. By b4.
27. Glowsticks are gear, not a dance (the user, 2026-10-30: "They are a gear equipped through dance HUD that can go with any other dance option selected - they are not their own dance"): a GLOWSTICKS toggle in the DANCE panel puts **a glowing stick in each hand** (rec), held over whatever dance is playing, in an existing ECLIPSE light colour. **Some NPC clubbers carry them, more in event mode** (rec). The uploaded Glowsticks arm-wave animation **stays as a normal dance** (against rec), renamed (e.g. LIQUID) so it doesn't clash with the gear. Replaces item 20's held-stick dance. By b1.
28. Faster dancing on hard and event tracks (the user, 2026-10-30: "hardstyle songs dance faster, event songs dance faster in general"), all as rec: the same rule as the DJs, a 1.4x target snapped to the nearest on-beat multiple of the track's tempo (usually 1.5x), so moves stay on the beat. **Everyone**: the NPC crowd, the DJs and players' own dances (a player's speed slider scales from there). On a normal night it applies to hard-set tracks; in event mode it applies to **every track**, the hall's event tracks included. The target is one Kit value shared with the DJs. By b1 with b4.
29. More halo LED animations (the user, 2026-10-30, after the director's elaboration):
   - patterns, all six added to the phrase rotation: counter-rotate (rings chase opposite ways), spiral (a corkscrew across the rings), scanner (two patches meet and bounce on the beat), bar fill (a quarter a beat, full at the bar's end), ripple (each kick pulses corona to inner to outer), comet (one sharp head with a long tail, a lap a bar);
   - drop and peak moments, all four: strobe ring (the whole loop strobes on the beat for a bar on the biggest drops, under the flash cap), blinder hit (on a peak, loop and corona to full for one beat, then black), gap hits (black in the beat before a drop, then full on it), rising chase (the build's chase keeps doubling until it reads as a solid ring on the drop);
   - colour: mostly white with **violet accents** (rec) from ECLIPSE's existing UvViolet: peaks, the break's ember and some pattern phrases; the Palette is unchanged;
   - where: **all tracks, toned** (against rec): a gentle version on club tracks on normal nights, full on hard tracks and in events. Reduce motion still keeps a player at the gentle breathing.
   Kit values, with tests. By b3, folded into rave before it merges.
30. The three halo levels don't converge (the user, 2026-10-30: "the 3 modes dont coverge"), all as rec:
   - **own pattern sets**: Club (club tracks on normal nights) smooth patterns only: comet, ripple, counter-rotate, a slow chase. Rave (hard tracks) sharp ones: scanner, bar fill, halves, alternate, quarters, sparkle. Event: spiral, rings and strobe-led patterns, plus every drop moment;
   - **colour per level**: Club white only, no violet; Rave white with violet accents; Event violet-led with white flashes (existing colours only);
   - **clear energy steps**: Club half-time, soft and never dark; Rave on the beat, high contrast; Event double-time chases, the deepest blacks and the strongest flashes.
   Refines item 29. By b3 in rave.
31. The lasers' "individually fire" (the user, 2026-10-30, correcting the interim single-beam chase: "When I said lasers firing as single beams, I didn't mean only one fires, I meant they operate on independent control"): each beam and laser unit has its own on/off, angle, sweep direction and speed, so many beams fire at once doing different things (crossing, fans opening and closing, groups alternating, some scanning while others hold, beat stabs); a one-at-a-time chase is only an occasional look. At Rave and Event (Event more beams, faster), under the flash cap and the no-beam-below-level rule. By b3 in rave.
32. Independent beams without a mess (the user, 2026-10-30, all as rec):
   - structure: **mirror symmetry** (the left and right laser units mirror each other); **beam groups** of 2-4 (each group independent, the beams inside it together); **at most two looks at once**;
   - timing: **locked to the beat** (every start, stop, turn and stab on a beat or half-beat); **one look per phrase** (8-16 bars);
   - density, a **graded cap**: Rave about half the beams lit at once, Event up to about three quarters, all only for a beat on peak drops.
   Not chosen: focal points, a forced order before drops. Refines item 31. By b3 in rave.
