# b2: MOON and the profile, rate limits, player, sound, club, lifts, sky, streets, display, gates, build and context

b2's durable state (docs/builders/README.md). Written 2026-11-01 by the offline b2 of the external-review session; a
new b2 carries the area on from here. The earlier b2 file (food, ordering and the MOON shop) is
`docs/builders/history/b2-history-food.md`; its food content belongs to b1 now, ordering and tables to b3.

## The area (this session, the director's split)
- **MOON and the profile** (`DalbitProfile`: Profile.server, ProfileRules, ProfileRequests, the shop and its client;
  b1's ProfileSaves and ProfileLeave split landed through b1-rv-moon).
- **Remote rate limiting**: the shared `DalbitShared.Limiter` on every client-to-server remote (the user's pick from the
  external review, `docs/reviews/2026-11-01-external-review/PICKS.md`).
- **Player features** (`studio/player`), **sound** (`studio/sound`), **the club** (`studio/club`), **lifts**
  (`studio/lifts`), **sky** (`studio/sky`), **streets** (`studio/streets`), **display** (`studio/display`): the areas
  of b3, b4 and b5's files (`docs/builders/b3.md`, `b4.md`, `b5.md` hold their history and open items).
- **Gate tools** (`studio/gates`, `tools/luau`) and, this session, **the building code** (`studio/build`,
  `studio/context`, `plans/`): b6's area (`docs/builders/b6.md`). Build and context merge to main only at a MOONLIGHT
  turn the director schedules.
- Peers: b1 (food, NPCs, staff jobs; TestPlace 34874), b3 (ordering and tables; TestPlace3 34875).
- Test place: TestPlace2 (placeId 72231162201649, Rojo 34873), opened mid-session; the director moves its checkout.

## What's merged (main)
- **b0094227, rate limits** (b2-rl-int; gate RATCHET DOWN ONLY dfea06b8; full suite; Play: playtest aa8811d5bda4b02c5
  on TestPlace2 at 333b3014, all six PASS). Every handler checks the act against a constant table before
  `Limiter.allow`, since the limiter warns once per unknown act and a client string must never reach it;
  `forget` on PlayerRemoving; gaps are Kit values built by a pure helper.
  - F4-01, the Party remote (studio/npc HostDesk, HostRules.admit/partyVerb/requestGaps; `Kit.Party.RequestGap` =
    `Kit.Party.Tick`; done in b1's area with b1's agreement).
  - F6-01 and X15-01's glowstick half: Emote, Cheers and the Sticks toggle on one limiter (EmoteLimits); Playing keeps
    the latest dance and applies it once per `Kit.Emotes.ReportGap` (a quick switch isn't lost; a stop goes at once);
    glowstick equip flips reach the server at most once per `Kit.Emotes.SticksGap` with a trailing apply of the Tool's
    real state (ClubStickToolRules.flip).
  - F9-13, the staff request: StaffRules.admit (text, known control, `Kit.Atmosphere.Staff.valueMax`, the limiter at
    `requestGap`) before the staff check and the parse; SkyStaff caches a failed group check for `Staff.retry`.
  - F6-04, gusts (the user: "Only real updrafts"): a Direct gust plays only after the server's scan saw the player out
    past a guard and then on that edge's set-down row, within `Kit.Updraft.SetDownWindow`; one per set-down; the
    request also goes through the limiter (`GustRequestGap`). DECISIONS "External review picks: rate limits on
    remotes"; b30-16 amended.
- **38017be3 (b1-cand2, b1's Play run a61ed77ce10cb968d PASS)**: b2-rl-profile 91b452dc, F3-02 (the profile Request
  admits only `Kit.Profile.Actions`, then the limiter per action at `Kit.Profile.Client.ServerGap`, 0.8 of the client's
  RequestGap for jitter; ProfileRequests.luau) and F3-10 (the MOON client reads `Kit.Profile.Actions`;
  `MoonRules.Request` removed). The same merge carries b1's MOON fixes (F3-01, X17-01, F3-03, F3-04, the refusal toast,
  held gifts and refunds); MOON follow-ups are b2's.
- **8b07f90d, F13-04, live in MOONLIGHT** (SkyCeiling rebuilt 2026-11-01 from main 8b07f90d by a moonlight-writer;
  trial diff 7,791 rows unchanged, only +SkyCeilingQueue ModuleScript, +ListSeparator and +QueueModule attributes and
  the glow's source; locks PASS; 196,893 parts; backups deleted). The ceiling's recolour queue is SkyCeilingQueue
  (explicit head and tail), cloned into the SkyCeiling model by SkyCeiling.build; SkyCeilingGlow is strict. The
  SkyCeiling root's last live build is now main 8b07f90d.
- Food remotes went to their owners on the same pattern: X15-01's food Tool equips and F1-47 (PourEnd) to b1, F1-22
  (SWITCH) to b3.

## Open items
- HostDesk.luau (studio/npc) and Profile.server.luau are not `--!strict` (a strict trial of Profile.server gave 38
  diagnostics against its baseline's 1). Profile.server is about 870 lines.
- SkyCeiling.luau is not strict (only `build()` was migrated, literals 0).
- Sky.server.luau is 1,004 lines: split it before anything more goes in.
- F9-14: the staff chat path parses before `request`, bounded only by TextChatService's cap.
- The F6-04 gust starts up to one scan (0.1 s) after a set-down; a body that crosses the out region inside one scan is
  refused (`Unseen`). Play showed a deep fall gusting normally.
- updraft.luau (test) is not strict (13 diagnostics if turned on).
- Lifts: F8-01 (OPEN has no cap) wasn't picked.
- F10-01 and F7-01 (b1, main 96a81b12) are in sound and the club: follow-ups are b2's.
- Earlier areas' open items stay in b3.md, b4.md, b5.md and b6.md.

## Worktrees and branches (pushed)
`-b2-rl-party`, `-b2-rl-emotes`, `-b2-rl-sky`, `-b2-rl-gust`, `-b2-rl-int` (all on main b0094227), `-b2-rl-profile`
(on main 38017be3), `-b2-ctx-f13` (on main 8b07f90d), docs `-b2-docs-0111f`. Deletes are the user's call. Never `git stash`.
