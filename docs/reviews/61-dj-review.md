# Brief 61: the hall player DJ, read-only review (2026-11-11)

Reviewed at `origin/main` 26f22ecc4 (local main is level with it). Scope: `DalbitMix` (ReplicatedStorage and
ServerScriptService), the panel clients (`MixPanel*`, `MixEngine`, `MixWave` in part), `HallPulse`, the sound handover
(`Playlists.hand`/`release`, `MusicSync`, `MusicFade`, `MusicState`), and the access seam (`DeckHooks`, `WorkAccess`).
Spec: brief 61 items 59 to 82, 89 to 93, 114 to 133 and 141, and `docs/detail-notes/61/dj-workflow.md`.

Each finding is marked **probe** (reproduced offline), **read** (confirmed by reading the code, not run) or
**suspected**. Nothing was run in Studio. Paths are under `studio/`.

## Verdict

Not a pass. 13 bugs (4 High, 5 Medium, 4 Low), 6 gaps, 7 code-quality items. Two gaps restate bugs from the spec's
side (G2 is B11, G4 is B8), so there are 4 gaps beyond the bugs.

## Item 141: the four symptoms

| Symptom | Cause | Finding | Status |
|---|---|---|---|
| Heard only in HEADPHONE, hall silent | `route()` destroys the mixer chain's last wire | B1 | read |
| Buttons do nothing | a first DJ owns deck A only, so every deck B and channel B request is refused; deck A's presses land but can't be heard (B1) | B2 | probe |
| Panel flickers | every input-type change re-lays the panel, which re-shows both LOAD AGAIN plates until the next 10 Hz draw. One confirmed mechanism; it needs a click, key or wheel, so it does not explain a flash with the pointer idle, and other sources are not ruled out | B4 | read |
| Layout broken | view-level: pill corners, the chat and key-row placeholders drawn as dark plates, the HEADPHONE LEVEL label, the untruncated title, the unslotted disc and the hotbar | B7 to B11 | read, with offline numbers |

The path for a press, traced: `frame.InputBegan` (`player/client/MixPanelInput.luau:482`) -> `onPointer` ->
`beginButton` (:314) -> `press` -> `send` (`player/client/MixPanel.client.luau:220-227`) -> `MixRequest` ->
`Requests.handle` (`services/ServerScriptService/DalbitMix/MixDecksRequests.luau:284`) -> `parseRequest` -> `run`:
the handover lock, the next-DJ lock, the cap lock, `mayDo` (:260), the limiter, `perform`, `Core.flush` ->
`HallMix` attributes -> the client's `decode`. The client half works: HEADPHONE is a button on the same path and the
user's report shows it responding. The break for deck B is `mayDo`. Deck A's requests are accepted.

## Bugs

### High

**B1. The hall never hears the decks: `route()` cuts the crossfader's input wire.** (read)
`player/client/MixEngine.luau:122-124` parents each chain wire to its target, so the channel -> crossfader wire is a
child of the crossfader:
```lua
for i = 1, #order - 1 do
	wire(order[i], order[i + 1], order[i + 1])
end
```
`:189-195` then destroys every child of the crossfader before wiring it to the hall's outputs:
```lua
for _, w in chain.crossfader:GetChildren() do
	w:Destroy()
end
```
The first successful `route()` on each client removes the crossfader's only input, on both decks. HEADPHONE taps at
the shifter (:202-206), upstream of the cut, so it still plays. `HallMix` exists from server start, so this happens on
every client. Direction: the output wires need their own home or their own mark, apart from the chain's wires.

**B2. The first DJ of a session owns deck A only.** (probe)
`services/ServerScriptService/DalbitMix/MixDecks.luau:120`: `setOwnerIds(core, owner, nil)`. The line's solo path,
`MixLineApply.luau:98-110` (`onTookDecks`), calls only `decks:take(id)`; every other path sets both
(`setOwners(host, host)` at :130, `(nextDj, nextDj)` at :216). `mayDo` (`MixDecksRequests.luau:90-95`) then refuses
LOAD, PLAY, CUE, SYNC, loops, pads, tempo and the whole channel strip for deck B. The DJ cannot load a second track,
so cannot mix. The workflow says of the first turn "You mix out of it with your first track on deck B"
(`docs/detail-notes/61/dj-workflow.md:36`). Probe output: `owners after take: A=11 B=0`,
`Load from 11 refused: not the owner of that control`. The existing tests call `setOwners(DJ, DJ)` by hand before
touching deck B, so they pass. Direction: decide who owns deck B after a solo take and test it through the line's own
call.

