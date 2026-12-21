# Brief 88 Play E, rail, dining and lift

**Blocked on compact dining.** Compared 88e stills against local study=1 renders of idle, menu, dish and lift at 1366 × 768 and 844 × 390. Source references use hud88 at e73b6667a. Dining paths below are under studio/services/ReplicatedStorage/DalbitFood. Measurements use capture pixels.

## High

- **E1. Missing prompt exit.** phone-menu has no visible way to dismiss the root page while seated. The compact Menu board has a top-right arrow and MENU. The plan requires retaining the prompt exit. `MenuPanel.client.luau:4` describes dismissal on second prompt or leaving the seat. `DiningWindow.luau:170–173,197–199` attaches page.back to the header and supplies edge.close to focus when back is absent. Preserve a visible touch exit while keeping the prompt toggle. Confirm actual dismissal without keyboard or standing.
- **E3. Quantity controls cut off.** phone-qty and phone-edit hide the quantity and ± controls below the body edge at y 344, above REVIEW ORDER. Only the upper arcs and a sliver of the count remain. The compact dish board shows the whole picture and stepper. `MenuView.luau:109–150` puts both in the hero row. `DiningLayout.luau:147` permits a three-target picture while `DiningWindow.luau:124` guarantees only one target for the body. Fit the full stepper before sizing the picture. Use the shorter QUANTITY title with a clear parent label.

## Other findings

- **E2, medium.** phone-menu shows one dish row and a tiny scroll cue beside SIGNATURE. The compact board shows two rows. Check available vertical reservations and keep two rows when they fit. Food previews, category labels, table and seat are legible. SEND and JOIN omit the board icons in `MenuView.luau:78–85`.
- **E4, low.** phone-basket and phone-back show the thumb touching EDIT and TABLE 1 / 24. Reserve a right gutter for the body in `DiningWindow.luau:121,184`. ADD DISHES and ORDER 1 ITEM both fit.

## Rail and checks

- Item 14 passes the visible sets so far. desktop, desktop-staff and desktop-dj show seven circles on x 1858, diameters about 80 and center intervals 105–106. phone uses two staggered columns for seven. phone-hide drops Staff and phone-seat drops DJ, each repacking six with consistent pitch within each column. The idle boards show six in one column. The extra live disc and available height differ. phone-dj and phone-staff retain just the active disc. desktop-staff still shows CLO… in this build. The builder reports a correction pending verification.
- The seated phone hotbar shows three similar glyphs. Tool identities cannot be established from that image. No Studio access, controller or touch interaction, live geometry, heavy checks or transaction verification by this reviewer.

## Desktop dining and timer

- **E5, high.** In desktop-menu the white selection outline from SAMGYEOPSAL continues into the pinned footer. At x 1060–1150 near y 872 a white line cuts across the lower letters of REVIEW ORDER (1). `DiningLayout.luau:132–161` stretches the featured cell across four rows. Keep its selection clipped within the scroll area or fit the whole feature above the footer.
- desktop-qty and desktop-edit show the picture, count, ± buttons and actions. Both use only a small chevron to return. desktop-basket and desktop-back show 1 + 2 = 3 with readable actions and no thumb conflict. The desktop meal panels keep their top at y 99. desktop-seat has six evenly spaced discs without DJ. phone-stand and desktop-stand repack the numeric timer alongside the discs and no longer show a menu. Standing alone does not verify E1.

## Lift

- **E6, low.** desktop-lift and phone-lift fit both floor controls and both door buttons. phone-lift-return shows a selected 151 MOONLIGHT and upward direction. `studio/lifts/client/LiftTravel.luau:44–54` combines floor number and name in a centered label, shifting left when the check appears. The boards align floor numbers on the left and checks on the right. Keep those columns stable. Preserve the actual served list at lines 77–93.
- desktop-call and desktop-lift show the timer beside a full column, without an interior gap. In phone-lift and phone-lift-return the eight discs form two complete columns. No overlap between panel, gear, run control and rail. The stills cannot verify prompts after exit, door commands or travel timing.

## Play F disposition

- **Pass, rail item 14.** rail and phone-rail show seven evenly spaced discs within their columns. phone-exit shows six without an interior gap.
- **Pass E1–E4 for the captured states.** phone-menu has a visible MENU exit, two complete rows and both footer icons. phone-exit shows the panel gone. phone-entry, phone-plus and phone-minus show the full stepper and 1 → 2 → 1 above REVIEW ORDER. phone-basket has clear space beside EDIT and TABLE 1 / 24.
- **Pass E5.** desktop-menu shows the full selection outline ending above REVIEW ORDER (1).
- desktop-entry shows the full stepper with REMOVE and REVIEW ORDER. The exit input method, phone edit mode and longer scrolling basket remain unverified.
