# MOONLIGHT / Brief 88 / HUD redesign

Updated 2026-12-21. **Approved for Roblox development, including the full typography rollout. See brief 88 item 10.** The user asked to document the active work at 72% context, without asking to pause. The user declined adding a general handoff workflow to the implementation plan. This specific file is explicitly requested and separate. The project-wide docs/HANDOFF.md remains the onboarding guide.

## Resume here

Use the sibling DALBIT-hud88 checkout on branch hud88 based on 8820e747d. Verify git worktree list, git status -sb -uall and git log -1. Preserve uncommitted work. Leave unrelated files in the main checkout alone.

1. Read ~/.llm/AGENTS.md first, repository AGENTS.md and the moonlight-director skill. Follow docs/ops/codex.md, docs/ops/ui-loop.md, docs/ops/rules.md Screen UI, docs/prompts/88-hud.md and this folder’s plan.md. User explicitly requests GPT-6.3 Astra medium designers and autonomous reviewers. Use model gpt-6.3-astra, reasoning_effort medium, fork_turns none on every delegate. Previous agent IDs are historical across sessions. The director owns design questions and records answers verbatim.
2. Open the files through macOS with open docs/ui-spec/88/compare.html or open docs/ui-spec/88/overview.html. Codex file links open in the CLI viewer for this user. Reveal the files with open -R if needed. Preserve all local dependencies. No web server required.
3. Resume from the implementation checkpoint below. The approval is recorded in brief 88 item 10 and the vertical placement correction in item 11.

## Decisions and boundaries

- User wants a ground-up redesign of the game HUD, components and architecture in the visual language of MOONLIGHT. The review sequence is research, plan, mockups, independent automatic reviews, user approval, only then Roblox development.
- Clean and modern, detailed enough to avoid the basic feel, no gaudy gradients. Quiet black glass, cool-white Montserrat, restrained rings, brass spending, violet dance, thin dividers, custom illustrations and generous spacing. Keep 3D world design, palette, finish, lighting, economy, account permissions, product terms, saves and gameplay intact. Never change HttpEnabled or fetch code over HTTP.
- Strengthen hierarchical sizing. Distinguish title, task, value, description and control emphasis. Preserve 44 px targets and 8 px spacing. The type comparison is a proposal across eight examples. Approved for all screens.
- A circular end button must occupy the whole end of the capsule. The reference shows a left arrow alongside MENU. Remove all exterior inset. The second screenshot demonstrated a bright perimeter makes the equal-height circle appear larger. Match the pill outline and use a quieter internal arc, preserving hover and click feedback.
- Move Back navigation from the footer to the header as a breadcrumb. Keep prior levels actionable and the current title prominent. Collapse older ancestors first on phones. Keep real Cancel, Exit, transaction decisions and pagination separate.
- Keep changes on the development branch until verified. No live purchases or publication.

## File guide

- overview.html is the 16-scene gallery. index.dc.html is the browser canvas with the shared components, state selector, viewport selector, day and grey test backgrounds, keyboard and click routing. Its raw view uses ?raw=1&w=844&h=390&state=menu. Window states holds the registered examples. go(id) renders a state. resizeGame(w,h) changes the preview dimensions.
- dining.js covers table, meal, gifting, party, tablet and room mockups. social.js covers MOON, shop, goals, album, emote, dance and photo. activity.js covers lifts, sky cars, work, staff and DJ. venue.svg is original atmospheric scene art. The bundled Montserrat face has a license. Static menu-preview.jpg and moon-phone.jpg show the first layout round’s final version. Use the live HTML to judge later revisions.
- compare.html uses matched before and after scenes. study=0 preserves the original. study=1 enables hierarchy.css for menu, dish, settings, moon, giftConfirm, decks, work and controls. The shared prompt changes and navigation apply by default outside the baseline. navigation-map.js defines destinations. navigation.js and navigation.css render them. sizing.md and research.md contain evidence and recommendations.
- plan.md covers the proposed Roblox architecture and validation. Rebuild shared Fusion components, use Kit.Display through HudLook and HudText, one HudViewport and HudRegions layout owner, EdgeSlot for panel exclusivity and feature-local typed transitions. Preserve server authority, ProfileState and confirmations. Only HudToastStack called HudRegions.solve at the baseline. Prove Settings first, migrate task families, then verify the integrated UI. No source modifications yet.

## Evidence

