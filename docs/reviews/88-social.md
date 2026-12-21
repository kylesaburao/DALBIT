# Brief 88 social review

Reviewed from 6745b652e through families e0dbe9bca, including social 1170138b1 and status 91968f5fc. Checked the approved social boards, sizing and navigation against the live client paths in source. Paths below are under studio/player/client unless qualified.

**Verdict — Pass for the reviewed offline scope at families c14a9521d.** Both findings below were resolved. The final five client files match social 4ad8a711c. No Studio checks were authorized.

## Resolution

1. MoonCommerce.luau:158–178 now replaces art with a dedicated spend summary. The bundled moon_review test passed on 844 × 390, 667 × 375 and 640 × 360. I also measured five rows totalling 70 px in a 206 px panel for a 20-character identity, five-digit price and seven-digit balance, with Cancel selected.
2. MoonSheet.luau:193 returns the card key. MoonSheetView.luau:138–170,215 stores the selection by page and chooses `priority or restored or first`. This restores card identity while preserving explicit confirmation priority. I reran moon_directory and moon_sheet on the integrated change and the scoped git diff --check passed. Actual focus movement still needs Play evidence.

## Findings at e0dbe9bca

1. **High — Gift confirmation can omit price from the visible phone viewport.** MoonCommerce.luau:147,157–165,203–204 pins the action pair in `page.footer` but puts the gift name and `targets = 3` preview before `Sheet.label("PRICE")`. For the 640 × 360 matrix phone, the maximum body is 164 px after topbar 44, two outer gaps of 8, two pads of 16 and two rows of 44 plus 8 spacing each. Movement can reduce it further. Price begins 192 px into the body on a gift, and ends at 184 px for a purchase. The player can confirm without seeing the cost. Keep item, cost and balance consequence visible before commitment under short-screen reflow.
2. **Medium — Back loses the invoking card.** MoonBrowser.luau:93–97 clears `state.pickedItem = nil`. MoonSheetView.luau:143–157,186 uses `priority or first` and visits the footer first. MoonCommerce.luau:46–73 gives cards no return focus and starts the footer with PREV. On a second shop page, choosing the third item then returning with B can select PREV instead of the item. Carry the invoking key across the detail view and restore it when the grid remounts.

## Verified

- Reviewed the profile State listener, request queue and Result routing, purchase guard and pending handling, restricted and unavailable offers, goal snapshot identity, album controls, seated and standing emotes, dance ownership and venue controls, PHOTO holding and restoring GUI roots, and visible-time accounting for notices. The status files match 8b8307604. The social follow-up includes explicit Cancel priority, gift item identity, pending offer refresh, character removal cleanup and tonight progress. PHOTO now provides X recovery from hidden previews and guards the store link on profile availability.
- Direct Luau runs passed for moon_directory, moon_sheet, moon_tab_results, photo_sheet and dance_sheet. With python3 -B studio/gates/luau_bundle.py and the header fixtures, moon_pane passed 23, moon_item_pane 11, moon_shop 14, moon_store 20, moon_toast 8 and flash_notice 25. Photo and photo_extras both reported ALL PASS. Direct runs missing Kit and initial photo runs with the wrong fixture order were rerun with the correct arguments. The older pane geometry tests exercise the earlier layout, so their success does not establish the new sheet geometry.
- No Studio, live transactions, capture comparison, heavy gates or construction checks were part of this review. Actual rendering, controller navigation, platform prompts and restoration timing remain unverified in Play.
- Rechecked families f686ca2ee. HudCard.luau:195 now calls `HudFocus.bind` for activation and reveal. The bundled hud_card run passed all 6 checks. PhotoCamera.client.luau:200 calls `Tabs.openStore`, provided by MoonTabs.luau:54 and observed in MoonHud.client.luau:231.

## Follow-up measurements

With the real SettingsView.rail and HudLayout.panel run via Luau stdin, a 640 × 360 touch fixture using scale 0.7, top inset 44, MOON alone, thumbstick width 256 and the Kit jump rectangle at (545, 270) gave right 572.8 and panel (264, 52, 308.8, 210). The body is 74 px high with both header and actions pinned. Moving only the art below price still leaves a second gift row at y52–96 partially hidden. HudFontMetrics.width measured @ followed by twenty W characters at 242.6 px on compact Meta. Together with one 44 px return target and one 8 px gap this requires 294.6 px before title against 276.8 px available. Preserve an unambiguous recipient and visible amount on these screens.
