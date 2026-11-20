# Brief 81: a sky-junction storey in the old megatall's gap

## The user's request (2026-11-16)

"When we moved MOONLIGHT from the original tower into Gust Tower, the original location has a gap left behind that
wasn't filled in with anything. Fill that gap with the same park section observed in the other section transition
zones of that tower"

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Area: the context's own tower
(`studio/context/Context.luau` `Context.ownTower` and `Context.junction`, `ContextPlan.OWN`; README sections 16
"Own tower", 20 and 24). It completes brief 66 answer 9's "finer tidy-up later" of the old site ("Skyline tower, gap
closed"). Context changes are deployed at a MOONLIGHT context turn.

## What exists

- The megatall (OwnTower) repeats the sky junction once below and once above MOONLIGHT's old slot,
  `ContextPlan.OWN.junction_gap` (600) away: JunctionBelow, and JunctionAbove (floor 181, brief 67: decks, the eight
  ring columns, a glass balustrade with a brass rail, a glass room with a lit ceiling, its core and tables, a lawn with
  trees and benches; seen from outside only, nothing collides, no lift stops).
- MOONLIGHT's old slot is the band between `Plan.Z_DECK_BOT` (-12) and `Plan.Z_DECK_TOP` (80): 92 studs, exactly one
  junction storey's height (`jh` in `Context.ownTower`). Since the move it stands open. The builder first records what
  is in the slot now (any infill from the move) before building.

## The user's answers (2026-11-16)

1. **Reach:** "Seen from outside only (Rec)". The slot gets the same sky-junction storey as floor 181, built in full
   detail and lit at night as the others are, with no lift stop, no collision and no routes, as section 24's floor 181.
2. **Variation:** "Same design, own tree layout (Rec)". The same storey design, its trees and benches placed by a seed
   of its own (as floor 181's trees draw from a Random of their own on `OWN.seed`), so the three storeys do not read
   as copies.

## Build items

3. One more call of the existing junction constructor at the slot's band (no second implementation), named as the
   others (for example `JunctionMid`, a chunk of OwnTower), meeting the deck bands face to face; any plain infill left
   by the move is removed in the same turn. Its seed is a Kit or ContextPlan value.
4. The context snapshot (`context.sums`), the locks gate and `build_mock_test.py` (the new storey holds the full
   storey's pieces, none colliding) are updated; the part count against the part cap (`docs/ops/rules.md`).
5. README sections 16, 20 and 24 say the megatall has three junction storeys and what the middle one is.
6. Captures from the street, a skyline view from GUST's junction, and a near view by sky car, day and night, for the
   user.

**MOONLIGHT turn released** (the user, 2026-11-17: "Release it (Recommended)"): gust's context turn now, not waiting for any
save (DIRECTOR.md "No save gates"), ahead of brief 79's light-faces turn. Expected diff: DalbitContext OwnTower gains JunctionMid (one closed storey,
about 128 parts, no lights), compared against a live DalbitContext snapshot; context.sums retaken after the swap.
