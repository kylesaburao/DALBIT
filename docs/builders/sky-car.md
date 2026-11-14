# sky-car: the sky car (brief 68)

Live state only. The builder works under dir1, which reports to dir-1. TestPlace2 (placeId 72231162201649, port 34873)
was lent for the car's playtest; it is dir-1's to move.

## Pause record (2026-11-13, form: pause, the session's close-out)
- Phase / step: brief 68 delivered: the sky car's MOONLIGHT turn (the car, the HUD and both bays).
- HEAD: 2033e11c8 (the squash on main); this record lands after it. Uncommitted on purpose: none.
- Place: MOONLIGHT <TURN_RESULT>. TestPlace2 holds a rebuilt `DalbitSkyCarTemplate` in ServerStorage, unsaved.
- Transient changes left in the place: none from sky-car (the TestPlace2 stand-in pads and probes were removed).
- Done this phase: items 82-84 (the HUD's fade, the resting panel, BOARDING); the stage-4 key cap fix; the bays package
  (items 77-80, 87, 88) with `BAYS` on; the landing and the turn.
- Half done: `sky-car-68-prompts` (items 64 and 66) is built and OK'd, but its landing stopped on a rebase conflict
  with the key cap fix (Branches below).
- Waiting on: nothing.
- Resume: (1) the next-session Play below on MOONLIGHT, one `playtest` subagent; (2) the follow-ups in brief 68
  "Follow-ups"; (3) rebase `sky-car-68-prompts` onto main and land it.

## Area

Brief 68 (`docs/prompts/68-sky-car.md`, items 1-90) covers the sky car's fast travel between MOONLIGHT's bay and the
Sky Garden bay on SKY GATE's park:
- the runtime;
- the car (the accepted Lens recipes, item 76);
- the two bays (the accepted bays page, items 77-80, 87, 88);
- the SKY CAR HUD (the accepted boards, item 73; items 82-84);
- the changes the sky car needs in other areas (`proposals.md` (a) to (d)).

## Files owned

- `studio/services/ServerScriptService/DalbitSkyCar/` and `studio/services/ReplicatedStorage/DalbitSkyCar/`, with
  their `tests/`;
- `studio/build/Build/SkyCar.luau`, `studio/build/SkyCarRecipes.luau` and `studio/build/tests/sky_car*.luau`;
- `Kit.SkyCar` and `Kit.Palette.ThrusterGlow` (item 60);
- `tools/rs/seoul-facades/src/game/skycar*`, its `tests/game_skycar*.rs` and `data/skycar_pieces.json` (the bays
  package behind the `BAYS` switch; the crate is b6's);
- `docs/detail-notes/68/`.

## Live

- Landed on main as 2033e11c8 (one squash of `sky-car-68-final`: the runtime, the HUD, gust-sky's (a) (b) (d), the
  player changes, the updraft (c), the template constructor, and the bays package with `BAYS` on and its 16 Towers
  pages, plus the regenerated numerics). check.sh proof: c19dd7eac, tools/rs tree 897ec90a3.
- The MOONLIGHT turn: <TURN_RESULT>.
- The Towers graft: 2 elements changed (SkyGate garden_fit.1007.1.0, park.7.1.0), 16 added (Gust detail.23.1-23.11,
  SkyGate detail.24.1-24.5), 1 removed (Gust detail.20.7.0, the hall's south balcony); Towers parts 94,378 to 95,554.
  The car template is built at edit time into `ServerStorage` by `Build.SkyCar.template` (36 unions, 116 parts in
  TestPlace2's trial), with SkyCarNames, SkyCarTypes, SkyCarVec and SkyCarModel loaded fresh.

## Branches

- Every sky car branch but one is in the landed squash. Their worktrees are removed, and the branches stay as refs.
- Not landed: `sky-car-68-prompts` (dee0b478b, worktree `scratchpad/sky-car/p-prompts`), items 64 and 66. It gives
  house prompts a 44 px tap target and 12 px text on every touch device. g2 OK'd it. Its landing stopped at the rebase
  (2026-11-13): it conflicts with main in `studio/player/client/HousePromptRules.luau` and `HousePrompts.client.luau`,
  which the landed key cap fix (`HousePromptRules.keyCap`) also changed. Rebase it by hand onto main, keeping both, then
  land it through land.sh; its three touch captures (a seat prompt, a lift call panel, the POUR hold) join the next
  session's Play.
- `sky-car-68-final` (worktree `scratchpad/sky-car/turn`) and `p-bays` (it holds `expected-Towers.json` for the
  writer) stay until the turn is live.

## Next session

The Play checks deferred by items 85 and 90, in one Play on MOONLIGHT:
1. Both bays built, with a car on each Home pad (4 cars).
2. A rider seated in a resting car who hasn't flown reads BOARDING with RIDE TO + E (item 84), captured at desktop and
   phone; the key cap is the boards' 28 square with clear space to the ring.
3. RIDE NOW's cap is ink on the Primary face, the words centred, captured.
4. One flight MOONLIGHT to Sky Garden: LANDED, the doors open, house prompts back.
5. The Sky Garden gate walk has no step (item 87).
6. Standing on each bay's deck, the updraft doesn't catch the player (the stand boxes).
7. REDUCE MOTION keeps the horizon level in flight (untested: Studio had no settings profile).
8. Once `sky-car-68-prompts` lands: its three touch captures (a seat prompt, a lift call panel, the POUR hold).
9. The HUD states no capture has covered: Holding (WAITING FOR PAD), the pick card, SKIP pending and SKIP FAILED, RIDE
   FAILED, day glass, and the 844x390, 1280x600 and tablet frames.

## Open items (brief 68 "Follow-ups")

The list is in the brief; each item there names its file.
