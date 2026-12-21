# Brief 88 hierarchy study

**A−, recommend the revised study for the eight illustrated screens.** The clearest gains are dish names, mixer readings, recipient and cost, and deck transport. The comparison addresses the concern about similar type sizes. The controls still share a common height in most cases. Their importance now reads through width, shape, label size and fill.

## Measured comparison

I captured each board in isolated Chrome at 1366 × 768, 844 × 390, 1024 × 768, 667 × 375, 1280 × 600 and 1920 × 1080. I compared native desktop and phone panel crops side by side, inspected all six sizes in contact sheets and enlarged suspected overflow. The initial state of each example counts once per size.

| Visible samples | Baseline | Study |
|---|---:|---:|
| Text lines at 12–15 px | 695/768 (90.5%) | 509/766 (66.4%) |
| Text lines at 12 px | 440/768 | 85/766 |
| Button or input boxes exactly 44 px tall | 334/471 (70.9%) | 333/470 (70.9%) |

I used Range.getClientRects on nonempty text nodes outside SVG, getComputedStyle for type and getBoundingClientRect for buttons and inputs, including the rail. A line crossing a scroll boundary counts if any part is visible. The totals vary as the first visible rows change. This is a sample of eight screens, with repeated labels, so it cannot estimate the entire HUD. Hit areas include transparent padding. They exclude any inference about the painted size of an icon or slider.

Only the Montserrat 500 face loaded in both cases. Baseline declared heavier weights on some lines. The study uses 500 throughout, with desktop title, name and caption sizes of 30, 18 and 13 px and compact sizes of 22, 16 and 12 px. The larger gap between names and descriptions survives the smaller display.

## What changed on screen

- **Menu and quantity.** Names now lead translations. The outlined quantity circles distinguish adjustment from Review Order. The 44 px MENU end circle sits flush with the left and top of the 44 px return prompt, measured at zero offset at all six sizes.
- **Settings and MOON.** Larger values and thicker slider tracks make the current levels easier to read. Restoring desktop navigation tiles to 64 px removed the large gutters from the first study. The balance leads without enlarging the currency unit.
- **Gift and Controls.** The amount being spent stands apart from the remaining balance. Send is wider than Cancel. Selected tabs retain a pill inside a track while primary actions use a broader rounded rectangle. Two columns on compact Controls keep the spend label visible.
- **Decks and Work.** The 68 px short-window jog and 36 px waveform keep Sync and Load fully visible at 1280 × 600. Moving Close into the phone header keeps Runner and its status legible at 667 × 375.

## Limits

1. **Low.** At 1280 × 600 the scroll boundary falls 4.1 px inside the line box of “Korean beef ribeye” on entry. The capitals are readable in the render and scrolling reveals the entire row. The short desktop rule in docs/ui-spec/88/hierarchy.css under `@container (max-height: 680px)` addresses the decks. Allow a little more space under this menu line in that same size band.

The 48 study combinations passed the checks for overlapping text and controls, pane insets, visible furniture, modeled text contrast and minimum sizes. Minimum text was 12 px, minimum target 44 px and minimum independent control gap 8 px. I tested initial views in HTML. Runtime font metrics, focus traversal, touch input, dynamic strings and screens outside the eight examples were outside this comparison.