**B3. A handover gives the incoming DJ nothing, and a cancelled one leaves the outgoing DJ locked.** (probe)
`MixLineApply.luau:105-109` locks the outgoing DJ and calls `decks:take(id)`; `MixDecks.luau:101-104` returns early
while the hall is already held ("take asked while the players already hold the hall; nothing changed"). The workflow
says "When they take the decks, the whole mixer passes to them" (dj-workflow.md "Turn end and handover"). Result: the
outgoing panel is read-only, the incoming DJ owns no deck (their panel does not open), and the turn only ends when the
louder deck changes, which the incoming DJ cannot cause. From reading only (not probed): it resolves when the last
song runs out and the silence fill lands. `onIncomingLeft` (:143-149) calls the same no-op `take` to "give the
controls back", but `core.locked` is only cleared in `owned()` and `Core.reset`, so the outgoing DJ stays read-only
for the rest of the turn. Probe output: owners unchanged `A=11 B=0`, the incoming LOAD refused, the outgoing PAUSE
refused before and after the second take. `tests/mix_line.luau` stubs the decks, so the seam between the two modules
is not covered.

**B4. The panel flashes on every input-type change.** (read)
`player/client/MixPanel.client.luau:531-536` runs `relayout()` on every `LastInputTypeChanged` while open. On a laptop
that fires on each change between mouse movement, a click, the wheel and a key, with the layout result unchanged
(`inputKind()` maps them all to Mouse). `player/client/MixPanelView.luau:384-388` sets `Visible = true` on every
laid-out element, including each deck's Notice overlay (a solid plate reading LOAD AGAIN TO REPLACE over the title
row, `MixPanelLayout.luau:281-284`). `render` hides it again (:495) on the next 10 Hz tick. So each click shows both
plates for up to 100 ms, twice (move to click, click to move). The same relayout resets every meter cell to unlit
(`MixPanelView.luau:572-574`, a side effect inside `slots()`). The user reports the flashing as continuous; `MixWave`,
`MixLineHud*` and `Decks*` were not traced and could also redraw. Direction: relayout only when the layout's inputs
change, and keep visibility owned by one of layout and render.

### Medium

**B5. A hand-over with no track playing silences the hall for the server's life.** (read)
`sound/PlaylistRules.luau:183-191` returns `Hold, nil, nil` when the zone has no current track. `sound/Playlists.luau:
711-716` still sets `handed`, stops the player and returns nil. `MixDecks.luau:110-114` then aborts with `core.active`
false, so the later `release` is refused ("release asked while the players do not hold the hall", :171-173) and
`Playlists.release` is never called. Every later `hand` is refused as already handed. `z.now` is nil while a skip or
pick loads, before the first track starts, and permanently once the zone falls back to its built loop
(`Playlists.luau:265`). Direction: a hand that gives no track must not leave the zone handed.

**B6. The house track never drives the hall lights (item 131).** (read)
`player/client/HallPulse.client.luau:198-217` takes the deck feeds whenever `mixState ~= nil` and returns; the house
branch (:218 on) runs only with no `HallMix` Configuration. The server creates it at start
(`MixDecksEnv.luau:98`) and publishes the empty state (`MixDecks.luau:231`), so the house branch is unreachable. With
no player DJ both decks are empty and nothing pulses; after a release the feeds follow the stale deck state.

**B7. The panel, its buttons and its overlays are drawn as pills.** (read)
`MixPanelView.luau:280-285` calls `HudLook.corner(frame)` with no radius on the Panel and the overlays, and :244 and
:270 on buttons and jogs. `player/client/HudLook.luau:188-193` makes that `UDim.new(0.5, 0)`. On a 1400 x 583 panel
that is the capture's "one huge pill" with controls past its curved ends.

