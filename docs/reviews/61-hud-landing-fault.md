# Brief 61 HUD work: why it took so long (2026-11-11)

The user, 2026-11-11: "why is this UI working taking so long? it's literally just HUD UI work", then "document this
process fault". A dated record, written by the gameplay director from its own process checks and g2's landing reports.

## What happened

HUD fixes (the DJ panel, MOON panel, right rail, jog, left cards) were small client-side changes. Most of the wall
time went into landing them and reworking them, not into writing them.

1. **Over-picked suites.** Any new `Kit.Display` / `Kit.DisplaySpacing` key made `which_suites` count
   `studio/context/SeoulRows.luau` (which reads `Kit.Display` as a whole table) as a build reader. The wide set
   followed: g2-rail picked 271 of 639 suites (Seoul context included). g2-bcmoon2's run had 278 suites (131 Seoul
   context, 63 club including golden_compare and rave_*) and ran 44 min before it was stopped. 7 Seoul suites timed
   out at 1800 s. DIRECTOR.md already said new Kit keys don't need the Kit-field suites; the tool didn't enforce it.
2. **Machine overload.** Four `land.sh` runs with their gates ran at once (three were docs-only area-file landings)
   plus a 25 min Seoul roof test: load 116 on 18 cores, so every run was several times slower.
3. **One branch per landing, stacked.** g2 landed each fix as its own branch, and later branches carried earlier ones
   (panelhud carried rail; bcmoon2 was based on bcmoon). Each landing paid a rebase, a suite run and the gate; jog and
   bcmoon each lost two push races and reran. Stacked branches queued behind each other.
4. **Rework from never looking.** The DJ panel was built and passed a bug loop without any capture or comparison with
   its approved boards. The user found the overlap, the ON THE DECKS strip and the missing jog marks by eye. Item 157's
   board check and item 164's captures were added after, and their fixes are much of the later HUD work.
5. **Play serial and stuck.** MOONLIGHT runs one Play at a time, and Studio stuck once ("Start play hasn't finished
   yet") until the user pressed Play.

## Measured after the fixes

| Landing | Suites | Wall |
|---|---|---|
| g2-bcmoon2 via land.sh (stopped) | 278 | 44 min, unfinished |
| g2-rail via land.sh (failed on timeouts) | 271 | ~30 min |
| 2405d9eb7 jog, by hand per 3a | 6 + gate | 161 s |
| 6a6130c5c BC-MOON batch 1, by hand per 3a | 65 + gate | 191 s |

## Fixes

- Rules: BUILDER.md 3b (one area's fixes land as one; read the suite count first; report count and wall time);
  DIRECTOR.md "Watch landing cost"; BUILDER.md: docs-only branches skip land.sh (b8fa953ee); hand chains with `&&` and
  no unguarded pipe (3a).
- Tooling (b4): per-checkout targets and locks (e9a54e8d0, c66e64d1f, d80418b7c); land.sh runs the downward
  rebaseline itself (ca5032ef5); the `which_suites` Display over-pick fix (b4-62-disp, in flight).
- Look: every screen change is captured at desktop and phone and checked against its boards before it counts as done
  (brief 61 item 164, `docs/ops/ui-loop.md` stage 4).
- Now: g2 merges viewport, bcmoon2, panelhud and bccards into one landing, g2-hud1.
