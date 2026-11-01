# Brief 35: hand selection follows the mouse (b2)

Owner: b2 (DalbitFood hand: HandClient, HandTarget, HandAim, HandGlow, HandIntent, HandTap, HandScene, HandRig).
Runtime only: merged to main, Rojo carries it to MOONLIGHT. No Build or MOONLIGHT write turn.

## The bug (the user, 2026-11-01)

"the food item hover/selection is based on where the IK arm points, not where the mouse is over. The food item
hover/selection should be based on the mouse and the IK arm is just a visual representation."

Scope increase (the user, 2026-11-01): "for the IK ARM / mouse bug, the mouse icon should not disppear. The mouse icon
is what should drive the food/drink/item hover and selection"

## The user's answers (2026-11-01, all the recommended option)

1. **Hover:** the item the cursor is directly on is the hovered (outlined) one, including the side of a tall bottle
   or glass. While holding something, the spot under the cursor is the one that glows bright (and gets the ghost).
2. **Click:** a click on the hovered item picks it at once; the arm then reaches to it and brings it back purely as
   animation. Placing works the same way: the click places on the spot under the cursor at once.
3. **Cursor over nothing or off the table:** over empty table the arm hovers under the cursor with nothing
   outlined; off the table it waits at the table's edge, as now. A click on nothing does nothing.
4. **Touch:** a tap selects and picks the item under the finger, by the same rule as the cursor. Gamepad is out of
   scope (unchanged).
5. **Cursor:** the mouse icon stays visible over the table at all times while the hand is on (HandClient no longer
   sets `MouseIconEnabled = false`).

## Items

1. Hover, outline, pick and place targets come from the cursor ray (the item or spot it hits), never from the arm's
   eased position. The arm's IK target still follows the cursor as animation only.
2. The cursor icon is never hidden by the hand.
3. Offline test: with the arm's position far from the cursor, the hovered item and the click's target are the
   item under the cursor; a click on empty table sends nothing.
4. Code-quality gate passes with no raise (no `:: any`, names from constant tables), full suite passes.
5. One Play check on TestPlace2 (a new `playtest` subagent, Sonnet): hover and pick follow the cursor while the arm
   lags; cursor stays visible; over nothing nothing is outlined.
6. Merge to main (runtime only).

Standing rules: never change `HttpEnabled`, never load code over HTTP; no gate tampering; no new symlinks under
mapped paths; no deletes or renames under mapped paths without the user's yes.

## Status and follow-ups (2026-11-01)

Items 1 to 4 and 6 done by b2, main 62b54e60 (suite 164/0, gate pass). Item 5, the Play check, is deferred to the
next director session (the user: "Defer playtests to NEXT director session - we are only interested in
implementing, merging to main, and deploying to MOONLIGHT rojo.").

The user's answers to b2's open items (2026-11-01, both the recommended option):

7. **Pour onto a table glass: fix it now.** While holding a bottle, hovering a glass that stands on the table
   outlines it, and a click pours into it (today only a glass another diner holds works).
8. **A click on nothing is silent:** while holding something, a click on empty table sends nothing and plays no
   sound (no soft tick).
