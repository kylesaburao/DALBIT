# mb2: retention, NEW IN SHOP and the DJ and chef game systems (brief 61)

**Area:** brief 61 items 45 to 47 (`docs/prompts/61-monetization.md`), from the strategy proposal
`docs/detail-notes/61/strategy.md` (item 39, mb2's two planners; the user took every recommendation except question 7,
item 43). Reports to m1 (the monetization director), never to the user or director-1. Every helper runs on Sonnet.
No test place: offline only, focused suites and the gate, add-only merges to main.

- **Item 45, retention:** FIRST NIGHT (q11), the GOALS tab with TONIGHT and THIS WEEK (q12, q13), NIGHTS OUT milestones
  and the LOCAL title (q14), event nights unchanged (q15), WITH FRIENDS and INVITE (q16), photocard set rewards (q17),
  the offer rules (q19 to q22).
- **Item 46:** the first NEW IN SHOP batch of four MOON items, proposed to m1 before building; featured first in the
  vitrine.
- **Item 47:** DJ MIX and chef THE LINE (phase 2), then TABLESIDE GRILL with REQUEST GRILL (phase 3); each phase's
  design goes to m1 before it is built. The stadium stays NPC-only.

**Multiplier scope (m1, item 43):** VIP and Double MOON multiply play, DAILY, VISIT and TEAM included; never goal
rewards, FIRST NIGHT, rank-ups, set rewards, NIGHTS OUT milestones, packs, gifts, refunds or the welcome.

**Files owned:** new modules only (folders to be settled with mb1). mb1 owns `DalbitProfile`'s existing files, `Kit.Profile`,
`Kit.Store` and the MOON panel (`studio/player/client/Moon*.luau`); seams are agreed with mb1 directly.

**Worktrees and branches** (session scratchpad `mb2/`):
- `wt` on `mb2-retention`: item 45 (DalbitGoals pure and runtime, MoonGoalsTab, GoalsHud pill, DANCE via `Dancing`), at 29389b521.
  Merges after mb1's store train brings ProfileApi and MoonTabs to main; then the gate and its suites once.
- `shop` on `mb2-shop` (from mb1-store): item 48, the four NEW IN SHOP items, LOCAL, the NEW chip, vitrine new-first,
  `boutique = false`, parts fitted to mb3's meshes (4cd21f647; suites queued behind a lock). mb1 reviewed it (no HIGH or MED).
  Merges after the store train.
- `boutique-rb`, pushed as origin `mb2-boutique` at c8e30dcef: item 53, boutique spare anchors and the spare hide; rides
  director-1's District turn through b2's train (not merged by mb2).
- `mix` on `mb2-mix` (9f5685cca): MixRules and the hall track generator change. `line` on `mb2-line` (aee2d9d7d):
  LineRules and LineRush. Both wait on mb1's DECKS and cook port; the hall band-log run needs a TestPlace2 gap from m1.
- `docs` (detached): docs-only commits to main.

**Live:** docs only: strategy.md (0c9c2af4, 38f3c5af7), phase2-design.md (a464de0f8, 4293f50c7).

**Open items:**
- Merge items 45 and 48 after mb1's store train (gate and which_suites once per candidate; check the show-deps list).
- item 52: MIX (ECLIPSE first) and THE LINE runtime after mb1's port; ask m1 for the TestPlace2 gap for hall band logs.
- item 47 phase 3 (TABLESIDE GRILL): a design to m1 before building.
- mb3: send the item 48 branch and sha when merged.
- README, DECISIONS and this file at close-out.
