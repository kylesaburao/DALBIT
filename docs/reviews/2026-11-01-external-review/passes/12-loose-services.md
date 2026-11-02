# Pass 12: Loose service scripts and shared helpers

Reviewed by scope(s): 9b.
Findings: Low 4, Nit 1 (total 5).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F12-01 | Low | Error handling and observability | Confirmed | Scope.clean stops at the first item that throws, and every older item is lost for good |
| F12-02 | Low | Design | Confirmed | StoreRetry and PathFind are unused and Limiter has one caller, though their headers name their users; hand-written copies remain and one has drifted |
| F12-03 | Low | Design | Confirmed | The HUD-scale rule exists five times, and two unrelated modules are both named HudLayout |
| F12-04 | Low | Design | Confirmed | DoorWords walks the whole Workspace at every server start to patch a prompt word the build hard-codes |
| F12-05 | Nit | Brittleness | Confirmed | The header says the Palette is frozen, but the module returns a mutable table |

## Findings

### F12-01  Scope.clean stops at the first item that throws, and every older item is lost for good
- Severity: Low (reviewer said Medium; changed after verification)
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/services/ReplicatedStorage/DalbitShared/Scope.luau:64-70 (release 36-62); the code-identical copy studio/services/ReplicatedStorage/DalbitFood/Scope.luau:60-66 (scope 2a); untested in DalbitShared/tests/scope.luau
- Scenario: a lifetime's scope holds connections, Instances and cleanup functions (NPC HUDs, the celeb card clients, the STAFF panel, the food client's sessions). If any one release throws, the `for` loop stops. Examples: a cleanup closure indexing a destroyed object, `task.cancel` on the running thread (PanelUi's `spawn` adds exactly that), a nested `subscope` clean that throws. `clean()` has already swapped `self.items` for an empty table, so every older item is never disconnected or destroyed, even by a second `clean()`. The error also skips whatever the caller does after `clean()`, for example the rest of a PlayerRemoving or character-removed handler. Each such event leaks the remaining connections and Instances. A thread item only gets a warn ("can't be released"), which is why callers wrap `task.cancel` in closures.
- Evidence: `DalbitShared/Scope.luau:64-68`
  ```
  function Scope.clean(self: Scope)
  	local items = self.items
  	self.items = {}
  	for i = #items, 1, -1 do
  		release(items[i])
  ```
- Fix direction: release each item in its own `pcall`, warn with the error, and carry on, so every item is released once. Accept `thread` items directly (`task.cancel`, guarded against cancelling the running thread). Make DalbitFood/Scope forward to the shared module. Add tests for a throwing item and for an add during clean.
- Related: docs/reviews/2026-11-01-staff-panel.md finding 8 (late adds to a cleaned scope); handoff for DalbitFood/Scope.luau
- Verification: CONFIRMED (mechanism) by an independent re-read. Severity lowered: hardening; no item that throws today was shown. Citation corrected: in DalbitShared/Scope.luau clean is at 64-70 and release at 36-62; the DalbitFood copy has the same code but different header comments, so it is not byte-identical.

### F12-02  StoreRetry and PathFind are unused and Limiter has one caller, though their headers name their users; hand-written copies remain and one has drifted
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/services/ReplicatedStorage/DalbitShared/StoreRetry.luau:2-5,18; PathFind.luau:2-4,14; Limiter.luau:15. Hand-written copies: studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:496-501; studio/player/Settings.server.luau:126-131 (GetAsync retry loops); dotted-path walkers at Profile.server.luau:625, DalbitProfile/ProfileFlairClient.client.luau:13, npc/LifeGeo.luau:51, npc/SeatGroups.luau:305, npc/SeatPrompts.server.luau:92, player/Updraft.server.luau:95; food's limiter at DalbitFood/Interact.luau:196-197
- Scenario: a grep for `StoreRetry` and `PathFind` finds only their own tests. `Limiter` is used only by Lifts.luau:247. The headers say otherwise:
  - StoreRetry: "Shared: the server's DataStore users (settings, profile)".
  - PathFind: "the lifts, the seat groups, the seat prompts, the NPCs' geometry and the profile".
  - Limiter: "Shared: every system's remote handlers".
  Meanwhile the profile and the settings each keep their own copy of the same retry loop, six runtime modules walk dotted paths by hand, and food still uses `Interact.limiter`. That copy has drifted: it keys Players in a weak table, the bug class b6.md says the shared Limiter dropped on purpose ("Limiter has no weak keys, callers `forget` on leave"). A maintainer trusting these headers would think the rate-limit and DataStore rules have one home. If StoreRetry is adopted as written, it retries at a fixed gap with no backoff and never checks the DataStore request budget.
- Evidence: `DalbitShared/StoreRetry.luau:18` and `Profile.server.luau:496-497`
  ```
  -- Shared: the server's DataStore users (settings, profile). Owner: b6. Offline test: tests/storeretry.luau.
  		for try = 1, K.LoadTries do
  			ok, raw = pcall(store.GetAsync, store, keyOf(player))
  ```
- Fix direction: move the hand-written copies onto the shared helpers, food's limiter first (with `forget` on PlayerRemoving). Until then, rewrite the "Shared:" lines to name the real users. Add budget-aware backoff to StoreRetry before the profile adopts it.
- Related: handoff for Interact.luau:197; b1.md next step 2 ("Fold in DalbitShared PathFind"); architecture-proposal step 6 (ProfileStore on StoreRetry)
- Triage: The weak-keyed Interact.limiter drift is F2-22's defect (its owning file) and is counted there; this finding keeps StoreRetry and PathFind being unused and the stale 'Shared:' headers.

### F12-03  The HUD-scale rule exists five times, and two unrelated modules are both named HudLayout
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/services/ReplicatedStorage/DalbitShared/HudLayout.luau:37-40 and header 23-24; studio/player/client/SettingsRules.luau:265-267; studio/lifts/client/LiftHudLayout.luau:107-109; studio/club/client/DanceHudLayout.luau:113-115; studio/sky/client/Banner.client.luau:73-74 (inline); name clash with studio/player/client/HudLayout.luau
- Scenario: the peer report is confirmed. `DalbitShared/HudLayout.scale` is the same `clamp(viewH / ReferenceHeight, MinScale, MaxScale)` as SettingsRules.scale (used by PlaceCard and AwayTimer), LiftHudLayout.scale, DanceHudLayout.scale and Banner's inline copy. They already differ in API: the shared one takes a nil height, the others make each caller supply the fallback. The header lists eight users (place card, menu, MOON panel, dance HUD, lift HUD and others), but only PartyHud, PartyLook, DeskPanel and the sky's PanelUi require it; the menu requires the *other* HudLayout (`MenuParts.luau:28`). A change to the scale rule has to be made in five places. A names-table entry `HudLayout` means a different module in SkyNames.Other than in PlayerNames.
- Evidence: `DalbitShared/HudLayout.luau:37-39` and `SettingsRules.luau:265-266`
  ```
  function HudLayout.scale(viewH: number?, d: Display): number
  	local h = if viewH ~= nil then viewH else d.ReferenceHeight
  	return math.clamp(h / d.ReferenceHeight, d.MinScale, d.MaxScale)
  function SettingsRules.scale(viewH: number, p: Sizes): number
  	return math.clamp(viewH / p.ReferenceHeight, p.MinScale, p.MaxScale)
  ```
- Fix direction: keep one scale function (the shared one), have the others forward to it, and rename one of the two HudLayout modules (for example DalbitShared's to HudKit) so a name means one module. Correct the header's user list.
- Related: none
- Also reported separately by scope 6a (as its own Low finding) "The HUD scale formula still has two homes, in two different modules both named HudLayout's neighbours" — merged here as the same defect (the same HUD-scale formula duplicated and the same two-HudLayout name clash; F12-03 lists all five homes). Its sites: studio/player/client/SettingsRules.luau:264-267; studio/services/ReplicatedStorage/DalbitShared/HudLayout.luau:36-39 (scope 12). Name clash: studio/player/client/HudLayout.luau vs DalbitShared/HudLayout.luau.

### F12-04  DoorWords walks the whole Workspace at every server start to patch a prompt word the build hard-codes
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DoorWords.server.luau:20-30; root cause studio/build/Build/Walls.luau:222 (scope 13a)
- Scenario: Walls.swing builds every swing door's prompt with the literal `"Open"` instead of `Kit.SwingDoors.ActionText` ("OPEN"). To avoid a rebuild, DoorWords calls `workspace:GetDescendants()` at every server start (an array of 200k+ instances at this place's part count) and rewrites ActionText. So one property has two writers that disagree, and the fix holds only for doors present in the Workspace at run start. The header says the live doors therefore "need no rebuild", so the workaround never retires.
- Evidence: `DoorWords.server.luau:20-26`
  ```
  for _, d in workspace:GetDescendants() do
  	local door = d.Parent
  	if d:IsA(CLASS.Script) and d.Name == swing.ScriptName and door ~= nil then
  		for _, p in door:GetDescendants() do
  			if p:IsA(CLASS.Prompt) then
  ```
- Fix direction: make Walls.swing read `Kit.SwingDoors.ActionText`, then retire DoorWords at the next Building rebuild (P9: disable it in a meta.json). Meanwhile, find doors through a CollectionService tag instead of a full Workspace sweep.
- Related: handoff Walls.luau:222

### F12-05  The header says the Palette is frozen, but the module returns a mutable table
- Severity: Nit
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau:3, 94
- Scenario: Kit.Palette is a frozen value set (the user's rule), and every Kit reader on a client or the server shares this one table. Nothing stops a module from writing `Kit.Palette.X[2] = ...` at runtime and changing every other reader's colours. Today nothing writes to it (checked). The two "KitPalettes" are not a drift risk: studio/build/KitPalette.luau holds no values and forwards to this one.
- Evidence: `KitPalette.luau:3` and `:94`
  ```
  -- { material, colour, Transparency?, Reflectance? }. The Palette is frozen (the user): values change only with the
  return Palette
  ```
- Fix direction: `table.freeze` each swatch and the table (check first that no Edit-time constructor mutates it).
- Related: none

## Coverage

### Scope 9b

_Scope 9b also contributes to another pass; its coverage list covers both._


##### Pass 9 (sky visuals, client)

| File | Lines | Read | Notes |
|---|---|---|---|
| studio/sky/client/SkyCycle.client.luau | 476 | full | F9-16, F9-08, F9-20, F9-11 |
| studio/sky/client/DayNight.client.luau | 173 | full | F9-09 |
| studio/sky/client/Weather.client.luau | 205 | full | F9-11 (tint untested), F9-22 |
| studio/sky/client/CityLights.client.luau | 213 | full | F9-09, F9-11, F9-12 |
| studio/sky/client/CityScreens.client.luau | 258 | full | F9-17 |
| studio/sky/client/Drones.client.luau | 208 | full | F9-10 |
| studio/sky/client/Lightning.client.luau | 121 | full | REDUCE MOTION conforms to brief 34 item 8; handoff (flash latency, server) |
| studio/sky/client/StreetRain.client.luau | 108 | full | no finding |
| studio/sky/client/DroneShow.luau | 331 | full | no finding |
| studio/sky/client/DroneConfig.luau | 249 | skimmed | data (glyph stroke tables skimmed); header, counts, swarms, timings read |
| studio/sky/client/DroneFlight.luau | 189 | full | no finding |
| studio/sky/client/SkyProps.luau | 213 | full | accessor table; no finding |
| studio/sky/client/SkyClock.luau | 147 | full | client/server clock agreement checked (conforms) |
| studio/sky/client/StormPlan.luau | 143 | full | no finding |
| studio/sky/client/NightCount.luau | 132 | full | no finding |
| studio/sky/client/ScreenContent.luau | 129 | full | no finding |
| studio/sky/client/Interior.luau | 97 | full | no finding (per-frame use in SkyCycle is F9-08) |
| studio/sky/client/WeatherConfig.luau | 83 | full | data + header; checked every Shift/Toward prop is a key prop |
| studio/sky/client/ScreenConfig.luau | 72 | full | data |
| studio/sky/client/RainParts.luau | 66 | full | no finding |
| studio/sky/client/DawnMist.luau | 64 | full | DECISIONS 5d-37 conforms |
| studio/sky/client/RainFade.luau | 36 | full | no finding |
| studio/sky/client/RainLevel.luau | 29 | full | no finding |
| studio/sky/client/SkyLit.luau | 25 | full | F9-11 (no test) |
| studio/sky/client/Outdoors.luau | 21 | full | used by F9-16 |
| studio/sky/client/StreetSharedNames.luau | 20 | full | no finding |

##### Pass 12 (loose service scripts, display, DalbitShared helpers)

| File | Lines | Read | Notes |
|---|---|---|---|
| studio/services/ServerScriptService/DoorWords.server.luau | 30 | full | F12-04 |
| studio/display/Display.server.luau (+ Display.meta.json) | 42 | full | header "RunContext Legacy" matches meta.json (conforms) |
| studio/services/ReplicatedStorage/DalbitShared/HudLayout.luau | 88 | full | F12-03 |
| studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau | 94 | skimmed | swatch data skimmed; header and return read; F12-05 |
| studio/services/ReplicatedStorage/DalbitShared/Limiter.luau | 57 | full | F12-02 |
| studio/services/ReplicatedStorage/DalbitShared/PathFind.luau | 43 | full | F12-02 |
| studio/services/ReplicatedStorage/DalbitShared/SayOnce.luau | 29 | full | bounded in current use (inventory) |
| studio/services/ReplicatedStorage/DalbitShared/Scope.luau | 76 | full | F12-01 |
| studio/services/ReplicatedStorage/DalbitShared/StoreRetry.luau | 51 | full | F12-02 |
| DalbitShared/tests/{hudlayout,limiter,pathfind,sayonce,scope,storeretry}.luau | 494 | full (names) / scope + hudlayout bodies read | F12-01 (no error-path test) |
| Empty service folders | - | checked | Lighting, ServerStorage, SoundService, StarterGui, StarterPack, Teams, TextChatService hold only `.gitkeep`; StarterPlayer holds StarterCharacterScripts/.gitkeep and StarterPlayerScripts/.gitkeep only. default.project.json maps each with `$ignoreUnknownInstances: true` |

##### Other files read for context
- studio/sky/client/SkyNames.luau, SkyRead.luau (full); studio/sky/Sky.server.luau lines 1-520 (header, publish, clock, showers, parenting); SkyDrones.luau, SkyStorm.luau (full); SkyValues.cycle; tests name lists for sky/tests/*.luau.
- studio/build/Kit.luau: Atmosphere (1026-1420), Display (185-237), SwingDoors (9767), dayNight (8596), ReduceMotion aliases (8231); studio/build/KitPalette.luau; studio/build/Build/Walls.luau 205-240; studio/build/Build/DoorSwing.server.luau 1-140.
- studio/context/ContextPlan.luau CITY (686-716); Context.luau build/skyline (1937-2047) and lit part names; Build5o.luau roots.
- studio/player/client/HudText.luau width (369-394); player/client/HudLayout.luau header; SettingsRules.scale; LiftHudLayout.scale; DanceHudLayout.scale; DalbitFood/Interact.luau limiter (196-220); DalbitFood/Scope.luau (diffed); Settings.server 120-132; Profile.server 490-505; LifeGeo, Updraft path walkers; PanelUi spawn/subscope; Lifts.luau Limiter use.
- default.project.json (service mappings), meta.json RunContext survey.

##### Known items and spec read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b5.md and b6.md (all), docs/reviews/2026-11-01-staff-panel.md (all).
- docs/ops/rules.md (Values have one home, Code quality, Architecture patterns); CLAUDE.md For everyone + Architecture map.
- README (studio/Workspace.README.lua) §9 LIGHT 1360-1504, §13 MOTION 2030-2170, §16 SKYLINE 3722-3832, Streaming 4640-4660.
- docs/prompts/34-area-features.md, docs/detail-notes/b5-features-design.md (items 1-19); DECISIONS 5d-22, 5d-24, 5d-28, 5d-37.
