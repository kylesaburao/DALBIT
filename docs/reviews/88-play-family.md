# Brief 88 family Play review, 88d

**Blocked.** The category track and item price lose essential text. Source references use hud88 at 23fa3fe84. The numbers match the live review messages. Paths below are relative to studio/player/client unless specified.

## High

1. **Shop categories run together.** In store, back and item the CHOPSTICKS ink runs outside its white selection into dark glass and crowds CUP. POCKET and HAND have almost no separation. `MoonSheet.luau:149` tests `#tabs.labels * m.Target > width - 2 * m.Pad`. This ignores both measured words and gaps before `HudTrack.luau:24–29` divides the width equally. Reflow using actual text and target sizes while preserving all live slots.
4. **Item price clipped.** In detail the bottoms of PRICE and 150 are cut off at y 740 above GOALS. The balance and shortfall are absent from the visible area. `MoonCommerce.luau:178–185,215–226` stacks a three-target preview, TURN, then `Sheet.label("PRICE")` and metadata in the scrolling body. The approved product and short boards put the preview beside the terms. Keep the full price, available balance and reason for the alternative action readable together at desktop width. No spend was tested.

## Medium

2. **Item art is too small and dark.** The store cards have narrow streaks around 40 × 12 capture pixels centered over mostly empty cards. The first two previews peak near 1.7:1 against local glass. The dark Lacquer Chopsticks preview nearly disappears in detail. `MoonSheetView.luau:62–74` passes `preview = preview :: Instance` to the shared card. Give each item a clear crop and backing beside its name as in the Shop board.
5. **Shop loses the wallet context.** `MoonCommerce.luau:40–49` uses `page.header.tag = string.format("%d / %d", current, count)` and `tier = Names.Tier.Meta`. Store and back show only pagination and small gray prices. The first price peaks around 5:1, so this is a hierarchy issue. Keep balance visible with pagination and restore the board's brass currency treatment.
6. **MOON directory hierarchy differs materially.** `MoonWallet.luau:64–76` uses `style.Cancel` and `Names.Tier.Figure`. In moon and p-moon the small balance sits over flat gray, with a single silhouette. BALANCE peaks around 3.64:1. `MoonDirectory.luau:13–20,51–54` uses chopsticks for Shop and gives SAVING OFF a full grid row. In p-moon it pushes Goals below the fold and cuts the Album and Stats row. Restore the layered night card, prominent balance, legible caption, cart and flat rectangular destination tiles from social.js:82–103. Place status in the header when possible. Retain current policy and real goal availability.
7. **Empty Album lacks context.** The file shop shows Album. Six low-contrast question marks occupy the right side, the left is blank and there is no collection total. `MoonDirectory.luau:92–105` reserves `{ art = card.id }` for every entry while `MoonBrowser.luau:397–403` draws art only for collected cards. Provide collection progress and a readable locked state while preserving hidden identities.
8. **Wraps has a nearly invisible scroll cue.** In wraps the thumb at x 1758 contrasts about 1.07:1 with adjacent glass at x 1755 over y 493–581. The fourth row is partially shown. `studio/services/ReplicatedStorage/DalbitFood/WrapBookView.luau:22–35` uses `ScrollBarThickness = HudLook.number(HudLook.Name.Hairline)` without a contrasting color. Use the visible house thumb and give locked entries the board's card boundaries. Replace the repeated WRAPS / WRAP BOOK headings with one title and a section count.
9. **Staff header truncates.** In staff, CLO… follows STAFF ONLY. `studio/sky/client/StaffWindow.luau:138–148` passes `edge.close, "CLOSE"` and merges label and value into one pill. Omit the redundant dismissal on this disc panel. Match the Staff board's separated names, right-aligned states and chevrons. The People row is partly clipped with a nearly black scrollbar.
11. **Dance loses its accent.** The disc is violet but dance shows a neutral heading, selected tab, slider and rings. `studio/club/client/DanceHudSheet.luau:55–71` supplies the shared model with `title = Word.Dance`. Carry the approved Dance accent into the panel. Shake is conditional on venue at lines 90–92.