The initial independent review found broken links, small-screen clipping, an orphaned settings heading, incomplete compact DJ controls, overlapping photo controls and a missing multi-bay choice. The designers revised them. See ../../reviews/88-ux.md and ../../reviews/88-layout.md. Round three passed 224 states at six viewport sizes, 1,344 checks. The director checked all 224 rendered states and 1,173 shell and scene navigation references before the hierarchy work. The separate hierarchy study in ../../reviews/88-hierarchy.md measured 90.5% of visible text at 12–15 px before and 66.4% after. Its 48 comparisons predate the breadcrumb change. It noted a short desktop scroll boundary that received a tighter menu padding rule. All figures are offline browser evidence. No claims about Roblox font parity, gamepad traversal, camera motion, live commerce or server effects.

## Design checkpoint before approval

**Current decision — user review of the revisions.** The current focus is the animated end button and header navigation. The browser comparison opens on the arrow. Hover and press the right-hand example to see it react without leaving the close-up. Select Next for the breadcrumb comparison, then choose Desktop or Phone. Clicking the Proposed heading opens an interactive board. The original remains available on the left. The size proposal is restricted to the eight examples. Do not confuse this with a complete rollout. The brief quotes all requests, including the two later visual corrections and the request for this file.

The director inspected the rendered comparison. An isolated headless Chrome mouse test on the 844 × 390 Menu recorded a resting dark surface, a two-pixel leftward hover, 84% arrow scale on press, brighter fill and return to idle. Reduced motion produced zero transition time and no glyph transform. A separate sweep of registry states found 82 header paths and no unresolved targets in 749 phone links. Escape from an item on Shop page two returned to page two. The dish header returned to Menu without a duplicate exit prompt. Increasing a quantity and returning via the header left the previous basket amount intact. These tests cover the sample state, not live networked sessions.

The director kept optical interaction in index.dc.html. A shared perimeter with a subtle inner arc replaces the bright double outline. The key has no exterior inset. The click handler delays navigation for feedback and ignores stale or double clicks. In navigation-map.js the parent is a route, not a purchase or submission. The shell measures the new state's layout after putting the state on the game element. Do not move this assignment after installNavigation. dining.js excludes header clicks from basket writes. See navigation.js for measuring and collapsing longer paths, and sizing.md for the underlying sizing research and tradeoffs.

## Latest design review

The independent judge gave the revised HTML an A− in ../../reviews/88-navigation.md. All 183 tested desktop and phone breadcrumb activations reached the expected screen. The judge covered 492 navigation layouts plus 48 size-study layouts, confirmed the complete Components label and closed the 1280 × 600 menu clipping finding. Node syntax checks passed for the five JavaScript files. No design contributors remain active at this checkpoint. No background build, implementation or playtest was started. The requested file was revealed in Finder and the revised comparison opened via macOS. The user subsequently approved development. Begin with the shell and Settings under plan.md phase 1.

## Implementation checkpoint

Brief 88 approved at 10b99e553. The user added a stable top position for expanding windows at bc6f6ebae. Item 12 at 347de8ffd requires the opening window to be centered beside the right menu column. Keep that initial top through navigation and expansion. On compact screens use the resting column before docking. Recompute after resize. The designer checked 211 windows at six sizes. Content grows down and scrolls at the safe limit.

The director verified both Rojo listeners and the Studio reader confirmed both Edit locks. Codex session 57225 holds ports 34872 for MOONLIGHT and 34874 for TestPlace with auto-pull. Recheck on resume. The user confirmed both connected. TestPlace is the trial venue. No redesigned UI has been delivered to MOONLIGHT at this checkpoint.

Shell builder shell88 owns shared controls, typography, layout, Settings, rail and ambient HUD. Family builder family88 is preparing pure dining mappings. The independent review of the additional held items, bar mixing, DJ and VIP boards passed at A−. See docs/reviews/88-service.md. Verify agent status and local commits before continuing. The next playable milestone is the integrated shell and Settings on desktop and phone in TestPlace.

## Live verification checkpoint

The integrated shell at e01698cb0 passed 47 focused suites and the gate. See docs/reviews/88-shell.md. TestPlace Play A found brief item 13, clipped focus and switches, and hidden rail after a viewport change. The correction at 838ea9fdf passed 70 selected suites and the gate. In both moves all 59 mapped folders matched. The digest reports 516 unmapped folders under unrelated ServerStorage backups. Do not remove them.

