# Gameplay director handoff (brief 61; live state 2026-11-11, late)

The session "gameplay" directs player gameplay, the DJ, MOON and the HUD (brief 61, `docs/prompts/61-monetization.md`,
items to 186) beside director-1 (session k-bbq-roblox-5c, socket uds:/tmp/cc-socks/31275.sock), who owns serves,
MOONLIGHT turns, `land.sh --director` landings, the gate and the Rust tooling (b4).

## Builders and agents

- **g2** ("g2 [51a009]", `docs/builders/mb2.md`, worktrees under scratchpad/g2/): the HUD, DJ and MOON. Live:
  - g2-itempane (item 170, MOON item pane on Fusion): director-1 lands it with `land.sh --director` (it deletes
    MoonPaneView); e0fe40c80 failed the gate (HudType literals 1, HudTypeRules analyze 1); the fix is in flight, then
    director-1 reruns. Then g2's cleared capture Play run: item pane, GOALS, STATS, with studio/gates/hud_overlap.luau.
  - Next: STATS on Fusion, the tab Track, the gap under the tabs, hudicons Rust rewrite (cleared by director-1; one
    tool; adds the Notice cross and circled i), EdgeSlot discs at max(inset, ScreenMargin) (186.5), the HudRegions
    glue (retires EdgeCover; panels publish claims only), items 173/178 pills, DJ LINE restyle on components
    (build to Components where DjLine deviates: 280/136 widths, pending state, spacing scale).
  - Interim rule: g2 runs the full code_quality once per candidate before land.sh; implementers never run the gate
    (BUILDER "Heavy runs" item 1). b4 is timing a warm gate; if about a minute, ask the user whether implementers may.
- **g4** (`docs/builders/mb4.md`): venue DJ, HANMADANG first, runtime only (no MOONLIGHT turn). Landed: registry
  75f6267ba, item 182 loudness 018ca0f48 (Play check passed), B/C/D. Folding E1 3e5a4a0fd + E2 38bcc86bb + DanceCrowd
  speed + DalbitWork heir fix (agree with g2) into one land.sh. Club file edits are cleared by director-1 if no show data
  or hashed file; recorded in docs/builders/b6-club.md. Then a Play run (clear with director-1 first).
- **board-check** (Opus verifier): judges every capture run against the boards; never starts Play itself.
- **ui-judge** ("ui-judge [b078be]"): passed the redrawn MOON tab boards at A- except empty OWNED (frame 2).
- **moon-designer**: stopped. Its redrawn MOON boards are in the design worktree
  scratchpad/design (branch gd-design).

## Waiting on the user

- **11 MOON board files modified in the main checkout** (moon-designer wrote there after a restore): Album, Bright,
  Inputs, Owned, PhoneAlbum, PhoneEvents, PhoneOwned, PhoneStore, Store, StoreToday, canvas.json under
  docs/detail-notes/61/moon-ui/. The user stopped my copy-and-restore; ask how to handle them. director-1 holds
  stash@{0} until the main checkout is clean of mine.
- The redrawn MOON tab boards' questions (ui-judge report): post-approval ListRow variants and 18 px section titles;
  data tabs sizing to content; aligning the approved item boards; retiring six old phone boards; event names.
- Uploads: the MoonCoin image (id into Kit.Display.MoonCoinImage); the others in USER_REQUIRED_ACTIONS.md.
- A 2-player Studio test for the handover rear spot and B2B sides.

## Rules in force this session (all in the docs)

- Brief 61 items 164 to 186; rules.md "Code quality" (explicit general state machines, never enumerated; one layout
  owner HudRegions; UI on Fusion from the component hierarchy, Fusion vendor folder outside the gate by the user's
  word); ui-loop (boards are the spec; hierarchy and spacing blocking; one 44 px button height; capture runs with the
  in-Studio overlap gate); BUILDER 3a/3b (land.sh; suite count and wall time per landing); every Play run cleared
  with director-1 first; design agents write only in a worktree, never the main checkout.
- Watchdog: scratchpad/runwatch.sh via Monitor flags runs over 10 min; re-arm every 30 min.
