# Brief 36: the HUD recreation and improvement pass

Status: questions in progress (the director, 2026-11-01). Builders start when this says "Answered".

The spec is `docs/ui-spec/moonlight-hud/` (zip beside it as `docs/ui-spec/moonlight-hud.zip`), a required
refinement (the user, 2026-11-01): recreate every HUD panel to match it. Read its `README.md`,
`docs/design-system.md`, `docs/calculations.md`, `docs/decisions.md`, `docs/placeholders.md`, then your panels'
`docs/panels/NN-*.md`, comparing against `screenshots/` and `panels/*.html`.

## Owners and places

| Builder | Test place (port) | Panels |
|---|---|---|
| b1 | TestPlace (34874) | 13 party and desk (the party HUD, host desk) |
| b2 | TestPlace2 (34873) | 09 menu, 10 your orders, 11 send, 12 tablet and place, 07 MOON shop, 08 MOON album, stats, events |
| b3 | TestPlace3 (34875) | 01 hero, 02 right-edge column, 03 settings, 06 emote, 15 photo, 16 banner and toast, 17 tipsy edge, 18 loading; `HudText`, `EdgeSlot` |
| b4 | TestPlace4 (34876) | 05 dance |
| b5 | none (offline) | 14 lift, 04 staff (the sky panel), Kit.Display and `studio/display` |

Shared look values live in one place, Kit.Display (b5 owns the additions; others ask b5), never copied per area.

## The user's answers (2026-11-01)

1. **Builders:** the user opened TestPlace3 and TestPlace4, so b1 to b4 each hold a test place and b5 works offline.
2. **No Play runs this session** (the user: "Defer playtests to NEXT director session - we are only interested in
   implementing, merging to main, and deploying to MOONLIGHT rojo."). Every panel's Play check against its spec
   screenshot moves to the next director session. This session: implement, offline tests, gate, merge to main,
   and MOONLIGHT build turns for Edit-time displays.
3. **Font:** switch the screen HUD to Roblox's built-in Montserrat, Medium weight (the spec's face). Screen HUD
   only: in-world displays (lift displays, tablets, seat labels, directory boards) keep Gotham Medium
   (`Kit.Display.LabelFont`). The HUD's face is its own Kit.Display value.
4. **Icons:** the spec's line icons are drawn from GUI shapes (frames and strokes), no image uploads.
5. **Palette:** add the spec's photo plate near-black `#0A0B0C` to the palette (the user's yes to a Palette
   change), used at 95% opacity by the photo-mode plates only.
6. **The name** (the user, 2026-11-01): always MOONLIGHT, wordmark 달빛 MOONLIGHT, never DALBIT, and no DALBIT wordmark
   rule. In-game text that still reads DALBIT (the loading screen, the champagne tower sign, the moon formation
   text) becomes MOONLIGHT in this pass; code identifiers like DalbitFood stay.
7. **Placeholders:** lists show live game data (the real tracks, visiting acts, rooms, players and catalogue). The
   invented shop items (ECLIPSE SPIN, HEART, SHINE) are left out: no new items. The short hints (WAY BACK, TAP TO
   ORDER, Q E TURNS THE PAGE, FOR YOU, FOR SOMEONE HERE, PLAYING, PAUSED, ON STAGE) are kept as written.
8. **Resting text at 55%**, not the spec's 50% (`rgba(222,228,236,.55)`, the spec's own recommendation, passes AA).
9. **Lit means primary** on SWITCH (seat) and JOIN (party): those are lit; the other choice is the grey cancel fill.
10. **HOLD stays** as a button under a photocard in the album.

## Panels

(to follow)

## Standing rules

No gate tampering, no `:: any`, plain asset names, the name is always MOONLIGHT, no middle dot in any game text, one
row with margin and padding from Kit.Display for every label, no new symlinks under mapped paths, no deletes or
renames under mapped paths, no FPS checks, no time estimates, never change `HttpEnabled` or load code over HTTP.
