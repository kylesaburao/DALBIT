# Brief 88 / Component sizing and hierarchy

[Compare eight views and the Menu button](compare.html) at equal scale. For the closest comparison to play, open each scene at native size. A gallery may shrink both samples to fit the window.

## Finding

The first proposal gives too many things similar emphasis. In the dining menu, dish detail, sound settings, MOON, gift confirmation, decks, work and action samples, the reviewer found 695 of 768 visible lines at 12–15 CSS px across six viewport sizes. Of those 768 lines, 440 were exactly 12 px. In the same samples 334 of 471 visible buttons and inputs were 44 px high. The measurements count repeated controls and partially visible rows. They describe these layouts, without estimating how frequently players see each screen.

**Recommendation.** Keep a generous hit area. Vary the proportion of that area occupied by type, icons and filled surfaces. Read a large heading first, a name or live value second and the description last. Give the one consequential action more width and stronger type. Equal choices stay equal. Preserve the existing font family and avoid adding colours or gradients to compensate for weak hierarchy.

| Purpose | Desktop | Compact |
|---|---:|---:|
| Title | 30 | 22 |
| Featured item | 22 | 18 |
| Live value | 20 | 16 |
| Item name | 18 | 16 |
| Primary action | 16 | 14 |
| Supporting action | 14 | 13 |
| Caption | 13 | 12 |

These are starting CSS sizes for the comparison. Use only the tiers needed in a view. The balance is a display number at 40 / 28. Keep controls comfortably separated, with a minimum 44 × 44 hit area and 8 px between independent controls. Keep action rows 44 high, preserving the house rule. In the gift decision the two actions divide the width roughly 40/60. The larger share goes to the complete cost. Keep cancel visible and the safe focus position unchanged.

**Circular ends.** The diameter equals the capsule height. Use zero top, bottom and outer-side inset. Center the arrow within that circle, with padding between the circle and label only. Mirror it on a right-end action. A single-action control shares one focus stop and a full hit area across its end and text. If there are distinct actions, each end owns a separate hit area. Leave inset icons on unrelated controls alone. Menu and Desk use the flush edge by default. A single outer stroke frames both parts. A quiet inner arc and a small fill change separate the arrow without making it look larger. Hover shifts the arrow two pixels over 140 ms. Press changes its fill and scales the glyph to 84% before the route changes after 110 ms. Reduced motion keeps instant contrast feedback. Select Original in the comparison to see the inset version.

## Evidence and limits

- [Roblox accessibility guidance](https://create.roblox.com/docs/production/publishing/accessibility) encourages readable small labels, contrast and support for player preferences. TextScaled prevents PreferredTextSize from increasing the label. In Roblox measure text at the preferred size and reflow the pane. Switch secondary details to another row or scroll the list before shrinking the type.
- [Xbox Accessibility Guideline 101](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/101) measures visible glyph height. At 1080p its default body text guidance distinguishes PC at 18 px from console at 26 px. Check actual letter heights on the target display. CSS font sizes, Roblox TextSize and rendered glyph heights are different measurements. The desktop example makes no console readability claim.
- [W3C enhanced pointer target guidance](https://www.w3.org/WAI/WCAG22/Understanding/target-size-enhanced.html) uses 44 × 44 CSS px with exceptions. That aligns with the project's existing target for the browser prototype. The graphic inside that area may be smaller. Verify physical reach and spacing on real phones.

The proposed size scale is a design choice. The sources do not prescribe these seven values. The [review](../../reviews/88-hierarchy.md) covers the eight examples. Keep the other screens on their original type until the direction is approved. The study changes no game files.

## Header navigation

[Compare a product detail](compare.html?view=product) and switch to Phone. Use one header row. The available ancestors are buttons and the current view is the prominent title. On small displays retain the nearest parent, then compact its label to a chevron with its accessible name if space runs out. Hide older ancestors before wrapping the item name. Escape uses the immediate parent. The desktop path can return directly to MOON or Shop. Preserve the appropriate shop page and the current basket, including when abandoning quantity edits. Keep confirmation, cancellation, paging and exit distinct. The root dining prompt exits the menu and is hidden in nested views with a breadcrumb.

The earlier sizing comparison predates the move of Back. In the revised dish window the action now uses the available footer width. Compare the live canvas when the screenshots differ.
