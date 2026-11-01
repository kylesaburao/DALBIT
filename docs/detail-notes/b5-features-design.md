# b5 features: lifts, sky, streets and display (design, 2026-10-31)

Interview by d2 (the designer, briefed by the director k-bbq-roblox-51) with the user, 2026-10-31, run as a grilling
interview through AskUserQuestion at the user's word ("Use Grilling WITH AskUserQuestion"). Each item records the
chosen option, quoted as the user picked it, and the options not chosen, so nobody re-proposes them. The user confirmed
the whole summary ("Yes, write them").

Binding for every item:
- New modules and new Kit values only. No existing module is split or reshaped until brief 33's proposal is approved
  (BUILDER.md); hooks go into existing code as small additions.
- Every runtime change to the sky's light below has the user's yes in its own question. Nothing is saved to Lighting;
  each client changes it at runtime, as SkyCycle and rain do (README "Sky cycle", "Rain").
- No FPS checks. Parts count against the cap of about 250,000 (198,521 at brief 21, before 6b2/6b3).
- Screen text is upper-case English, one row with margin and padding (Kit.Display), no middle dot.
- Uploads get plain names (docs/ops/rules.md "Asset names"); .rbxmx under `studio/anim/out/<folder the user names>`.

Places named here, from the plans: the wind portal spans x 144-200 and is open at its south end (y 0) and north end
(y 240) (README:482); the Sky Garden at 181 (SkyGardenPlan); the moon pool on Moonlight's plaza south of the G hall
(DistrictPlan.luau:770-777); the sunken market (README:4664); the towers from ContextPlan.luau:548-645.

## Features chosen (round 1)

The user picked all four offered: drone light show (the recommended option), thunderstorm and misty dawn, street life,
city screens.

## 1. Drone light show

1. **When:** "Event nights + staff chip" (the recommended option). Once each event night at the night's middle, about
   90 s; a staff DRONES chip on the sky panel and `/drones` start one at any time. Not chosen: every night; staff only.
2. **Sequence:** "That sequence" (the recommended option). The drones rise as scattered stars, then form a full moon,
   the 달빛 DALBIT wordmark, a grill table with three rising wisps, a heart, then scatter into stars and sink away.
   About 12 s per shape, about 4 s between shapes. Not chosen: a shorter moon-and-wordmark show.
3. **Colours:** "Cool white + warm gold" (the recommended option): the lift displays' cool-white LED, with the moon and
   the grill's embers in warm gold. This is the user's yes to the new light colours (Palette is otherwise frozen).
   Not chosen: white plus the club's violet; shifting colours.
4. **Build and sound:** "As described" (the recommended option). About 300 neon spheres per swarm, no real lights,
   moved on each player's client; no soundtrack of its own (the zone's music carries on); a soft swarm hum at the
   portal and in the Sky Garden while it runs. Not chosen: its own track; silent.
5. **Where:** "Two mirrored shows" (against the recommended single south-south-west show). Two swarms run together:
   - south: centred about plan (-20, -720), height z 300-500, about 740 studs from the portal's south end, seen from
     the south end and the Sky Garden, the far south tower lit behind it, clear of the south-west tower's footprint and
     450+ studs above the south air-taxi route;
   - north: its mirror, about plan (170, 900), z 400 or higher, seen from the portal's north end and the Sky Garden,
     clear of the north air-taxi route (z 150-210).
   About 600 parts in all. The staff chip starts both.
6. **Telescopes:** "Leave the scopes" (against the recommended re-aim of one scope each way). The Sky Garden's six
   telescopes keep their towers.

Owners: b5 (studio/sky: the schedule, the chip, the swarm client; the event-night hook). The hum is a library sound in
b3's sound zones (b3 adds it).

## 2. Thunderstorm

7. **How often:** "1 rain night in 3" (the recommended option). About one rain night in three is a storm: heavier rain,
   lightning, thunder. The sky panel's RAIN row gets a STORM chip (and `/rain storm`). Not chosen: every rain night;
   staff only.
