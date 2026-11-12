# Gameplay handoff (brief 61)

**2026-11-12: folded into the one director session** (docs/DIRECTOR-HANDOFF.md holds the live state). Today: MOON boards
accepted and landed (items 189 to 192); g2-goals189 landed 437c09ff6; ECLIPSE player DJ E1 to E5 plus G landed and
enabled (19a9cb47c, item 190); g2 removed the dead DECKS paths (065b6b7d6); capture run 4 judged (63bf3c770), fix round 4
running; E6 (scripted two-player Play) running. The sections below are the 2026-11-12 early state.

## Earlier state (2026-11-12 early)

The session "gameplay" directs player gameplay, the DJ, MOON and the HUD (brief 61, `docs/prompts/61-monetization.md`,
items to 188) beside director-1 (session k-bbq-roblox-5c, socket uds:/tmp/cc-socks/31275.sock), who owns serves,
MOONLIGHT turns, `land.sh --director` landings, the gate and the Rust tooling (b4).

## Builders and agents (all stopped, no runs open)

- **g2** (`docs/builders/mb2.md`, its State section is the live list): the HUD, DJ and MOON. Landed: item pane and
  GOALS/STATS a3935b76d, hudicons Rust e5fdf04f7, item 187 rail 1649fa7ac, MOON fix round f561dd76f, state-audit
  step 5 c6cc06f0a. Next: the MOON round 3 from board-check (GOALS wide fit and SWAPs, +MOON tier, scroll cue, STATS
  width, SAVING OFF in its own header slot, the band above BUY, the price aligned to the preview, the 3D item under
  ON SHOW, staff-off for captures is server-set); g2-djplay WIP 0a65ff894 (title cut, DJ panel first-open EdgeBox);
  L2 staff REMOVE DJ by zone needs the sky owner's word on PanelMusic, HallDj, SkyDj (add-only zone argument).
- **g4** (`docs/builders/mb4.md` "Open items"): HANMADANG player DJ live at 6248c01d4; Play fixes (step back, stands
  2 and 3 lit alone) 849dab3ce, not yet Play-checked. Next: the stadium rerun (step back and return, NPC silence,
  stadium-only skip vote), then ECLIPSE.
- **board-check** judges capture runs; **moon-designer** stopped, its redraws in scratchpad/design (gd-design).

## Waiting on the user

- The redrawn MOON tab boards (in gd-design) for review; the ui-judge questions: ListRow variants and 18 px section
  titles, data tabs sized to content, aligning the approved item boards, retiring six old phone boards, event names.
- Uploads: USER_REQUIRED_ACTIONS.md "Ready now" (MoonCoin is done, main 62588ba83).
- Tests only the user can run: a 2-player Studio test for the DJ handover rear spot and B2B sides; the rail on a real
  notched phone (item 187; HudViewport.safeRight is untested on a device).
- `docs/reviews/61-board-check.md` is modified uncommitted in the main checkout (likely board-check's); not mine.

## Rules in force (all in the docs)

- Brief 61 items 164 to 188; rules.md "Code quality"; ui-loop (boards are the spec; full phone captures, no crops;
  in-Studio overlap gate); land.sh from a worktree, never the main checkout; implementers run
  `code_quality --check-new` before hand-back and have SendMessage; every Play run cleared with director-1 first;
  design agents write only in a worktree.
- Watchdog: scratchpad/runwatch.sh via Monitor flags runs over 10 min; re-arm every 30 min.
