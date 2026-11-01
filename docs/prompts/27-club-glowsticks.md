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

4. **Bug: the DANCE disc rests with a bright white rim (the user, 2026-10-31; logged only, not yet assigned).**
   The user's capture: EVENTS, PHOTO and EMOTE rest with a faint grey ring and grey text, but DANCE always
   shows a bright white ring with white text, even when not dancing and with no glowsticks on.
   Cause, from the code: studio/club/client/DanceHud.client.luau:209-211 builds the toggle's rim at
   RingWidth with Transparency 0 (a "bright rim" by its header, line 199). Line 217 sets its label to
   "Primary". Line 604 colours the rim LedColor when idle, so at rest it never uses the edge discs' resting
   look.
   Expected: at rest DANCE matches the other edge discs (their resting ring transparency and Secondary
   text), and goes bright only while the panel is open, a dance is playing or glowsticks are on. In ECLIPSE
   the breathing rim (lines 934-966) applies only in those active states. Take the resting values from
   the same Kit source the other edge discs read (EdgeSlot), not new literals.
   Also seen in the capture, for the owner to check: STAFF's text rests bright (Primary) while the others
   are grey. It may mean "available to you"; if not, it rests Secondary too.
   Scripts only. Assigned 2026-10-31 to builder1, to fix before this session closes (the user: "Yes, fix now").