## Low

10. **Photo obscures the composition.** Photo and restore show widely separated left-aligned hints. `PhotoSheet.luau:57–59` makes a separate `Sheet.grid` row for each hint. The live panel occupies about 35% of the frame height versus 21% on photoExtras. Center and group the hints compactly while retaining the controls.

## Checks and limits

- I compared the captures by their visible content with local raw study=1 renders in isolated Chrome at 1366 × 768, including moon, shop, product, short, album, goals, wraps, staff, photoExtras, dance and emote. I also rendered moon, shop and product at 844 × 390. I used read-only Pillow samples of JPEG luminance. The ratios above are local estimates, not full contrast certification.
- MOON, Shop, item and Back keep their header top near y 286. **Observation 3 withdrawn.** Photo has a ring in store, but item shows selection on the first Shop card. A still cannot attribute the earlier focus to navigation. Goals shows PROFILE UNAVAILABLE. The populated goal board remains unverified. Emote has readable gesture labels and no apparent overlap. Hidden, restore and exit show a clean camera frame, returning controls and restored HUD respectively.
- No Studio, live geometry, purchase, controller, performance or heavy checks. Rail spacing has a separate reviewer. Sample counts and unavailable commercial destinations are not treated as requirements to change game rules.

### Additional compact evidence

- **1, High.** In p-shop, pagination appears before any product is visible. Plate and Pin are partly cut by the footer. The twelve categories become six rows above the products via `MoonSheet.luau:149–164`, `Sheet.grid(list, cells, 2)`. In p-last, two products are visible but the category context is gone. Use a compact category selector that leaves a product row visible.
- **4, High.** In p-item the Najeon preview clips at the body boundary. The only visible footer action is disabled GIFT. Neither the price nor an available next action is visible on entry. `MoonSheet.luau:184–186` moves the first footer row into the scrolling body with `table.remove(out.footer, 1)`. Keep an available primary action and its cost or shortfall in view. Preserve the separate safe-cancel rule at confirmation.
- **1 and 4, follow-up.** p-back shows Shop at the top of categories again with no product in view. Preserve the product scroll position on return. In p-price the scroll thumb reaches the bottom and GOALS appears without a visible cost or shortfall. p-bottom shows the MOON destinations and p-goals shows PROFILE UNAVAILABLE.

### Final 11 captures, completing all 34

- **12, High. Compact Photo truncates two controls.** Both p-photo and p-restore show E… for EXIT beside FOV and DO… for DOWN below UP. `PhotoSheet.luau:75–85` supplies the full words. Make room for both labels or use clear action icons. Verify both on entry and after restoring the overlay. p-hidden has no visible camera controls and p-exit returns to the HUD.
- **9, additional evidence.** rail shows Staff → Crowd, also with CLO… on desktop. In p-staff CLOSE fits but the VENUES heading is cut horizontally by the lower body boundary and the scroll cue is almost black.
- p-wraps shows a visible outer thumb beside 0 OF 20 and a partly visible second row. p-dance repeats issue 11. p-emote shows six readable gestures and Q / E. The last row of both grids loses its lower border at the scroll boundary. idle and p-idle show the HUD without a family panel. Rail spacing remains outside this review. This final pass used stills only.

## Play F disposition

- **Pass 1, 4, 5, 6.** Desktop and phone MOON show balance, Goals and six destinations together. Shop category labels fit, with a complete product visible on entry, header balance and gold prices. Both detail captures show PRICE 150, NEED 115 and GOALS without scrolling.
- **Partial 2.** Shop cards now have distinct, larger previews. The dark Lacquer detail model remains faint against the panel on both screens.
- **Pass 9, 10, 12.** Both Staff roots show separated values without truncated CLOSE. Phone has a visible scroll cue. Photo hints are compact and centered. Phone EXIT and DOWN fit.
- Stills only. Shop scroll restoration, Staff subpages and Photo after restoring controls remain unverified in this sample.
