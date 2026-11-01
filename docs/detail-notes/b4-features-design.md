# b4 features: the ECLIPSE club (design, 2026-10-31)

Interview by d2 (the designer, briefed by the director k-bbq-roblox-51) with the user, 2026-10-31, run as a grilling
interview through AskUserQuestion at the user's word ("Use Grilling WITH AskUserQuestion"). Each item records the
chosen option, quoted as the user picked it, and the options not chosen. The user confirmed the whole summary ("Yes,
write them").

Binding for every item:
- New modules and new Kit values only; no existing module split or reshaped until brief 33's proposal is approved
  (BUILDER.md). The light row drives the rig through its existing `Cue` hook (README:1677-1679) and the existing looks.
- Lasers stay blue and never aim down (DECISIONS:868, 915); flashes stay under the 3-a-second cap at every level
  (README:1704); REDUCE MOTION keeps removing strobes and flashes.
- No FPS checks. Palette and Lighting frozen. Uploads get plain names (docs/ops/rules.md "Asset names").
- Staff UI follows the sky panel's chip rows and Kit.Display (one row, margin, padding, upper case).

## Features chosen (round 1)

Staff LIGHTS row (the recommended option), CO2 jets and confetti, glowstick throw. Not chosen: the dance-off ring.

## 1. Staff LIGHTS row

1. **The chips:** "As listed" (the recommended option). A new LIGHTS row on the STAFF panel (and a chat backup):
   - BLACKOUT DROP: the rig goes dark until the next drop, then everything fires at once; it gives up after 32 s if no
     drop comes;
   - STROBE BURST: 4 s of strobes at the existing cap of 3 flashes a second;
   - LASER SWEEP: every laser group sweeps together for 8 bars;
   - FOG BLAST: the haze machines puff hard for 6 s;
   - AUTO: back to the music-driven show;
   - CONFETTI (item 3): one burst on demand.
   Not chosen: BLACKOUT DROP and AUTO only.
2. **Event nights:** "Yes" (the recommended option). The LIGHTS row works on event nights too (unlike the crowd row,
   which stays locked until dawn). Not chosen: locked on event nights.

Owners: b4 (the cues in studio/club); the row on the staff panel is the sky panel's (b5, studio/sky), which passes the
request to b4's rig.

## 2. CO2 jets and confetti

3. **When:** "CO2 every peak, confetti events" (the recommended option). CO2 jets shoot up from the DJ booth's front
   on every peak drop, every night; confetti falls over the pit only on event-night peak drops; the staff CONFETTI chip
   fires a burst on demand. Not chosen: both every peak; both on event nights only.
4. **Confetti look:** white plus the room's current accent colour (violet, or red on a red peak).
5. **Confetti build:** particles, not parts. The user, correcting the earlier "real small pieces" answer: "Correction to
   confetti, use particles, NOT BLOCKS". Then "Fall and vanish" (against the recommended fake floor layer): falling
   particles over the pit only; nothing stays on the floor. Not chosen: real pieces that settle; a flat particle
   layer on the pit floor.

Owner: b4 (studio/club; the CO2 nozzles, if they need fittings on the booth front, are a Lower/Eclipse build change for
b6's turn).

## 3. Glowstick throw

6. **"Club only"** (against the recommended "anywhere glowsticks are on"). Inside ECLIPSE, a THROW button shows in the
   DANCE panel while GLOWSTICKS is on. A thrown glowstick arcs forward, lands, keeps glowing on the floor for 60 s and
   can be kicked around (loose, not fixed); no pickup. One throw every 3 s per player; at most 30 on the club floor,
   the oldest fading first; it takes the wash colour. On peak drops 2 to 4 NPC clubbers throw one too. One upload: an
   overarm throw (`OverarmThrow`). Not chosen: anywhere; with a pickup.

Owners: b4 (the throw, the floor glowsticks, the NPC throws); the THROW button sits in the DANCE panel (b3's
studio/player DancePanel adds the button and sends the press to b4).

## Uploads for the user (plain names)

`OverarmThrow`. No sounds to upload (library only).
