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

- **The owner:** `shared/MixLocal.luau`, a pure module that keeps the DJ's own presses over the published state. The exact
  contract is "Local-first contract" below. In short:
  - per deck, each press replayed with `DeckMath.reanchor` at its press time, with the server's own rule
    `max(at, deck.anchor)` (`server/MixDecksRequests.luau:227`). `DeckMath` is what the server applies, so an accepted press
    0 to 0.3 s old publishes what the client already predicted;
  - per channel control and the crossfader, the DJ's own value. This replaces `MixPanelInputRules`' Hold (`hold`/`read`), so
    one local value serves the shown value and the sound;
  - each press kept until the server's echoed sequence number reaches it (the director's rule; there is no fixed hold);
  - `merge(published) -> MixState`, which lays the outstanding presses over the decoded state.
- **Where it lives on the client:** one instance in `MixEngine`, which `MixPanel` already calls (`setHeadphone`,
  `client/MixPanel.client.luau:402-404`), with entry points for a press and a control value. A press re-runs `apply` at once, and
  `apply`, `MixPanel`'s `getState`, MixWave's `getState` and `MixPanelInput`'s `deckState` all read the merged state. That last
  reader makes a second press inside one round trip see the first one (PLAY then PAUSE, a pad set then a jump, Loop then exit,
  two fine steps). `MixPanel` and `MixAudio` share that one `MixEngine` instance; the contract's "Where the one instance lives"
  gives the evidence.
- **Refusals the client can see.** The local apply refuses what the server would refuse from state the client holds:
  - DeckMath's own refusals (the same function);
  - an empty deck (`server/MixDecksRequests.luau:219-225`);
  - NEXT DJ (`Attr.Flag.NextDj`, read in `client/MixPanel.client.luau:210-221`);
  - read-only (`MixPanelAccess`);
  - the 8 a second transport limit, counted locally.

  Cap lock (`core.capLocked`, `server/MixDecksRequests.luau:311-316`) comes from the line's hold. **To be checked:** whether
  the client can see the exact moment it starts; it has `CapEndsAt`. A press the server still refuses shows until its echo,
  then the published state returns: one audible jump back, which is the accepted cost.
- **Files this touches:** the contract's "Ownership" table lists every file. The core of it is `shared/MixLocal.luau` (new),
  `shared/MixPanelInputRules.luau` (its Hold goes), the client glue (`client/MixEngine.luau`, `client/MixPanelInput.luau`,
  `client/MixPanel.client.luau`) and, for the echoed sequence number, `shared/MixState.luau`, `shared/MixNames.luau` and the
  server's `MixDecksRequests` and `MixDecksCore`.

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
- **The hold's end** (`shared/MixPanelInputRules.luau:246-252`): today the hold ends 0.5 s after the last touch, whether or not
  the published value has caught up. An RTT over about 0.4 s, or a value parked for the drain, therefore shows the old
  published value until the new one lands. **The rule (the director):** there is no fixed hold. Each local press is kept until
  the published state acknowledges it, through a per-player press sequence number that the server echoes in the venue's state
  (`Ack_<userId>`, written by `MixDecksCore.flush`). The local layer drops a press once the echoed number is at or past it,
  which covers a refused press as well as an accepted one. "Local-first contract" below has the exact rule.
- **HYPE** (`client/MixPanelInput.luau:313-314`): the press reaches the server one RTT later. **The rule (the director):** the
  DJ's own press shows at once on the DJ's client, and the crowd's cheer stays server-side (brief 61 item 193.5). The cheer is
  `Hype_<zone>`, which `client/DecksCheer.luau` plays for every client in earshot ("the crowd's cheer", its header), and the
  NPC glasses follow it (`docs/detail-notes/61/dj-workflow.md` "NPC crowd"). "Local-first contract" below says what the DJ's
  press shows and the one question left on it.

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

## Local-first contract

What g2 sends g4 before anyone edits a shared module. It applies brief 61 item 193 (the DJ hears and sees every press at once)
and item 193.5 (the DJ's lights instant, everyone else on the server's timing), with the director's two rules: no fixed hold
(each press is kept until the server echoes its sequence number) and HYPE shown at once on the DJ's client with the crowd's
cheer kept server-side. Paths are at origin/main `54810c80c`. Names marked (new) don't exist yet. Every value is read from its
owner (MixConfig, MixNames), never copied.

### 1. MixLocal: the DJ's own presses over the published state

