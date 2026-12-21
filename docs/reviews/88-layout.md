# Brief 88 visual review

**A−, pass for design approval.** No open layout blocker in the 224 registered boards reviewed in round three. The idle rail leaves the restaurant visible. Food illustrations distinguish dishes at a glance. The MOON pane puts goals alongside the balance, and the compact decks keep transport controls in view. Flat surfaces and restrained highlights let the warm venue supply the colour.

| Round | States | Coverage | House look | Usability | Layout | Mobile and inputs | Production | Overall |
|---|---:|---|---|---|---|---|---|---|
| 1 | 203 | B | B+ | B | C | C | B | C |
| 2 | 221 | A− | A− | B+ | C | B+ | B+ | C |
| 3 | 224 | A− | A | A− | A | A− | A− | A− |

## Findings resolved during review

References point to the revisions under docs/ui-spec/88.

1. **High.** At 844 × 390, SIGNATURE exceeded its track and the second menu row ran into the body boundary. Desktop dish rows subsequently had zero vertical gap. The phone now shows two full rows and dining.js:6 sets `gap:8px 24px` for the featured grid.
2. **High.** The phone decks exposed jogs while Play and Pause were below the fold. The compact `.act-jog` rule at activity.js:18 now makes room for those actions. Settings ended on a heading with its switches hidden. The Sound and Controls tabs at index.dc.html:145–147 separate the tasks.
3. **High.** A full-screen photo button overlapped controls, and the stamp vanished over white. The scene action no longer adds an overlapping button. The stamp at social.js:71 now uses `background:#111820dd` and a 56 px right inset.
4. **Medium.** The phone shop cut through item names on entry. The four-item page at social.js:160 and compact sizing at lines 50–54 now show all four items above the footer.

## Independent evidence

I ran isolated headless Chrome with HTTP and HTTPS blocked, opened index.dc.html in raw mode and drove window.resizeGame and window.go through Node and the Chrome DevTools Protocol. I inspected paired contact sheets of every desktop and phone screenshot each round, enlarging selected boards and suspected hits. I also inspected tablet examples including the refreshed venue at idle. The 448 final desktop and phone renders include the destination picker and refused ride. Contact sheets establish composition. Text measurements came from the DOM at native size.

| Width × height | Reference scale from Kit.Display | Boards checked |
|---|---:|---:|
| 1366 × 768 | 1.067 | 224 |
| 844 × 390 | 0.7 | 224 |
| 1024 × 768 | 1.067 | 224 |
| 667 × 375 | 0.7 | 224 |
| 1280 × 600 | 0.833 | 224 |
| 1920 × 1080 | 1.4 | 224 |

The reference scale clamps height / 720 to 0.7–1.4. HTML uses CSS pixels with compact reflow. Across 1,344 combinations I measured 18,032 text, target and furniture rectangles. Minimum text was 12 px, minimum target 44 px and minimum independent control gap 8 px. No remaining flags for collisions, container escape, pane margins or target size. I used Range.getClientRects and getBoundingClientRect, clipped to scroll viewports, excluded controls' own labels from collisions, allowed about one pixel for font metrics and checked visible Core, rail, jump, Run and stick reservations. Pane padding was at least 16 px. Twelve clean camera previews intentionally expose no text or controls.

| Axis | Grade | Evidence and limits |
|---|---|---|
| Matrix, touch spacing and coexistence | A− | Measurements above. Live chat and Roblox purchase surfaces are outside the mockup. |
| Worst-case content | A− | The gift fixture fits MOONLIGHTGUESTSEOUL7, CELADON MAKGEOLLI BOWL, 9,999,999 MOON and 12,500 MOON. I did not enumerate the live catalogue. |
| Contrast | A− | CSS foreground and ancestor backgrounds composited over black, #808080 and white produced no modeled text failures. Dim LED over shared glass measured 5.09, 4.99 and 4.85 to one. The shared action ring measured 4.15, 4.11 and 4.02. LED focus on glass exceeded 12 to one. Calculations exclude image pixels and transient hover effects. |
| Disclosure, density and hierarchy | A | Four shop choices per page, anchored actions and distinct title, caption and value tiers. Selected tracks and persistent state words aid scanning. |
| Component consistency, language and spacing | A− | Shared panels, actions, tabs and value rows. Travel boards share the same edge. |
| Purchase clarity, feedback and prevention | A− | Review, waiting, result, refusal and policy variants are visible. Costs sit beside decisions. |
| Focus and steps | B+ | Visible focus styling. From Shop, item → Buy → Confirm is three activations. Item → Gift → recipient → Send is four. Full directional traversal, focus restoration and controller counts remain unverified. |
| Motion and performance | A− for specification | The plan defines 100–160 ms transitions, 200 ms pending feedback, 3 s notices, reduced motion, bounded previews and list virtualization. Runtime performance and timing remain untested. |

This review covers initial rendered states and the visual system. Dynamic permutations, interaction semantics, engine font parity, payment handling and live inputs need separate evidence. No Studio access or game changes.
