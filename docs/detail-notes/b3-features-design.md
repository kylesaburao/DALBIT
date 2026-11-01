# b3 features: player features and sound (design, 2026-10-31)

Interview by d2 (the designer, briefed by the director k-bbq-roblox-51) with the user, 2026-10-31, run as a grilling
interview through AskUserQuestion at the user's word ("Use Grilling WITH AskUserQuestion"). Each item records the
chosen option, quoted as the user picked it, and the options not chosen. The user confirmed the whole summary ("Yes,
write them").

Binding for every item:
- New modules and new Kit values only; no existing module split or reshaped until brief 33's proposal is approved
  (BUILDER.md). Hooks into existing scripts are small additions.
- Screen text upper-case English through HudText (Kit.Display); mobile works for every UI.
- Sounds are Roblox library sounds, no uploads; animations are uploads with plain names (docs/ops/rules.md "Asset
  names"), .rbxmx under `studio/anim/out/<folder the user names>`.

## Features chosen (round 1)

Seated poses, street soundscape. Not chosen: photo mode upgrades (the recommended option), two-person emotes.

## 1. Seated poses

1. **The poses and rules:** "As described" (the recommended option). LEAN BACK, CROSS LEGS, CHIN ON HAND, ARM OVER
   THE BACK. While the player is seated, these replace the emote wheel's page (B or the EMOTE disc). A pose holds until
   the player stands, picks another, or picks something up with their hand (6b3's hand: eating ends the pose). Works on
   any seat. Four uploads: `SeatLeanBack`, `SeatCrossLegs`, `SeatChinRest`, `SeatArmOverBack`. Not chosen: keeping the
   normal wheel with the poses on a second page.
2. **NPC diners:** "Yes" (the recommended option). NPC diners fall into these poses between bites, with the same
   uploads. That part is b1's (studio/npc, the dining routine).

Owners: b3 (the wheel's seated page, the pose player, ending on a pick: listen to the hand's held state, 6b3's C3);
b1 (NPC diners).

## 2. Street soundscape

3. **"As listed"** (the recommended option). New ambience zones at street level, under the AMBIENCE slider:
   - the sunken market: chatter and sizzle;
   - the moon pool on Moonlight's plaza: water;
   - the crossings: a chime when a crossing turns to walk, and countdown beeps while it flashes (in step with the
     signal cycle, studio/streets);
   - everywhere else on the street: soft EV hums, a far siren now and then, and wind.
   Not chosen: everything except the sirens.
4. **Thunder** (b5 note item 9): b3 adds the thunder sound and its reach: full in the main floor's open areas, the Sky
   Garden and the street; muffled inside the main floor; faint on the lower floor; not heard in the club.
5. **Drone hum and busker** (b5 note items 4 and 14): b3 adds the swarm hum at the portal and in the Sky Garden while a
   drone show runs, and places the busker's guitar track (heard within about 40 studs) if it goes through the zones.
6. **Wet footsteps** (b5 note item 11, "Rain at the street too"): while it rains, footsteps on outdoor surfaces sound
   wet, the street included. Hook: `studio/sound/client/Footsteps.client.luau`'s per-material step (lines 127-150)
   reads the rain level (RainLevel, as SkyCeilingGlow does) and uses a wet group in `Kit.Sound.Footsteps`.

Owner: b3 (studio/sound); the crossing timing is read from b5's signals.

## Uploads for the user (plain names)

`SeatLeanBack`, `SeatCrossLegs`, `SeatChinRest`, `SeatArmOverBack`.
