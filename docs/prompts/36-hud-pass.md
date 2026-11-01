# Brief 36: the HUD recreation and improvement pass

Status: Answered (2026-11-01). The director's survey of spec against code, panel by panel, with every file, gap and
icon: `docs/detail-notes/36/hud-survey.md` (a read-only helper wrote it; check its claims against the code).

The spec is `docs/ui-spec/moonlight-hud/` (zip beside it as `docs/ui-spec/moonlight-hud.zip`), a required
refinement (the user, 2026-11-01): recreate every HUD panel to match it. Read its `README.md`,
`docs/design-system.md`, `docs/calculations.md`, `docs/decisions.md`, `docs/placeholders.md`, then your panels'
`docs/panels/NN-*.md`, comparing against `screenshots/` and `panels/*.html`.

## Owners and places

| Builder | Test place (port) | Panels |
|---|---|---|
| b1 | TestPlace (34874) | 13 party and desk (the party HUD, host desk) |
| b2 | TestPlace2 (34873) | 09 menu, 10 your orders, 11 send, 12 tablet and place, 07 MOON shop, 08 MOON album, stats, events, toasts (`MoonToast`); brief 35 items 7 and 8 first |
| b3 | TestPlace3 (34875) | 01 hero, 02 right-edge column, 03 settings, 06 emote, 15 photo, 16 prompts, run and jump, 17 tipsy edge, 18 loading; `HudText`, `EdgeSlot`, the shared HUD components (below) and the shared prompt style |
| b4 | TestPlace4 (34876) | 05 dance |
| b5 | none (offline) | 14 lift, 04 staff (the sky panel), the staff banner (`studio/sky/client/Banner.client.luau`), Kit.Display and `studio/display`, the palette entry (answer 5) |

Each file keeps its one owner: the banner's code is in b5's folder, so b5 restyles it; the toast is b2's
`MoonToast`. Shared look values live in one place, Kit.Display (b5 owns the additions; others message b5), never
copied per area. Shared components live in one place, b3's (below); others use them, never re-draw them.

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
   ORDER, FOR YOU, FOR SOMEONE HERE, PLAYING, PAUSED, ON STAGE) are kept as written; a key hint always names the
   real keys (the spec's "Q E TURNS THE PAGE" shows the keys that actually turn the page).
8. **Resting text at 55%**, not the spec's 50% (`rgba(222,228,236,.55)`, the spec's own recommendation, passes AA).
9. **Lit means primary** on SWITCH (seat) and JOIN (party): those are lit; the other choice is the grey cancel fill.
10. **HOLD stays** as a button under a photocard in the album.
11. **New features: build all the spec draws except two.** Build: hover labels on the discs, MOON's breathing glow at
    rest and its pulse when something is new, the house look for every proximity prompt, the English line under
    menu dishes, progress rails on orders, the tablet's screen content. Not built: a custom touch jump button
    (Roblox's stays) and new photocard art (cards keep their current art in the new frame).
12. **Controls the spec doesn't draw stay**, redrawn with the spec's components: LEFT-HANDED, STORM, the staff LIGHTS
    section, THROW, the POSES page, shop titles, SOBAN ROOM, the away timer.
13. **The spec wins where it differs from today's Kit values:** the big figure 56 px (TitleTextSize, read only by
    the lift HUD), button fill the 85% glass, inner dividers 18%, icon strokes 1.6 px. Changed in one place.
14. **Roblox's limits: the closest look, no tricks.** Plain text spacing (no letter tracking), the 85% glass without
    blur, glows as a faint second ring. No image uploads in this pass.
15. **Proximity prompts: b3** builds one client script that draws every prompt in the spec's style
    (`Style = Custom`); the systems that make prompts don't change.
16. **SHAKE (DANCE panel):** under SPEED as the spec draws it, shown only while the player is in ECLIPSE (the user,
    2026-11-01, recommended). Its readout reads like speed's ("0.8X") with tick labels 0X, 1X, 2X under the rail, as
    speed's (the director, from the brief's item "shown as its real 0 to 2X range, like speed").
17. **Menu and MOON shop keep today's 3D cards** (the user, 2026-11-01): the 2-column cards with turning 3D previews
    stay, restyled in the spec's look (glass, rings, type, row actions, steppers); not the spec's glyph rows.
