# sky-car: the sky car (brief 68)

Live state only. The builder works under dir1, which reports to dir-1. It has no test place.

## Area

Brief 68 (`docs/prompts/68-sky-car.md`): the sky car's fast travel between MOONLIGHT's bay (it replaces hall v3.2's
south balcony) and the Sky Garden bay at SKY GATE's park. That covers the runtime, and later the bay, lobby and car
geometry once the user accepts their designs.

## Files owned

- `studio/services/ServerScriptService/DalbitSkyCar/` and `studio/services/ReplicatedStorage/DalbitSkyCar/`, with
  their `tests/` folders;
- `Kit.SkyCar` in `studio/build/Kit.luau`;
- `docs/detail-notes/68/`.

## Design docs (on main)

- `docs/detail-notes/68/runtime.md`: the runtime design.
- `docs/detail-notes/68/proposals.md`: the changes in other areas.
  - gust-sky makes (a) to (c), after F6e.
  - (d), the SkyBar place, is reviewed by skygate-sky after turn B's Play.
- `docs/detail-notes/68/site-and-route.md`: the bays' sites and the flight rule's check. The park figures come from
  turn B's candidate bc183c853 and are rechecked when turn B lands.

## Branches and worktrees

| Worktree (scratchpad/sky-car/) | Branch | What |
|---|---|---|
| `code` | `sky-car-68-runtime` | the runtime. It touches Kit, so it lands only after the hold clears |
| `docs` | `sky-car-68-docs` | site-and-route.md |
| `props` | the docs landings | the docs-only landings |

## Live

Nothing in the place.

## Open items

- The SKY CAR HUD is in the UI loop (dir1 started it); its view model is built offline meanwhile.
- Geometry waits for the user's acceptance: the car first (a Fable prototype, being redrawn as the "Sleek concept car", items 49-53), then the bays' design page.
- gust-sky's changes (a) to (c) and (d)'s owner. The modules are built against the proposed interfaces with
  stand-ins.
