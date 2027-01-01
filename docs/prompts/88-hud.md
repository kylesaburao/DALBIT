# Brief 88 — MOONLIGHT HUD and UI

```text
1. User request
"$moonlight-director Use GPT 6.3 Astra medium agents to redesign the game HUD/UI from scratch. Develop a series of UI components and rearchitecture from scratch using the visual design language of the game. Use autonomous Astra 6.3 astra agents to also automatically review design proposals. First come up with a concrete plan in how to design according to modern UI/UX principles for the game, create detailed mockups, present for approval, then once approval is given -> develop in ROBLOX"

2. Visual direction
"The UI currently looks way too basic, but I also don't want gaudy gradients. Clean modern approach"

3. Optional instructions for pausing and resuming
"No, leave them out"

4. Approved design proposal
See docs/ui-spec/88/plan.md and index.dc.html. Approval applies to
the player-facing interface. Preserve the game's rules, player data,
commercial terms, world geometry, palette, finish and lighting.
Use GPT-6.3 Astra medium for designers, builders and independent reviews.
No builder holds a place. Work offline before approval. Never change
HttpEnabled or load code over HTTP. No implementation before approval.

After approval, the director records the decision here and coordinates
the place per docs/ops/codex.md, docs/BUILDER.md, docs/ops/rules.md
and docs/ops/ui-loop.md. Follow the plan's acceptance criteria and
report files, checks, outcomes, outstanding issues and evidence per
docs/ops/merge-and-record.md. Do not publish the experience.

5. Approved size and hierarchy study
"This is starting to look really good - do some additional research on UI component sizing. Currently a lot of the controls and fonts view as very similar sizing. We may require better hiearchy indication"
See docs/ui-spec/88/compare.html and sizing.md. Preserve the original as a comparison.

6. End buttons
"Furthermore, [Image #1] controls like this where a button essentially exists as a side of a UI component should have the circle end of the control be the button, rather than the button sit inside some sort of margined space. That is the example photo has the left end circle cutout be completely as the button"
The MENU arrow in the phone example fills the left end. Use the same geometry on each end button.

7. Header navigation
"Furthermore, I want back navigation to be on header level rather than at the bottom of a ui window. Think of navigation breadcrumb design"

8. Optical alignment and interaction
"[Image #1] In this example, the proposal on the right has a visual quirk to humans where the button looks larger than the menu control even if the radii are the same"
"the button should still have a hover and click animate so it isn't a static visual element"

9. Record the work
"Begin documenting everything in a HANDOFF file because your own context is now 72% - we don't want to lose info"

10. Approval on 2026-12-21
"Do you approve the revised design for the full HUD, including extending the typography from the eight examples, and authorize Roblox development?"
"Approved"

11. Vertical expansion
"One correction: UI windows which expand vertically should maintain a consistent top aligned vertical position so the entire window doesn't jump if contents expand"

12. Initial window position
"Correction: [Image #1]

The UI window is too high

I was thinking the window is closer to the centre of the screen, but the top of the window itself is made a vertical top bound"
The reference shows the MOON window. Center the initial window and keep its own top fixed through content changes. Scroll the body at the lower safe limit.
"It needs to look balanced with the right menu icons"

13. Live icon sizing
"TestPlace (not sure if there's a live playtest) has weird sizing issue on the HUD icons [Image #1]"
In the screenshot the Dance and Staff circles are narrower and farther right than Photo, MOON, Emote, the player group and Settings. Match the shared diameter and centerline across the entire column.

14. Dynamic icon spacing
"[Image #1] Strange icon spacing
Icons should populate in a continuous sequence without any gaps"
The reference shows empty space after Dance and after Staff. Pack only currently visible controls in their existing order and keep normal gaps equal.

15. Consistent control spacing
“Also look at an issue where the right side UI control buttons seem to scale and space weirdly on different displays. They should all be next to each other and should not dynamically change distance.”
“Don't bother with display size change, just drop the incorrect spacing.”
Keep current button sizes and display scaling. Pack visible controls with the same gap. Never change HttpEnabled or load code over HTTP.
“They should operate like a margin-based spacing, not some overkill flexbox that autosizes and centres items in the flexbox list.”
“I'm not saying fix the position with absolute coordinates, but rather it's a list seperated by a fixed margin”
```
