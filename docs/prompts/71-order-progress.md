# Brief 71: order progress over the tablets

## The user's request (2026-11-16)

"Some progress indicator over each table's ordering tablet of food/drinks being prepared, and delivery progress. I was
thinking over a tablet, food items and drinks currently in progress have a circular progress indicator wrapping over
an icon of the ordered item, with multiple of them representing different items, with naturally an upper bound so the
list of items being shown doesn't overflow and get super long. This would be a UI element anchored in the real world
rather than player HUD."

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Area: food and ordering (`DalbitFood`,
`DalbitBars`, the kitchen's tickets in `studio/npc/Kitchen` and `FoodBus`), which has no builder at present
(`docs/builders/README.md`). The director picks the builder.

## What exists (read before building)

- `Workspace.README` section 31 "Ordering" and "House": an order goes to the kitchen as tickets (the rail, cooks,
  the pass, then a server's Carry, two trays a trip; a lower-floor tray rides the service car). The MENU panel's YOUR
  ORDERS list already shows each ticket's step: SENT; POURING, PREPARING or COOKING; CHEF'S PLATE; ON ITS WAY.
- `Kit.Food.Kitchen.Classes`: each class's cook and plate seconds. A ticket takes its slowest class's times, so
  every item on one ticket finishes together. `OpenOrders` (3) tickets per table are released at once; more wait on
  the rail.
- The tablets: `TabletScreen`, `TabletDraw`, `TabletScreenClient` (the screen stays as it is, item 1).
- The food models: `FoodModels` / `FoodRecipes` build each menu item's model.

## The user's answers

Round 1 (2026-11-16):

1. **Where:** "Floating above the tablet (Rec)". A small row of icons hovering just above each tablet, always turned to
   face the viewer. The tablet's own screen is unchanged.
2. **What an icon stands for:** "One per menu item (Rec)". Each different item on the table's open orders gets one
   icon; several of the same item show one icon with a small count on it (2, 3 ...). Items sent on one ticket move
   together, because the kitchen works a ticket at its slowest item's pace.
3. **The ring:** "Two passes: cook, then carry (Rec)". The ring fills at rest while the kitchen cooks and plates,
   timed from the ticket's own cook and plate seconds. When a server picks up the tray, the ring empties and fills
   again in the lit colour as the tray travels (the walk, and the service lift ride for a lower-floor tray), reaching
   full as the tray lands.
4. **Cap:** "6, then a +N chip (Rec)". At most 6 icons in one row, oldest order first. Items beyond the sixth fold
   into a +N chip at the row's end.

Round 2 (2026-11-16):

5. **The picture inside each ring:** "The item's own 3d Model. I am currently preparing another feature request
   message to convert all food and drink items into meshes made in blender". Each icon shows the item's actual model
   (the one the table receives), small, inside the ring. It must take the model from the one source that builds the
   item (`FoodModels`), so the coming mesh conversion appears in the rings with no change here.
6. **Who sees it:** "Everyone nearby (Rec)". Any player near the table sees its row; further away it is hidden.
7. **Which tables:** "Every tablet, NPC tables too (Rec)". Every grill table and every bar tablet place, whether
   players or NPC parties ordered.
8. **Start and finish:** "Waiting dim, landed flashes (Rec)". A ticket still waiting on the rail shows its icons dim
   with an empty ring. When the tray lands the ring goes full and bright for about 2 seconds, then the icon fades and
   the row closes up.

Round 3 (2026-11-16):

9. **Distance:** "About two tables away (Rec)". The row shows within about 24 studs of the tablet (a Kit value) and is
   hidden beyond it, which also keeps the number of 3D views drawn small.
10. **Motion:** "Slow turn (Rec)". Each model turns slowly, about one turn every 8 seconds (a Kit value). It holds still
    for a player with Reduce Motion on (`Kit.Settings`, README section 29).
11. **Size:** "Fixed size in the world (Rec)". Each icon is a fixed size in the world, about a small plate across
    (roughly 1 stud, a Kit value), so it reads as an object over the table and shrinks with distance.

## Build items

12. The server publishes, per tablet, the table's open items for the row: per item its icon key (the menu item), count,
    phase (Waiting, Cooking, Carrying, Landed), the phase's start stamp and its length in seconds. Cooking's length is
    the ticket's cook plus plate seconds from `Kit.Food.Kitchen.Classes`. Carrying's length is the carry's expected
    travel time (the server's route at its walk speed, plus `LiftRide` for a lift tray); if the carry runs long, the
    ring holds just short of full until the tray lands. Each client animates the rings from the stamps; the server
    does not send per-frame progress.
13. The row is drawn on each client in the world, anchored just above the tablet and facing the camera. Ring colours,
    the count badge, the +N chip and the text come from `Kit.Display` and the house UI look (screen text upper case,
    no middle dot). Palette and Lighting are unchanged.
14. One owner for the published state, beside the existing ticket steps the MENU panel reads, so the panel's YOUR ORDERS
    and the row never disagree. NPC parties' tickets and bar tablet places publish through the same path.
15. Pure rules (the row's order, the cap and the +N, ring fraction from phase and stamps, fade timing) sit in a pure
    module with offline tests; the drawing is a thin client.
16. Play check: a player's order at a grill table on each floor (one lower-floor tray riding the service lift), an NPC
    party's table and a bar tablet place each show waiting, cooking, carrying and the landed flash. More than 6 items
    shows the +N chip. The row hides beyond the distance, and the models hold still with Reduce Motion on.
