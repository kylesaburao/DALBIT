# Brief 61 state and screen-space audit (item 174)

Reviewer, read-only, on main at `c9805fd95`. Scope: brief 61's player code (the DJ, its line and handovers, shifts and
tool jobs, the turn-end and call-up cards, the MOON panel, and every HUD element's placement). Per the user's
correction, each flow is judged by the one general rule it lacks, not by a list of cases.

## Verdict

Not a pass. Three High findings, five Medium, one Low. The code already has three good examples to copy:
`MixLineRules` (the line as pure events), `MoonPaneRules` (a typed `Phase` union with `press`, `answer`, `tick` and
`wake`), and `LineHooks.stopped` (one "the job left the hand" event for every path). The problems sit around these
modules. The same fact is kept in several places, two paths report the same event differently, and every HUD element
has its own rule about which specific others it avoids.

## What I verified myself

- **Leave order changes pay** (finding 1). I copied the `mix_line.luau` rig into a scratch clone of `studio/` and ran a
  3-song turn with a player waiting, then made the DJ leave in each of the two orders the scripts can run in:
  `mix-first: unseat:1:ChipWord:Completed` and `work-first: (no unseat from the line)`.
- **DJ panel under the touch controls on phones** (finding 2). In the same scratch clone I ran `MixPanelLayout.compute`
  (touch, open, each tab) and compared it with the sprint disc's rect as `Sprint.client.luau:216-225` computes it, and
  with the jump button's fallback rule (`EdgeSlot.jumpRule`, Kit's SprintJump values; I did not use a measured button).
  Both GUIs use the whole screen as their origin (`MixPanel.client.luau:94` IgnoreGuiInset true; `Sprint.client.luau:162`
  ScreenInsets None). At 844x390, `DeckB.Play` (691,320,96,44) overlaps the sprint disc (690,313,45,45) and the jump
  button (749,300,70,70) on all three tabs. `DeckA/DeckB.TempoFader` and `ChannelB.Headphone` also overlap the jump
  button. At 667x375 the `Crossfader` overlaps the sprint disc too.
- Existing suites, all green, which shows these overlaps are missing tests rather than failing ones: `mix_line` 38
  pass, `mix_line_rules` 28, `mix_panel_layout` 36, `topstack` 12, `left_stack` 13, `edge` 27, `moon_pane` 31,
  `deckseats` 15. Each was run with the invocation in its own header.
- Grep evidence for (B): which client calls a shared hide rule, and which layout tests mention which foreign elements
  (table below).

Nothing was written under the repo except this file. The scratch clone is under the session scratchpad.

## Findings

### 1. High: three paths end a DJ's seat, and the shift's pay depends on which runs first

- `WorkRequests.luau:163-164`: Work's `PlayerRemoving` calls `ctx.shifts.clockOut(player, nil)`. That fires ClockOut
  with no reason, so it is a plain clock-out (`WorkShifts.luau:141-150`). It then runs `Decks.stop`, then
  `DeckHooks.stopped`, then `MixLine.stopped`.
- `MixLine.luau:251-259`: `stopped` clears `ctx.seated[id]` and then calls `leaveDecks`.
- `MixLineApply.luau:106-108`: `unseat` returns early when `not ctx.seated[id]`. So the Completed outcome that
  `MixLineTurn.leaveDecks` computes (`counted >= Songs`) never reaches the shift book.
- `Mix.server.luau:382-383`: Mix's own `PlayerRemoving` calls `playerLeft`. When it runs first, the same turn unseats
  `Completed`, which pays SHIFT and saves the Dj shift.
- Failure: a DJ who finishes 3 songs and quits is paid SHIFT or not depending on which script's connection Roblox
  fires first. The B2B host's "no card when gone" rule (item 169.4, `MixLineRules.luau:99-103`) also depends on that
  order: through `stopped` the `HostLeft` event carries no `gone`, so the gone host is handed a card.
- The re-entrancy flag `ctx.ending` (`MixLineApply.luau:111-113`, read at `MixLine.luau:252`) exists only because the
  two systems call back into each other.
- **Missing rule:** one "seat ended (why)" input that every path feeds: the player left, the shift ended elsewhere, idle,
  staff removal, out of the area. The line alone decides the outcome, and Work's clock-out on leaving defers to it.

### 2. High: the touch controls are not part of any layout, so the open DJ panel's controls sit under them on phones

- Reproduced above. The sprint disc places itself next to the jump button (`Sprint.client.luau:198-226`), and its
  `visible()` (`:230-244`) reads only the input type and photo mode. It is the one disc that never calls
  `EdgeSlot.shows`, so it ignores the rail cover the DJ panel sets (`MixPanel.client.luau:550-553`). Compare
  `EmoteWheel.client.luau:398`, `MoonPanel.luau:526`, `PhotoCamera.client.luau:510`, `Settings.client.luau:311` and
  `DanceHudView.luau:435`.