`shared/MixLocal.luau` (new), pure Luau with no Roblox API. It requires DeckMath, MixBeat, MixConfig, MixJudge, MixNames and
MixState, and none of them requires it. It owns what the DJ's client has pressed and the server hasn't yet echoed. It never
sends, and it never reads an Instance.

**Types.**
- `Local`: one per bound venue session; `MixEngine` holds it (section 2).
- `Context`: what a merge and a refusal check read beside the published state:
  - `userId`;
  - `trackOf(key) -> MixJudge.TrackInfo?`: `{ analysis, duration }`, the server's `TrackInfo` shape, from the venue's analyses
    (`MixBound.tracks`): the beats feed `reanchor`'s loops, the duration a hot cue set's clamp and `MixJudge.levelsAt`;
  - `nextDj: { [deck]: boolean }`: the published `Attr.Flag.NextDj`;
  - `capEndsAt: number?`: the line strip's `CapEndsAt`;
  - `hype: boolean`: the bound venue's `MixVenues` hype.

**API.** A request is a wire table keyed by `MixNames.Field` (`MixLocal.Wire`), as `MixPanelInputRules`' builders make it;
MixLocal runs `MixState.parseRequest` on it first, so a value is clamped as the server clamps it. A refusal is a
`MixLocal.Refusal` reason, or `parseRequest`'s.
- `MixLocal.new() -> Local`: nothing outstanding. The next number is the counter plus 1, and the counter is the highest
  number given or echoed: `Ack_<userId>` stays on the venue until the player leaves the server, so a fresh Local under an old
  Ack numbers above it. MixEngine echoes once from the published state before the first press. `reset` never rewinds the
  counter (g2, 2026-11-12).
- `MixLocal.press(l, request, published, ctx, now) -> (Request?, refusal?)`, for a discrete press: Load, Play, Pause, Cue,
  CueHold, CueRelease, Sync, NudgeDown, NudgeUp, NudgeRelease, Loop4, Loop8, LoopExit, HotCueSet, HotCueJump, HotCueClear, a
  fine tempo step (a Tempo request) and Hype. A fine tempo step is a continuous verb on the server (`MixState.actOf`): it is
  not counted in the transport limit or the cap, it can be parked, and it replaces an unsent tempo-fader value of its deck.
  - It checks the refusals below against `merge(l, published, ctx, now)`.
  - If the press is allowed, it gives the request the next sequence number (`MixNames.Field.Seq`, new), keeps it, and returns
    the stamped request for the caller to send.
  - If the press is refused, it keeps and returns nothing, and nothing is sent.
  - `at` is the press time the request already carries (`workspace:GetServerTimeNow()` at the press,
    `client/MixPanelInput.luau:165-167`).
- `MixLocal.set(l, request, published, ctx, now) -> refusal?`, for a continuous value: Channel (LOW, MID, HIGH, FILTER, fader), Crossfader, or the tempo fader's
  Tempo.
  - The control's local value changes at once and is marked unsent. A newer value of the same control replaces it.
  - It refuses what the server would (NEXT DJ, not the owner, a Tempo on an empty deck), and keeps nothing then.
  - The control's key is `MixNames.controlKey(verb, deck, control)`, the server's limiter and parked key.
- `MixLocal.stamp(l, key) -> Request?`: the throttled send (`client/MixPanelInput.luau:210-217`). It gives the control's latest
  unsent value the next sequence number and marks it sent. It returns nil when nothing is unsent.
- `MixLocal.echo(l, echo, rev) -> boolean`: the server's echo (`MixNames.Echo`) beside the published state's revision (section
  1, "Echo"). It drops every settled press and returns true when anything was dropped.
- `MixLocal.merge(l, published, ctx, now) -> MixState`: the published state with every kept press replayed in sequence order,
  then every unsent value. This is the only state the DJ's client plays, draws and chooses verbs from. The replay is
  idempotent: each deck press keeps the instant it landed locally, `max(at, the merged deck's anchor)`, which is the anchor the
  server gives it (later only past `Press.WindowSeconds`). A published deck anchored strictly past that instant already holds
  the press and it is not replayed (a jump, a loop or a LOAD replayed at a later anchor would land elsewhere); one anchored at
  that instant replays it there, which changes nothing it holds (a press inside the take's hand lead, where the deck is
  anchored ahead of the press). A continuous value is absolute. The state and the echo may therefore arrive in
  either order: state before the echo shows the press once; an echo before its state keeps the press until the state lands
  (section 1, "Echo").
  SYNC's tempo and LOAD's arm-or-load are decided once at the press and kept with it.
