# HUD review: club, lifts, NPC, celebrity, house prompts and display (2026-11-01)

Read-only review requested by the user ("Please run code review agents to review the HUD UI"), on main at b03e29f2.
Scope: `studio/club/client` (the DANCE HUD, the glowstick controls), `studio/lifts/client` (the lift HUD and the call
prompts), `studio/npc/client` (the seat prompt, the host desk's PRIVATE ROOMS panel, the party HUD), the DalbitCeleb
client UI (held photocards, LivingCard, the star prompts), the house prompt look (`studio/player/client/HousePrompts`
and `HousePromptRules`) and `studio/display`. The STAFF panel (`studio/sky/client`), the player/loading HUDs and the
food/MOON HUDs (including the MOON album's own panel code) are other reviewers' scope.
Spec: brief 36 (`docs/prompts/36-hud-pass.md`) with the HUD spec's panels 05, 13, 14 and 16.

## Verdict

No High findings. Two Medium, seven Low, plus three spec/doc notes (listed separately). The panels in scope update
their controls in place (no chip or button is rebuilt on a refresh), keep their connections in scopes, and the pure
modules have passing offline tests.

## Findings

### Medium

**M1. The YOUR TABLE marker stays on screen in photo mode.**
`studio/npc/client/PartyHud.client.luau:198-205` draws the marker as a `BillboardGui` parented to the PlayerGui:
```
local board = markerScope:add(Instance.new("BillboardGui"))
...
board.AlwaysOnTop = true
board.ResetOnSpawn = false
board.Parent = playerGui
```
Photo mode hides only ScreenGuis. `studio/player/client/PhotoCamera.client.luau:520-522`:
```
local function skip(g: Instance): boolean
	return g == gui or not g:IsA("ScreenGui") or KEEP[g.Name] == true
end
```
Prompts are hidden a different way, through `ProximityPromptService.Enabled = false` at :636, so only the marker is
left out.
Scenario: the host leads a player's party to a table. Before sitting, the player opens PHOTO. The brass YOUR TABLE
label and its chevron are drawn always-on-top in every shot until the player sits.
Direction: the marker follows photo mode's state (the marker's owner hides it while photo mode is on), or photo mode
also hides the HUD's world markers.

**M2. The whole DANCE panel sits inside a CanvasGroup, the construction suspected in the STAFF panel.**
`studio/club/client/DanceHudView.luau:110-116`:
```
local panel = Instance.new("CanvasGroup")
panel.Size = UDim2.fromOffset(c.panelW, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
```
Every control in the panel is drawn inside this group: the tab track, RANDOM, the GLOWSTICKS switch, THROW, both
sliders and the scrolling grid of dance chips. The group's only purpose is the fade-in when the panel opens
(`DanceHudLook.luau:221-224`, `GroupTransparency` 1 to 0). After the fade the panel stays a CanvasGroup for as long as
it is open, so every hover or state change on a chip re-renders the whole group's texture.
I can't reproduce the reported hover delay or lost clicks offline (no Play), so this finding is conditional. If the
STAFF reviewer confirms the CanvasGroup as the cause there, the DANCE panel has the same construction.
`LiftHud.luau:171` also uses a CanvasGroup, but only for the title arrow, which holds no controls, so it has no input
risk.
Direction: fade the glass sheet and its children's own transparencies, or drop the fade, so the panel's root is a
plain Frame.

### Low

**L1. A yielding text measure runs inside the lift HUD's RenderStepped.**
`LiftClient.client.luau:77-89` calls `hud.step` every frame. Its path `show` → `serve` (`LiftHud.luau:273-303`) calls
`text.width` (`HudText.width`, `studio/player/client/HudText.luau:366-373`, which is
`TextService:GetTextBoundsAsync`), with no `pcall`, whenever the car's served list changes. `serve` sets
`p.served = list` and resets `p.labelW, p.figureW = 0, 0` (:277, :285) before those yields. Both break the rule
"Nothing yields inside a per-frame callback" and the rule that external calls run in `pcall`.
Scenario: a player boards a car whose Floors list differs from the last one (for example the service car).
- On that frame the handler suspends, so the frame's prompts, rumble and load steps don't run.
- On the next frames `serve` returns early (the list already matches `p.served`), and `fit` lays the chips out with
  `labelW = 0` and the old slots until the measuring finishes.
- If `GetTextBoundsAsync` throws, `p.served` already equals the new list, so the floor chips keep the previous car's
  slots (wrong floors shown or hidden) for as long as the player rides that car.

Direction: measure the floor labels once, outside the frame callback (at build, or on the Floors attribute's change
in its own thread under `pcall`), and have the frame step read cached widths only.

**L2. Dragging off the house prompt's pill can leave the prompt held.** Not reproduced: needs a Play check.
`studio/player/client/HousePrompts.client.luau:263-281`:
```
scope:add(button.InputBegan:Connect(function(input: InputObject)
	if PRESS[input.UserInputType] == true and prompt.ClickablePrompt and not held then
		held = true
		prompt:InputHoldBegin()
...
scope:add(button.InputEnded:Connect(function(input: InputObject)
	if PRESS[input.UserInputType] == true then
		release()
```
The hold ends only on the button's own `InputEnded`. The shared slider (`HudInputs.luau:272-330`) listens on
`UserInputService.InputEnded` for its release, because a pointer can be released off the control.
Scenario: a player on touch starts holding TABLE FOR N or a seat prompt (HoldDuration > 0), then slides their finger
off the pill to cancel. If the button gets no `InputEnded`, the prompt stays held: it completes and triggers anyway,
and `held` stays true, so later taps are ignored until the prompt hides.
Direction: end the hold from `UserInputService.InputEnded` for the input that began it, as `HudInputs.drag` does.

**L3. The GLOWSTICKS switch can show ON while the server leaves the sticks off.**
`DanceHud.client.luau:237-241` relies on the server's attribute to correct the switch:
```
-- the glowsticks switch asks the server; the switch flips at once (HudInputs) and refresh sets it back to the
-- server's attribute whenever the two differ
onSticks = function(on: boolean)
	c.remotes.sticks:FireServer(on)
```
The server ignores some requests without touching the attribute. `studio/player/Emotes.server.luau:260-263`:
```
if on and (who == nil or who.Health <= 0) then
	warnOnce("a Sticks toggle on from a player with no living character is ignored")
	return
```
`SticksAttribute` doesn't change, so `refresh` (`DanceHudLook.luau:195-198`) isn't triggered.
Scenario: a player taps GLOWSTICKS on while dead or respawning. The switch reads ON with no sticks in hand until some
unrelated refresh.
Direction: put the switch back to the attribute's value when the server doesn't apply the change (a short refresh
after the request, or a reply from the server).

**L4. The lift call prompts are found anew every frame.**
`LiftPrompts.luau:22-29` runs `part:GetDescendants()` for every call panel on every RenderStepped. That allocates a
table per panel per frame, which breaks the rule "allocate nothing per frame in hot loops" and "events over polling".
The header (:4-6) gives a reason: a panel that streams in again is a fresh copy. A CollectionService tag watch on the
panel (already tagged `CallTag`) covers that case without polling.
Direction: collect each panel's prompts when its tag arrives, and set Enabled only when the aboard state changes.

**L5. The DESK panel polls for the walk-away.**
`DeskPanel.client.luau:249-260` runs `while opening == mine do task.wait(P.Tick) ... end` while the panel is open. The
loop is bounded and documented, but it breaks "events over polling".
Direction: close on the DESK prompt's `PromptHidden` (it hides past its reach), or keep the loop and record the
exception in the header.

**L6. LiftDisplays keeps fade state in a weak-keyed Instance table.**
`LiftDisplays.luau:145-146`:
```
local function weakKeys(map: { [BasePart]: Board })
	setmetatable(map, { __mode = WEAK_KEYS })
```
Each record holds the display's fade state, `on` and `t0` (:222-226). When the plate's userdata proxy is collected,
the record is rebuilt with `on = nil`, so `t0 = -math.huge` and that display snaps to its colour instead of fading.
The repo's own note on this hazard is in `SeatClient.client.luau:30-31`. The DIRECTOR-HANDOFF already lists it as
leftover scope ("the leftover weak-keyed tables (LiftDisplays, ClubShake, DjGear)").
The effect is cosmetic. The ClubShake, DjGear and StickColor weak tables are caches whose loss only reloads a track
or recomputes a mix, so they're not findings.
Direction: a strong table cleared on the plate's removal.

**L7. Rule breaks in older files the HUD pass touched only through the prompt look.**
- `studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau`:
  - It is the only file in scope without `--!strict`.
  - `:: any` at :42-43: `(Enum.KeyCode :: any)[a.key]`.
  - Literal names at :26, :50-51 (`"HumanoidRootPart"`, `"Humanoid"`) and the state literal `"Toast"` at :45 and :85.
    The latter duplicates the `Kit.Celeb.Prompts.order` key.
  - Truthiness tests at :27, :52 and :74.
- `studio/npc/client/SeatClient.client.luau`:
  - literal `"Humanoid"` (:74), `"ProximityPrompt"` (:35) and `"SeatPart"` (:75);
  - truthiness tests at :24, :70 and :85.
- `studio/npc/client/HouseClient.client.luau:18`: `part: any, text: any` where the rule asks for `unknown`.

Direction: migrate when a task next touches these files (rules.md "Code quality").

## Spec and doc notes (marked separately)

**S1. SHAKE readout: brief 36 answer 16 is stale; the code follows the later decision.**
- Answer 16 says SHAKE "reads like speed's ("0.8X") with tick labels 0X, 1X, 2X".
- The code shows a whole percent with no rail labels: `DanceHudView.luau:292-299`, `DanceHudRules.percentText`
  (commit 227d60ff "SHAKE in percent").
- That change was in the look-round defect list the user chose to fix (DIRECTOR-HANDOFF: "SHAKE as "1X" (spec %)")
  and matches spec 05 ("SHAKE slider: 40%").
- The brief's answer and the DanceHud header line 20 ("ShakeSliderMin..ShakeSliderMax ...") still describe the old
  form, and DECISIONS has no row for it.

Direction: record the percent decision and update answer 16's text.

**S2. The star prompts' spacing comes from Roblox's default prompt, not the house pill.**
`studio/build/Kit.luau:12687-12691`:
```
-- ... a default prompt's height and a RowGap. 72 px is Roblox's default prompt
-- frame's height, which no Kit value carries (the prompts keep the default look, DECISIONS 5q-b4-2)
Stack = 72 + Kit.Display.RowGap,
```
Brief 36 answer 15 draws every prompt as the house pill. With a sub-line (the star's name), the pill is
RowGap + max(KeyCapSize, ChipTextSize + Unit + LabelTextSize) + RowGap = 8 + 30 + 8 = 46 px at HUD scale 1
(`HousePromptRules.size`). The comment is out of date, and the four star prompts (WAVE, PHOTO, AUTOGRAPH, TOAST) stand
in a loose column whose gaps change with the screen. The pitch is a fixed 80 px while the pills scale:
- at MinScale 0.7: about 48 px between pills;
- at scale 1: about 34 px;
- at MaxScale 1.4: about 15 px.

The intent in the comment is RowGap between them. The fix that answered the overlap of the DESK and TABLE FOR pills
(`PartyLayout.promptRise`, scaled at the HUD scale) is the model.
Direction: derive the pitch from the house pill's height at the HUD scale, and update the comment.

**S3. A stale photo-mode comment points at this scope.**
`PhotoCamera.client.luau:12` says the LocalPlayer's photo attribute "the dance HUD reads to leave its ScreenGui
alone". Nothing in `studio/club/client` (or lifts, or npc) reads a photo attribute (grep `-i photo`: no hits). The
DANCE HUD is simply hidden with every other ScreenGui. The comment is in the player reviewer's scope; noted here
because it names the DANCE HUD.

## Checked and found sound

- **Refresh without rebuilds.**
  - DanceHudLook.refresh re-places cells and sets chip states in place.
  - DeskPanel.render updates text and state on fixed rows.
  - LiftHud updates its floor chips' states in place.
  - PartyHud builds its card only on open.

  So no button loses hover or clicks to a rebuild in this scope.
- **Connection lifetimes.**
  - DanceHud holds its connections in one list, disconnected on the GUI's Destroying.
  - DeskPanel, PartyHud, HousePrompts and HeldCards use Scope.
  - LiftHud's door discs use `world.own`.
- **The house prompt look.**
  - It adopts prompts on DescendantAdded and at start.
  - It skips Custom and PromptOff prompts.
  - It handles a hide during the measuring yield (`drawn[prompt] ~= clean`).
  - It follows ActionText, ObjectText and PromptOff.
  - It gives an undrawable prompt back to Roblox with one warning.
- **The DANCE HUD's own JOIN prompt.** It is hidden on the owner's client whichever of the two DescendantAdded
  handlers (HousePrompts' or DanceHudDance's) runs first.
- **DESK and TABLE FOR N pills.** The DESK pill (no sub-line) is 44 px; `promptRise` gives 56 px at the same scale
  (`HudLayout.scale` and `SettingsRules.scale` are the same formula), so the two stand RowGap apart outside their rings.
- **Spec 13.**
  - PRIVATE ROOMS is 420 px (105 Units).
  - The rows' words match the spec HTML: FREE, BOOKED, BOOKED | YOU, BOOK, RELEASE.
  - The unavailable BOOK is at 0.6 transparency (40% visible, the user's look-round answer).
  - JOIN is lit and NOT NOW uses the cancel fill (answer 9).
  - Names show in capitals through `HudText` (answer 26).
- **Spec 14.** The lift panel is 232 px with 188 px of content, the title at TitleTextSize, LOADING at ControlTextSize,
  floor chips highest first, and door discs at ButtonSize.
- **Display.server.** It publishes Kit.Display and Kit.Loading as attributes before parenting. No issues.
- **CelebHeld's weak `cards` table** (`CelebHeld.luau:23`) is not a loss risk. While a card is held, the `check`
  closure that its two attribute connections hold (:55-62) keeps `character` strongly reachable. Dropped as a
  finding.
- **CelebPrompts' weak `made` table.** The runtime holds `s.model` strongly in its visit state while a star visits.
  Dropped as a finding.

## What I verified myself

- **Offline suites.** `python3 studio/gates/run_suites.py --only dancehud --only lifts/tests/hud --only deskrows --only
  partylayout --only house_prompts` gave:
  - `club/tests/dancehud.luau`: 29 passed, 0 failed
  - `lifts/tests/hud.luau`: 24 passed, 0 failed
  - `npc/tests/deskrows.luau`: 5 passed, 0 failed
  - `npc/tests/partylayout.luau`: 19 passed, 0 failed
  - `player/tests/house_prompts.luau`: 17 passed, 0 failed
  - `DONE 5 passed, 0 failed`
- **Code-quality gate**, check mode (`python3 studio/gates/tests/code_quality_test.py`):
  - `641 files in scope`
  - `totals: 545 of 641 files strict, 318 literal accesses, 91 analyze diagnostics, 0 too-complex files, 2 selene
    errors, 160 selene warnings, 3397 stylua hunks, 242 any casts`
  - `ALL PASS`
- **Strictness in scope.** Every file in scope starts with `--!strict` except `CelebPrompts.luau`, and no client file
  in scope has a `:: any`.
- **Pill sizes** from the Kit.Display values: Unit 4, RowGap 8, KeyCapSize 28, ChipTextSize 14, LabelTextSize 12.

## What I couldn't check, and why

No Play runs or Studio reads (read-only offline review), so these are unconfirmed:
- whether the DANCE panel's CanvasGroup delays hover or eats clicks (M2);
- whether a pointer released off the house pill gets the button's `InputEnded` (L2);
- whether `ProximityPromptService.Enabled = false` fires `PromptHidden` for drawn house pills in photo mode (I assumed
  it does);
- whether the house look redraws a shown prompt when the player switches between keyboard and gamepad (it depends on
  ProximityPromptService re-firing PromptShown with the new input type);
- the gamepad path through the DANCE sliders. `HudInputs.drag` takes mouse and touch only (`HudInputs.luau:265-267`);
  that's the shared component's owner's scope, noted without a rank.
