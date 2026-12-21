# Dining Play recipes for brief 88

Run in the assigned test place with a fresh Play. Use the player controls and live instances below. Wait for the room, desk or table to stream in after moving to it. Use a seated diner and, for guest cases, a second test player. Use separate sittings for mutually exclusive branches. Record PASS, FAIL or NOT RUN with the observed value per step. Leave unavailable players, inputs, roles or server responses marked NOT RUN. Never grant items, set a seat or write the replicated results below.

## Capture and measurement

After the server opens PlayKit and stages its client, run each case on desktop and with the server's `PlayKitView.viewport("phone")`. Restore `viewport("desktop")` and close PlayKit after the run. Keep the full Studio viewport larger than the simulated phone. The override exercises geometry. Record actual touch and pad input separately.

Capture each visible state locally under `docs/88-captures/`. Run this on the staged client for each open screen, replacing the target with its live ScreenGui name. Record the returned lines beside each state. For SurfaceGui and BillboardGui states record the live Adornee, visible words and screenshot instead.

```luau
local kit = game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient
return require(kit.PlayKitHud).hudOverlap("DalbitMenu")
```

For every opening compare the panel midpoint with the visible rail or available safe bounds. Record its AbsolutePosition.Y before and after navigation, scrolling and changes to pending or received data. It must keep its opening top until resize or dismissal. Check the last item and every footer action at the lower scroll limit, keyboard and pad traversal, visible focus and return to the selected row. Check tap bounds of at least 44 px, chat and movement clearance, one panel at a time and restoration of the rail on dismissal. Toggle Reduce Motion through Settings and repeat the open and close sequence.

## Menu and service

1. **SeatMenuClient, PlaceClient and MenuPanel**. Approach a grill table as a visitor, then sit. Compare the available MENU prompt with the live Dine Key, Table and Seat. Activate the table's tablet. Check DalbitMenu location, category selection, first and last dishes and descriptions. Scroll across all tabs. Open a dish, increment and decrement to its limits and use header Back. Check the original category, scroll and selection return. Repeat at a seated bar tablet and compare the eligible catalogue and services.
2. **MenuNavigation and MenuServer**. Choose two servings, review, add another dish, edit a line and remove it. Stand before ordering. The menu closes. Sit at the same table and reopen. Check the retained basket and the YOU and TABLE counters. Repeat with a mixed drink and grill order. Submit once and immediately press again. Check sending feedback and a single accepted set of lines under Orders. Where a cap or refusal occurs, check the disabled reason or restored basket and retry. Read the matching tablet's OrderRow and the delivered table entries under Workspace.DalbitFood. Return from Orders through the header. Check REQUEST GRILL before and after ordering meat where available.
3. **TabletScreenClient, OrderRowClient and FoodTablets**. Compare the Screen part's SurfaceGui and the nearby OrderRow billboard with that tablet's Screen, OrderLine and OrderRow. Check grouped counts, overflow when present, phase arcs, landed flash and removal. Move out of range and return while a delivery is active. The row must leave and recover without duplicates. Confirm the tablet still opens by its prompt.
4. **MenuPanel, FoodHooks and FoodSummary**. Open CHECK, cancel and verify no receipt. Request the check and compare the thank-you total and MEAL SUMMARY rows with the same tablet's Summary and SummaryAt. Check the meal card over the grill and the tablet's successive pages. Only the checking diner's own tablet view may show their personal MOON. Verify the second client cannot see those earnings. Return to Menu and stand.
5. **MenuNavigation and MenuServer gift path**. With a second diner seated elsewhere, use SEND, choose a dish, select their table and cancel. Repeat and have that diner leave the table before confirmation. Check the lost destination, absence of a stale send action and empty list when no tables qualify. Reseat the recipient, choose again and send once. Record success or the server's refusal and verify the basket remains independent.
6. **PlaceClient and AwayTimer**. Before checking out, stand. Compare the numbered world disc and DalbitAwayRing against Dine.Seat and AwaySince. Resize while both run. Check screen diameter and centerline against adjacent live discs and the synchronized sweep against server time. Sit in another free chair, open DalbitPlaceCard and keep the old place. Repeat with timeout and with departure before choosing. Only SWITCH may change the seat. Repeat at an occupied table and compare JOIN with the new Dine Key. Return to the held seat and check both rings disappear.

## Guests, tools and wraps

1. **DeskPanel and HostRooms**. As a diner at a host desk use DESK. In DalbitDesk book a free room. Compare BOOKED and YOU with that room's name and matching By attribute on ReplicatedStorage.DalbitFood.Rooms. Another booking must be unavailable. Open RELEASE, cancel, then confirm it. Check the attributes and room state clear. Walk out of prompt range while confirming another booking's release. Verify dismissal without release, then return and release it.
2. **PartyHud, PartyClient and HostDesk**. As inviter at a grill table choose JOIN in DalbitMenu, pick a guest and cancel confirmation, then leave the picker. Verify the menu and basket return. Repeat with the selected guest leaving the server. Check there is no stale send and verify the empty picker when alone. Invite a free guest. On DalbitPartyCard let the invitation expire, then test NOT NOW on a later invitation. Neither may set LedTable. After the invite cooldown repeat and accept while the inviter remains seated. Check LedTable and YOUR SEAT until the Dine Key matches. With eligible friends at the same desk, activate TABLE FOR N and verify YOUR TABLE until sitting. Photo mode hides the markers.
3. **Hotbar, CarryBar, HandClient and ToolIntent**. At a grill compare DalbitHotbar with Tools in Backpack and Character. Swap slots by dragging, select by number key, tap, and step using the pad. Put away with B. A scrolling touch drag must scroll without swapping. Type a digit in chat and verify no equip. Pick a dish with chopsticks, place it, then take a bite off the table or sip a drink. Compare the held Tool and remaining portions with the ring and bite feedback. Switch quickly and verify no stale name or ring. Check a valid cutting action with scissors. A press over UI must leave the world hand alone. Toggle Photo and return, then use the authorized DJ path to open and close the deck panel. The bar hides while either owns the screen and returns for a nonempty inventory.
4. **FoodWraps, WrapsClient and MoonTabs**. Open MOON then WRAPS. Compare the count, locked silhouettes and discovered names at both ends of the list. Make a classic wrap through normal plate placement and check the book update. Back returns to MOON.

## Supplementary live checks

With the staged client's PlayKitRecipeClient armed, use the existing server runner in a separate run for `food.tablet_tray`, `food.held` and `food.plate`. For each name run the following and record all lines. These checks exercise a real tablet and order, held model or dish stage through the recipe's own fixtures. They cannot establish UI input, placement or focus.

```luau
return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitRecipe).report("food.tablet_tray")
```
