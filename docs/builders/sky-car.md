# sky-car: the sky car (brief 68)

Live state only. The builder works under dir1, which reports to dir-1. It has a lent test place, TestPlace2 (below).

## Area

Brief 68 (`docs/prompts/68-sky-car.md`, items 1-83) covers the sky car's fast travel between MOONLIGHT's bay and the
Sky Garden bay on SKY GATE's park. The area is:
- the runtime;
- the car (the accepted Lens recipes, item 76);
- the two bays (the accepted bays page, items 77-80, with MOONLIGHT's pad set U, the 36-tall lobby and the ledge deck);
- the SKY CAR HUD (the accepted boards, item 73);
- the changes the sky car needs in other areas (proposals.md (a) to (d)).

## Files owned

- `studio/services/ServerScriptService/DalbitSkyCar/` and `studio/services/ReplicatedStorage/DalbitSkyCar/`, with
  their `tests/`;
- `studio/build/Build/SkyCar.luau`, `studio/build/SkyCarRecipes.luau` and `studio/build/tests/sky_car*.luau`;
- `Kit.SkyCar` and `Kit.Palette.ThrusterGlow` (item 60);
- `tools/rs/seoul-facades/src/game/skycar*` and `data/skycar_pieces.json` (the bays package; the crate is b6's);
- `docs/detail-notes/68/`.

## Design docs

- On main: `docs/detail-notes/68/runtime.md`, `proposals.md` (each owner's terms) and `site-and-route.md`.
- Not yet on main: `sky-car-lens-recipes.json` (the car's spec) and `bays/` (the accepted bays page's model, version 2:
  bays.js, check.js, build.js, the page and its template).
  - Both are on `sky-car-68-lens` (0c4800089), merged into the runtime at bba709526. They aren't docs-only (.json,
    .js, .html), so they land with the runtime.

## Branches (worktrees under the session scratchpad's `sky-car/`)

| Branch | Head | State |
|---|---|---|
| `sky-car-68-runtime` (worktree `code`) | bba709526 | The integration branch. It holds the runtime, the HUD and its board states, (a) N host desks, (b) LifeSkyCar, (d) SkyBar, the player changes (PromptGate, day glass), the constructor and template, ThrusterGlow, and sky-car-hud2 (the fade, item 82; the resting panel, item 83; R9, the RUN disc). Every owner review is OK. It is not landed: it touches Kit and studio/build, so it lands at sky-car's MOONLIGHT turn. |
| `sky-car-68-updraft` | abc3e82f2 | (c), the rider exemption and stand boxes. gust-sky OK'd it, and its nit is folded in. It lands with the runtime. |
| `sky-car-68-prompts` | dee0b478b | Items 64 and 66, prompts on phones and touch. g2 OK'd it. It lands on its own after the hall turn, with three touch captures (a seat prompt, a lift call panel, the POUR hold) in a Play slot. |
| `sky-car-68-bays` | dd6675603 | The bays package in seoul-facades: rings and marks (a751c24fe, b6), the hall cut (62704f8e8, gust-hall), and the park gate with the bays table (dd6675603, skygate-sky). The implementer a30a8679b8bdb2bc2 is still building the package itself (see open items). |

The rest (`-path`, `-machine`, `-pose`, `-ride`, `-server`, `-client`, `-bar`, `-player`, `-desks`, `-life`, `-hud`,
`-hud2`, `-lens`, `-ctor`, `-docs`, `-props`) are merged into the runtime or landed, so their worktrees can be removed.

Landing: squash the runtime and the updraft branches onto a fresh branch from `origin/main`, because the runtime holds
merge commits, then run `tools/land.sh`. The Kit change needs the numerics regeneration (prepared_freshness), and the
Build change waits for the MOONLIGHT turn.

## TestPlace2 (lent by dir-1; placeId 72231162201649, port 34873)

- The trial build at ce4a60cab passed: the lone-part UnionAsync resize, BellyShell's two-stage cavity, and the counts
  36 unions, 73 parts and 130 instances. An older template (ce4a60cab's) sits in its ServerStorage.
- Next:
  - dir-1 moves its checkout to the runtime's bba709526 (folder check from ce4a60cab: no VANISHES);
  - rebuild the template there;
  - one Sonnet playtest on stand-in pads: a car clones per Home pad, boards from either door, flies, lands, the camera
    rolls (and stays level under REDUCE MOTION), and dying mid-flight brings prompts back;
  - the HUD's stage-4 captures at desktop and phone, beside the lift HUD at 667x375 and in portrait; if the lift HUD
    itself overlaps chat or the rail there, that goes to dir1 as a question.
- Remove the stand-in pads and probes afterwards.

## Live

Nothing of brief 68 is in MOONLIGHT yet.

## Open items

- The bays package (sky-car-bays) still has to deliver:
  - MOONLIGHT's U deck, the 36 lobby, brackets, pads, host stand and bar;
  - the Sky Garden ledge deck;
  - the gate posts and the walk through the gate;
  - tagged pads, desk site and posts (AttachTags and AttachAttrs) and pad lights (LightTags and LightAttrs);
  - one stand box per deck (Kit.Updraft.StandTag);
  - the U clearance test (`game_skycar_clearance.rs`, pinning 19.9 at U1 and U2).
  Then the bays get their own graft into a test place and one short Play. Their Build merges at sky-car's MOONLIGHT
  turn.
- The (b) nit: LifeSkyCar's onError calls SkyTrips finish, then backToLift calls it again (LifeSkyCar.luau:305). It is
  harmless, but drop the first call the next time the file is touched.
- SkyCarBuild.missing checks names and classes at server start, not panels, struts or rig values; only the offline
  test does.
- SeoulRowsRead.luau is at 997 lines, so the next addition there needs a split (b6's).
- The NPC park door point (LifeSkyCar) is sky-car's own choice, since the park page names no guest points.
