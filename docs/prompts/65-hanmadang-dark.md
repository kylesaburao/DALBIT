# Brief 65: Hanmadang dark inside by day (investigation)

The user, 2026-11-11: "In parallel, investigate how to make HANMADANG stadium dark inside even when it's daylight
outside. I want it to be an enclosed dark stadium fit for a rave. Ideas include at least placing black tinted glass inset
in the roof cross beam supports" (with a capture of the roof's lit X-beam ring and the sky showing through it); then "Also consider sliding doors".

Lighting is frozen except by the user's word (CLAUDE.md); any Lighting or Palette change the findings need goes to the
user as a question. First step: a read-only investigation (owner: the director's Fable analyst), findings and options
here, then the user's answers.

## Findings (the director's Fable analyst, 2026-11-11; report in the director's scratchpad hanmadang-dark.md)

The roof is closed (no transparent parts, no oculus). Daylight enters through the open band where the wall forks (the
X-beams, README 33.2) stand, 67 to 110 studs up (about 13,000 sq studs open to sky), the louvre band 30 to 55 (about
6,400) and the ground openings (about 2,000). Glass alone can't make the bowl dark: Ambient and OutdoorAmbient light even
windowless rooms here (README 9, why the lift halls have a per-client zone), and the Atmosphere haze is drawn by
distance through walls. Only `SkyCycle` (studio/sky/client) writes Lighting.

## Answers (the user, 2026-11-11)

1. **Always dark** ("Always dark"): fixed black glass in the fork band's cells and behind the louvres; dark-glass sliding
   doors at the arrival and the exits (the existing parked sliding pairs run).
2. **A stadium lighting zone** ("Yes, a stadium zone"): `Kit.Atmosphere.Interiors` gains a Stadium entry with a round
   zone; inside, each player's Lighting blends to a dark, low-haze interior. The user's word for this Lighting change.
3. **A new stadium black glass** ("Add a stadium black glass"): one palette entry, near-opaque black; its exact
   transparency from a test-place trial. The user's word for this Palette change.
4. **The fork band closes** ("Accept, close it"): the climb through the fork cells ends; the forks stay climbable on
   their inner face.
5. The director's calls: a short test-place trial first (glass darkness, shadow, sky occlusion, the zone's values); the
   louvre band closes too; no moving parts on the roof band.
6. **The glass waits for the Rust Stadium** ("Wait for Rust"): the zone and the sliding doors are built now (game code,
   owner b3); the black glass in the fork band and behind the louvres comes with b5's Rust Stadium section (brief 62).
