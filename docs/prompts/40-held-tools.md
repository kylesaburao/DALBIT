# Brief 40: held food and drink tools, upright and larger

Area: food and ordering (`DalbitFood`, the brief 37 tools). Next session's scope; route it to that session's food
builder.

The user (2026-11-01): "correct the orientation of held (tool) food/drinks, and make them larger in the hand. You
can't really see a e.g. soju bottle being held".

**The user's capture of a held beer glass** (2026-11-01, seated, third person, beer glass equipped in hotbar slot 3):
the glass lies on its side in the right fist, its axis roughly horizontal with the rim pointing forward and outward,
and the hand overlaps the glass body. It reads as a small pale block rather than a glass of beer. This is the case to
reproduce first and the one item 6's Play check must show fixed. A second capture of the same glass, from closer
behind the shoulder, shows it nearer upright but tipped back, with the fist buried in its side and the beer's liquid
showing as a dark block out of line with the glass. So the grip also places the item inside the hand: the fix seats
the item against the palm, not through it.

**The user's capture of chopsticks holding meat, on activate (the bite)** (2026-11-01, seated, the arm reaching
forward): the chopsticks stand straight up out of the fist like a stick held upright, and no piece of meat is visible
at their tips. So the food grip is wrong too: per answer 1, the chopsticks point forward from the hand with the piece
held level at their tips, visible; the bite brings those tips, with the piece, to the mouth.

**The user's capture of a held soju bottle** (2026-11-01, seated, soju bottle in hotbar slot 4): the bottle lies on
its side pointing into the fist and is almost entirely inside the hand; only a dark green disc (the bottle's end) shows
through the fist's side, and no neck, label or shape reads. This is the user's original complaint ("You can't really
see a e.g. soju bottle being held"): upright, seated against the palm and at 1.5x, the bottle's neck, shoulder and
label should all show above and around the fist.

The four captures are in `docs/40-captures/`: `beer-glass-side.png`, `beer-glass-close.png`,
`chopsticks-meat-activate.png`, `soju-bottle.png`.

## The user's answers (2026-11-01)

1. **Orientation: upright, facing out.** Bottles and glasses stand upright in the fist, the label facing outward
   (away from the player). Food sits level on its chopsticks or spoon, in front of the hand. A swig, sip or bite
   tilts the item only while its animation plays; at rest it returns upright.
2. **Size: about 1.5x.** A held tool copy is 1.5 times its table size, one Kit value (for example
   `Kit.Food.Tools.HeldScale = 1.5`). Items on the table, the hotbar picture and dropped items keep their own sizes.

## Items

1. Reproduce the four captures first. Find how the held copy is built and gripped today (`studio/services/ServerScriptService/DalbitFood/EatHeldModel.luau`
   `gripModel`, `ToolWorld.luau`; the grip test `tests/tool_grip.luau`) and why the items don't sit upright, and
   record the cause in the area file.
2. Grip every tool kind (Piece, Wrap, Side, Morsel, Rice, Spoonful, Glass, Cup, and the SojuBottle and BrownBottle
   bottles) upright per answer 1, from one grip rule per kind with Kit offsets; no per-item literals.
3. Scale the held copy by the Kit value (answer 2), keeping its utensil (chopsticks, spoon) at its usual size and the
   item seated on it; the weld still holds the item firmly in the hand after the scale.
4. The hotbar picture stays framed on the held model's own pivot (`HotbarItem.frame`, from the hotbar spin fix) and
   keeps its pose; check it still frames the scaled copy well.
5. Offline tests: each kind's resting grip is upright with the label facing out, the held copy's size is the table
   size times the Kit value, and repeated equips leave the grip unchanged.
6. One short Play check in a test place on a new `playtest` subagent: hold a soju bottle, a beer glass and a piece in
   chopsticks; each is upright and clearly visible from the default camera; a swig, a sip and a bite tilt then return.
7. **Bug added to scope (the user, 2026-11-01):** "when a meat piece is on the grill, attempting to pick up another
   meat piece enters a buggy state where the assumed-to-be picked up 2nd piece of meat cannot be dropped or placed
   anywhere. I have to right click to drop it and regain control of table pickup". Reproduce it offline or in item 6's
   Play run (one piece on the grill, pick up a second), find the cause, record it in the area file, and fix it so the
   second piece can be placed or dropped like any held piece. Add an offline test for the case; check it in item 6's
   Play run.
   Answer (the user, 2026-11-01, to b1's question whether Backspace and a left click on the platter should also put a
   held raw strip back): "No, right click only". Right click stays the only way back to the platter; the fix is that a
   strip can't be picked up when the grill can't take it (the usual full-spot tick), and a full grill ticks instead of
   staying silent.
8. **Left-handed players (the user, 2026-11-01, answer to b1's finding):** a left-handed player plays
   HoldFoodChestLeft but the held copy welds to the right hand and hangs at the side. Answer: "Move it to the left
   hand". For a left-handed player the held copy welds to the left hand, upright and at 1.5x by the same grip rule
   (mirrored, from Kit), and tilts with its swig, sip or bite there. Offline test for the left-hand grip; check it in
   item 6's Play run if the playtest can set left-handed.
   Follow-up (the user, 2026-11-01, to b1's question): switching LEFT-HANDED while a tool is out moves the held copy to
   the new hand at once (re-grip and restart the hold pose), answer "Yes, move it at once".
9. **Bug added to scope (the user, 2026-11-01):** "tablet display is rendering at incorrect orientation w.r.t. the
   tablet physical part". The user's capture `docs/40-captures/tablet-display.png` (a table tablet seen from above):
   the screen's picture is a portrait card turned about 90 degrees to the tablet's landscape face, smaller than the
   face and not lying on it, so it crosses the bowl behind. Fix: the display lies flat on the tablet's screen face,
   in the face's orientation, filling it (margins and padding from Kit.Display). Find the cause (the SurfaceGui's
   Face or its adornee's orientation, or the tablet part's build), record it in the area file, add an offline test,
   and check it in the Play run. If the cause is in a Build constructor, stop and tell the director.

**Done 2026-11-02 (b1, main 24251554; full suite 220/0; two Play runs on new playtest agents, captures in
`docs/40-captures/play/`).** The user, on whole cooked pieces, grill sides and the rice bowl held with no chopsticks
(review F1-15, older than this brief): "Not now". Left open.

Standing rules: never change `HttpEnabled`, never load code over HTTP; no gate tampering; no `:: any`; no deletes or
renames under mapped paths, no new symlinks; the name is always MOONLIGHT; no middle dot; Play before main for
runtime restructures.