- `MixPanelFit.luau` (all of it) reserves the rail and the safe insets. It knows nothing of the jump button, the
  sprint disc or the thumbstick.
- Nothing publishes the thumbstick's box. `TipsyIndicator.client.luau:15-18` measures it privately for itself.
- Failure: on a phone the DJ taps PLAY B and hits the sprint toggle or the jump button instead. This is the reported
  Play bug, and it is still on main.
- **Missing rule:** the touch controls (jump, sprint, thumbstick) are regions in the same screen-space owner as the
  panels, so a panel lays out around them or they yield.

### 3. High: every HUD element carries its own rule about which other elements it avoids

Each rule names one or two specific others, so every new pair is a new special case. That is how the five Play bugs
arose.

| Element | How it decides now | Where |
|---|---|---|
| Top stack (ON SHIFT, goals, work line) | hides only when the open panel is DECKS, or when MOON holds it | `TopStackRules.luau:99-101`, `TopStack.luau:193` |
| FIRST NIGHT pill | treats DECKS as "no panel", centres beside any other | `GoalsHud.client.luau:116` |
| Left cards (DJ line, turn-end) | hide when their box overlaps the open panel's box | `LeftStackRules.luau:204`, `MixLineHudView.luau:403` |
| Hotbar | hides under DECKS only, moves clear of every other panel with its own solver | `Hotbar.client.luau:316`, `HotbarRules.luau:36-43` |
| Right rail discs | hide only when a panel sets the cover attribute, and only the DJ panel sets it | `EdgeSlot.luau:278`, `MixPanel.client.luau:550-553` |
| Sprint disc | places itself beside the jump button and never hides for a panel | `Sprint.client.luau:225, 230-244` |
| Staff banner | turns off only for MOON | `Banner.client.luau:91` |
| MOON toast | holds back while the banner shows; moves when MOON is open | `MoonToast.luau` header, `MoonRules.push` (`:528`) |
| Tipsy indicator | bottom-left corner; measures the thumbstick itself | `TipsyIndicator.client.luau:13-18` |
| Lift HUD | a fixed side from Kit; consults nothing | `LiftHud.luau:3-4` |
| DJ panel | rail and safe insets only | `MixPanelFit.luau:29-54` |

The overlap pairs no offline test covers across the size matrix. This comes from grepping
`mix_panel_layout`, `mix_panel_fit`, `topstack`, `left_stack`, `edge`, `hotbar_rules` and `moon_layout` for each
element's name:

- the thumbstick against anything (no test mentions it);
- the sprint disc or jump button against any panel (only `edge.luau` mentions them, and only against the rail);
- the hotbar against the left cards, the top stack or the touch controls (only `hotbar_rules` mentions it, and only
  against panels);
- the tipsy indicator, the lift HUD and the staff banner against anything (no test mentions them);
- the MENU, MOON, settings, DANCE, STAFF and DESK panels against the top stack (`topstack` tests only the DECKS hide
  rule);
- item 173's action section and the moved shift pill against the thumbstick and the tipsy indicator, which already
  owns the bottom-left corner above the thumbstick on touch.

**Missing rule:** a single owner takes every element's claim and returns each visible element's rect, or hides it.
An open panel occludes the space it covers, and lower-priority elements in that space yield. One offline test then
checks every pair across the size matrix.

### 4. Medium: placing a player is a one-shot step that frees the character only from a seat

- `MixLineStand.luau:27-37` frees a Seat (it destroys the weld and sets `Sit = false`, then pivots in the same call).
  `:47-57` refuses, with a warning, a character that is dead or riding a lift.
- `MixLineApply.luau:195` places the player once, at the take. Nothing in DalbitMix listens to `CharacterAdded`
  (grep). A refused or undone placement leaves the turn running with the DJ off the spot. The AFK stamp
  (`MixLine.luau:152-171`) then never marks them busy.
- Four character movers each have their own holder checks: `MixLineStand`, `LiftBodies.stand` (`LiftBodies.luau:127`),
  `Updraft.server.luau:158`, and `Emotes.server.luau:228` and `:278` (which refuses seated players).
- The reported "unseated but not moved" bug is this step being too narrow. I could not confirm its exact cause offline:
  it may be the same-call unseat-then-pivot on a client-owned character.
- **Missing rule:** one shared "place the player at a slot" step that frees the character from whatever holds it
  (a seat, a lift ride, a paired dance) and is applied again whenever the slot or the character changes.

### 5. Medium: "left the area" exists only for players waiting in the line

