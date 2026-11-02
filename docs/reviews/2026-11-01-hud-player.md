# HUD review: the player HUD (studio/player, studio/first, studio/sound client), 2026-11-01

Reviewer: the read-only `reviewer` subagent, on main at `3ca0a197`. Requested by the user ("Please run code review
agents to review the HUD UI") after they found the STAFF panel buggy. Scope: the shared HUD helpers (HudText, EdgeSlot,
EdgeDisc, HudChips, HudInputs, HudTracks, HudLines, HudLayout), settings and the mixer, the emote wheel, sprint, photo
mode, the house prompts, the tipsy indicator and edge, the updraft, the loading screen, and `studio/sound/client`. Out of scope: the
STAFF panel (`studio/sky/client`), food, bars, MOON, club, lifts and NPC HUDs, except where a shared helper here affects
them. Spec: `docs/prompts/36-hud-pass.md` and `docs/ui-spec/moonlight-hud/docs/panels/01, 02, 03, 06, 15, 17, 18`.

## Verdict

Not a pass. I found no High-severity defect in scope. There are 7 Medium bugs (input handling, gamepad paths, photo mode
and loading robustness), 4 Low bugs or code-quality items, and 1 Low spec question. The code is in good order overall:
every in-scope file is `--!strict` with no recorded debt, all 26 offline suites pass, and every Kit.Display value I
checked against the spec matches.

On the STAFF panel's suspected cause: no CanvasGroup in my scope wraps an interactive control. The only CanvasGroup here
is the tipsy indicator's root (`TipsyIndicator.client.luau:94`), which holds no buttons. HudLines' strip root is a plain
Frame, even though the comment at `HudLines.luau:108` mentions a clipping CanvasGroup. Two shared-helper patterns here
could produce STAFF-style symptoms, though: finding 2 (HudTracks rebuilds its rows) and finding 1 (the same DisplayOrder
for every HUD).

## Bugs, ranked

### Medium

**1. The emote wheel's full-screen sheet can cover every other HUD, and which HUD is on top isn't fixed.**
`studio/player/client/EmoteWheel.client.luau:268-274`:
```
local sheet = HudText.new("TextButton")
sheet.Size = UDim2.fromScale(1, 1)
```
At `:685-693`, a press anywhere on the sheet closes the wheel, and only the hub and the EMOTE disc are exempt
(`onRound(hubButton, ...) or onRound(edgeDisc.root, ...)`). Every house HUD's ScreenGui has the same DisplayOrder
(`Kit.House.HudDisplayOrder = 5`, `studio/build/Kit.luau:5317`; Emotes `:6372`, Photo `:7713`, Settings `:8156`, STAFF
`:5749`, and others). Roblox doesn't define how ScreenGuis with equal DisplayOrder stack, so the result can vary from
session to session.
- **Failure:** with the wheel open, the player presses the gear, MOON, DANCE or PHOTO disc. If the emote gui happens to
  be on top, the sheet takes the press, so the wheel closes and the other panel doesn't open. Hover labels on those
  discs don't appear either. If the gui happens to be underneath, the sheet doesn't catch outside presses at all.
- **Direction:** give the modal sheet its own DisplayOrder from Kit, or don't let it span the disc column, and stop
  relying on equal-order ties between HUDs.

**2. Shared HudTracks list: `items()` destroys and rebuilds every option row (shared-helper defect; affects STAFF).**
`studio/player/client/HudTracks.luau:440-448`:
```
for _, row in list.options do
	row.button:Destroy()
end
...
list.options[i] = optionRow(list, i, item)
```
`sky/client/PanelMusic.luau:110` calls it each time a zone's playlist attribute (`LIST..zone`) changes.
`PanelVisit.luau:103` calls it only when the rows' states change.
- **Failure:** the player presses a track row (mouse down), the zone's list attribute is republished, and the row they
  pressed is destroyed. The release lands on a new button, so `Activated` never fires and the click is lost. Hover is lost
  too.
- How often a STAFF user hits this depends on how often a zone's list changes, which is the STAFF reviewer's to judge.
  The defect itself is in the helper.
