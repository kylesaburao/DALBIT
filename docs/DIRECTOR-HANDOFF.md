# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-31 evening, before the director's second compaction (main at or after 147ef8d2).

## First task for the next session (the user, 2026-10-31)

Once the in-flight batch below has closed (every MOONLIGHT turn done and saved), start the **hand-steered
eating gameplay**: brief 22 items 42 (servers carry a visible tray) and 43 (the full interview: the hand
follows the mouse with its utensil, click to pick and place, hinting glows, grilling with cuts, flips,
flare-ups and sides, pouring and spills, water uses, tipsy levels, NPC dining routine, CHEF and SPILL MOON).
Item 43 is the spec; don't re-ask what it settles.

The brief is `docs/prompts/31-6b3-hand-eating.md`: tasks 6b3-0 CONTRACTS, then 6b3-A to 6b3-F in parallel, with owners, checks, dependencies and its "Before dispatch" steps; assign owners at dispatch
(proposed; confirm it with the user before dispatching).

## Live state (2026-10-31 evening): read this first

- **Standing order (the user):** finish what is in flight. Dispatch no new work unless asked; don't
  hurry builders. Bugs the user reports are still assigned (to the owner, as a numbered brief item).
- **Sessions:** director `k-bbq-roblox-93` [35e13e]. Socket addresses for SendMessage:
  builder1 uds:/tmp/cc-socks/1829.sock (TestPlace, 34874), builder2 1999.sock (TestPlace2, 34873),
  builder3 2157.sock (TestPlace3, 34875), builder4 66899.sock (TestPlace4, 34876), builder5 75525.sock
  (TestPlace5, 34877). design1 is design only.
