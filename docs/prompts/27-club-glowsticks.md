# 27: glowsticks follow ECLIPSE's colour

The user, 2026-10-31: "when inside ECLIPSE club, the glowsticks color follow the club's color.
Outside, they remain purple." Builder: builder1 (between its turn 4 and A5's Studio check).
Directed by `k-bbq-roblox-93`. Scripts only.

```text
You are builder1 (director: k-bbq-roblox-93). Read README's ClubDance, the glowsticks paragraph
and ClubRig's wash before starting.
1. Inside ECLIPSE (Kit.clubBox, the same zone test as brief 24's crowd mode), every glowstick
   follows the club's current wash colour. That covers players' sticks and the crowd's, and both the
   Neon stick and its PointLight. It reads the colour from ClubRig's own state, the one source, and
   crossfades with the wash as it changes (no cuts, which matches ClubRig's rule).
2. Outside ECLIPSE the sticks stay Neon UvViolet, as now. Crossing the club's boundary fades between
   the two over a short time from Kit, with no pop.
3. It's done on each client (no server colour writes), so everyone sees the same colour from the
   shared state. With REDUCE MOTION on, sticks still take the colour but snap rather than flicker.
   Offline test for the colour pick (inside, outside, crossing). One short Play check with a
   scripted dancer inside and outside, one capture to the director. README, DECISIONS, report.
```