- **Direction:** have `items()` update the existing rows in place (text, count) and add or remove only the difference,
  so the helper owns stability rather than each caller.

**3. Gamepad players can't pick an emote or change a volume.**
- **Emote wheel:** a slice is a plain Frame. It is picked only by pointer position on the sheet
  (`EmoteWheel.client.luau:665-713`: `slotAt(input.Position)` for `MouseButton1`/`Touch`). The header (`:29`) says
  gamepads reach "the disc and the hub" through GUI selection, but not the slices.
- **Volume sliders:** `HudInputs.slider`'s drag accepts only `MouseButton1` or `Touch` (`HudInputs.luau:266-268`,
  `isPointer`), and the band offers nothing for a gamepad to select or nudge.
- **Failure:** a controller player opens the wheel and can turn its pages but can't play any emote. They open SETTINGS
  and can't move MUSIC, AMBIENCE or EFFECTS.
- PhotoCamera and HousePrompts do handle gamepads, so this is a gap rather than a deliberate choice.
- **Direction:** make slices and slider bands selectable (or bind the stick or D-pad while the panel is open) through
  the shared component.

**4. A house prompt's click-hold can stick when the press is dragged off the pill.**
`studio/player/client/HousePrompts.client.luau:270-280`:
```
scope:add(button.InputBegan:Connect(function(input) ... prompt:InputHoldBegin() ...
scope:add(button.InputEnded:Connect(function(input) if PRESS[...] then release() ...
```
The release is heard only on the pill's own `InputEnded`. HudInputs' slider deliberately uses UserInputService for this
reason (`HudInputs.luau:270-272`).
- **Failure:** the player clicks or taps the pill, moves off it and lets go. `InputHoldEnd` never runs:
  - a HoldDuration prompt completes and triggers even though the player let go;
  - `held` stays true, so the `not held` guard at `:271` ignores every later press until the prompt hides.
- I couldn't confirm offline whether Roblox fires a GuiObject's InputEnded for a release outside it. The deferred Play
  checklist should cover this.
- **Direction:** end the hold from `UserInputService.InputEnded` for the input that began it, as HudInputs.drag does.

**5. Photo mode leaves the HUD's world markers on screen.**
- `studio/player/client/PhotoCamera.client.luau:520-522` hides only ScreenGuis:
  `return g == gui or not g:IsA("ScreenGui") or KEEP[g.Name] == true`.
- Not hidden: the party HUD's YOUR TABLE marker is an AlwaysOnTop BillboardGui in PlayerGui
  (`npc/client/PartyHud.client.luau:198-205`), and PlaceClient's seat labels are BillboardGuis in PlayerGui
  (`DalbitFood/PlaceClient.client.luau:140-145`).
- Prompts are covered separately, through `ProximityPromptService.Enabled`.
- The spec (panel 15, Purpose): "every other HUD element is hidden". Brief 36 panel 13 calls the YOUR TABLE marker part
  of the HUD.
- **Failure:** a photo taken near your table shows the brass YOUR TABLE chevron floating over the scene.
- **Direction:** have photo mode also hold the HUD's LayerCollectors in PlayerGui (BillboardGui), or have the owners
  follow `Kit.PhotoMode.Attribute`. Decide which in-world labels count as HUD.

**6. Photo mode scans PlayerGui every render frame and turns guis back on regardless of what happened meanwhile.**
- `PhotoCamera.client.luau:604`, inside the RenderStep callback, runs
  `PhotoRules.hold(held, playerGui:GetChildren(), skip)`. That allocates a table every frame and polls instead of
  listening for events (rules: "Events over polling... allocate nothing per frame in hot loops").
- `PhotoRules.luau:121-124` restores every held gui with `gui.Enabled = true`, unconditionally.
- **Failure:** while photo mode is on, a staff member loses STAFF. `SkyPanel.client.luau:167-170` sets
  `frame.gui.Enabled = false`. On EXIT, `release` turns it back on, so the STAFF disc shows (and can be pressed) for a
  non-staff player until the attribute changes again.