- `MixLinePresence.luau:33-47` drops only a waiting entry after `OutOfHallSeconds`. A called-up player, the DJ, the B2B
  guest and the incoming DJ have no presence rule (`line.hall` is read only in `MixLineB2b.luau:36` and
  `MixLineQueue.luau:75,115`).
- The DJ's only exit is the idle clock-out, and `WorkRules.moved` (`WorkRules.luau:231-239`) restarts that clock on any
  movement. A DJ who walks off to the restaurant keeps the decks, and the panel, until the turn cap or two house fills
  (`MixConfig.luau:246-250`).
- The client says presence is unpublished (`MixLineHud.client.luau:13`, and its warning at `:148`), yet
  `Mix.server.luau:373-380` already publishes `Kit.DjLine.MusicAreaAttribute`. So the vote card shows everywhere.
- **Missing rule:** one "in or out of the music area" event that every line state handles, from the attribute already
  published.

### 6. Medium: the decks' locks are flags that copy the turn's phase

- `MixDecksTypes.luau:76, 91-92` (`locked`, `nextDj`, `capLocked`) are set and cleared by imperative calls spread
  through `MixLineApply.luau` (`:190-192`, `:200-208`, `:223-236`, `:255-261`, `:288-302`, `:366-371`).
- Each handover outcome must remember to relock or unlock. `onIncomingLeft` relocks only `if turn.handover`
  (`:299-301`), and `keepPair` repeats the same check (`:258`).
- **Missing rule:** the locks and owners are a function of the line's state (`turn`, `incoming`, `handover`, the cap),
  computed in one place and applied as a whole.

### 7. Medium: a DJ's seat is recorded in four places

- The Work book (`WorkShifts.luau`, `state.book.shifts`).
- MixLine's `seated`, `earns`, `rear` and `ending` (`MixLine.luau:67-84`).
- Decks' `on` (`Decks.luau:127`).
- DeckHooks' hall `claim` (`DeckHooks.luau:103`).
- Finding 1 is one result of these disagreeing. **Missing rule:** the line's state is the single source for who is
  seated, at which slot and earning what. The others read it, or are told once.

### 8. Medium: the DJ panel's client state is six booleans

- `MixPanel.client.luau:105-118` holds `open`, `moreOpen`, `listDeck`, `pickerOpen`, `selectFirst`, `ticking` and
  `discShown`. They are cleared by hand at `:197-232`, `:450-463` and `:531`.
- `:216-218` opens a LOAD list without closing MORE, so `listDeck` and `moreOpen` can both be set.
- **Missing rule:** one panel state, Closed or Open with a tab and one overlay (none, MORE, a deck's LOAD list, the
  guest picker). `MixPanelEdge` already owns open and closed and is the natural place to extend.

### 9. Low: item 173 is not built yet and would add one more self-placed corner

- `TopStackRules.luau:3-4, 49-50` still puts Shift in the top-centre column (only the brief changed in `208b5afb1`).
- The new action section and the bottom-left shift pill would sit where the tipsy indicator already places itself
  (finding 3).
- **Direction:** build them as the first claims on the shared owner instead of as new TopStack columns.

## (A) Player flows

| Flow | Where its state lives today | General rule missing or too narrow | States it needs |
|---|---|---|---|
| DJ seat (take, B2B, handover, leave) | `MixLineRules` (good) plus `ctx.seated/earns/rear/ending` (`MixLine.luau:67-84`), the Work book, `Decks.on`, DeckHooks' claim | one "seat ended (why)" input (finding 1); one source of truth (finding 7) | per player: Off, Seated (slot, earns), Ending |
| Placement | `MixLineStand`, `ctx.rear` (`MixLineApply.luau:156-177`) | free from any holder and re-apply on character or slot change (finding 4) | the slot from the line: None, Spot, Left, Right, Rear, RearLeft, RearRight |
| Area presence | `line.hall`, `entry.outSince` (waiting only) | one in/out event for every line state (finding 5) | In, Out (since) |
| Deck locks and owners | `MixDecks` `locked`, `nextDj`, `capLocked`, set from `MixLineApply` | locks as a projection of the line (finding 6) | none new: derived |
| Shift (WORK) | `WorkRules` book, `WorkShifts` | already one exit (`clockOut`); it just must not decide a DJ's outcome (finding 1) | unchanged |
| Tool job (THE LINE) | `LineSession` over pure `LineSteps`, `LineHooks.stopped` for every path | none found: this is the model | unchanged |
| Turn-end and call-up cards (client) | a pure `MixLineView.model` of the published state plus `closedEndsAt` (`MixLineHud.client.luau:75`) | none in the model; its placement is finding 3 | unchanged |
| DJ panel (client) | six booleans (finding 8) | one panel state | Closed, Open (tab, overlay) |
| MOON panel and purchases | `MoonHudState`, `MoonPaneRules` | none found: the model to copy | unchanged |