18. **The table tablet stays sideways** (the user, 2026-11-01): the spec's content laid out to fit the existing
    landscape screen, the brass frame drawn on its SurfaceGui. Runtime only, no build turn.
20. **Drone STOP is built** (the user, 2026-11-01): the staff panel's STOP ends a running drone show early (b5).
22. **Menu fit** (the user, 2026-11-01): on short screens YOUR ORDERS shrinks first, down to one scrolling line;
    if the panel is still too tall, the order bar's progress rails fold into its counter words. Desktop always keeps
    at least one whole card row.
23. **Long dish names shrink to fit one row** (the user, 2026-11-01): a card's name text gets smaller just enough to
    fit its card, never below the 12 px floor; one row always, never wrapped.
24. **Phone menu** (the user, 2026-11-01): on phones YOUR ORDERS folds down to just its heading; a tap opens the
    order lines.
25. **Menu copy and the tag** (the user, 2026-11-01): the UNBROKEN tag moves from the name row to a corner of the
    card's picture; the menu name MOONLIGHT CHAMPAGNE TOWER becomes CHAMPAGNE TOWER (the tower's own sign still
    reads MOONLIGHT); the English lines become COUPES FOR THE BOOTH, BOARD, CUTS AND SSAM, BOURBON, JUJUBE, SUGAR,
    MELTING DOME, CARAMEL, PORK AND BEEF TO SHARE, GRAPEFRUIT, GLOW STICK, LAB-GROWN A5, 3 GRADES, BUCKWHEAT, ICE
    BROTH, OMIJA AND PEAR, NO ABV.
26. **Player names in capitals** (the user, 2026-11-01): display names in the HUD (party invites, GIFT TO, GIFT
    FROM) show in capitals like every label, not as typed.
27. **GIFT TO names are plain full-white text** (the user, 2026-11-01), as the spec draws them; SEND is the only
    button on the row.
21. **Notes taken by builders, kept unless the user objects:** the shop's staff row reads FOR STAFF (b2); SPEED's
    notches sit only at the slider's stops 0.5X, 1X, 1.5X, 2X, not the spec's seven (b4).

## Order of work

**Expedite (the user, 2026-11-01: "expedite on work, split a budget of 20 subagents among builders"):** at most 20
subagents running at once across all builders, split by workload: b2 6, b3 6, b5 4, b1 2, b4 2. Use the share to
run sub-tasks in parallel (one implementer per worktree); a builder with spare share when its work is done tells
the director, who may move it.

1. **b5 first, small:** the Kit.Display additions every panel needs, named in Kit.Display (or a list beside it,
   like Kit.DisplaySpacing): the spec's strengths (rule 18%, track fill 6% and border 10%, cancel fill 16%,
   highlight row 8%, hover ring 75%, key-cap ring 50%, field ring 30%, unavailable 20%, resting text 55%), sizes (tab
   28, list option 32 and 3 rows, stepper and row action 120, small pill 28, key cap 28 with radius 6, tag 20, switch
   44 by 24, LED strip 28, big figure 56), radii (20, 18), icon sizes (18, 22, 26, 34) and stroke 1.6, and the HUD
   face (`Montserrat`, Medium) as its own value beside LabelFont (which stays Gotham for in-world displays). Add the
   palette entry (answer 5). Values a Build or context constructor reads keep their values (in-world displays
   keep their look); an HUD-only change of one is a new name. Kit values no constructor reads merge with their
   scripts (`docs/ops/rules.md` "When studio/build merges"). Message every builder the names as soon as they're
   settled.
2. **b3 next:** the shared HUD components in `studio/player/client` beside HudText and EdgeSlot, one small module
   each where it helps: chip, row action, card-footer action, cancel, tab track (with the ghost tab), list box,
   stepper, switch, slider, field, tag, key cap, small and large pill, LED strip, highlight row, rule, disc with its
   hover label and breathing or pulse, and the drawn icon set (answer 4: GUI shapes, the spec's glyphs from
   `source/generator/kit.py` ICONS). Message every builder the module names and APIs as soon as they're settled,
   before they're finished, so others build against them.
3. **Everyone in parallel** from the start: read the spec and the survey, and lay out your panels against the
   agreed names, then switch to the real modules as they land. Never wait idle on another builder.