**B8. The chat and key-row placeholders are drawn as empty dark plates.** (read, offline numbers)
`MixPanelLayout.luau:885-901` adds `Element.KeyRow` and `Element.Chat` as `Kind.Graphic` and puts them in `order`.
`MixPanelView.luau:232-239` draws every Graphic as a solid plate. At 1512 x 885 that is a 360 x 172 box at (16, 58)
and a 1400 x 40 strip at (16, 238): the capture's "large dark box with nothing in it above the panel". Nothing in the
Mix clients writes key hints into the key row.

**B9. HEADPHONE LEVEL's label has zero height and lands on the knob.** (read, offline numbers)
`MixPanelView.luau:308-320` stacks a knob over its label (`label.Size = (r.w, r.h - dialPx)`). The layout gives
HEADPHONE LEVEL a one-row rect, 216 x 53 at scale 1.215, and `dialPx` is 53, so the label is 0 px tall at the dial's
bottom edge.

### Low

**B10. Track titles carry the library credit and overflow their row.** (read)
`MixPanel.client.luau:109-115` takes the title from `Kit.Sound.Assets[key].name`, which is "Terrace After Dark
(Soulful Mix) (DistroKid, Deep Vocallo)" (`build/Kit.luau:596`). The title row is 230 to 275 px wide and
`HudText` sets no truncation (`TextWrapped = false` only, `HudText.luau:295`), so it runs into BPM.

**B11. The DECKS disc takes no rail slot, and the hotbar stays up.** (read)
`MixPanel.client.luau:255-256` pins the disc at the right edge's centre instead of `EdgeSlot.place`, which the EMOTE
disc uses (`EmoteWheel.client.luau:390`). No Mix client calls `SetCoreGuiEnabled`. Suspected only, with no failure
traced: `MixPanel.client.luau:73-78` sets no `DisplayOrder` on the panel's ScreenGui.

**B12. `route()` treats an empty output list as wired.** (suspected)
`MixEngine.luau:181-188`: `intact` starts as `hall == hallPlayer` and is only weakened by listed targets. If
`MusicFade.outputs` returns nothing on the first call (the hall player replicated before its sibling wire), the
crossfaders stay wired to nothing with no warning and no retry. Timing-dependent; not reproduced.

**B13. In the tabs layout the LOAD list closes after the first pick.** (suspected)
`MixPanel.client.luau:352-360` keeps the list only in the full panel. A load onto an audible deck needs the same track
picked twice inside `Load.ReplaceSeconds` (2 s), so in tabs the DJ must reopen the list and find the row again in that
time. With B1 and B2 this leaves deck A, the only deck the DJ owns, with no visible result from LOAD.

## Gaps against the spec

**G1. Hall presence is not wired (items 70, 71, 79).** `MixLineProbe.luau:71-90` returns true for every player
whether `RoomAt` is there or not ("its shape is not wired here yet"), though `RoomAt` landed in ba630d30e. So nobody
is dropped after a minute out of the hall, the SKIP DJ vote counts the whole server, and the guest picker lists every
player (`MixPanel.client.luau:300-310`).

**G2. Item 141's fix items not in the code yet:** the hotbar hidden while the panel is open, and a rail slot per
button (B11).

**G3. The empty-deck crescent (item 117) is not built.** No "crescent" in the Mix clients or `DalbitMix`. An empty
deck shows the bare word BPM (`MixPanelView.luau:463-467`), the capture's "DECK B shows BPM with no value".

**G4. The key hint row has a rect and no content** (B8); the layout's header cites the Main board for it.

**G5. Item 129 says the tabs show "at real size"; the layout scales them up.** At 1000 x 585 the tabs panel is at
scale 1.291 (968 x 419, 72% of the height). A question for the user, not a defect by the layout's own header.

**G6. Item 141 asks for an offline check at 1000 x 585;** `tests/mix_panel_layout.luau`'s cases do not include it,
and the layout test cannot see B7 to B9, which are in the view.

