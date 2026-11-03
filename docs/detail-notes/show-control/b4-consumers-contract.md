# b4 item 20 contract: the shared beat for the club's consumers (brief 41 answers 15, 21, 22)

Goal: the camera shake, the DJs, the dancers (NPC crowd and players' own dances) and the club NPCs take their
musical timing from the show's canonical beat (b3's Show/Beat over Show/TrackData) and its semantic events
(b3's Show/Semantic), never from the lighting clock. Look and behaviour otherwise stay. Each consumer has a Kit
switch that hands it back to today's timing at once.

## Base
- Every implementer branches from `b4-41-beat` (worktree /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b4-41) into its
  own worktree and branch (names in each brief). Commit there; never commit to b4-41-beat; b4 merges.
- b3's contracts are on b4-41-beat: studio/club/client/Show/RoomTypes.luau exports BeatClock, BeatSample,
  SemanticParams, AccentPolicy, SemanticEvent, SemanticState, SemanticStream; Show/RoomNames.luau exports
  SemanticKind = phrase | section | scene | peak | energy | accent. Show/Beat.luau and Show/Semantic.luau (b3) are
  coming; their API:
  - Beat.build(analysis: ShowTypes.TrackAnalysis, beatsPerBar: number) -> Outcome<BeatClock>
  - Beat.newSample() -> BeatSample; Beat.sample(clock, songTime, out) -> boolean (false on non-finite time); fills
    beat (musical beat number), beatIndex, phase (0..1 in the beat), bar, beatInBar (0-based), barPhase, period
    (seconds per beat there), phrase. Allocates nothing.
  - Semantic.build({ analysis, clock, score: ShowScore?, cues: {Cue}?, params: SemanticParams }) -> Outcome<SemanticStream>
    (score nil: no scene events; cues nil: no peak events)
  - Semantic.events(stream) -> { SemanticEvent } (for Show/EventCursor), Semantic.window(stream, fromSec, toSec)
    (stateless, (from, to]), Semantic.newState() / Semantic.at(stream, songTime, out) -> boolean.
  - Events: a `section` event at every analysis section start with its label (drops included); a `peak` event at
    every drop cue of the cue list passed in, with peak = energy, major = the cue's peak flag, selected on one drop
    per track. ids are stable; recovery is skip_on_seek.
- Show/EventCursor.luau (existing) is the one cursor: new(events), cursor.advance(epoch, position, discontinuity),
  cursor.reset(epoch, position). A join, seek or new epoch never replays.

## The shared module (implementer A owns it): studio/club/client/ClubBeat.luau
ReplicatedStorage.DalbitClub.ClubBeat. Pure `--!strict`, no Roblox API, every value passed in, so server and client
both require it. API (exact; B to E code against it):

```
export type Track = {
    key: string,
    bpm: number,            -- the track's nominal tempo: Kit.ClubLife.Tempo[key] when set, else the analysis's own
    clock: RoomTypes.BeatClock,
    stream: RoomTypes.SemanticStream,
    zero: number,           -- the musical beat number of the grid's zero: the first downbeat (bar 0's start)
}
export type Deps = {
    tracks: { [string]: ShowTypes.TrackAnalysis },   -- Show/TrackData
    tempo: { [string]: number },                      -- Kit.ClubLife.Tempo
    beatsPerBar: number,                              -- Kit.ClubLife.BarBeats
    params: RoomTypes.SemanticParams,                 -- accent nil (b3: optional; no accent events)
    cuesOf: (key: string) -> { Cue }?,                -- the track's drop cues: ClubCues.parse of the published CueMap_<key>
}
ClubBeat.new(deps: Deps) -> Source
source:track(key: string?) -> (Track?, string?)   -- built once per key and cached; nil plus a reason when the key is
                                                     -- nil, has no TrackData, or a build fails (caller warns once, falls back)
ClubBeat.beats(track, seconds) -> number?    -- beats since the grid's zero at song seconds (BeatMap beat - zero); nil
                                             -- when non-finite. Callers use `% 1` for the beat's phase, `% BarBeats` etc.
ClubBeat.timeAt(track, beats) -> number?     -- inverse of beats (song seconds of a grid beat)
ClubBeat.sample(track, seconds, out: BeatSample) -> boolean   -- Beat.sample
ClubBeat.state(track, seconds, out: SemanticState) -> boolean -- Semantic.at
ClubBeat.phrases(track) -> { number }        -- the song seconds of each phrase start (clock.phrases through timeAt)
ClubBeat.follow() -> Follower                -- seek-safe event follower over the current track
follower:step(track: Track?, seconds: number, now: number, paused: boolean, seekJump: number) -> { SemanticEvent }
    -- the events crossed since the last step, via EventCursor; a new track (key change or restart), a seek (seconds
    -- off where the last step and the time since put it by more than seekJump; paused: off the last seconds) or a
    -- first step resets the cursor: within seekJump of the track's start it fires the events from 0 (CueClock's
    -- rule), joined further in or after a seek it returns nothing (no replay). Shared frozen empty list when none.
ClubBeat.isPeak(e) / ClubBeat.isMajor(e) / ClubBeat.isDrop(e) -> boolean   -- kind peak; peak with major; section drop
```

## Kit (implementer A adds; additive, read by no Build constructor)
`Kit.ClubLife.ShowBeat = { Shake = true, Djs = true, Dancers = true, Npcs = true, EnergyStep = <A picks, commented>,
MaxLate = <A picks> }` and the Client entries ClubLife publishes as ReplicatedStorage.ClubLife attributes:
`ShowBeatShake, ShowBeatDjs, ShowBeatDancers, ShowBeatNpcs` (booleans). Names in ClubClientNames / ClubLifeNames.
Switch meaning: true = the shared beat; false = today's timing, unchanged code path.
- Shake: ClubShake.  Djs: DjGear/DjPlan (client) and the DJs' deck dances on the server (ClubLifeMusic.djBeat).
- Dancers: DanceTempo grid for the NPC crowd (ClubDance/DanceCrowd), DanceBounce, players' DancePlay.
- Npcs: the server drop signal (hype DJ jumps, moments, glowstick throws) and the B2B phrase grid.

## Song position
Every consumer uses Transport.at(TrackStart, PausedAt, GetServerTimeNow()) (DanceTempo.track), never
music.TimePosition.

## Rules (every implementer)
- No magic strings (names from the constant tables), `--!strict`, typed APIs, small modules, no globals, explicit nil
  checks with one warning (ClubWarn) on a fallback, every connection tied to a lifetime.
- Existing APIs stay as they are; add beat-domain siblings beside them. Off-switch path = today's code, unchanged.
- New files start at 0 on every gate count. No gate tampering of any kind (CLAUDE.md "Gate tampering is forbidden").
- No deletes or renames of mapped files. No `git stash`. Write only in your own worktree or the scratchpad.
- No heavy runs: only `python3 studio/gates/run_suites.py --only <suite>` for your suites, and per-file luau-lsp /
  selene / StyLua on your changed files (CLAUDE.md "luau-lsp"), no new diagnostic. Long runs in background with a
  Monitor that runs its own job and ends on DONE.
- Never touch Studio, HttpEnabled, or load code over HTTP.
- Each module's header comment is its contract: update it.