Play B at 838ea9fdf measured all seven desktop rings at 52 px on X 1210.5, all seven phone rings at 44 px in two columns. Settings center aligned with the rail. Top remained fixed through phone tabs, scrolling and reopening. Mobile and desktop return worked. See docs/reviews/88-play.md for remaining compact hover, scrollbar, tab scroll and Sprint findings. Native gamepad unverified. Both Play runs stopped and returned to Edit. No saves, purchases, pushes or publication.

The shell builder is fixing the compact findings. Family implementations are in separate worktrees hud88-dining, hud88-social, hud88-work and hud88-transit coordinated by family88. They are not yet integrated at this checkpoint. Check current live agents, Git log and worktrees before resuming. The main checkout and TestPlace serve separate revisions.

### Compact fixes and family integration

TestPlace at 6745b652e passed six selected checks and the code-quality gate and matched all mapped folders. Play C stopped in Edit. The reviewer passed all seven captures including the hover position, scroll contrast, RUN, focus and tab scroll restoration. Observed phone header Y24, Sound offset 58, Controls 0, Sound restored 58. Treat these as observations only. Raw logs had three infinite-yield warnings for missing sky car objects despite clean PlayKit logs, so the run did not pass the error check. Studio reader found no sky-car pads, posts or vehicle template in TestPlace. The family builder is coordinating client-side handling of unavailable transit services. Never synthesize gameplay objects in the live place for these checks.

Family integration is on the separate hud88-families branch under the temporary worktrees. Keep that work, including uncommitted changes and reports. Only integrate 2a636d6ce when replacement reservations are active. Verify current agent status, the family builder’s integration tip, and any pending tests before moving TestPlace. MOONLIGHT is still on the main revision.

### Combined desktop and phone checks

The family changes are integrated on hud88. TestPlace at 52f1821b6 exposed uneven placement after startup, detail and category clipping, keyboard focus loss and visual discrepancies in MOON, Photo and Staff. See docs/reviews/88-play-family.md. The profile showed saving off. Gift and populated goals were unavailable. The run had no game script errors.

Item 14 at 23fa3fe84 requires continuous packing. The shared rail at e73b6667a passed 44 selected checks and the quality gate. Live TestPlace Play E confirmed seven desktop controls centered on X1210.5, evenly spaced at 68–69 px, and phone columns with 55–56 px pitch. Removing Staff, moving out of the DJ zone and adding the Away countdown repacked the visible controls. Hidden inactive buttons kept old hit boxes in the diagnostic. 98014d957 hides their roots as well. Play E also confirmed lift travel in both directions, desktop and phone Menu to basket and Back, and found remaining dining defects. See docs/reviews/88-play-dining.md. The seated prompt worked using E. Billboard visibility is not established by Studio captures. No purchase or submitted order. TestPlace returned to Edit.

08377d623 combines the rail, family and dining corrections. The next check is limited to changed states. No publication, remote push or live MOONLIGHT update.

### Latest verified checkpoint

Runtime ded50ccbf on TestPlace, identical studio tree on hud88. The family builder reported 117/117 affected suites and the code-quality gate passed. The reader confirmed the active lock and all 59 mapped folders matched, with the unchanged backup-only difference. Play F passed on 1251×619 desktop and 844×390 Studio phone simulation. All tested open panels passed overlap. Continuous icon placement, Shop keyboard activation after selection, price and shortfall, Staff toggle, Photo exit and down, visible dining quantity 1 → 2 → 1, basket and animated arrow exit worked. The independent reviewer passed those captured states. Play stopped and Edit confirmed. No game script errors. Studio denied profile and settings API access. No purchases, order submission, saves, pushes or publication.

Limitations include a faint Lacquer detail preview, unverified Shop scroll restoration, physical touch and controller use, multiplayer and profile-dependent flows, and sky-car flight without TestPlace fixtures. Play F was a focused check, not exhaustive coverage of every live variant. The verified runtime is included in the brief 88 delivery commit. Earlier hashes are local worktree references. Check the current main revision and Rojo listeners before further work. See 88-play-family and 88-play-dining in docs/reviews for the final disposition.

## Delivery

The user requested “Now deliver to MOONLIGHT if work is ready”. The delivery uses the TestPlace-verified runtime without changes. Saving and publishing remain with the user.