## (C) Migration order, worst risk first

Extend before creating. `MixLineRules`, `MoonPaneRules`, `LineSession`, `DeckSeats` and `MixPanelEdge` are pure and
tested, so g2 should extend them, not rewrite them. Each test covers each state against each event once, with no lists
of cases.

1. **The DJ seat, in `MixLineRules`** (findings 1 and 7).
   - Add `SeatPhase = "Off" | "Seated" | "Ending"` and the per-player record `{ phase, slot, earns }` to `Line`.
   - Add one input, `MixLineRules.seatEnded(line, id, why: "Left" | "ShiftEnded" | "Idle" | "Removed" | "OutOfArea", now) -> { Event }`.
     `playerLeft` and `stopped` both become it.
   - `MixLineApply` drops `ctx.seated`, `earns`, `rear` and `ending` and reads the record.
   - Work's `PlayerRemoving` asks `DeckHooks.active` and leaves a line seat to the line.
   - Test: each phase against each event once, including the two leave orders giving one outcome.
2. **The screen-space owner, a new pure `HudRegions`** (findings 2, 3 and 9). One module in `studio/player/client`,
   with no Roblox API.
   - `HudRegions.solve(screen: { w, h, touch: boolean, safe }, claims: { [string]: Claim }) -> { [string]: Rect? }`,
     where `Claim = { region: Region, size: Vector, priority: number, visible: boolean }` and `Region` is a typed union:
     `Panel`, `Rail`, `TopStack`, `LeftStack`, `Action`, `Hotbar`, `Touch` (jump, sprint, thumbstick), `Band` (toast
     and banner), `Corner`.
   - A nil rect means hidden. Higher priority occludes, and the lower element moves within its region or hides.
   - A thin client glue registers each element's claim and applies the rects. It replaces the cover attribute, the
     jump attribute and the per-element hide rules.
   - Move first: the touch controls (Sprint's jump box and disc, a thumbstick claim), then the DJ panel, the hotbar,
     the left cards and the top stack, then item 173's action section and shift pill as new claims. The other
     panels, discs, the tipsy indicator, the lift HUD, the banner and the toast follow.
   - Test: the existing size matrix (the `mix_panel_layout` CASES and `edge.luau`'s screens), with no panel and with
     each panel open, asserting that no two visible rects intersect.
3. **Placement, extending `LiftBodies.stand` into one shared step** (finding 4).
   - `place(player, slot)` frees the character from whatever holds it, then stands it.
   - A pure `holderOf(body) -> "Free" | "Seat" | "Lift" | "Dance" | "Gone"` decides how to free it.
   - The line publishes each player's slot (step 1), and the glue applies it on a slot change and on `CharacterAdded`.
   - `MixLineStand`, `Updraft` and the Emotes pair move use it.
   - Test: each holder once.
4. **Area presence, extending `MixLinePresence`** (finding 5).
   - `setInHall` applies to every line state, and being out past the grace feeds `seatEnded(..., "OutOfArea")`.
   - The client reads the published `InMusicArea`.
   - Test: each line state against in and out once.
5. **Deck locks as a projection, `MixLineRules.decksOf(line, now) -> { owners, locked, capLocked }`** (finding 6).
   - `MixDecks` applies the difference, and the lock calls leave `MixLineApply`.
   - Test: each turn phase once.
6. **The DJ panel's state, extending `MixPanelEdge`** (finding 8).
   - `Panel = { kind: "Closed" } | { kind: "Open", tab, overlay: "None" | "More" | "List" | "Picker", deck? }`, with
     `MixPanelEdge.step(panel, event) -> Panel`.
   - Test: each state against each event once.

## What I could not check

- Studio and Play: not touched, per the brief. The cause of the seated bug is inferred, not observed (finding 4).
- I skimmed, but did not review line by line, `MixDecks*` beyond its types, `MixEngine`, `HallPulse`,
  `MixPanelInput`, `TopStack.luau`'s body, `WorkCard`, `MixLineView.model`, the MOON panel's tab modules and the emote
  disc's placement beyond its `EdgeSlot.shows` call. Their flows are not claimed as clean, only as not assessed.
- The sprint and jump repro uses the jump button's fallback rule and no notch safe insets. A measured jump button or a
  notch shifts the numbers by a few pixels but not the overlap of the bottom-right controls.
- Roblox's firing order for `PlayerRemoving` connections from different scripts is not something I can observe
  offline. Finding 1 rests on both orders being possible, and the code relies on neither.
