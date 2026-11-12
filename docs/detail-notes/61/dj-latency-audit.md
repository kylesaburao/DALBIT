# DJ press latency audit: the HALL DJ panel and the shared mixer path

What this audits: every performance control on the player DJ panel, from the press to the DJ's own sound and panel state,
against brief 61 item 193 (`docs/prompts/61-monetization.md`: "every DJ control ... takes effect on the DJ's own client the
moment it is pressed") and `docs/detail-notes/61/dj-workflow.md` section 3 "The system's view", its "Press latency" part (the
press time stamped at the press, accepted 0 to 0.3 s old; the DJ's client applies its own presses at once and keeps its local
value 0.5 s after a touch). Read-only audit by g2's helper of origin/main at `d1471afdf`; every `file:line` below is at that
commit. Paths are short: `client/` is `studio/player/client/`, `shared/` is `studio/services/ReplicatedStorage/DalbitMix/`,
`server/` is `studio/services/ServerScriptService/DalbitMix/`.

Scope: `client/MixPanel.client.luau`, `MixPanelInput`, `MixPanelView`, `MixPanelJog`, `MixWave`, `MixEngine`,
`MixAudio.client`, `MixBound`; `shared/` MixPanelInputRules, MixAudioRules, DeckMath, MixState, MixConfig, MixNames;
`server/` Mix.server, MixDecks, MixDecksRequests, MixDecksCore, MixDecksEnv. MixPanelMake, MixPanelLists, MixKeyRow,
MixDanger, Mixer.client and MixerGraph carry no press path (layout, list rows, hints, colours, the player's volume groups).

## How a press travels now

- **Three readers of the published state, no local layer under them.** The audio is `MixEngine` `apply`, which decodes only
  `config:GetAttributes()` (`client/MixEngine.luau:321`) and runs on `config.AttributeChanged` (`:344`), on the PHONES Player
  attributes (`:345-349`) and on a `Listener.CheckSeconds` (0.25 s) loop (`:362-369`). The panel decodes the same Configuration
  deferred (`client/MixPanel.client.luau:745-764`, `:792-797`) and repaints it on its own `Wave.StateHz` (10 Hz) tick
  (`:635-660`). `MixWave` reads that decoded state at `Wave.StateHz` (`client/MixWave.luau:606-607`). `MixPanelInput` chooses
  verbs from it too (`deckState`, `client/MixPanelInput.luau:153-159`).
- **The only local layer is the knob and fader hold.** `MixPanelInput` `apply` (`client/MixPanelInput.luau:170-193`) sets the
  shown value (`view.setValue`), stores it in the hold (`MixPanelInputRules.hold`, `shared/MixPanelInputRules.luau:242-252`, kept
  `Press.LocalHoldSeconds` = 0.5 s) and queues it in the throttle. `MixPanelView.setPublished` (`client/MixPanelView.luau:573-579`)
  is the hold's only reader. It covers the position of a knob, a fader, the tempo fader and the crossfader. It does not cover the
  sound, the TEMPO and BPM readouts, the tempo fader's centre mark, the jog or the waveform.
- **Buttons only send.** `press` and `sendNow` (`client/MixPanelInput.luau:161-167`) go to `MixPanel`'s `send`
  (`client/MixPanel.client.luau:373-380`), then `RemoteEvent:FireServer`. Only the hot cue pad's pressed tint is local
  (`view.holdPad`).
- **Continuous values are throttled.** `Rules.put` queues them, and `drive` on Heartbeat flushes the latest per control at most
  every `1 / Rate.ControlHz` = 0.1 s (`client/MixPanelInput.luau:210-242`, `shared/MixPanelInputRules.luau:226-236`). That adds
  0 to 0.1 s before the send.
- **The server applies and publishes on receipt.** `Mix.server` routes the request to the venue's decks
  (`server/Mix.server.luau:324-333`, `server/MixVenue.luau:276-277`). `Requests.handle` and `run`
  (`server/MixDecksRequests.luau:286-349`) check it, `perform` applies it (transport through `DeckMath.acceptPress`, so a press
  0 to 0.3 s old keeps its stamp, `:227`), and `Core.flush` (`server/MixDecksCore.luau:75-95`) `SetAttribute`s the changed keys
  (`server/MixDecksEnv.luau:147-151`). There is no tick between an accepted request and its publish.
- **The server's continuous limit is one act per player, shared by every control.** `ACT_CONTINUOUS` has a gap of
  `1 / Rate.ControlPerSecond` = 1/30 s (`server/MixDecksRequests.luau:82`, `:130-131`). A refused value is parked in
  `core.pending` (`:325-328`) and applied by `Requests.drain` on the next `Judge.SampleSeconds` (0.25 s) tick
  (`server/MixDecks.luau:166`). `drain` runs every parked value with the same `now` (`server/MixDecksRequests.luau:351-356`), so
  only one of them passes each tick. The client sends every throttled control in the same Heartbeat
  (`client/MixPanelInput.luau:210-217`). A second control moved together with the first (two touches, a pad's stick on a knob
  with the triggers on the crossfader) is refused by the server's limit. It then reaches the state only on a drain tick, and at
  most one parked control passes each tick.
- **What the DJ hears after a transport press.** The engine's target position is `pos + (now - anchor) x speed`
  (`shared/MixAudioRules.luau:93`), and the anchor is the press time. The DJ's audio therefore starts or jumps one round trip
  late and that far into the track, as a listener's does.

Delay words in the table:
- **RTT** is the DJ's own round trip: the request reaches the server, then the attribute replicates back.
- **tick** is the panel's 10 Hz repaint, up to 0.1 s.
- **throttle** is the client's continuous send interval, 0 to 0.1 s.
- **Listener** is the DJ's one-way trip plus the listener's one-way trip. A listener's engine applies the change on
  `AttributeChanged`, with no tick.

## The table

| Control | Press handler | Changes locally at once | Waits on (path) | DJ perceives / listener perceives | 0.5 s local hold |
|---|---|---|---|---|---|
| Deck LOAD (open the list) | `MixPanelInput.beginDeckButton` (`client/MixPanelInput.luau:284-285`) to `panelHooks.toggleList` (`client/MixPanel.client.luau:344-349`) | The list opens | Nothing | None / not sent | n/a |
| Deck LOAD (pick a track) | `MixPanelLists` row to `MixPanel` lists callback (`client/MixPanel.client.luau:578-590`), `Verb.Load` with `at` | The list closes, or stays for a second pick on a playing deck in the full panel | Track row, BPM, waveform, LOADING, and the LOAD AGAIN TO REPLACE arming. The server decides the arming from its own levels (`server/MixDecksRequests.luau:161-197`, `Core.levels` above `Silence.Audible`). The AudioPlayer's Asset is set only when the state's track changes (`client/MixEngine.luau:259-270`) | RTT, then the asset fetch, plus a tick for the panel / listener: one way each, then their own asset fetch | No |
| PLAY / PAUSE | `beginDeckButton` (`:286-287`), key X / Period (`deckKey`, `:620-623`), pad Y (`:685-690`). Verb from the published `deck.playing` (`playVerb`) | Nothing | `playing` from `HallMix`: the PLAY lit state (`client/MixPanelView.luau:680`), the engine's `Play`/`Stop` (`client/MixEngine.luau:302-318`), the time readout, jog notch and waveform | RTT (+ tick for the lit state, + up to 0.1 s for MixWave). The audio starts RTT into the track / listener: one way each, starting that far in | No |
| CUE (set, return, preview hold and release) | `beginDeckButton` (`:288-291`) and `endDeckButton` (`:304-310`), key Z / Comma, pad X (`:674-684`). Verb from the published state (`cueVerb`) | Nothing | `cue`, `playing`, `preview` and `pos` from `HallMix`: CUE lit (`client/MixPanelView.luau:681`), the engine's seek, stop or preview | RTT for the stop, return or preview, and again for the release / listener: one way each | No |
| Hot cues 1..4 (set, jump, clear) | `beginButton` to `beginPad` (`:266-274`). Touch acts on release, or clears after `HotCue.ClearHoldSeconds` (`:436-456`). Verb from the published `hotCues` (`padVerb`) | The pressed tint (`view.holdPad`) | `hotCues` and the jump's re-anchor from `HallMix`: pad lit (`client/MixPanelView.luau:685-690`), the engine's seek | RTT (+ tick) / listener: one way each | No |
| SYNC | `beginDeckButton` (`:292-293`) | Nothing | The tempo is computed on the server (`syncTempo`, `server/MixDecksRequests.luau:200-211`), then the tempo fader, TEMPO, BPM, the engine's PlaybackSpeed and Pitch. The refusal flash waits on `SyncRefusedAt` | RTT (+ tick) / listener: one way each | No (the fader then moves from the published value) |
| Tempo fader (drag, stick, double-click reset) | `onPointer`/`dragMove` (`:363-381`), `drive` stick (`:232-237`), `resetValue` (`:417-428`), all through `apply` (`:170-193`) | Fader position (`view.setValue`), held | The sound: `tempo` from `HallMix` sets PlaybackSpeed and Pitch (`client/MixEngine.luau:158-160`). The TEMPO % and BPM readouts (`client/MixPanelView.luau:642-643`), the centre mark (`:708`), the waveform speed and the jog's motion read the published tempo | Fader: none. Sound and readouts: throttle + RTT (+ tick), + up to 0.25 s when another control moves in the same flush / listener: throttle + one way each | Fader position only |
| Tempo fine steps (TEMPO - / +) | `beginDeckButton` (`:297-300`): `DeckMath.stepTempo` of the published tempo, sent with no throttle | Nothing | As the tempo fader, plus the fader position. Two presses inside one RTT both step from the same published tempo, so one step is lost | RTT (+ tick) / listener: one way each | No |
| Nudge keys and pad A on a jog half | `deckKey` (`:630-631`, C/V and N/M), pad A (`:691-706`): NudgeDown/NudgeUp on down, NudgeRelease on up | Nothing | `nudge` from `HallMix`: the jog's lit half (`MixJogRules.face`, `client/MixPanelView.luau:582-604`), BPM, the engine's speed | RTT for the bend and again for the release / listener: one way each | No |
| Jog drag (mouse, touch) | `dragMove` jog branch (`:382-394`): a nudge press on each change of direction, `releaseNudge` (`:356-361`) on stop and on `endDrag` (`:409-411`) | Nothing (the frame does not turn with the pointer) | As the nudge keys. Each change of direction spends one of `Rate.TransportPerSecond` (8) slots (`server/MixDecksRequests.luau:105-112`); a press over the limit is dropped, not parked | RTT / listener: one way each | No |
| Loop 4 / Loop 8 (in; length by button) and exit (the same button while looping) | `beginDeckButton` (`:294-296`): `Loop4`/`Loop8`, or `LoopExit` when the published `deck.loop` is set. There is no separate loop OUT on this panel | Nothing | `loop` from `HallMix`: the loop lit state (`client/MixPanelView.luau:682-684`), the engine's wrap through `DeckMath.position`, the waveform marks. A second press inside one RTT sends Loop again instead of LoopExit | RTT (+ tick) / listener: one way each | No |
| LOW, MID, HIGH (per channel) | `onPointer`/`dragMove` knob (`:365-366`), stick, double-click reset, through `apply` | Knob position, held | The sound: `channels[d].low/mid/high` from `HallMix` sets the AudioEqualizer gains (`client/MixEngine.luau:161`, `shared/MixAudioRules.luau:95-99`) | Knob: none. Sound: throttle + RTT, + up to 0.25 s with another control / listener: throttle + one way each | Knob position only |
| FILTER (per channel) | As the EQ knobs | Knob position, held | The sound: `channels[d].filter` sets the two AudioFilters' Bypass and Frequency (`client/MixEngine.luau:162-163`, `shared/MixAudioRules.luau:89`, `:100-101`) | As the EQ | Knob position only |
| Channel faders | `dragMove` fader (`:367-381`), stick, through `apply` | Fader position, held | The sound: `channels[d].fader` sets the channel AudioFader's Volume (`client/MixEngine.luau:164`). The level meters and the ON AIR tag are MixWave's judge levels from the published state | Fader: none. Sound: throttle + RTT, + up to 0.25 s with another control / listener: throttle + one way each | Fader position only |
| Crossfader (drag, keys F/G, triggers) | `dragMove` (`:367-381`), `crossfaderKey` (`:638-656`) and `drive` (`:223-231`), through `apply` | Crossfader position, held | The sound: `crossfader` sets each deck's crossfader AudioFader through `DeckMath.crossfaderGains` (`shared/MixAudioRules.luau:112-113`, `client/MixEngine.luau:165`) | Position: none. Sound: throttle + RTT, + up to 0.25 s with another control / listener: throttle + one way each | Position only |
| PHONES (cue select per deck) | `beginButton` to `togglePhones` (`:261-264`) to `MixEngine.setHeadphone` (`client/MixEngine.luau:96-104`), Player attributes | The headphone branch, at once (`client/MixEngine.luau:237-255`, through the attribute signal `:345-349`) | Nothing on the server. The lit state is painted on the next tick (`client/MixPanel.client.luau:640`, `client/MixPanelView.luau:691`) | Sound: none. Lit: a tick / never sent | n/a (never replicated) |
| Headphone level | `apply` HeadphoneLevel branch (`:176-183`) | The knob and the branch's Volume, at once | Nothing | None / never sent | n/a |
| HYPE | `beginShared` (`:313-314`), `Verb.Hype` | Nothing | `Decks.hype` on the server (`studio/services/ServerScriptService/DalbitWork/Decks.luau:75-88`; `HypeGap` decides) sets SoundSync's `Hype_<zone>`, which `client/DecksCheer.luau` plays | RTT / listener: one way each | n/a |

## Rows that wait

### The common cause and the one fix it calls for

Every waiting row below has one cause: the engine, the panel and MixWave each read the published state with no local layer
under them. The fix is one owner for "the DJ's own presses over the published state", not a fix per control.

- **The owner (a proposal):** a pure shared module in `shared/`, `MixLocal` for example. It keeps the DJ's own presses over the
  published state:
  - per deck, the deck as `DeckMath.reanchor` moves it at the press time, with the server's own rule
    `max(at, deck.anchor)` (`server/MixDecksRequests.luau:227`). `DeckMath` is what the server applies, so an accepted press
    0 to 0.3 s old publishes what the client already predicted;
  - per channel control and the crossfader, the held value. This absorbs `MixPanelInputRules`' Hold (`hold`/`read`), so one
    hold serves the shown value and the sound;
  - each entry for `Press.LocalHoldSeconds` after its touch;
  - `merge(published, now) -> MixState`, which lays these over the decoded state.
- **Where it lives on the client:** one instance in `MixEngine`, which `MixPanel` already calls (`setHeadphone`,
  `client/MixPanel.client.luau:402-404`), with entry points for a press and a control value. A press re-runs `apply` at once, and
  `apply`, `MixPanel`'s `getState`, MixWave's `getState` and `MixPanelInput`'s `deckState` all read the merged state. That last
  reader makes a second press inside one round trip see the first one (PLAY then PAUSE, a pad set then a jump, Loop then exit,
  two fine steps).
  - **To be checked:** whether `MixPanel` and `MixAudio`, two RunContext Client scripts, share one `MixEngine` module
    instance. PHONES uses Player attributes as the bridge, which suggests this wasn't relied on. If they don't share it, the
    overlay goes over the same attribute bridge, or `MixPanel` hands its presses to the engine another way.
- **Refusals the client can see.** The local apply refuses what the server would refuse from state the client holds:
  - DeckMath's own refusals (the same function);
  - an empty deck (`server/MixDecksRequests.luau:219-225`);
  - NEXT DJ (`Attr.Flag.NextDj`, read in `client/MixPanel.client.luau:210-221`);
  - read-only (`MixPanelAccess`);
  - the 8 a second transport limit, counted locally.

  Cap lock (`core.capLocked`, `server/MixDecksRequests.luau:311-316`) comes from the line's hold. **To be checked:** whether
  the client can see the exact moment it starts; it has `CapEndsAt`. A press the server still refuses shows for the hold, then
  the published state returns: one audible jump back, which is the accepted cost.
- **Shared modules this touches:**
  - `shared/MixPanelInputRules.luau` (the Hold moves to the new owner, or the new owner calls it);
  - the new `shared/` module;
  - `shared/DeckMath.luau`, read only.

  Client glue it touches: `client/MixEngine.luau`, `client/MixPanelInput.luau`, `client/MixPanel.client.luau`. The server is
  unchanged.

### Each row

- **PLAY / PAUSE** (`client/MixPanelInput.luau:286-287`, `:620-623`, `:685-690`): sound, lit state and readouts wait one RTT.
  Fix: the press goes through the local owner as `reanchor(Play|Pause)` at `deps.now()`, and the engine plays or stops at once
  from the merged deck.
- **CUE, preview and release** (`client/MixPanelInput.luau:288-291`, `:304-310`): wait one RTT each. Fix: local
  `reanchor(Cue|CueHold|CueRelease)`, and `cueVerb` reads the merged deck.
- **Hot cues** (`client/MixPanelInput.luau:266-274`): set, jump and clear wait one RTT. Fix: local
  `reanchor(HotCueSet|Jump|Clear, pad, duration)`, and `padVerb` reads the merged deck.
- **SYNC** (`client/MixPanelInput.luau:292-293`; computed in `server/MixDecksRequests.luau:200-211`): waits one RTT. Fix:
  compute it locally with the same `DeckMath.sync(MixBeat.bpmOf(own), effectiveBpm(other), Tempo.Range)` over
  `MixBound.tracks`, apply it as a local Tempo change, and flash the refusal locally when it finds none. That logic moves from
  `MixDecksRequests` into a shared pure function (in `DeckMath` or `MixBeat`) that the server and client both call. Touches
  `shared/DeckMath.luau` or `shared/MixBeat.luau`, and `server/MixDecksRequests.luau` (calls the shared function).
- **Tempo fader sound and readouts** (`client/MixPanelInput.luau:170-193`; readouts `client/MixPanelView.luau:642-643`, `:708`):
  the fader is local, but the speed, pitch, TEMPO, BPM and the waveform wait throttle + RTT. Fix: `apply` also sets the local
  deck's tempo through the owner, so the engine and readouts follow the merged deck. The send stays throttled.
- **Tempo fine steps** (`client/MixPanelInput.luau:297-300`): wait one RTT, and two quick presses step once. Fix: step from the
  merged tempo and apply it locally first.
- **Nudge keys, pad A on a jog half, jog drag** (`client/MixPanelInput.luau:630-631`, `:691-706`, `:382-394`, `:356-361`): the
  bend and its release wait one RTT each, and the jog's lit half waits. Fix: local
  `reanchor(NudgeUp|NudgeDown|NudgeRelease)`, plus the server's release at `DeckMath.nudgeEndsAt`
  (`server/MixDecksWatch.luau:45-47`) mirrored in the merge. The jog drag's dropped presses over 8 a second are a server limit
  the local count must mirror, or the jog stops sending direction changes over it.
- **Loop 4 / Loop 8 and exit** (`client/MixPanelInput.luau:294-296`): wait one RTT, and a quick second press sends Loop again
  instead of LoopExit. Fix: local `reanchor(Loop4|Loop8|LoopExit, beats)` from the venue's analysis, with the exit choice read
  from the merged deck.
- **LOW, MID, HIGH, FILTER, channel faders, crossfader: the sound** (`client/MixPanelInput.luau:170-193`;
  `client/MixEngine.luau:161-165`): the control is local, but the sound waits throttle + RTT. Fix: `apply` writes the value to
  the local owner (the same hold), and the engine re-runs at once on the merged channel. The throttled send stays for the
  listeners.
- **Deck LOAD, the pick** (`client/MixPanel.client.luau:578-590`): the track row, waveform, LOAD AGAIN arming and the asset fetch
  wait one RTT. Fix: apply the Load locally (the engine sets the Asset at once, so the fetch starts one RTT sooner) when the
  deck is not audible by the client's judge levels (MixWave's `levels`, the same `MixJudge` as `Core.levels`). When it is
  audible, show LOAD AGAIN TO REPLACE locally and send. `Load.GapSeconds` is mirrored locally.
