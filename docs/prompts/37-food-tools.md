# Brief 37: food and drinks as tools, and the plate bug (next session)

Status: answered, for the NEXT director session (the user, 2026-11-01: "Document pivot for next session"). Owner:
b2 (DalbitFood: Hand, Eat, EatDrinks, TableItems, the hand client). Not started.

## The pivot (the user, 2026-11-01)

"Instead of clicking on character head to eat, picking up a directly consumable food item or drink, equips it as a
player ROBLOX gear/tool. A player can switch between the different food/drink tools to consume them. A player can
have at most 10 food/drink tools. Reuse existing roblox eating/drinking animations."

## The bug (the user, 2026-11-01)

"There is a bug where when clicking on the table with a picked up food item, the food item does not appear on the
plate."

## The user's answers (2026-11-01)

1. **Which items become tools:** ready food and drinks: cooked pieces, wraps, sides, morsels, rice, spoonfuls,
   glasses and cups (Hand.ITEM Piece, Wrap, Side, Morsel, Rice, Spoonful, Glass, Cup). Not tools, they stay
   hand-held as today: raw strips on the grill (tongs), lettuce leaves (wrapping), stems, the soju and beer
   bottles and the water bottle (pouring), dishes and photocards.
2. **Consuming:** each click (the tool's Activated) while the tool is out takes one bite or sip, keeping today's
   bite counts (Kit.Food.Eat.Bites). Finished food vanishes. An emptied glass or cup goes back on the player's
   table, empty, ready to refill.
3. **Leaving the table:** tools come with the player anywhere in the building (walk around eating and drinking).
4. **The limit:** at most 10 food and drink tools. Picking an 11th is refused with a short toast, HANDS FULL;
   eat something or put one back first.
5. **Animations** (the user: "Use whatever makes sense. Combine our animations with roblox animations"): the
   director's proposal, to confirm at the start of next session: a food bite plays Roblox's own free eat animation
   (by id, no upload; Roblox-owned, nothing for the user to upload); a sip from a glass or cup plays Roblox's free
   drink animation; the game's Swig stays for the bottle; the game's ToastRaise is the toast.
6. **Put back:** yes. At the player's table, with a tool out, the cursor hand shows the spots that take it (the
   brief 35 cursor rules) and a click sets it down there; the tool leaves the backpack.
7. **Feeding and the toast:** toast only. The toast (T) raises whatever tool is out. Feeding another diner is
   removed.
8. **The head click goes:** picking ready food or drink equips it as a tool at once; eating is the tool's click.
   The head and near-edge mouth target (brief 35's mouth) is removed.
9. **Hotbar:** the game's own, in the HUD look (brief 36's components): a row of up to 10 glass slots at the
   bottom, each with the item's turning 3D model (the MenuCard model path) and its bites left, keys 1 to 0;
   Roblox's default backpack is hidden.

## Items

1. Picking a tool item (answer 1) through the cursor hand gives the player a Tool for it and equips it; the
   hand is empty again.
2. Answers 2 to 9 as written.
3. The plate bug: find why a held food clicked onto the table doesn't appear on the plate, fix it, and add an
   offline test that fails before the fix.
4. Server owns the tools (create, count, bites, return to table); the client never makes one.
5. Offline tests for the rules (which kinds are tools, the limit of 10, bites, put back, an emptied glass going
   back), the gate, the full suite, merge to main (runtime; Rojo carries it to MOONLIGHT).
6. One Play check per the session's rules then.

Standing rules: never change `HttpEnabled`, never load code over HTTP; no gate tampering; no `:: any`; plain asset
names; the name is always MOONLIGHT; no middle dot; no new symlinks, deletes or renames under mapped paths.