- `MixLocal.flags(l, published) -> flags`: the published `LoadAgainUntil` and `SyncRefusedAt` with the local ones
  over them: LOAD AGAIN armed by a local press, and a SYNC that found no tempo locally.
- `MixLocal.hypedAt(l) -> number?`: the press time of the last local HYPE (section 1, "HYPE").
- `MixLocal.pending(l) -> number`: the presses and values kept, sent or not.
- `MixLocal.reset(l)`: drops everything.

**What each control applies at once** (the audit's rows 1 to 10). Each replay goes through the same function the server
applies, so an accepted press publishes what the client already shows:
- PLAY, PAUSE, CUE, CueHold, CueRelease, the nudges, Loop4, Loop8, LoopExit and the hot cues: `DeckMath.reanchor(deck, t,
  change)` with `t = max(at, deck.anchor)`, the server's rule (`server/MixDecksRequests.luau:227`). Loops take the track's beats;
  hot cue sets take its duration.
- A held nudge past `DeckMath.nudgeEndsAt` is released in the merge at that time, as the server's tick does
  (`server/MixDecksWatch.luau:45-47`).
- SYNC: the tempo from `DeckMath.syncTempo` (new). That function is the server's `syncTempo` arithmetic
  (`server/MixDecksRequests.luau:200-211`) moved into `shared/DeckMath.luau`, taking both tracks' own BPM (`MixBeat.bpmOf`) and
  the other deck. The server calls it too. No tempo: nothing changes and the local `SyncRefusedAt` is set to `at`.
- The tempo fader and the fine steps: the absolute Tempo value, through `reanchor` at `t`.
- LOW, MID, HIGH, FILTER, the channel faders and the crossfader: the absolute value on the merged channel or the shared
  crossfader.
- LOAD:
  - on a deck that isn't audible, `reanchor` Load. The level is measured by `MixJudge.levelsAt` (new: the server's
    `Core.levels`, `server/MixDecksCore.luau:109-118`, moved into `shared/MixJudge.luau` with its unanalysed level, so both
    sides call one function) above `MixConfig.Silence.Audible`;
  - on an audible deck, the local LOAD AGAIN TO REPLACE is armed until `at + Load.ReplaceSeconds`, and a second press of the
    same track inside that time loads it;
  - the engine sets the AudioPlayer's Asset from the merged track, so the fetch starts at the press.
- HYPE: no state changes. `hypedAt` records the press (section 1, "HYPE").
- PHONES and the headphone level stay where they are: local, never sent, outside MixLocal.

**Refusals mirrored** (a refused press is neither applied nor sent):
- DeckMath's own (the same function);
- an empty deck for a transport verb (`server/MixDecksRequests.luau:219-225`);
- a deck the player doesn't own in the merged state; the crossfader and HYPE go to either owner (`mayDo`, `:137-149`);
- NEXT DJ on that deck (`ctx.nextDj`, `:304-310`);
- the cap: a transport verb other than Hype once `now >= ctx.capEndsAt` (`:311-316`). The line sets `capLocked` when
  `now - turn.startedAt >= MixLineData.capSeconds(line)` (`shared/MixLineHolds.luau:76-80`) on its own tick, so the server locks
  at or a tick after that moment and the local refusal can only lead it;
- HYPE where `ctx.hype` is false (`server/MixDecksEnv.luau:162`);
- the transport limit: `MixConfig.Rate.TransportPerSecond` presses in any rolling second, counted over this client's own press
  times with the server's slot rule (`server/MixDecksRequests.luau:105-112`). Releases of a held CUE or nudge are never
  counted;
- `MixConfig.Load.GapSeconds` per deck, over this client's own LOAD times;
- a LOAD of a key `ctx.trackOf` doesn't know (the server's `env.track`).

The read-only panel (`MixPanelAccess`) already stops the press before MixLocal (`client/MixPanelInput.luau:332`). A press the
server still refuses, which the client couldn't see coming, rolls back at its echo: the merge loses it, so the published state
shows. That is one jump back, the accepted cost.

**Echo: the server acknowledges each press, and the local press ends there.** The director's rule replaces the 0.5 s hold.
- **On the wire:** every MixDecks verb carries `seq`, `MixNames.Field.Seq` (new): a whole number from 1, one counter per client
  session. `MixState.Shape` and `buildRequest` (`shared/MixState.luau:80-129`, `:361-397`) add it to every MixDecks verb's
  shape. `MixLineArgs.parse` ignores it; the line's verbs carry none.
