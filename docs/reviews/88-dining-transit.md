# Brief 88 dining and transit review

**Verdict — all four findings passed offline recheck at 52f1821b6.** The follow-up covers the four findings only. Studio rendering and interaction remain unverified.

## Resolution

1. DiningWindow now probes available height and calls DiningLayout.fit before applying the minimum. In the Luau REPL I passed the same landscape fixtures through HudLayout.panel and DiningLayout.plan/fit with both jump and stick reservations, four actions, tabs and 15 rows. At 667×375, 844×390 and 640×360 the panels measured 384.2×225, 443.4×219 and 368×210 px. Tabs moved into the scrolling body. The footer remained 44 px and the body retained 89, 83 and 74 px respectively.
2. GuestPages.offer splits the formatted message into sender and invitation. DiningLayout stacks them when needed. HudTypeRules.box with HudFontMetrics measured the 20-W sender and invitation at 298 and 158 px compact, 344 and 165 px regular. HudTypeRules.cut preserved both fields in 336 and 392 px respectively.
3. AwayTimer sizes the cell from EdgeSlot.hit. ServiceRings now uses EdgeDiscRules.artScale on each rail solve. I reproduced 52 and 44 px faces from the 48 px design for 64 px regular and 44 px compact cells.
4. MenuView.status removed the duplicate MENU action. The header owns Back and the conditional grill action remains available.

I reran guest_pages, menuview and dininglayout directly with luau. All three passed. I inspected diningmatrix and independently probed the three affected phones in memory. I did not run the bundled full matrix.

## Original findings at 38838dced

 Reviewed the family changes from 6745b652e through 38838dced on hud88-families. The checkout is under active development. Findings describe that snapshot. Paths starting with DalbitFood are relative to studio/services/ReplicatedStorage.

1. **High — MENU vanishes on landscape phones.** DalbitFood/DiningWindow.luau:122 sets `minimum.h = layout.fixed + m.Target`. DalbitFood/DiningLayout.luau:95–100 adds header, category tabs and actions at one pitch each. With the compact Kit values this needs 32 + 3 × 52 + 44 = 232 px before any footer wrapping. The jump reservation and safe margins leave 225 px at 667×375, 219 at 844×390 with the notch and 210 at 640×360. studio/player/client/HudLayout.luau:333 rejects `bottom - (fixed or top) < minimum.h`. I passed these three fixtures with jump only and chat closed to HudLayout.panel in the Luau REPL. All three returned 0×0. Reflow the fixed sections or place the pane beside jump and test the actual dining minimum through the shared panel solver.
2. **Medium — invitation hides information needed to decide.** studio/npc/HostDesk.luau:503 sends `string.format(P.InviteFormat, from.DisplayName, tableWords(from))`. studio/npc/client/GuestPages.luau:189 uses `a.pages.row(page, words)`. DalbitFood/DiningComponents.luau:161 renders that single line at m.Name and studio/player/client/HudText.luau:302 sets `t.TextWrapped = false`. A 20-W display name followed by “ INVITES YOU TO THEIR TABLE” measures 502.3 px at 16 and 578.7 at 18 with HudFontMetrics.width, beyond the 352 and 392 px inner widths. The table can be cut off before Join. Give the entire server message a measured, readable layout.
3. **Medium — away disc misses the shared diameter in item 13.** DalbitFood/AwayTimer.luau:85 sets `cellScale.Scale = size / D.ButtonSize` and DalbitFood/ServiceRings.luau:32 uses `local side = p.AwayScreenSize`. At a 64 px cell the face is 48 px. A normal rail disc at that size is 52 px via studio/player/client/EdgeDiscRules.luau:60–61 and EdgeDisc.luau:457. The difference also varies with scale. Apply the same measured rail diameter to the passive face on each solve.
4. **Low — Orders repeats Back at the bottom.** DalbitFood/MenuView.luau:203 calls `Page.action(page, V.Title, (assert(page.back, "Missing page.back for menu page")))` while DiningWindow.luau:154–159 supplies the same return in the header. Remove the duplicate to match item 7 and free footer space.

## Checks and limits

I compared the brief, plan and dining and activity board sources to client paths for ordering, gifting, check and receipt, invitations and desk, seat and inventory, delivery and away indicators, lift calls, scheduled journeys and pilot and VIP actions. I traced order sequence recovery, the outstanding gift guard, picker focus, prompt key release and the VIP result subscription. I found no change to server pricing, purchase authority or remote definitions in these paths. I did not test server acceptance or platform dialogs.

I ran luau on DalbitFood/tests/{dininglayout,mealpages,menunavigation,menuview,carryview,partyclient}.luau, DalbitSkyCar/tests/{travel_layout,skycar_hud_model,vip_request}.luau and studio/npc/tests/guest_pages.luau. All ten scripts passed, including six sky car model checks. Dining layout tests cover cell geometry separately from the panel solver.

Retirement remains open. Source search found no direct production string requires for MenuShell, MenuRows, HotbarSlot or LiftHud, whose constructors remain on disk. Confirm dynamic consumers and integrated behavior before retiring those paths as the plan specifies.

This was a focused offline review. No Studio, live rendering, input trials, heavy gates or geometry checks were in scope. I did not assess unrelated families or verify subsequent revisions.