## Code quality

1. Literal names: `"Handle"` (`MixPanelView.luau:208`, beside `PIECE_CHILD`), `"AbsoluteSize"`
   (`MixPanel.client.luau:530`), the four direction words (`MixPanelInput.luau:665-668`), `"CrossLeft"` and
   `"CrossRight"` (:727-728), `A =` and `B =` for `Deck.A` and `Deck.B` (`MixState.luau:150-151`), and the module
   prefix written out again (`DeckHooks.luau:147`).
2. A literal Kit names: `MixConfig.Input.TouchTarget = 44` copies `Kit.Display.ChipHeight`
   (`build/Kit.luau:359`); item 134 makes control sizes Kit.Display tokens.
3. Function and file size: `MixPanelInput.newInput` is about 665 lines (:111-775), `MixPanelView.newView` about 495,
   `MixEngine.start` about 200 with `run` nested inside it; `MixPanelLayout.luau` is 954 lines, at the split line.
4. Missing tests at the seams: no test drives `MixLineApply` against the real `MixDecks` (B2 and B3 pass every suite),
   and nothing covers `MixEngine`'s wiring, whose rule (which wires `route` may remove) is not in a pure module.
5. Silent failures: an empty output list in `route()` (B12); the no-op `take` warns once per server, so each later
   failed handover is silent.
6. Polling: `MixEngine.luau:317-324` decodes the whole state on every client four times a second for the client's
   life, DJ or not; `Mix.server.luau:310-318` and `HallPulse` poll too, each with a stated reason.
7. Stale seams described as not landed: `Mix.server.luau:118-120` casts `DeckHooks` to make `renew` optional though
   it exists, and `MixLineProbe` still probes for `Playlists` and `RoomAt` as "not on every branch yet".

The gate's baseline entries for the reviewed files are at zero (strict only), and every file starts with `--!strict`.

## What I verified myself

- `luau studio/services/ServerScriptService/DalbitMix/tests/mix_decks.luau`: 14 passed, 0 failed.
  `.../tests/mix_line.luau`: 28 passed, 0 failed. Both on the repo as it is.
- Two probes added to a scratch copy of `mix_decks.luau` (an APFS clone of `studio/` in the session scratchpad, not
  the repo): the solo take (B2) and the handover and incoming-left sequence (B3), with the outputs quoted above.
- `MixPanelLayout.compute` on Kit's own `Kit.Display` through `gates/luau_bundle.py`: 1000 x 585 mouse gives tabs,
  scale 1.291, panel 968 x 419, 0 elements outside the viewport, 0 overlapping interactive rects (three tab and
  list states); 1512 x 885 gives full, scale 1.215, panel 1400 x 583, 0 outside, 0 overlaps; `fullMinWidth` 1264.
  The layout module's rects are sound at these sizes; the breakage is in the view.

## What I couldn't check, and why

- **Which mode the capture was in.** At 1000 x 585 the layout gives tabs, but item 141 describes both decks, the
  mixer and three lanes at once, which is the full panel (1264 x 640 or more). Points against pixels on the user's
  display cannot be settled offline.
- **Other flicker sources.** B4 needs an input-type change. Whether anything flashes with the pointer idle was not
  traced.
- **The waveform lanes** ("dark strips with stray blocks"): `MixWave`'s drawing was not traced.
- **The fader look** (loose pills, the crossfader handle) against the boards: the boards in
  `docs/detail-notes/61/dj-ui/` were not opened, nor `hall-lights.md` and `cdj-booth.md`. No finding cites a board.
- Not read: `MixLineHud*`, `Decks*` (the DECKS HUD), `DeckSeats`, `HallPulseFixtures`, `MixJudge`, `MixLineVote`,
  `MixLineB2b`, and `DalbitWork` beyond `DeckHooks` and `WorkAccess`.
- B1 and B4 are from reading; neither was run in Play. B12 and B13 are suspected only.
- The full code-quality gate was not run; its baseline was read instead.
- Builder g2 was not messaged during the review: this session had no SendMessage tool.