- **What the server writes:** on the venue's state Configuration, in each `Core.flush` (`server/MixDecksCore.luau`):
  - `Rev` (`MixNames.Attr.Rev`): the state's revision, a whole number the flush raises whenever a state or flag key changes,
    never lowered;
  - `Ack_<userId>` (`MixNames.Attr.ack(userId)`): one string attribute per player, `MixNames.Echo` (`seq/rev/parked`, encoded
    and decoded there), so its parts can't replicate apart. `seq` is the highest sequence number the server has processed from
    that player, whether accepted, refused or parked; `rev` is `Rev` once it was processed, so the press is in every published
    state at or past it; `parked` is the lowest sequence number among that player's continuous values parked for the drain
    (`server/MixDecksRequests.luau`), or `MixNames.Encoding.NoSeq` with none parked. Requests arrive in order on one
    RemoteEvent, so the processed numbers only rise.
  - **Order:** the state and flag keys go in one `Env.publish`, then `Rev` and the echoes in a second, after every key `Rev`
    covers. A refusal changes no state, so its echo carries the `Rev` already published.
- **Every exit of `Requests.run` echoes** (`server/MixDecksRequests.luau:286-340`):
  - a release from a non-owner (`:294-296`), the read-only lock (`:297-303`), NEXT DJ (`:304-310`), the cap (`:311-317`), not
    the owner (`:318-324`), the transport limit (`:325-334`) and `perform` returning false (`:336`) each set `Ack` and flush;
  - a parked continuous value sets `Ack` and records its number in the echo's `parked`. A newer value of the same control
    replaces the parked number;
  - `drain` (`:351-357`) applies a parked value, clears its number from `parked` and flushes.
  - `Requests.handle` reads `seq` before the shape check (`:342-349`), so a request refused by `parseRequest` is echoed too when
    its `seq` reads.
- **What never reaches `run`:** a request with no venue (`server/Mix.server.luau:326-328`) or with no decks handler
  (`:330-333`). Both happen only when the player owns no deck in a built venue, and then the client's reset (below) has already
  dropped its presses.
- **The client's drop rule** (`MixLocal.echo`; the director's rule, 2026-11-12: an echo that arrives before its state keeps the
  local press until a published state carrying it, or a later one, is seen):
  - nothing is dropped while the published `Rev` is behind the echo's `rev`; every pass of the engine echoes again, so the
    presses settle on the pass where that state lands. The counter still rises to the echo's `seq`;
  - then a press numbered at or below the echo's `seq` is dropped;
  - except a continuous value numbered at or above a set `parked`, which stays until `parked` passes it. Continuous values are
    absolute, so replaying one over a state that already holds it changes nothing;
  - an unsent value is never dropped by an echo;
  - a refused press's echo carries the `Rev` the client has seen (or one already in flight), so it drops, and rolls back, as
    soon as that state is there;
  - transport presses are never parked, so the echo's `seq` settles them exactly.