- **The server's continuous limit** (`server/MixDecksRequests.luau:82`, `:130-131`, `:325-328`, `:351-356`;
  `server/MixDecks.luau:166`): a second control moved with the first reaches the state only on the 0.25 s drain, one parked
  control a tick. This delays the listeners' sound, and the DJ's own until the local fix lands. Fix: the limiter act per control
  (`ACT_CONTINUOUS` plus the request's `pendingKey`), with its gap per control. Touches `server/MixDecksRequests.luau` only.
- **The hold's end** (`shared/MixPanelInputRules.luau:246-252`): the hold ends 0.5 s after the last touch, whether or not the
  published value has caught up. With the last send up to 0.1 s after the touch, an RTT over about 0.4 s (or a parked value
  waiting on the drain) shows the old published value until the new one lands: a visible snap back now, and an audible one once
  the sound reads the hold. The design's 0.5 s stands. **To be checked** in the two-client Play: the snap back at a high ping.
  If it shows, the hold ends at the later of 0.5 s and the published value matching it, in the new owner.
- **HYPE** (`client/MixPanelInput.luau:313-314`): the cheer is heard one RTT late. It is not among item 193.1's controls, and
  its cooldown and cheer are DalbitWork's (`Decks.hype`, `DeckRules.hype`, `client/DecksCheer.luau`). Fix, if the director
  includes it: `DecksCheer` plays the DJ's own HYPE at once when the shared `DeckRules.hype` allows it, and skips the echo of
  that stamp. Touches `studio/services/ReplicatedStorage/DalbitWork/DeckRules.luau` (read only) and `client/DecksCheer.luau`.
  It is outside DalbitMix, so the director decides whether to include it and who owns the change.

Local repaints, not server waits: the PHONES lit state and every state-drawn button wait up to one 10 Hz tick
(`client/MixPanel.client.luau:635-660`), and MixWave reads its state at 10 Hz. Under the local owner, a press can repaint the
panel at once (`view.render` on the merged state) instead of waiting for the tick.

## Server-only actions that keep their confirmation

- **LEAVE DECKS** (the panel's confirm): `client/MixPanel.client.luau:267-275` sends `Verb.Leave` to `MixLineAct.request`
  (`server/Mix.server.luau:324-350`). The panel closes when the published owner changes (`client/MixPanel.client.luau:755-763`).
- **INVITE B2B** (the panel's guest picker): `client/MixPanel.client.luau:566-577` sends `Verb.Invite`. ACCEPT and DECLINE come
  from the guest's DJ LINE panel.
- **JOIN and LEAVE DJ LINE, TAKE THE DECKS, SKIP DJ and its votes, B2B accept and decline:**
  - the clients send from `client/DjLine.client.luau:120` and `client/MixLineHud.client.luau:58` to `MixLineAct.request`
    (`server/Mix.server.luau:350`, `server/MixLineAct.luau:19`);
  - the DJ LINE panel waits on its answer through `shared/MixLinePress.luau` (COULDN'T JOIN after `Panel.AnswerSeconds`).
- **Paid unlock and DJ PASS:** `client/DjLine.client.luau:373-376` goes to the profile server (`UnlockRole`, `BuyRobux` of the
  Dj pass).
- **The take and the hand-over:**
  - `server/MixLineApply.luau:207` calls `decks:take`, and `server/MixLine.luau:243` calls `decks:apply`
    (`server/MixDecks.luau:221-260`, through `server/MixLineDecks.luau:71-82`);
  - the house's fade, `decks:fadeToHouse` (`server/MixLineApply.luau:265`, `:342`);
  - the release, `decks:release` (`server/MixLineApply.luau:437`).

## Where ECLIPSE shares this path (builder g4's, not audited)

`client/MixBound.luau` binds the same client parts to HANMADANG and ECLIPSE while the player is there or holds their line or
decks: `MixPanel`, `MixPanelInput`, `MixEngine` and `MixWave`. `MixVenues` enables both (`shared/MixVenues.luau:217-251`), and
`Mix.server` routes each venue's requests to that venue's own `MixDecks` (`server/Mix.server.luau:324-333`,
`server/MixVenue.luau:276-277`). Every fix above therefore reaches ECLIPSE's panel and decks too. These parts are g4's:
- `server/MixVenue*`;
- the club side;
- `client/MixOnAir.luau`. It reads `MixEngine.deckPlayer`, so once the DJ's audio leads, the venue rig's on-air source on the
  DJ's own client leads the listeners' by one way.

## ECLIPSE venue deck (rows by builder g4, read-only audit at d1471afdf)

Headline: at ECLIPSE no press reaches the DJ's ears or rig before the server answers, because the shared path is
server-first. Every press is FireServer (MixPanel.client 373-379); MixEngine builds the deck audio only from the server's
state (MixEngine 320-344); only PHONES and the 0.5 s knob hold are local. The venue readers (the rig beat clock, cones,
cue maps, ClubRigDrops, DancePlay) all read the local deck player, so they inherit that round trip and need no club change
once MixEngine applies the DJ's own presses locally (g4 checks that the reconcile seek doesn't trip VenueStep.jumped or
re-index cue maps).

| Control or effect | Handler | Local at once | Waits on | DJ delay | Listener delay | 0.5 s hold |
|---|---|---|---|---|---|---|
| Lights follow the bass deck after a LOW swap, fader, crossfader or filter | MixPanelInput send | the knob only | server tick (MixDecks 168-170 sampled, 0.25 s) to MixShowDeckFeed to the ShowDeck/ShowAt attributes (MixVenue 183-197) to MixOnAir litAt (152) | half RTT + up to 0.25 s + half RTT; usually hidden by the 1-beat hold and the next-downbeat switch published ahead; a whole bar when it pushes the hold past a bar line or ShowAt arrives late | same | no |
| Lit deck lost (STOP, PAUSE, a fader, crossfader, EQ or filter to inaudible) | MixPanelInput send | the knob only | the at-once switch (MixShowDeck 194-202) still waits for the tick | RTT + up to 0.25 s | same | no |
| PLAY, CUE, STOP, tempo, nudge, loop, hot cue to the rig beat clock, cones, sections and cue maps | MixPanelInput | nothing | MixEngine applying the server state (344); RigClub reads TimePosition and PlaybackSpeed (582-583, 645-646) | RTT | half RTT + the sync rule | no (the club adds nothing) |
| The DJ's audio at ECLIPSE | n/a | n/a | the local chain wired to MusicEclipse's outputs (MixEngine 204-235) | RTT (MixEngine; ECLIPSE adds none) | n/a | n/a |
| LOAD to the show's prepare (VenueShow compile) | n/a | n/a | MixOnAir prepare on the server's Track attribute (76-88, 119-121) | RTT + compile | same | n/a |
| NPC dancers' tempo and beat lock | n/a | n/a | ClubLifeHold.onAir on the server state, ClubDance LockTick 0.2 s (459), AdjustSpeed replicating | RTT + up to 0.2 s | same | server-owned NPCs |
| Crowd cheer on a good blend | n/a | n/a | the server judge (at least 1 s by design) to the Crowd bus | n/a: a server outcome, kept | n/a | n/a |
| TAKE or call-up to a live panel | n/a | n/a | the Owner attribute (MixPanelAccess.mode); the show deck resets at the take, the rig dark up to 0.25 s + replication | server-only, kept | n/a | n/a |

Proposed fixes that touch g2's files: the server calls `sampled` after each accepted request as well as on the tick
(MixDecks and MixVenue; removes the 0.25 s for everyone, one rule); LOAD's prepare from the local LOAD press through a
hook in the DJ's local state (MixOnAir). Whether the DJ's own MixOnAir should predict the show deck from its local state
(the DJ's lights possibly a bar off the listeners') is a question for the director.