- The same happens to the Sprint touch disc (`Sprint.client.luau:200-206`) if the input type changed during photo mode.
- **Direction:** watch `ChildAdded` and each gui's `Enabled` change instead of polling. On release, restore only what the
  owner hasn't changed meanwhile, or have the owners follow the photo attribute.

**7. The loading screen can stay black for good if a HudText sibling hasn't replicated yet.**
- `studio/first/LoadingScreen.luau:125-138` waits only until `ReplicatedStorage.DalbitPlayer.HudText` exists (or
  `IsLoaded`).
- Then `:292` runs `require(hudText)` outside a pcall. HudText's own string requires `./HudLook` and `./PlayerNames`
  (`HudText.luau:49-50`) don't wait for those siblings.
- **Failure:** in a join where HudText replicates before HudLook (possible before `game:IsLoaded()`), the require throws.
  The run function dies after `firstFrame`. Its black sheet stays up for the session at DisplayOrder 0 (DisplayOrder is
  set only at `:295`), with the world black under the HUDs.
- I couldn't reproduce this; whether it happens depends on replication order.
- **Direction:** wait for `IsLoaded()` (or for the helper's dependencies) before the require, and pcall it, falling back
  to the screen going away, as the missing-Kit path already does.

### Low

**8. Inline attribute names through `cfg()`, `look()` and `kit()` wrappers.**
- The rule is "Attribute names... come from one named constant table". The gate only counts `GetAttribute("x")`
  directly, so these pass it.
- PhotoCamera.client has 80 such literals, 12 of them repeated: for example `cfg("SpeedStep")` at `:379` and `:756`
  (twice), `cfg("FovStep")` at `:384` and `:775` (twice), and `cfg("ReferenceHeight")` twice at `:458-459`.
- Settings.client has 28 (3 repeated), Sprint.client 6.
- TipsyIndicator hard-codes `Kit = "Kit"` (`:38`), duplicating `PlaceNames.Kit`, and the Roblox thumbstick names
  (`:47`), which belong in `PlayerNames.Roblox` beside `JumpButton`.
- EmoteWheel shows the intended pattern (`N.Attr.*`).
- **Failure:** a renamed Kit key fails silently, as nil, at a call site the gate can't see.
- **Direction:** add a names table per Configuration, as EmoteNames.Attr does.

**9. Three copies of the HUD-scale formula.**
- `PhotoCamera.client.luau:456-460` and `EmoteWheel.client.luau:342-343` each write
  `math.clamp(viewH / ReferenceHeight, MinScale, MaxScale)` inline.
- Settings, Sprint, TipsyIndicator and HousePrompts use `SettingsRules.scale`.
- **Failure:** a change to the scale rule reaches only some HUDs, so the discs drift apart in size.
- **Direction:** use the one helper.

**10. `HudText.width` (GetTextBoundsAsync, which yields and can fail) runs unprotected at PhotoCamera's load.**
- `PhotoCamera.client.luau:314, 334-335` measure EXIT and the group values at the top level, outside a pcall.
- EmoteWheel wraps the same call in its own pcall-and-retry (`EmoteWheel.client.luau:187-206`), so the protection is
  duplicated per caller.
- **Failure:** a font-load failure stops the whole photo script, so there's no PHOTO disc for the session.
- **Direction:** move the bounded pcall and retry into `HudText.width`. The rules require it for yielding calls.

**11. Sprint's touch disc can be left on while hidden.**
- `Sprint.client.luau:200-206` disables the gui when the last input stops being touch.
- `down[TOUCH]` (set by a tap, `:97-101`) isn't cleared then.
- **Failure:** a player on a touch laptop taps RUN, then uses the keyboard. Sprint stays on with no visible disc to turn
  it off, until a respawn or a touch.
- **Direction:** clear the touch entry when the disc hides.

## Spec mismatches

**S1 (Low): the page key on the emote wheel.**
- Panel 06 draws "Q E TURNS THE PAGE".
- Brief 36 answer 7 keeps that hint but requires it to name "the keys that actually turn the page". That presumes
  paging keys exist.
- The wheel has none and draws no hint: `EmoteWheel.client.luau:25-26`, "no key turns the page, so the wheel shows no
  key hint".
- **Direction:** the user decides whether the wheel gets paging keys (and the hint) or answer 7 is read as satisfied.

Checked and matching the spec:
- The disc column, from `Kit.luau:313-335`: 64 px discs, 16 px apart and 16 px in from the edge, a 28 px hover pill 8 px
  left of the disc, and BreathePeriod 3.2 / PulsePeriod 1.6.
- The column order, bottom to top: Settings, Staff, Dance, Emote, Moon, Photo.
- Hover-only labels, with no label while lit.
- The settings panel is 240 px; LEFT-HANDED is kept (answer 12).
- Photo mode: controls 48 px tall with 24 px control text; both hint lines word for word against panel 15
  (`Kit.luau:7728-7738`); keys E/Q/Z/X/P.
- The loading wordmark reads 달빛 / MOONLIGHT (`Kit.luau:9758-9759`).

## What I verified myself

- **Offline suites:** `python3 studio/gates/run_suites.py --only player/tests --only first/tests`, run in the
  background with a log. Result: `DONE 26 passed, 0 failed`. That covers edge, edge_disc, hud_layout, hud_icons (shapes
  match the spec), house_prompts, photo, settings, sprint, wheel, the tipsy suites and loading_rules, among others.
- **Gate baseline:** I read `studio/gates/code_quality_baseline.json` for every in-scope file (studio/player/client
  except Moon*, studio/first, studio/sound/client). None has a non-zero count or a non-strict entry. I didn't run the
  gate itself.
- **Middle dot:** `grep "·"` over studio/player, studio/first and studio/sound found none.
- **Naming:** no "DALBIT" in game text in scope.
- **Reduce motion:**
  - every place in scope reads the same attribute: `Kit.House.ReduceMotion`, which `Kit.Food.Tipsy.ReduceMotion`
    aliases at `Kit.luau:11599`;
  - EdgeDisc's breathing and pulse, TipsyIndicator's brighten and Updraft's streaks all follow it;
  - the remaining motion in scope is fades.
- **CanvasGroup and `Active` overlays:**
  - grepped the scope;
  - the only full-screen input catcher is the emote sheet (finding 1);
  - photo plates are `Active` on purpose, so a press on a plate isn't a tap on empty screen;
  - the EdgeDisc hover pill is a non-Active Frame, hidden by transparency, and doesn't take input.
- **The mixer:** `Mixer.client.luau:191-209` reads the same `Prefix .. name` attributes the panel writes, applies
  Kit's defaults until the server's values arrive, and holds its connections for the session. I found no drift from
  the panel. MixerGraph builds no UI.
- **Events:** `EventsRules.luau` is pure (the `events.luau` suite passes). The EVENTS tab itself is MOON's
  (`MoonEventsTab`) and another reviewer covers it. `Events.server.luau` has no UI.
- **studio/sound/client** builds no screen UI: only audio instances (AudioPlayer, AudioFader, Wire, emitters).
- **The dance UI** is club's (`studio/club/client/DanceHud*`). DanceSession, DanceClient and DancePlay are protocol and
  playback, not UI.

## What I couldn't check, and why

There were no Studio reads or Play runs (read-only and no Play, per the brief). That leaves these unconfirmed:
- how ScreenGuis with equal DisplayOrder actually stack (finding 1);
- whether a GuiObject's InputEnded fires for a release outside it (finding 4);
- the replication order behind finding 7;
- touch behaviour of a settings slider inside the panel's vertical ScrollingFrame on short screens
  (`Settings.client.luau:108-116`): a horizontal drag that drifts vertically may scroll the list too. Not a finding
  without a Play check;
- layout at phone and very large sizes (EdgeSlot's column wrapping is covered by `edge.luau`);
- the tipsy indicator's clearance from the hotbar and the thumbstick.

These belong on b3's existing deferred Play checklist for the next director session. I recommend no extra rounds.

## The user's answers (2026-11-01)

- Emote wheel paging: "Add Q / E paging": Q and E turn the page, with the small Q E TURNS THE PAGE hint, as spec panel 06
  and brief 36 answer 7 say.
- Gamepad (wheel slices, volume slider): "Not now either"; controllers stay as they are this session.
