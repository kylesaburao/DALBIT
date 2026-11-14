# sky-car: the sky car (brief 68)

Live state only. The builder works under dir1, which reports to dir-1. TestPlace2 (placeId 72231162201649, port 34873)
was lent for the car's playtest; it is dir-1's to move.

## Pause record (2026-11-13, form: pause, the session's close-out)
- Phase / step: brief 68 delivered: the sky car's MOONLIGHT turn (the car, the HUD and both bays).
- HEAD: d7eb2a5f3 (the squash on main; 2033e11c8 is the code-quality rebaseline after it); this record lands after it. Uncommitted on purpose: none.
- Place: MOONLIGHT has the sky car live (turn68_Towers, main 2033e11c8; Towers 95,554 parts; sky mask sums 1fbeac90a),
  saved by the user. TestPlace2 holds a rebuilt `DalbitSkyCarTemplate` in ServerStorage, unsaved.
- Transient changes left in the place: none from sky-car (the TestPlace2 stand-in pads and probes were removed).
- Done this phase: items 82-84 (the HUD's fade, the resting panel, BOARDING); the stage-4 key cap fix; the bays package
  (items 77-80, 87, 88) with `BAYS` on; the landing and the turn; items 64 and 66, the touch prompts (main 1a3d0a0e0).
- Half done: none.
- Waiting on: nothing.
- Resume: (1) the next-session Play below on MOONLIGHT, one `playtest` subagent; (2) the follow-ups in brief 68
  "Follow-ups".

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

- Landed on main as d7eb2a5f3 (one squash of `sky-car-68-final`: the runtime, the HUD, gust-sky's (a) (b) (d), the
  player changes, the updraft (c), the template constructor, and the bays package with `BAYS` on and its 16 Towers
  pages, plus the regenerated numerics). check.sh proof: c19dd7eac, tools/rs tree 897ec90a3.
- The MOONLIGHT turn (turn68_Towers, run by dir-1's writer, 2026-11-13): live.
  - The graft was 19 units, exactly the expected list; the trial diff was equal, with 0 differences.
  - Locks and counts PASS.
  - `DalbitSkyCarTemplate`: 36 unions, 116 parts, PrimaryPart Root, 0 unanchored.
  - The sky mask was rebuilt (sums 1fbeac90a).
  - The one-minute error check (item 90) was clean, and the user saved MOONLIGHT.
- The Towers graft: 2 elements changed (SkyGate garden_fit.1007.1.0, park.7.1.0), 16 added (Gust detail.23.1-23.11,
  SkyGate detail.24.1-24.5), 1 removed (Gust detail.20.7.0, the hall's south balcony); Towers parts 94,378 to 95,554.
  The car template is built at edit time into `ServerStorage` by `Build.SkyCar.template` (36 unions, 116 parts in
  TestPlace2's trial), with SkyCarNames, SkyCarTypes, SkyCarVec and SkyCarModel loaded fresh.

## Branches

- Every sky car branch is on main: the squash d7eb2a5f3, and `sky-car-68-prompts` (items 64 and 66: house prompts get a
  44 px tap target on every touch device and 12 px text on phones), rebased over the key cap fix and landed at
  1a3d0a0e0. Their worktrees are removed, and the branches stay as refs.
- No sky car worktree is left.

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
8. The touch prompts (items 64 and 66): three touch captures (a seat prompt, a lift call panel, the POUR hold).
9. The HUD states no capture has covered: Holding (WAITING FOR PAD), the pick card, SKIP pending and SKIP FAILED, RIDE
   FAILED, day glass, and the 844x390, 1280x600 and tablet frames.

## Open items (brief 68 "Follow-ups")

The list is in the brief; each item there names its file.

## In flight (2026-11-13)

- Bug: the car's parts come apart in flight (ROADMAP "Queued"). Confirmed in TestPlace2 at e91007ba0 by a Sonnet
  playtest with stand-in pads (removed). In two flights (lag 0 and 0.15 s), the whole body was off Root by 11 studs
  at about 75 studs/s for single frames, then whole again; rig parts held. Fix proposed to the director: the client
  places every part absolutely each frame (one BulkMoveTo per car) from built offsets the server stamps at spawn
  (`SkyCarBuild.car`). Waiting on the user's pick.
