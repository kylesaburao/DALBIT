# Brief 85: the accepted firing designs (the build spec)

Accepted by the user on 2026-11-24 ("Accepted"). This is the spec: the game build matches it, and differences ship
only with the user's word (`docs/ops/rules.md` "Building in the place"). Designed by Fable designers, judged by Sonnet
judges over four rounds against the checks in brief 85; the research behind it was session-local.

- `INDEX.md`: the coordination layer (one clock and song read, named orders, phase rules, leading layer, head looks
  and moves, landing light, short-section and outro rules) and the six patterns with their variants.
- One folder per pattern (`runway`, `carousel`, `kickwave`, `riser`, `burst`, `canopy`): README, filmstrips and timing
  strips for both venues; `storyboard_*.png` (a whole real track per venue), `orders_*.png` (the named fixture orders).
- `spec/patterns.py`: the design's single data spec, every pattern, variant and step table the images were drawn
  from, kept as the design record (not a tool; the build ports its data to Luau). `spec/check.json`: the designer's
  offline limit check per pattern and venue.
