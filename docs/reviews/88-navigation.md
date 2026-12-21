# Brief 88 breadcrumb review

**A−, pass for the HTML proposal.** The current page leads the header. The compact layout retains the nearest parent and the desktop layout can show several destinations. Moving the return action to the header frees space beside the main action. Nested Dining shows one Menu destination and the deck crates now read Tracks.

## Coverage and results

I used isolated headless Chrome with network requests blocked. I identified the changed boards by their mounted breadcrumb or any remaining footer Back button. I measured 82 default boards at 1366 × 768, 844 × 390, 1024 × 768, 667 × 375, 1280 × 600 and 1920 × 1080. I also checked all eight opt-in sizing examples at those sizes. Dish and Controls carry breadcrumbs in that sample. Blocking gift confirmation retains Cancel.

- **492 default combinations and 48 study combinations.** No remaining footer Back, dangling breadcrumb destination, text collision, wrapped header, undersized target or modeled text contrast failure. I inspected paired desktop and phone header contact sheets and selected native captures. The DOM checks included visible text lines, target rectangles, furniture and pane boundaries.
- **57 px desktop headers and 45 px compact headers** on default breadcrumb boards. The default links measured 44 px high and at least 49 px wide. Each compact header kept one visible parent. The desktop view exposed 101 links over 82 boards.
- **183 successful link activations.** I returned to idle before opening each example to keep the entry path stable. At 1366 × 768 and 844 × 390 I checked the element at each link centre, invoked its DOM click and compared the resulting state with the declared destination. The checks cover these entry paths. The gift route can vary by the preceding screen.
- **Resolved during review.** The first pass found partially visible lines at the initial scroll boundary on seven 844 px boards and three 667 px boards. The row fitting in navigation.js now leaves complete lines on entry. At 1280 × 600 the reduced study menu tile padding also clears the ribeye description, resolving the earlier hierarchy note.

- **Controls recheck.** Applying the state before measuring the header restores the full Components link at desktop size. I reran all 48 study combinations with this ordering.

These checks cover the offline examples. Live input, motion, prompt timing and Roblox rendering are outside this review.
