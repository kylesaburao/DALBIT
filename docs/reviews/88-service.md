# Brief 88 service boards

**A−, pass for the offline proposal.** I reviewed the hotbar, bartender, DJ tools, two deck views and VIP variants. The segment rings communicate remaining portions, the selected tool retains a distinct background and the recipe stays above the tray on short screens. The VIP stack preserves the second action slot during pending and result states.

## Service evidence

I drove isolated Chrome through Node and the DevTools Protocol, blocking network requests. I examined desktop and phone contact sheets and enlarged selected boards. I measured visible text ranges and controls after the font loaded and the page had a frame to lay out. The 27 boards ran at 1366 × 768, 844 × 390, 667 × 375, 1280 × 600, 1024 × 768 and 1920 × 1080. I checked for text collisions, cut labels, 12 px type, 44 px targets, 8 px gaps, movement controls, viewport edges and link destinations.

1. **Resolved.** The hotbar originally left 6.5 px to the stick at 667 and 4 px to movement controls at 1024. The revised 56 px touch slots fit whole between those reservations.
2. **Resolved.** At 1280 × 600 the bartender shelf and second deck cut through rows. The revised shelf keeps whole rows visible, the recipe is visible at entry, and the DJ controls clear the scroll boundary. Increased line height separates the two lines of Walnut Liqueur.
3. **Resolved.** Six VIP variants lacked the MOON breadcrumb. All eight now provide it.

I checked all 91 enabled scene links by DOM activation against their declared destinations. I exercised slot selection and stowing, six taps followed by undo and finish, the loop doubling limit and independence between decks. I compared the samples with Hotbar.client.luau, BarHud.client.luau, WorkConfig.Bar, MixConfig.Grid, Brake and KeyLock and SkyCarVipFlow.show. The Full Moon recipe uses Soju, Yuja, Honey and Soda with Stir. The 4-beat size, 0.25–32 beat loop range and 1-beat brake default agree with the game.

## Items 11 and 12

I checked the revised opening position in a separate run of 25 successive views per size, including idle, 15 MOON views, four bar states and five DJ views. The desktop window sits evenly beside the rail. On compact screens the active disc docks above wide panes, so the reference is the centre of the resting column.

| Size | Rail centre | MOON centre | Fixed top |
|---|---:|---:|---:|
| 1366 × 768 | 384 | 384.5 | 184 |
| 844 × 390 | 203 | 203 | 65 |
| 667 × 375 | 195.5 | 198 | 60 |
| 1280 × 600 | 300 | 300.5 | 100 |
| 1024 × 768 | 384 | 384.5 | 184 |
| 1920 × 1080 | 540 | 540.5 | 340 |

The 667 px window meets the top safety bound. No measured family changed its opening top during the sequence. MOON retained its top through Shop, Item, Gift, Goals, Week, Owned and VIP. I scrolled every overflowing body in the sequence to its limit and verified that the last child cleared the bottom while the pane stayed fixed. At 844 × 390, Week had 208 px of travel inside a 148 px body. No panel crossed the bottom safe limit.

The first matrix covered service layouts before the opening-position revision. The subsequent family sequences covered the revised position. Static food art, silent deck transport and example transactions do not establish live Roblox rendering, platform purchases, audio, controller behavior or server responses. No Studio or game changes.
