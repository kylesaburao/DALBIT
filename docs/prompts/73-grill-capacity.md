# Brief 73: grill capacity

## The user's request (2026-11-16)

"I want to raise the limit of grill items on the grill because I find often the grill only accepts 1 piece of meat at a
time."

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Area: food (the grill: `Kit.Food.Grill`,
`ReplicatedStorage.DalbitFood.Grill` and its `GrillPiece`, `GrillCuts`; the server's `FoodGrill`). It fits the food
builder (briefs 71 and 72).

## What exists

- `Workspace.README` section 31 "Grills": an order is 2 long strips, each cut into 4. `Kit.Food.Grill.Capacity`
  gives the grate's slots by table class: Small 4 (a 2-top, a lower 4-top), Trench 4 (a communal counter section),
  Large 8 (a 6-top). A cut bite takes 1 slot; an uncut strip takes `Strip.Pieces` (4). So a small grill holds one
  uncut strip, and a 6-top two, by design.

## The user's answers (2026-11-16)

1. **Where it happens:** "6-seat grill tables too". The user sees a 6-seat grill refuse a second piece, which the
   design above does not explain (a 6-top should take two uncut strips, or eight bites). This is treated as a bug as
   well as a limit.
2. **The new limit:** "Double the spaces". The count rule stays and doubles: Small 8, Trench 8, Large 16 (2 uncut
   strips on a small grill or a counter section, 4 on a 6-seat grill).

## Build items

3. **Reproduce first.** At a 6-seat grill table (main floor and lower floor), place uncut strips, cut bites, garlic
   and mushrooms one by one and record what the grill accepts and refuses, with the reason the code gives. Find why a
   6-top takes only one piece (for example the table being mapped to the wrong size class, slots not freed when a piece
   is taken, or a strip's slots counted twice), fix it, and add an offline test that fails before the fix.
4. **Double the capacity** in `Kit.Food.Grill.Capacity` (Small 8, Trench 8, Large 16), updating the comments' "item 43"
   figures to the user's new word, and the README section 31 "Grills" text.
5. **Room on the grate.** Check that the doubled count fits each grate without pieces overlapping (where the grill lays
   each piece). If a grate cannot hold its new count at today's piece size, stop and report to the director with the
   measured grate and piece sizes before changing either. The user decides; do not shrink the meat or change the grill
   on your own.
6. **Linked values** that read the capacity (NPC diners' placing, tableside grill visits, flare-ups, smoke and sizzle
   levels, brief 72's meshes) keep working at the new counts; their offline tests run at the doubled numbers.
7. **Play check:** each table class takes its new count (2 strips small, 4 strips at a 6-top, bites up to 8 and 16),
   refuses the next piece with its message, and NPC diners at a 6-top fill and clear the larger grill.

## Round 2 (the director, 2026-11-16, on food's findings)

- The bug: not reproduced (a 6-top held 8 bites in Play; an uncut strip takes 4 places). The user: "Uncut strips,
  likely": doubling capacity is the fix; no "fails before" test is required.
- Sides: "Sides take 2 places (Recommended)": meat strips and bites double; garlic and mushroom take 2 places each, so
  their count stays at today's; no size or grill change.
- Bite size (food found each cut bite drawn at a whole strip's size): the user, "A quarter of the strip
  (Recommended)": each cut bite is drawn at its share, a quarter as long; the whole strip keeps its size.
