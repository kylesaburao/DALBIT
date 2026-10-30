# Prompt 13: atmosphere prep (phase 5d, offline stage)

Written by the director session (`k-bbq-roblox-5c2-bf`) for b3. The user chose this work for b3 on 2026-10-30 (rec).

````text
This session prepares phase 5d of docs/ROADMAP.md (atmosphere: sound, time of day, weather) while other builders hold the place. The 5d scope is the ROADMAP's 5d row, in full: read it first. This stage is the interview, the design and offline code. The place work comes after 5c3.

Read first, in full: docs/HANDOFF.md, docs/BUILDER.md (the "Process rules" section at the top overrides the rest), the ROADMAP 5d row, docs/lighting-sound-notes.md (the 5b sound build), studio/Workspace.README.lua (§9 lighting, the sound sections), the sound code in studio/build (zoned sound, the club muffle, the music-driven strips) and studio/club (6e's runtime scripts, which read the music).

## 1. Who holds what
- b1 holds the place for 5c2; then b2 holds it for 5j and 5c3. You make no place writes, no Play mode and no captures. Read-only Studio calls only when the holder confirms it is between writes: ask b1 [8c45f3] (or b2 [3a19c0] once it holds) directly.
- Work in your own worktree, `git worktree add ../k-bbq-roblox-5d -b 5d origin/main`. Commit and push only on `5d`. Rojo is the director's and always serves main: never start, stop or repoint it, and don't merge into main until you hold the place.
- Don't edit render_plan.py, Kit.Palette, Kit.Finish or Lighting values. Changes to the frozen Lighting (the time-of-day cycle) are proposals for the user, through the director.

## 2. Work
1. **The three bugs the user found**, diagnosed from the code (and read-only Studio reads when allowed): the club music heard in the "outdoor hallway" (the user's correction, 2026-10-30: "outdoor hallway" means the main BBQ floor's exterior section open to the outside, the open-air wind portal and terrace, on the floor above the club); ECLIPSE's silent south-west corner; the music muting when the camera is placed against the floor. For each: the cause with file and line, the proposed fix, and how it will be tested once you hold the place.
2. **The sound design**: zone playlists (3–5 library tracks each, server-timed so every player hears the same moment, built so a later player DJ can skip and pick in the hall and ECLIPSE), grill sizzle, crowd walla, door and object sounds, material footsteps, kitchen bustle, the city at the portal, ECLIPSE's bass felt in HWA and UMBRA, UMBRA's fire and record crackle. Survey the Roblox audio library candidates by asset id where you can.
3. **Time of day and weather**: a slow dusk-to-night cycle (golden hour → blue hour → night over about 30–45 minutes, then a short skip back), server-shared with a staff override; the city's lights coming on through dusk; interior lights, exposure, ambient and haze following the time; clouds below the junction and occasional rain on the glass. Propose the Lighting keyframes as values.
4. Write the code you can offline on `5d` (new runtime scripts mapped by Rojo like 6e's, values in Kit), with `luau-analyze` clean.

## 3. Questions
Send the director the design decisions as numbered questions (options, a recommendation, the reasoning), blocking items first, in rounds of up to four. Don't ask about part locks or performance (the process rules).

## 4. Report
Notes in docs/detail-notes/5d/ on your branch. Report to the director: the bug diagnoses, the design proposals, the code written, and the branch hash.
````

## 5. Answers

1. 5d round 1 (the user, 2026-10-30, all as rec; b3's docs/detail-notes/5d/bugs.md on `5d` 50e275f):
   1. Listener: **the character's head** (SoundService.DefaultListenerLocation = Character). The user's yes to this SoundService write.
   2. The club on the main floor above it: **silent** (a fourth muffle state, Above, for listeners above the lower ceiling).
   3. ECLIPSE's SW corner: **a wall speaker** on the west wall at about plan (146, 99), aimed east, the twin of the service bar's BarSpeaker, with an 8th emitter at its aim. b3 adds `CLUB_SW_SPEAKER` to render_plan.py on `5d` in its own marked block (the director's call), with both checks passing, and rebases before merging.
   4. Playlists: **server shuffle, synced** (one AudioPlayer per zone; the server publishes the track and its start time; a later player DJ uses the same call).
   b3's own calls stand: one club box owner (Kit.clubBox), and UMBRA's bookcase door added to ClubMuffle.
2. 5d round 2, the dusk-to-night cycle (the user, 2026-10-30; b3's docs/detail-notes/5d/time-of-day.md on `5d` 70cf3e9; the keyframes Golden 17.65 (today's frozen Lighting), Sunset 18.05, Blue 18.45, Night 19.25, applied per client from a server clock, accepted as proposed):
   5. City lights: **wake up floor by floor** (rec): 30% of the window panels lit at golden hour, the rest by floor line and tower from 17.75 to 18.45; crowns, bridges and halls from 18.10.
   6. Night: **moonlit plus about 400 stars** (against rec: no stars); Brightness 0.8 at blue hour and 0.5 at night, soft moon shadows.
   7. Loop: **about 38 minutes, then a 20-second cloud bank** through the junction that clears on golden hour; a short brightness dip on the lower floor (rec).
   8. The test window (transient Lighting changes, all restored, nothing saved) is in scope under the standing yes: b3 runs it when it holds the place (the director's call; no question for the user).
3. 5d round 3, the sounds (the user, 2026-10-30, all as rec; b3's `5d` 32f17d6, docs/detail-notes/5d/audio-candidates.md):
   9. Footsteps: **Roblox's footstep varied by the floor material**, for players and NPCs tagged "DalbitNpc".
   10. Playlists: **b3's lists**, auditioned by the user in Play after the build; b3 checks the club rig's burst rate on each new ECLIPSE track.
   11. **Per-table sizzle** (three loops dealt in turn, louder when seated) **and a murmur that follows the seated count** (6a sets WallaLevel per zone).
   12. **Both**: a bass-only copy of the club's set in HWA and UMBRA (never upstairs), and the city at the portal (far traffic, gusts, a hum on each air taxi).
   Director's calls on b3's process questions: b3 may edit context_plan.py on `5d` in a marked 5d block (re-export ContextPlan.luau, its checks passing), as with render_plan.py; and b3 adds the frozen ColorShift_Bottom 0,0,0 and ShadowSoftness 0.2 to README §9 as a record of existing values (no change to Lighting).
4. 5d round 4 (the user, 2026-10-30, all as rec; b3's `5d` df43235):
   13. Clouds: **a deep particle deck** 220–400 studs below the plate, under the taxis' lowest route, tinted by the time of day.
   14. Rain: **evening showers**, about one cycle in three, about 5 minutes, after sunset only; drops and streaks on the façade glass, rain past the façade and into the portal, rain sounds.
   15. Sky staff: **the owner plus a Kit list of user ids**, by chat command (/sky, /rain), moving to a group rank and phase 6's staff UI later.
   16. Small sounds: **all of them**, auditioned by the user in Play.
5. 5d Q17, rain's effect on the light (the user, 2026-10-30, rec): **grey plus overcast**: while it rains, on the main floor and outside only, Atmosphere Density +0.06 and Haze +1.5, Brightness ×0.6, Glare off, and Roblox Clouds overcast (Cover up to 0.85) above the junction; both fade with the rain; the club and the lower floor are untouched; each switchable in Kit.
6. The sky admin UI (the user, 2026-10-30: "members of group https://www.roblox.com/communities/802018614 have an admin UI (closeable just like dance UI) which can control (time of day, weather)"). Every member of group 802018614 (any rank; checked on the server with Player:IsInGroup, with the group id in Kit) gets a small admin panel, toggled open and closed like the ECLIPSE dance HUD and in its visual style: time of day (jump to Golden, Sunset, Blue, Night; hold; resume the cycle) and weather (rain on, rain off, auto). Every action is validated on the server (membership checked per request, not trusted from the client). This replaces 15's owner-plus-id-list as the control (the owner keeps access; the chat commands stay as a backup for the same people). By b3 in 5d.
7. The sit sound comes out (the user, 2026-10-30: "remove the seat sitting sound - it sounds like something rude"): no chair-scrape or any other sound when a player or NPC sits; remove it and its Kit entry (amends item 16). By b3 in 5d.
8. 5d round 5, from the transient Lighting test (the user, 2026-10-30, all as rec; captures docs/detail-captures/5d-lt-*.jpg on `5d` 3c656dc):
   18. Sunset key **moves to 17.95**: the sun on the horizon in the corridor, glare and rays showing.
   19. Moonrise: **a soft fade** of the light down before Roblox's switch at about 19.21 and back up after it; the soft moon shadows kept.
   20. The sun's disc **shrinks to nothing between sunset and blue hour** during the cycle; the saved value stays.
   21. Night: **about 2,000 stars and a warm night glow on the city's lit windows** (255, 190, 120, set per client; a new Context.Finish entry, the user's yes).
9. A full Minecraft-style day (the user, 2026-10-30: "day night cycle should follow minecraft day/night cycle sped"; then "Full day, 20 min", rec). This replaces item 2's dusk-only cycle and item 7's loop (the cloud-bank skip): a full 24-hour day in 20 real minutes with Minecraft's proportions (about 10 minutes day, 1.5 sunset, 7 night, 1.5 sunrise), looping continuously with no skip. It needs a daytime look (bright noon) and a sunrise added to the keyframes: the user's yes to retuning the frozen Lighting for midday, with the saved place still holding today's golden values. Kept from earlier rounds: the city waking floor by floor through dusk (and going dark by floor through sunrise), the moonrise fade, the sun disc hidden below the horizon, 2,000 stars and the window glow at night, rain only after sunset, the admin panel's jumps (add Noon and Sunrise). The lower floor keeps its tuned interior values. By b3 in 5d, with captures at noon, sunset, night and sunrise.
10. 5d round 6, the 20-minute day (the user, 2026-10-30, all as rec): b3's plan stands (one looping 24 h clock; keys Night, Sunrise, Noon, Golden (the saved look), Sunset, Blue; a soft fade at moonset; the disc hidden below the horizon; the city lights by floor through dusk and dark again through sunrise; the lower floor unchanged; Noon and Sunrise on the panel; a short transient test first).
   22. Noon: **clear high noon**: Brightness 3, ColorShift_Top 255,250,240, Atmosphere Density 0.30, Haze 1.2, Glare 0, a pale warm-grey haze, OutdoorAmbient about 150,148,145, sun rays off, the main floor's exposure −0.5.
   23. Sunrise: **composed**: the sunset mirrored cooler (pink and gold in the east), the moon setting softly, the city going dark by floor to full sun.
   24. Timing: **linger on golden hour**: day 9, sunset 2.5, night 7, sunrise 1.5 minutes (20 in all), golden hour about a minute.
   25. Rain: **night only**, about one night in three, about 5 of its 7 minutes, with the approved greying and overcast.
11. ECLIPSE's SW corner (the user, 2026-10-30, rec; b3's play-test 2: (150,86) −7.7 dB against the 4 dB target, the moved wall speaker no help): **a second club emitter** in the SW corner, tuned to the target with no hot spot; a Plan constant in b3's marked render_plan.py block; measured in b3's sky Play run.
12. The user's play (2026-10-30): "Bottom floor music is way too loud and uneven across the floor" and "Club music is still audible outside the club" (heard in HWA and UMBRA). The lower floor's zone music comes down to about the main floor's level and evens out across the floor; **the bass-only copy in HWA and UMBRA comes out** (rec; amends item 12 of round 3): no club sound outside ECLIPSE with its doors shut, only a short spill by an open door. By b3 in 5d, measured on a grid before and after.
13. The user's play (2026-10-30): "the music on main floor overlaps. The main floor DJ and ambient music are audible at the same time at certain places." One music source at any spot on the main floor: the hall DJ's area ducks the zone playlist, with a short crossfade at a boundary set where the rooms change, never mid-seating; mapped on a grid before and after; values in Kit. By b3 in 5d.
14. The user's play (2026-10-30): "the rain drops are falling horizontally." Rain falls near-vertical, with at most a slight wind slant, past the façade, in the portal and as streaks on the glass; a rain capture in the report. By b3 in 5d.
15. The staff sky panel (the user, 2026-10-30, from a screenshot: "There is wasted empty space on the right side"; "It's not clear what the RESUME option does or CYCLE option does. There should just be a CYCLE option which I assume means follow the normal timing automatically"): HOLD and RESUME removed; a time key jumps to and holds that time, CYCLE returns to the automatic 20-minute day; the header and highlight show Held key or Cycle; three columns (SUNRISE NOON GOLDEN / SUNSET BLUE NIGHT / CYCLE full row; rain ON OFF AUTO in one row), no empty column. By b3 in 5d, with a capture.
16. The user's play (2026-10-30): "We should not be able to hear main level dj music, downstairs." Below the main floor's slab (the lower floor, UMBRA, ECLIPSE, the lower lobby, the stair past its upper landing) none of the main floor's music plays, and none of the lower floor's upstairs; a short crossfade on the stair; lower-floor grid points in the DJ's measurements. By b3 in 5d, in the room hand-over of item 13.
17. The user's correction (2026-10-30): "The audio/ambiance downstairs in HWA should be audiable throughout the HWA zone." Lower HWA's music and walla reach every part of it evenly (the glass bar, the communal grill, the bar lounge, the private rooms, the walks between), at about the main floor's dining level; not into UMBRA or ECLIPSE, not upstairs (item 16); grid points in each space before and after. Sharpens item 12. By b3 in 5d.
18. The user (2026-10-30): "Please drop `Waiting (APM, Richard Brown)` … from the game. It's creepy and not what you thought it was." DiningWaiting (1837629598) out of Kit.Sound and the Dining playlist (four tracks remain) and the audition list. By b3.
19. The user (2026-10-30): drop `House In The Sky (APM, After In Paris)` (1835490471) from the Hall DJ playlist (four tracks remain) and the audition list. By b3.
20. The user (2026-10-30): the lift HUD moves to the left side and gets a bit smaller (Kit.Lifts.Hud). By b3.
21. The user (2026-10-30, a screenshot of the staff panel): drop the 하늘 SKY subtitle; add a TELEPORT section to the lift destinations (G, 150, 151, 181). Answers, all as rec: staff only (isStaff, re-checked on the server); landing just outside each floor's lift doors; a quick fade (about 0.5 s, covering the streaming wait); one scrolling list (TIME, RAIN, TELEPORT). Also "/tp" beside "/sky" and "/rain"; refused while riding a lift or seated. By b3.
22. The lift HUD on phones (the user, 2026-10-30, rec): on small screens the floor buttons go into a 2x2 grid with a larger height share (about 30-33 px buttons); desktop unchanged at Height 0.45 on the left. By b3.
23. The lift halls' lighting (the user, 2026-10-30, a screenshot of 151: "unusual uniform lighting everywhere"): **dramatic and dim** (against rec: downlight pools and a door wash): mostly dark, tight spots on each lift door and its sign and on the bench vases and planters, shadows on; **all lift halls** (G, 150, 151, 181) through one Kit lighting set (rec); Lighting unchanged. By b3 in its Building rebuild.