- **Reset** (`MixLocal.reset`, by MixEngine): on a change of venue (the session's end, `client/MixEngine.luau:372-392`) and
  when the published state shows the player owns neither deck. There is no timer.
- **Leaving:** `decks:forget` (`server/MixDecks.luau`) removes the player's `Ack_`. `Core.flush` only publishes keys that
  are present, so MixDecksCore drops them from `sent`, and the Env clears them with `Env.unpublish(keys)` (new;
  `SetAttribute(key, nil)` at runtime, recorded by the test fake).
- **Arrival order:**
  - the server writes the state change and then the echo that acknowledges it in one flush, in one frame;
  - the client reads a burst of attribute changes in one deferred pass, in this order: decode, `echo`, `merge`, then the change
    signal. `MixEngine.apply` (`client/MixEngine.luau:344`) runs once per burst, deferred as the panel's decode already is
    (`client/MixPanel.client.luau:792-797`);
  - **to be checked in the two-client Play (the residual):** the echo can't run ahead of its state, but `Rev` is still one
    attribute among the state's keys: the guard holds only while `Rev` doesn't replicate ahead of another key of its own flush,
    which the write order (`Rev` after them) is there to keep. An assumption, not a fact, until the Play shows it.
- **The press time against the server's window:** an accepted press keeps `at` when it is 0 to `Press.WindowSeconds` old
  (`DeckMath.acceptPress`). When the server uses its receipt time instead (a one-way trip over that window), the echo drops the
  local press, and the engine's sync rule seeks to the published position. That is the only correction the DJ hears, and only
  at that ping. A reconcile goes through `MixAudioRules.sync` unchanged, and a late press always seeks: its error is at least
  `Press.WindowSeconds` x speed, over `Listener.SeekSeconds`.

**HYPE** (the director's rule, brief 61 item 193.5).
- On the DJ's client, the press shows at once as the HYPE button's own pressed look, which needs no server. The boards give
  HYPE no lit or cooldown state (`docs/detail-notes/61/dj-ui/States.dc.html` lists it only as a button).
- MixLocal keeps `hypedAt` for any DJ-side effect that needs the press time.
- The cheer is `Hype_<zone>`, which `client/DecksCheer.luau` plays for every client in earshot (its header: "the crowd's
  cheer"). With it come the NPC glasses (`docs/detail-notes/61/dj-workflow.md` "NPC crowd") and `HypeGap`
  (`DeckRules.hype`, `studio/services/ReplicatedStorage/DalbitWork/DeckRules.luau:29-36`, checked in
  `studio/services/ServerScriptService/DalbitWork/Decks.luau:75-90`). All of these stay server-side and server-timed, so
  `DecksCheer.luau` and `DeckRules.luau` don't change under this rule.
- **Open for g2:** whether the DJ's own client should also hear that cheer at once. If so, `DecksCheer` plays it on
  `MixEngine.changed` when `hypedAt` is new and a client-side `DeckRules.hype` allows it, and skips the server's echo of the
  same HYPE. The server can still refuse it (`DeckRules.apart(d.booking)`, `Decks.luau:77`), and then only the DJ would hear it.

### 2. Where the one instance lives and who reads the merged state

**One shared `MixEngine` instance (settled).** `MixPanel.client.luau` and `MixAudio.client.luau` are both Scripts with
RunContext Client in `ReplicatedStorage.DalbitPlayer` (their `.meta.json`; `default.project.json:6` sets `emitLegacyScripts`
false, so every `.client.luau` there is one), and no Actor holds them. The repo already relies on module state shared between
such scripts: `EmoteWheel.client.luau:851` calls `ProfileState.openShop`, and `MoonHud.client.luau:397` answers on
`ProfileState.shopAsked`, a BindableEvent in that module (`client/ProfileState.luau:80-83`). That is precedent, not a test of
this pair, and the two-client Play confirms it. If it ever failed, the bridge would be Player attributes, as PHONES uses today
(`client/MixEngine.luau:96-104`, `:345-349`).

**`MixEngine` holds one `MixLocal` per venue session**, made in `run` (`client/MixEngine.luau:185`) and dropped with the
session. Its API is keyed by the venue's chain folder, as `deckPlayer` is (`:77`):
- `MixEngine.press(container, request) -> Request?`: `MixLocal.press` with the session's published state and Context, then one
  `apply` at once; returns the stamped request (nil: refused locally, nothing to send).
- `MixEngine.set(container, request)` and `MixEngine.stamp(container, key) -> Request?`: the continuous value at once (then
  `apply`), and the throttled send.
- `MixEngine.state(container) -> MixState?`: the merged state. It is the published state when nothing is kept or the player
  owns no deck, and nil while that venue's chain isn't built.
- `MixEngine.flags(container) -> flags?`: `MixLocal.flags` over the published flags.
- `MixEngine.pending(container) -> number`: 0 for a non-owner and while no chain is built.
- `MixEngine.changed`: a BindableEvent's Event, fired with the container after every change of the merged state: a local press
  or value, a published burst, an echo, a reset.

**Readers:**
- **The audio:** `apply` builds its targets from `MixLocal.merge`, not the raw decode (`client/MixEngine.luau:321-342`).
- **The panel:**
  - `MixPanel.client.luau` drops its own decode (`:745-764`, `:789-797`) and reads `MixEngine.state` and `MixEngine.flags` on
    `MixEngine.changed`;
  - it repaints at once on that signal, not only on its tick (`:635-660`);
  - its `send` (`:373-380`) fires the request `MixEngine.press` returns.
- **The verb choice:** `MixPanelInput`'s `deckState` (`client/MixPanelInput.luau:153-159`) reads the merged state, so
  `playVerb`, `cueVerb`, `padVerb`, the loop exit and `stepTempo` see the DJ's own last press.
- **The continuous controls:** `apply` (`:170-193`) calls `deps.set` in place of `view.setValue` and the hold, and `flush`
  (`:210-217`) sends what `deps.stamp` returns.
- **MixWave:** unchanged; its `getState` is the panel's, so it gets the merged state.
- **`MixPanelView.setPublished`:** reads the merged value directly. `extras.held` and `MixPanelInputRules`' `Hold`, `hold` and
  `read` go, and so does `MixConfig.Press.LocalHoldSeconds`.
- **`MixOnAir`:** section 3.

### 3. Instant lights for the DJ (brief 61 item 193.5)

On the DJ's client only, the show deck is predicted from the merged state, by `MixShowDeck`'s own rule. Listeners, the venue's
stage hold and the NPC dancers keep the server's `ShowDeck`/`ShowAt` and their own server timing.

- **Module:** `client/MixOnAir.luau` changes (g4's implementer). While this client is bound to the venue (`here`) and
  `MixEngine.pending(names.audio) > 0`:
  - it runs its own `MixShowDeckFeed` over `MixEngine.state(names.audio)`, sampled on each `MixEngine.changed` for that
    container and every `MixConfig.Judge.SampleSeconds` while presses are kept;
  - its `litAt` (`client/MixOnAir.luau:152`) reads the local feed's `showDeck`/`showAt`;
  - once `pending` returns to 0 (every press echoed), it drops the local feed and reads the published `ShowDeck`/`ShowAt`
    again. The server samples after each accepted press (section 4), so the published values already hold the press then.
- **The track key** MixOnAir returns beside the deck's player (`:156`) and the LOAD prepare (`:76-88`, `:119-121`) read the
  merged state's track while `here`, on `MixEngine.changed`. A local LOAD therefore starts the show's compile at the press.
  - **To be checked by g4:** the cost of preparing a LOAD the server then refuses.
- **The seed:** a local feed starts from the published switch, not Dark: `MixShowDeckFeed.seed(feed, showDeck, showAt, now)`
  (new), with the matching `MixShowDeck` state entry (new). This is g2's edit in `shared/`, specified with g4. A feed that
  started Dark would pick the leading deck at once and could disagree with a switch the server holds.
- The DJ's lights may then switch up to a bar before the listeners'. Item 193.5 accepts that ("Instant for the DJ").

### 4. The server

- **One continuous limit per control** (`server/MixDecksRequests.luau`): the limiter's act for Tempo, Channel and Crossfader
  becomes `ACT_CONTINUOUS` joined to the request's control key (its `pendingKey`, `:278-284`). Each control gets its own gap of
  `1 / Rate.ControlPerSecond` (`:80-91` names one act per control key).
- **The show deck after each accepted press** (`server/MixDecks.luau`, `server/MixDecksRequests.luau`):
  - `run`'s accepted branch (`:336-339`) and `drain` call one `accepted(player)` callback from MixDecks;
  - that callback calls `deps.sampled(core.state, now)` while `core.active` (as the tick does, `server/MixDecks.luau:168-171`),
    then `deps.onRequest(player)`;
  - `sampled` is only MixVenue's show deck feed (`server/MixVenue.luau:281-283`, `:327`), so `MixVenue` doesn't change;
  - the feed's `ShowDeck`/`ShowAt` and the flush's state and echo are set in the same handler, in one frame.
- **The echo:** section 1, "Echo" (`MixDecksRequests`, `MixDecksCore`, `MixDecksEnv`, `MixDecksTypes`, `MixDecks.forget`).
- **The LOAD compile hook:** client-side, in MixOnAir (section 3). The server publishes the track as it does today.

### 5. Ownership

The owners are g2's ruling (2026-11-12): g2 owns DalbitMix's shared modules, `MixEngine`, `MixAudio`, `MixBound`, the panel,
`MixWave`, `MixDecks`, `MixDecksRequests` and DalbitWork's HYPE; g4's implementer edits `MixOnAir`.

The area files say otherwise in places, and they need updating:
- `docs/builders/mb2.md` and `docs/builders/mb1.md:16` name mb1 as DalbitWork's owner, and `mb1.md:111` has g3 editing
  DalbitWork.
- `docs/builders/mb4.md:46-47` lists `MixShowDeck`, `MixShowDeckFeed`, `MixBind`, `MixBound` and `MixOnAir` as g4's landing.

| File | Change | Owner (ruling) | Edits it |
|---|---|---|---|
| `shared/MixLocal.luau` (new) and `shared/tests/mix_local.luau` (new) | the local layer and its tests | g2 | g2 |
| `shared/MixState.luau`, `shared/tests/mix_state.luau` | `seq` on every MixDecks verb; read first for the echo | g2 | g2 |
| `shared/MixNames.luau`, `shared/tests/mix_names.luau` | `Field.Seq`, `Attr.ack`, `Attr.Rev`, `Echo`, `Encoding.NoSeq`, the shared control key | g2 | g2 |
| `shared/MixConfig.luau` | `Press.LocalHoldSeconds` removed | g2 | g2 |
| `shared/MixPanelInputRules.luau`, `shared/tests/mix_panel_input.luau` | Hold removed | g2 | g2 |
| `shared/DeckMath.luau`, `shared/tests/deck_math.luau` | `syncTempo` | g2 | g2 |
| `shared/MixJudge.luau`, `shared/tests/mix_judge.luau` | `levelsAt` with the unanalysed level | g2 | g2 |
| `shared/MixShowDeckFeed.luau`, `shared/MixShowDeck.luau`, their tests | `seed` and its state entry | g2 (mb4.md:46 lists them as g4's landing) | g2, specified with g4 |
| `client/MixEngine.luau` | the instance, the API, the deferred apply on the merged state | g2 | g2 |
| `client/MixPanel.client.luau`, `client/MixPanelInput.luau`, `client/MixPanelView.luau` | read the merged state; press, set and stamp through MixEngine | g2 | g2 |
| `client/MixWave.luau`, `client/MixAudio.client.luau`, `client/MixBound.luau` | unchanged | g2 | none |
| `client/MixOnAir.luau` | the DJ's local show deck; the track and LOAD prepare from the merged state | g4 (mb4.md:47) | g4's implementer |
| `server/MixDecksRequests.luau`, `server/MixDecksCore.luau`, `server/MixDecks.luau`, `server/MixDecksEnv.luau`, `server/MixDecksTypes.luau`, `server/tests/mix_decks.luau` | the echo, the per-control limit, the sample after a press, `unpublish` | g2 | g2 |
| `server/MixVenue.luau`, `shared/MixVenues.luau` | unchanged | g4 | none |
| `client/DecksCheer.luau`, `studio/services/ReplicatedStorage/DalbitWork/DeckRules.luau` | unchanged under the HYPE rule as read; `DecksCheer` changes only if g2 answers yes to the open question in section 1 | g2 (ruling; mb1.md:16 names mb1) | g2 if changed |
| `client/HallPulse.client.luau` | reads `MixEngine.state` for the owning DJ (instant hall lights, 193.5), the published state otherwise; `shared/HallPulseRules.luau` unchanged | g2 | g2 (I3) |
| `shared/MixLocalSession.luau` (new) | the pure core MixEngine wraps: decode, echo, reset, merge, flags, targets, lights | g2 | g2 (I3) |
| `docs/detail-notes/61/dj-workflow.md` section 3 "Press latency", last bullet | the 0.5 s hold becomes the echo rule | g2 | g2 |

**Overlap with gust-sky:**
- gust-sky's frame branches `gust-sky-66-frame` and `gust-sky-66-frame-c` edit `shared/HallPulseRules.luau`, its test,
  `client/HallPulse.client.luau` and `studio/services/ServerScriptService/DalbitWork/FrontJobs.luau`. `gust-sky-66-frame-b`
  and `-d` touch none of these files.
- This contract edits none of the four. It overlaps only if the question below is answered yes.
- The hall's lights (`HallPulse`) read `MixEngine.state` on the owning DJ's client (g2's answer, item 193.5's instant
  lights for the DJ); gust-sky's one line in `insideGate` is left as it is.

Stale 0.5 s sources for g2 to bring to the echo rule with the implementation:
- `MixConfig.Press.LocalHoldSeconds` and its uses (`MixPanelInputRules`, `MixPanelInput`'s header);
- `docs/detail-notes/61/dj-workflow.md` section 3 "Press latency";
- brief 61 item 193.2 (`docs/prompts/61-monetization.md`), which quotes that design. A brief records the user's words, so it
  gets the director's note, not a rewrite.

### 6. Offline tests: each local apply needs no server reply

These are `luau` suites under `shared/tests/` and `server/tests/`, with fakes as today. Each one proves its point without any
published change after the press.

- **`mix_local.luau` (new), every control in the table applies with no reply.** Each case presses or sets once over a
  published state that then stays the same. It checks `merge` and `MixAudioRules.targets(merge(...))`, the targets the engine
  plays:
  - PLAY: playing, the target's position runs from `at`;
  - PAUSE: stopped at the position at `at`;
  - CUE on a paused deck sets the cue; CUE on a playing deck returns and stops; CueHold previews; CueRelease returns;
  - HotCueSet, HotCueJump and HotCueClear (clear only on a paused deck);
  - SYNC: the other deck's tempo through `DeckMath.syncTempo`; with no tempo, the local `SyncRefusedAt`;
  - the tempo fader and a fine step: the target's speed and pitch;
  - NudgeUp, NudgeDown, NudgeRelease, and the release at `nudgeEndsAt` with no press;
  - Loop4, Loop8 and LoopExit: the position wraps inside the loop's beats;
  - LOW, MID, HIGH and FILTER on each channel: the target's EQ dB and filter pass;
  - each channel fader: the target's fader;
  - the crossfader: each deck's `crossGain`;
  - LOAD: on an inaudible deck, the track loaded at `at`; on an audible deck, the local LOAD AGAIN is armed and the same
    track's second press inside `Load.ReplaceSeconds` loads it;
  - HYPE: `hypedAt` set, no state changed.
- **Two quick presses inside one round trip both act.** With no published change between them, the verb functions read the
  merged deck:
  - PLAY then PAUSE: `playVerb` gives Pause on the second;
  - two fine tempo steps: two steps of `Tempo.TouchStep`;
  - a pad set then a press of the same pad: `padVerb` gives HotCueJump;
  - LOOP 4 then LOOP 4 again: LoopExit, so the loop is gone.
- **The echo:**
  - an echo at or past a press drops it and the merge is the published state;
  - an echo below a later press keeps that press;
  - an echo ahead of its state (its `rev` past the published `Rev`) keeps PLAY, a loop and a jump until the state at that
    `rev` lands, then the merge is that state;
  - a refused press (the echo at the `Rev` already seen, no state change) rolls back to the published state at once;
  - a continuous value at or above `Parked` survives an echo past it, and goes when `Parked` passes;
  - an unsent value survives any echo;
  - `reset` drops everything;
  - replaying a kept continuous value over a published state that already holds it changes nothing.
- **Reconcile:** the server's own `Requests` path, given the stamped request (fakes as in `server/tests/mix_decks.luau`),
  publishes a state whose deck equals the local merge's at the same server time, for every transport verb. When the server
  uses its receipt time (a press over `Press.WindowSeconds` old), the merge after the echo is the published state.
- **The mirrored refusals:**
  - each is refused locally and sends nothing: an empty deck, a deck not owned, NEXT DJ, the cap (`now >= capEndsAt`), HYPE at
    a venue without hype, the ninth transport press inside a second, a second LOAD inside `Load.GapSeconds`, and DeckMath's
    own (CueHold while playing, HotCueJump on an empty pad);
  - CueRelease and NudgeRelease of a held CUE or nudge are never refused by the count.
- **`mix_state.luau`:** `seq` required on every MixDecks verb (a whole number from 1); the line's verbs carry none; a refused
  shape still yields its `seq` for the echo.
- **`mix_decks.luau` (server):**
  - an accepted press publishes the state, then the raised `Rev` and the echo at it;
  - each refusal exit in `run` (`:294-336`) and a parse refusal with a readable `seq` publishes the echo alone, at the `Rev`
    already published;
  - a parked continuous value sets the echo's `parked`, and the drain clears it;
  - two controls in one frame both apply at once, with no drain (the per-control limit);
  - an accepted press calls `sampled` before the next tick;
  - `forget` unpublishes the echo.
- **`mix_show_deck_feed.luau` and `mix_show_deck.luau`:**
  - a feed seeded from a published switch keeps it, Showing or Pending, exactly as the server's would;
  - a PAUSE of the lit deck in the merged state switches at once (Lost);
  - a sample between ticks changes nothing a tick wouldn't.
- **`deck_math.luau` and `mix_judge.luau`:** `syncTempo` and `levelsAt` give the server's own values (the cases the server's
  suites cover today, moved).
- **What only the two-client Play measures** (E6, and the HALL DJ's):
  - the DJ's own response with no server delay;
  - listeners within the sync rule;
  - one server frame's attributes arriving in one client frame;
  - the shared `MixEngine` instance.