- **Test checkouts (detached):** TestPlace 576fa645 (tp-builder1, builder1's merge-only integration branch), TestPlace2 90e6d868 (main),
  TestPlace3 3b5e083e (26-item12), TestPlace4 d40704c8 (23-builder4), TestPlace5 97f6f9bf (6c1; its serve crashed on a tests rename and was restarted as task b3xqvw1xe, user reconnected). Move only after
  ancestor + no D/R + project unchanged, then curl 200.
- **MOONLIGHT:** no holder. All three 2026-10-31 turns saved: builder1's turn 6 (a39bb942), builder4's 6b2 (3f9a854a), builder5's 6c1 (4e67a0cd, sums ba3473a9; district swapped whole, CoreG and Market_1 were behind main, DECISIONS b25-51). The main serve was restarted for 6c1 as task byas5hck4 and the auto-pull as b1e7f6fhb. The user **published** after GO, with main at d0f44383 (fixA and fixB not yet on main; they ship with the next publish). Test places: restart a serve only when that place must move past 6c1's deletes (stop the serve, check out, restart, the user reconnects). TestPlace4 is first, for builder4's HEXA run after fixA and fixB. The user published with
  main at d20c6985, 65740a0e and da915cb2. Turn order: builder1 now (brief 30 wall removal, item 33 lower
  table numbers 52-64, item 36 empty settings with 40-builder1's items 40(b) and 41, brief 29 door plates);
  then builder4 6b2 (deploying without waiting for pass 2, which runs in parallel in TestPlace4); then builder5 6c1 last. The user, 2026-10-31: "get everything into MOONLIGHT, and let the playtests run in parallel on the test places. I want to be ready for immediate publish if everything is GO". **Push a notification on every
  save request.**
- **6c1 turn plan (my calls, sent to builder5):** stop the 34872 serve and the main auto-pull first;
  builder5 merges one delete commit (EventsHud.client.luau and meta, ProfileParts stub, builder2's
  ServerScriptService/DalbitFood/FoodModels.luau and builder1's SettingModels.luau stubs); restart 34872;
  user reconnects; builder5's subagent deletes the orphans by hand in MOONLIGHT. District: whole-district
  sibling, trial-diffed (only Market_1 and Shop_boutique), backup _Pre6c1; ask me before any old _Pre5o
  backup is deleted. Main/Lobby rebuild (planter out, vitrine in). Then deal with the test places, which
  can't fast-forward past the deletes.
- **In flight:**
  - builder1: item 38 (move your place; Setting side da8378ea, waits on builder2's Food side, then one
    TestPlace check with captures of each card); brief 30 updraft (offline); item 33 and door plates
    (33-builder1, re-crop coming); brief 29 party seating scripts (29b-builder1); item 36 empty tables
    (36-builder1, TestPlace preview capture of Main/Dining).
  - builder2: one uncommitted batch on b2-food: items 30-31 caps and step words, item 35 close on
    unseat (basket kept), item 39 spacing answers, menu title row, lounge seat MENU prompts (b22-f21),
    one-menu rule (brief 23 answer 11), the JOIN chip, the gift-list numberOf fix; then the TestPlace2
    check and merge. Also item 38's Food side and a clearTable leftover check. One spare subagent held
    for the lift lag fix.
  - builder3: brief 26 item 12 (load during the ride) done, ae8cdccc; residual hitches left for phase 7 (item 13).
    per-frame build budget in TableDetail, recommended; (2) prebuild during the ride; (3) keep the old
    floor). The user picks after the numbers. Sign-spacing Build list held, awaiting the user.
  - builder4: 6b2 ("ride" merge, combined TestPlace4 Play check, then its MOONLIGHT turn).
  - builder5: 6c1 fixes (boutique look up to Moonlight's language, flair, shop items; panel fixes at
    e59d3359), the TestPlace5 re-check, then the turn; the Bloom-on-pale-skin A/B (Lighting is frozen:
    bring it to the user). 6c2 offline groundwork.
- **Answers this segment** (all recorded in the brief files): brief 21 item 18 (SealRed); brief 22 items
  26-39; brief 23 answer 11; brief 24 item 8 (flank each door); brief 25 answer 7 (table 7.39 x 3);
  brief 26 items 7-11 (and item 37's display answers); briefs 28, 29 (answers), 30 (updraft).
- **6c2 seams held (not dispatched; the user's standing order):** builder5's offline 6c2 (origin/6c2-builder5
  28217dc7) needs: builder2 tints a player-mixed drink from payload[Kit.Work.Bar.LookKey]; a sound owner adds
  Playlists.queue(zone, key) and has MusicSync read SoundSync.Crossfade_<zone>; a ClubLife owner reads
  PlayerDj (Hina steps aside), cheers on Hype_<zone>, and moves ClubShakeScale into Kit; builder1's HostDesk
  contract (29b). Two sound uploads (RISER, HYPE cheer) come later for USER_REQUIRED_ACTIONS. Assign
  these when the user starts 6c2.
- **Closing work (the user: no hand-offs to the next session):** done and saved: builder4's turn 2 for the tower and CART_STRIP 4.5 (brief 23 item 12, sums adadfbb2); fixA and fixB's scripts (cab48263); builder1's DANCE and STAFF rest look (brief 27 item 4, f2cfb9ec). builder2's SeatServe and jeongja-hop fixes (1b213313). The user **published** again with main at 1b213313, with every fix in. Still to do: builder4's HEXA Play run on TestPlace4 (at 1b213313, serve restarted as b02869jgj), builder3's code-quality gate, then the shutdown. builder2's two decor items (the piano bench laying on a potted tree, and overlap with non-colliding decor) were dropped when the user stopped scope growth; they aren't done.
- **Code-quality gate** (builder3, bef91b48; `docs/ops/rules.md` "Code quality", `studio/gates/run_suites.py`).
  Baselines at main: 0 of 235 files strict, 1,294 literal-string accesses, 4,978 analyze diagnostics (mostly
  missing Roblox type definitions), selene 11 errors and 233 warnings, StyLua 4,207 hunks. A file missing from
  the baseline fails a normal run. Left by the user's choice: joints_test is broken on macOS (argument list
  too long), there's a stray tracked file studio/npc/tests/studio/npc/tests/.kitcheck/Kit.luau, and the
  Roblox type definitions for luau-analyze are "not now".
- **Open for the user:** none of the sign-spacing list (builder3's audit; the user declined a rebuild before this close, 2026-10-31); the lift lag fix after the
  measurement; Bloom if builder5's A/B shows it.
- **Rules:** record answers in the brief file before messaging; rebase before committing on main
  (the auto-pull loop runs there); never restart a connected serve; Build code merges only at a turn;
  check every capture with text for one row, margin and padding (rules.md world-display rule); no time
  estimates; describe places in plain words, not internal room codes.

## Where the rest is

- How to take the role, the loop and the rules: [`DIRECTOR.md`](DIRECTOR.md).
- Procedures by topic (Rojo, the place, reviews, compaction, pause): [`ops/README.md`](ops/README.md).
- Earlier live states, the 2026-10-29 pause, the phase-by-phase log and past
  reviews: [`DIRECTOR-HANDOFF-history.md`](DIRECTOR-HANDOFF-history.md).