8. **Lightning:** "Yes, softer with REDUCE MOTION" (the recommended option). Bolts flash inside the cloud deck below
   the junction (z -400 to -220); each flash also brightens the sky for a moment, a runtime change to the sky's light
   (the user's yes). With REDUCE MOTION on, the flashes are much softer; the bolts still show. Not chosen: bolts only.
9. **Thunder:** "Club stays sealed" (the recommended option). Thunder follows each flash after a second or two: full in
   the main floor's open areas (the wind portal, the terrace), the Sky Garden and the street; muffled inside the main
   floor; faint on the lower floor; not heard in the club. Not chosen: the same everywhere.

Owners: b5 (the storm plan, the bolts, the flash); b3 (the thunder sound and its zones, library sounds).

## 3. Misty dawn

10. **When:** "After every rain night" (the recommended option). After every rain or storm night the cloud deck rises
    into fog round the tower through sunrise and clears by mid-morning, a runtime haze change (the user's yes). Not
    chosen: one dawn in three at random.

Owner: b5.

## 4. Rain at the street and umbrellas

11. **Street rain:** "Rain at the street too" (the recommended option). Today the rain stops about 120 studs below the
    restaurant, far above the cloud deck and the street (z -2000). When it rains up top it now also rains at street
    level: drops near the camera on the street, the wet look, and pedestrians react (item 12). Wet footsteps everywhere
    outdoors in rain, the street included (b3's footsteps, b3 note item 6). Not chosen: dropping the umbrellas.
12. **Umbrellas:** "Two thirds; the rest hurry" (the recommended option). While it rains at the street about two thirds
    of the pedestrians open an umbrella (a small canopy and pole, only while raining) and the rest walk faster with a
    hand over their head. Two uploads: an umbrella walk (`UmbrellaWalk`) and a hand-over-head walk (`HandOverHeadWalk`).
    Not chosen: everyone with an umbrella.
13. **Street sky in rain:** "Yes, like up top" (the recommended option). The street's sky greys and dims with the rain
    like the main floor's, a runtime change to the sky's light at street level (the user's yes). Not chosen: drops
    only.

Owners: b5 (studio/sky: rain at the street; studio/streets: umbrellas and hurrying).

## 5. The busker

14. **Who and when:** "As described" (the recommended option). An NPC with an acoustic guitar who plays from dusk to
    late night: a library acoustic track heard within about 40 studs; passing pedestrians sometimes stop to watch for a
    few seconds; no tipping (6c's "Tips: none"). One upload: a guitar strum (`GuitarStrum`). Not chosen: all day.
15. **Where:** "Moon pool north edge" (the recommended option). On the stone strip along the moon pool's north edge,
    about plan (10, -47), facing south, clear of the plaza's walk routes; the benches south and west of the pool look at
    them across the water, framed by the moon ring. If the ring's plinth hides the busker from the south benches, use
    about (20, -47). Not chosen: the G hall forecourt.

Owner: b5 (studio/streets). The guitar track is a library sound (b3 places the emitter if it goes through the sound
zones).

## 6. The market vendor

16. **As described** (the recommended option). An NPC at one stall in the sunken market. About every 30 s while a
    player is near: a flip on the griddle, a sizzle, and a chat bubble with one line in upper-case English, for example
    "HOTTEOK, FRESH OFF THE GRILL", "TTEOKBOKKI, NICE AND SPICY", "ODENG, WARM BROTH". One upload: a griddle flip
    (`GriddleFlip`). Not chosen: a vendor at every stall; no bubbles.

Owner: b5 (studio/streets).

## 7. City screens

17. **What they show:** "That rotation" (the recommended option). Each screen cycles every 10 s: the time and the
    weather; the next event night, counting down; the drone show live while one is on; made-up 2100 ads for original
    brands (an air-taxi line, a robot noodle bar, a sky-garden tea house, MOONLIGHT 600 M UP). One row of upper-case
    English with margin and padding. Not chosen: ads only; info only.
18. **Which towers:** "Far south, far north, Lotus Star" (the recommended option): the far south tower's north face
    (y -1010, x -50 to 230; straight out from the portal's south end), the far north tower's south face (y 1120, x 50
    to 310; from the north end), and the south-west Lotus Star's north face (y -410, x -320 to -100; at about the Sky
    Garden's eye level, z 600-850). Not chosen: the two far towers only.

Owners: b5 (the screen client and content); the screen surfaces on the towers are context build (b6, studio/context).

## 8. Dropped

19. **Lift floor count:** "Drop it" (the recommended option). It was d2's own addition inside the city screens option,
    not asked for; the lifts stay as they are.

## Uploads for the user (plain names)

`UmbrellaWalk`, `HandOverHeadWalk`, `GuitarStrum`, `GriddleFlip`. Sounds are library sounds, no uploads.