4. Each builder merges its runtime work to main (Rojo carries it to MOONLIGHT). No MOONLIGHT build turn is
   expected: every panel is runtime (the survey: the in-world parts of 12, 13 and 16 are made at runtime). A
   builder that finds an Edit-time part tells the director before any build.

## Panels (items; the spec's panel doc is the detail)

Every panel: match its `docs/panels/NN-*.md` and screenshot (layout, components, states, sizes, copy), with the
answers above. Offline tests for any layout or rule logic; the gate; merge to main. Each builder records its
deferred Play checklist (per panel, against its screenshot) in its `docs/builders/<name>.md` for next session.

- **01 Hero, 02 right-edge column (b3):** discs 64 px, 16 apart, hover-only labels (28 px pill 8 px left), lit,
  breathing and pulsing MOON (answer 11), violet Dance disc; each owner's disc goes through EdgeSlot's shared disc.
- **03 Settings (b3):** sliders, reduce motion switch; LEFT-HANDED stays (answer 12).
- **04 Staff (b5):** tab tracks for time, rain, crowd; list boxes (3 rows, no count) for tracks and acts with live
  data (answer 7); teleports; banner field; STORM and LIGHTS stay (answer 12). b5 owns the panel file and draws
  every section with the shared components; it asks b1 (crowd), b3 (music) and b4 (lights) only for behaviour.
- **05 Dance (b4):** CLUB, HARD, MORE tabs (violet), speed and shake (shake shown as its real 0 to 2X range, like
  speed), glowsticks switch, shop rows from Catalogue only (no ECLIPSE SPIN), THROW stays.
- **06 Emote (b3):** wheel and the MOON page of bought emotes from Catalogue (no HEART or SHINE); POSES stays.
- **07 MOON shop, 08 album, stats, events (b2):** big figure 56, the saving-off warning glyph, tabs SHOP, OWNED,
  ALBUM, STATS, EVENTS, 120 px row actions, GIFT with live player names, HOLD stays (answer 10), shop titles stay.
- **09 Menu (b2):** category tab track with the AFTER DARK ghost tab, the English line under dishes (answer 11),
  steppers in the row-action column, ORDER N ITEMS footer; the item "DALBIT CHAMPAGNE TOWER" in MenuData reads
  MOONLIGHT (answer 6).
- **10 Your orders (b2):** order bar, states, progress rails (answer 11), the check, the highlight row.
- **11 Send (b2):** send mode, table list with seated counts, refusals, cancel fill.
- **12 Tablet and place (b2):** the tablet's screen content (answer 11), brass seat labels, switch cards with
  SWITCH lit (answer 9).
- **13 Party and desk (b1):** invite card with JOIN lit and NOT NOW cancel (answer 9), the YOUR TABLE world marker
  in brass, host desk rooms from Kit.Party.Rooms including SOBAN ROOM. The away timer is b2's code (DalbitFood AwayTimer,
  AwayRing, drawn round the way-back disc): b2 keeps and restyles it with panel 12.
- **14 Lift (b5):** floor readout at 56 px, floor buttons, doors, LOADING.
- **15 Photo (b3):** plates in the new palette near-black at 95% (answer 5), 24 px controls, key caps, EXIT as
  cancel fill.
- **16 Banner and toast:** the staff banner as the LED strip (b5); toasts as pills (b2, `MoonToast`); prompts in the
  house look (b3, answer 15); run and jump as drawn, but Roblox's touch jump stays (answer 11).
- **17 Tipsy edge (b3):** levels 1 to 4 as drawn (the tipsy effect's code is b1's; b3 owns only the edge HUD, and
  asks b1 if the level source must change).
- **18 Loading (b3):** the wordmark exactly 달빛 MOONLIGHT (the 달빛 in the built-in Hangul fallback face; Roblox has no
  Noto Sans KR 500).
- **The drone show's wordmark (b5):** `sky/client/DroneConfig.luau` reads MOONLIGHT (answer 6).

## Standing rules

No gate tampering, no `:: any`, plain asset names, the name is always MOONLIGHT, no middle dot in any game text, one
row with margin and padding from Kit.Display for every label, no new symlinks under mapped paths, no deletes or
renames under mapped paths, no FPS checks, no time estimates, never change `HttpEnabled` or load code over HTTP.
