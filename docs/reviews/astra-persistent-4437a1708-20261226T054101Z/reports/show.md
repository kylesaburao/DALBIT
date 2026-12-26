# Show review

Started 2026-12-26 05:42:14 UTC. Earliest completion 2026-12-26 06:27:14 UTC (+2700 seconds).

Assignment covers club, music and shows on main at 4437a1708.

**05:43:36 UTC** Verified main at 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78 with no tracked working changes. Reviewed the current contracts in docs/ops/rules.md and studio/Workspace.README.lua sections 1–4, 14 and 17. Mechanical Perl pass on inventory.tsv show paths read 33,624,988 bytes in 1,104 files, no empty or NUL files. Of 1,044 Luau files, 1,006 start with --!strict, 397 are under tests. A token match for shared is not evidence of a global. Tracing DalbitMix queue and playback next, with club, sound, light and tools checks still open. A required initial memory registry keyword lookup surfaced historical titles only for orientation. I set those aside and did not consult any rollout or prior review.

### SHOW-01 | High | Confirmed | Bug | A DJ can be paid for a turn that loses its running vote

**DJ line, empty queue.** The rule in `docs/detail-notes/61/dj-workflow.md:344–348` says a running vote finishes and a pass “still forfeits SHIFT and bars the DJ”. In `studio/services/ReplicatedStorage/DalbitMix/MixLineTurn.luau:42–54,97–125,183–201`, `rollover` emits `outcome = Outcome.Completed` and `carryOn = true` before assigning `vote.turn = fresh` and marking that new turn's vote spent. This bypasses `finish`'s `TurnPending` handling at lines 74–94. `studio/services/ServerScriptService/DalbitMix/MixLineApply.luau:381–416` immediately calls `payGoodSet` for qualifying grades and `renewShift`. That pays and saves an eligible DJ's old shift through `studio/services/ServerScriptService/DalbitWork/DeckSeats.luau:81–83,103–108`, `WorkShifts.luau:246–265` in the same directory and `studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau:82–111`. A later pass forfeits only the fresh shift via `studio/services/ReplicatedStorage/DalbitMix/MixLineVote.luau:116–140`.

**Verification.** Trace the existing `studio/services/ServerScriptService/DalbitMix/tests/mix_line_panel_server.luau:218–245` clock without the queued successor. With two songs counted and the third louder from second 91, start a vote at second 120 with two YES of three needed. Count the third at 121. Change louder deck at 123, then receive the last YES at 125. The previous turn has already paid although the vote remains open until 150. The handover test always joins player 2, taking the guarded branch. Running that file and `studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau` with Luau passed 10 and 45 cases. This is a branch trace, not a live payout measurement.

**Direction.** Keep settlement attached to the voted turn across a same-DJ rollover. Regression should exercise pass and timeout with no waiter, inspect the clock-out reason, saved shift, great-set count and next turn's ballot. Medium complexity across MixLineTurn, MixLineApply and DeckHooks because the same person holds both turns and must have exactly one live booking.

### SHOW-02 | High | Confirmed | Bug | Staff removing the stadium or club DJ can bar the hall DJ instead

**Staff MUSIC panel and venue control.** `studio/build/Kit.luau:1914–1915,13028–13038` supplies the four zone tabs. All three DJ venues are enabled in `studio/services/ReplicatedStorage/DalbitMix/MixVenues.luau:204–206,230–232,256–258`. `studio/sound/Playlists.luau:194–200,767–771` publishes `Handed_<zone>` for each. `studio/sky/client/PanelMusic.luau:74–84,192–200,236–240` displays REMOVE DJ and REMOVE AND BAR in each handed zone. The handler reads the selected zone to monitor the pending button but sends only `ui.ask(N.Request.Dj, if index == 1 then HallDj.Value.Remove else HallDj.Value.Bar)`. `studio/sky/SkyDj.luau:52–56` and `studio/services/ServerScriptService/DalbitWork/DeckHooks.luau:177–184` pass only staff and bar. The sole binding at `studio/services/ServerScriptService/DalbitMix/Mix.server.luau:393–395` is `hall.line.remove(bar)`.

**Repro and impact.** With a player at the hall and another at HANMADANG, select the stadium MUSIC tab and press REMOVE AND BAR. The wrong player or pair forfeits SHIFT and receives a 15-minute hall bar, while the stadium DJ continues. When the hall is empty no one is removed. The same path applies to ECLIPSE. I traced the value to the handler and ran the existing Luau hall-DJ tests, 4 passing for value, chat and refusal behavior. They do not route simultaneous venues.

**Direction.** Carry a validated target from the selected row through the staff and work contracts to the corresponding line. Test the three tabs with concurrent DJs, no hall DJ and a stale handoff. Medium complexity. Preserve staff authorization and the existing chat command's target semantics.

**05:45:43 UTC** Verified the vote settlement distinction between incoming handover and rollover, and traced per-zone staff actions through sky, work, sound and mix to their bound line. Basic argument and handover tests all passed. Rejected the global-state token hits after checking that shared was a local, a parameter or prose. Investigating B2B departures, the player line's tick cost and deck state changes next.

**Additional verification for SHOW-01.** I replayed that timeline directly in the Luau REPL via stdin against the real `MixLineRules` and `MixConfig`, with five people present. The event trace was `TurnEnd 1 Completed true` at 123, the vote target's start changed to 123, then `VotePassed 1` and `TurnEnd 1 Forfeit 0` at 125. This reproduces the two different turn outcomes. The downstream currency evidence remains a source trace.

### SHOW-03 | High | Confirmed | Bug | Leaving the decks can remove the subject of an active skip vote

**DJ line moderation.** A vote covering a pair must finish and bar both on a pass, per `docs/detail-notes/61/dj-workflow.md:344–348`. In `studio/services/ReplicatedStorage/DalbitMix/MixLineTurn.luau:64–87,245–265`, `leavePair` retains the departure only with `t.handover`. Otherwise a host leaving emits `HostLeft` at once and rewrites `t.dj, t.guest = guest, nil`. The vote stores the same mutable table as `turn = t` in `studio/services/ReplicatedStorage/DalbitMix/MixLineVote.luau:162–181` and bars whoever remains at lines 103–113 and 127–140. A solo early departure through `finish` explicitly sets `line.vote = nil` with reason Ended. These paths need no rollover. `studio/services/ServerScriptService/DalbitMix/MixLineApply.luau:310–317` closes the departed host's shift with the earlier outcome.

**Reproduced offline.** With the real MixLineRules in the Luau REPL, place players 1–5 in the hall. Seat 1, invite and accept 5, leave nobody queued. At 120 s start the vote and collect two YES votes before the third song counts at 121. At 122 let 1 leave with `seatEnded(..., SeatEnd.Asked, ...)`. It emitted `HostLeft 1 Completed`, with no pending departure. The third YES at 125 passed against 5 only. `line.bars[1]` was nil and `line.bars[5]` was 1025. In the solo early-exit variant the last ballot was refused “no vote” and there was no bar. The protected host case in `studio/services/ServerScriptService/DalbitMix/tests/mix_line_panel_server.luau:218–269` always has a queued successor.

**Direction.** Retain the voted identities and their pending settlement independently of who still controls a deck. Regress guest, host and solo exits on pass and timeout, including the no-waiter case. Medium complexity across seat, vote and work state. Avoid double clock-outs and accidental penalties for a replacement DJ.

### SHOW-04 | High | Confirmed | Bug | One house fill counts twice and can complete a handover

**Mixer silence recovery.** A house fill should count as one ROUGH song during a turn and nobody's song in a handover (`docs/detail-notes/61/dj-workflow.md:172,330–333`). In `studio/services/ServerScriptService/DalbitMix/MixDecksWatch.luau:199–211`, `fill` sets the deck louder, calls `deps.onFilled(id)` and, while active, also `deps.onLouder(id)`. `studio/services/ServerScriptService/DalbitMix/MixVenue.luau:318–334` forwards both to `studio/services/ServerScriptService/DalbitMix/MixLine.luau:376–389`. In `studio/services/ReplicatedStorage/DalbitMix/MixLineTurn.luau:183–201,211–241`, the first counts a ROUGH song immediately. The second restarts the count clock on that same track or completes an incoming handover as if the incoming DJ had started a song.

**Reproduced offline.** Calling the actual rules from Luau stdin with `fill(10)`, `onAir(10)`, `tick(40)`, then `fill(50)` on a new DJ gave SongCounted 1 rough, 2 ordinary, 3 rough, TurnEnd Completed. Only two fills were heard. A DJ who leaves a fill playing for 30 seconds can receive a premature SHIFT. With a successor already on the decks the pair of callbacks produced zero events from fill alone, then TurnEnd Completed and a running count clock for the successor. The existing `studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau:212–229` calls fill alone. Luau ran `studio/services/ServerScriptService/DalbitMix/tests/mix_decks.luau` (38) and `studio/services/ServerScriptService/DalbitMix/tests/mix_line.luau` (52), all passing in isolation.

**Direction.** Separate loudness publication from the single turn transition for a fill. Regress the real callback sequence for a normal turn, waiting successor and empty house. Small to medium change with deck ownership and audio release risks.

### SHOW-05 | Medium | Confirmed | Reliability | Deck state retains departed Player objects

**Server mixer lifetime.** `studio/services/ServerScriptService/DalbitMix/MixDecksCore.luau:43–59,218–231,243–263` creates a strong `people = {}` map for the lifetime of the venue. `studio/services/ServerScriptService/DalbitMix/MixDecks.luau:101–107` and `studio/services/ServerScriptService/DalbitMix/MixDecksRequests.luau:340–362` store `core.people[userId] = player`, even before an ownership rejection. `studio/services/ServerScriptService/DalbitMix/Mix.server.luau:423–432` calls each venue's forget handler, reaching `MixDecks.luau:358–362` which forgets the limiter and acknowledgment only. Neither owner changes nor reset remove the reference. A parked request still contains its player and can write them back in `MixDecksRequests.luau:396–405`.

**Verification and impact.** Trace a first-time DJ pressing a control, then disconnecting. Grepping all MixDecks modules for `people` found the two writes, lookup and initializer, no delete. The venue can retain one Player per distinct ID indefinitely after departures, including identities no longer needed to deliver ratings. `studio/services/ServerScriptService/DalbitMix/tests/mix_decks_echo.luau:412–420` checks the echo disappears but leaves a parked control and never drains it after departure.

**Direction.** End the player mapping and parked input together on departure, limiting identity lookup to current holders. Regress leave while dragging then drain, same-ID rejoin and B2B partner retention. Small change, with care around reentrant ownership updates.

### SHOW-06 | Medium | Confirmed | Performance | Every mixer change republishes acknowledgments for former DJs

**Server and client mixer replication.** In `studio/services/ServerScriptService/DalbitMix/MixDecksCore.luau:81–96,115–152`, `encodeEcho` loops over `core.acks` and substitutes `rev = core.rev` on every state change. `studio/services/ServerScriptService/DalbitMix/MixDecks.luau:112–127,358–362` retains previous holders' acknowledgments while they remain in the server. `studio/services/ServerScriptService/DalbitMix/MixDecksEnv.luau:136–154` writes each changed attribute to a ReplicatedStorage Configuration. Only the current user's echo is consumed in `studio/services/ReplicatedStorage/DalbitMix/MixLocalSession.luau:119–141`, and a new session needs the old sequence number for continuity, not a fresh revision on every unrelated move.

**Evidence and cost.** Luau stdin against MixDecksCore.flush with three acknowledged players and one crossfader change showed all three strings changing from `n/1/0` to `n/2/0` with unchanged sequences. With H acknowledged players still connected, each changing sample produces H acknowledgment writes. At the held-control rate of 10 Hz (`studio/services/ReplicatedStorage/DalbitMix/MixConfig.luau:198,341–345`) and ten previously active DJs plus one current, that is 100 unnecessary former-holder attribute writes per second if all samples change. These are derived call counts. Network coalescing, bandwidth and frame time were not measured. `studio/player/client/MixEngine.luau:624–643` defers and groups client changes, so this does not imply one full client update per write.

**Direction.** Retain each echo's original revision until its sequence or parked state changes. Count changed echo keys for one drag after several handovers and repeat the existing local reconciliation cases. Small to medium change. Preserve ordering for parked inputs and the first press after reentry.

**05:48:55 UTC** Replayed vote rollover, B2B departure, solo departure and the two fill callbacks directly in Luau. Investigated retained Player references and counted actual acknowledgment key changes in a synthetic three-player flush. The old Ack sequence is intentionally retained for initial presses, so the performance finding concerns only revision churn. The single active MixEngine session rules out competing listener-clock writers. Focused Luau checks so far passed 182 cases across mix rules (45), panel server (10), deck and line (38, 52), echo and local (12, 25). Separate hall-DJ check passed 4. Next checking transport, playlist loading and fallback failures.

### SHOW-07 | Medium | Confirmed | Reliability | A failure on an inactive playlist defeats retry backoff

**Sound service, event transitions.** The draw uses only `z.list` through `LoadRetry.ready` (`studio/sound/Playlists.luau:218–226`). The retry clock in `studio/sound/LoadRetry.luau:45–52` instead runs `for _, r in record do` and clamps the earliest delay to zero. `Playlists.setList` at `studio/sound/Playlists.luau:630–666` preserves the prior list's failures. If all current tracks are cooling down, `fallBack` at lines 285–305 warns, republishes and starts the built track, then `task.delay(wait, ...)` calls advance. At lines 384–411 the empty draw returns to fallback without probing any asset. No token supersedes that retry until another action intervenes.

**Reproduced offline.** In Luau, using the actual LoadRetry and Shuffle modules with the timing values at `studio/build/Kit.luau:1898–1904`, fail a normal hall track at 0 then switch to the two event tracks at `Kit.luau:1930–1939`. Have them fail at 50 and 60. At 60, 61, 79 and 109, wait returned 0, ready length 0 and draw nil. The first eligible draw was at 110. The old track stays absent and its failure record is never cleared. This causes zero-delay fallback scheduling, repeated Play calls and warnings for up to 50 seconds in this example, when a single delayed retry is expected. I did not measure scheduler cadence or audible effects. Current `studio/sound/tests/loadretry.luau` passes 5 cases within one list.

**Direction.** Derive the next retry from the active list while retaining failure history across switches. Regress a due inactive key, active keys in backoff and a later list switch. Small change across LoadRetry and Playlists with an empty-list edge case.

**05:51:40 UTC** Checked the house transport handoff against ListenerClock, the 0.2 s listener buffer and the 0.5 s seek tolerance. A pre-start client decision does not schedule its own wake. Normal playback also has a replicated Play, so I am separating evidence at the pure-rule boundary from unmeasured engine ordering. Luau passed 54 cases across loadretry, shuffle, transport, musicstate and playlistrules. A context rollover interrupted the read near 05:49:38–05:51:05 UTC. I resumed on the same checkout and checked the assignment and report. Next cross-checking LOAD ownership and the remaining sound integrations.

### SHOW-08 | Medium | Confirmed | Bug | A new deck owner can replace a live track on their first LOAD

**Mixer B2B.** The safety catch in `docs/detail-notes/61/dj-workflow.md:85–87` calls for a second press within two seconds. `studio/services/ReplicatedStorage/DalbitMix/MixLocal.luau:325–343,379–391` predicts this per client. But `studio/services/ServerScriptService/DalbitMix/MixDecksRequests.luau:173–192` stores only `{ track = key, expires = expires }` by deck. On a host's departure the guest takes both decks through `studio/services/ReplicatedStorage/DalbitMix/MixLineTurn.luau:245–259` and `studio/services/ReplicatedStorage/DalbitMix/MixLineHolds.luau:69–74`. The server's `setOwnerIds` calls `letGo` in `studio/services/ServerScriptService/DalbitMix/MixDecks.luau:84–99,112–126,270–274`, releasing holds while leaving the LOAD arm and timestamp intact.

**Reproduced offline.** In the Luau REPL I used the existing harness at `studio/services/ServerScriptService/DalbitMix/tests/mix_decks.luau:112–284`. Give A to the host, B to the guest. The host presses LOAD t2 on audible A at 1000 (t1 remains, flag 1002). After one second give both decks to the guest. Their first LOAD t2 returns track t2, playing false, flag 0. Their local decision would have armed. The room can lose the playing track without its new operator confirming. The current same-owner test at lines 435–451 passes.

**Direction.** Invalidate the deck's replacement arm and displayed deadline whenever its owner changes. Also check the local copy when the same player regains control. Test with the two owners above as well as an unchanged owner. Small change. Leave the load throttle intact.

### SHOW-09 | Medium | Confirmed | Performance | Wet footsteps test roofs even in areas that can never be wet

**Client weather audio.** `studio/build/Kit.luau:1596–1600` sets a 0.1 second poll. `studio/sound/client/Footsteps.client.luau:191–208,218–234` checks all streamed NPCs and players over a floor, including stationary diners, before checking movement. During rain `studio/sound/client/WetSteps.luau:79–98` calls `place.areaAt`, creates a new filter list and raycasts on each character's 0.5 second roof deadline. A miss also consults the sky mask. Yet `studio/sound/client/WeatherSoundConfig.luau:125–145` and `studio/sound/client/WeatherSoundRules.luau:93–100` limit wet floors to four named areas or no area. For HwaMain and HwaLower (`studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau:15–20`), `cfg.places[place] == true` is always false regardless of this probe.

**Cost and verification.** For N indoor characters on the floor in rain the nominal upper rate is 2N unnecessary roof rays and filter allocations per second per client plus up to 2N sky mask checks. For 40 such characters that is up to 80 rays a second, potentially clustered on the same tick. These are source-derived counts, not frame-time measurements. Luau passed all 16 weather rule and 3 footstep roster tests. Neither counts raycasts.

**Direction.** Apply the existing area predicate with roof false before scheduling a roof probe. Count roof probes and frame times in dry and rainy indoor and mixed populations, and test stepping from HwaMain under a terrace canopy. Small change. On crossing into a candidate area the cached roof may need an immediate refresh.

### SHOW-10 | Low | Confirmed | Performance | Pausing during preload leaves a canceled track loading on every client

**House playlist.** `studio/sound/Playlists.luau:249–268,351–378` publishes `NextAsset` when the next probe succeeds. Pause in the remaining lead window, nominally up to 20 s (`studio/build/Kit.luau:1898–1904`). In `Playlists.pause` at lines 577–586, “calls off the next track's preload and start” increments the token and clears only NextStart. The old task eventually destroys its server probe. `studio/sound/client/MusicSync.client.luau:137–146,149–173` refreshes even on PausedAt, but `studio/sound/client/Transport.luau:88–109` reads only the two assets and keeps the canceled one live. A newly joining listener starts loading that asset too. Resume clears the stale value through play at line 337 and schedules another draw.

**Scale and verification.** One unneeded silent AudioPlayer per client per such paused zone while it remains streamed, indefinitely during the pause. For 20 clients following two paused zones this is 40 retained players. Each new client creates up to two more, with unknown cache hits. No bandwidth or memory volume was measured. The passing `studio/sound/tests/transport.luau:172–202` cancellation case supplies nil to the consumer directly and misses the producer.

**Direction.** Clear NextAsset with NextStart on cancellation. Count live preload players on pause, late join and resume, including a fast re-pause. Small change with possible extra loading if the next draw happens to be the same asset.

**05:54:19 UTC** The existing deck harness reproduced replacement on the guest's first press after ownership changed. The sound integration pass covered startup, stream membership, roster cleanup, rain and crossfade. Focused Luau passed 35 more checks (footsteproster 3, weathersound 16, placedzones 8, musicfaderules 8). I ruled out a stale skip target after pause because skip checks cuedToken. The timing-only listener lead remains inconclusive given tolerance and replication order. Moving into club and stadium server lifetimes, then show playback, movement data and tools.

### SHOW-11 | Medium | Confirmed | Reliability | An exceptional stadium walk can permanently block the dancer's exit and retirement

**HANMADANG crowd.** In `studio/club/VenueFloor.luau:144–169,180–213`, an arrival or departure sets `npc.walking = true` directly before `o.walkTo`. Only a normal return clears it. Both an exit and retirement call `holdWhileWalking` with no way to recover after the walking thread dies. The production adapter at `studio/club/VenueStageCrowd.luau:49–53` calls `studio/club/StadiumDoorPass.luau:131–153`, which explicitly rethrows after releasing the door. `studio/npc/NpcWalk.luau:795–809` can propagate an exception after restoring walking speed. The runner retains the arriving body or the leaver waiting for its done callback in `studio/club/VenueCrowd.luau:246–280`.

**Reproduced offline.** In the existing `studio/club/tests/venuefloor.luau:37–114` REPL harness, injected an exception in its walk callback by clearing the mock's walks collection before the arrival. The arrival thread died with walking true. Calling retire and pumping twice, as lines 225–237 do, left the retirement thread suspended and destroyed nil. Reading the closed-over only writer shows why further pumping cannot clear it. This is an exceptional dependency failure, distinct from ordinary no-path returns, which the 9 passing venuefloor tests cover. Its live incidence is unknown.

**Direction.** Protect the walk and release the flag on every outcome, as in `studio/club/VenueDance.luau:193–211`. Settle or retire the affected entry exactly once. Inject failure before and after a yield during both arrival and exit, and check holds, counts and retirement. Small to medium complexity. Recheck walk generation before acting on a failed callback.

**05:57:19 UTC** Read the stadium runner through VenueStageCrowd, VenueBuilds, VenueFloor, StadiumDoorPass and NpcWalk. Normal nil/false and pcall paths recover, but a rethrow strands the floor flag. Luau passed venuebuilds 8, venuefloor 9, venuecrowd 18. An initial direct invocation also included venuesignals, venuedance and stadiumdoors without their source arguments. I corrected that invocation using -a for VenueSignals and in-memory loadstring with kit_source.kit_chunk and npc/tests/kit.luau for the two Kit consumers. They passed 6, 21 and 16 respectively. No bundle directories or fixtures were written. Emotes checks finite aim, equipment and health before ClubThrow. Measured per-lock music reads in the venue harness, now tracing their cost back to deck decode.

### SHOW-12 | Medium | Confirmed | Performance | Retiming a full stadium decodes the same live deck hundreds of times

**Server dance synchronization.** At `studio/club/DanceCrowd.luau:750–761`, `Crowd.lock` reads the music once and calls perform for every playing dancer with a changed key or rate. Lines 387–399,424–429 and 245–250 then call `self:music()` and `env.music()` afresh per record. With a player DJ, `studio/club/ClubDance.luau:289–295,465–476` and `studio/club/VenueDance.luau:453–465,484–496` route each read through `studio/club/VenueHoldWire.luau:45–47`, `studio/club/VenueDeckSource.luau:34–38,55–60` (`state:GetAttributes()`), `studio/club/DeckOnAir.luau:72` and `studio/services/ReplicatedStorage/DalbitMix/DeckPlaying.luau:66–80` (`MixState.decode(attributes)`). Both decks and channels are reconstructed at `studio/services/ReplicatedStorage/DalbitMix/MixState.luau:479–490`.

**Measurement.** I counted calls to the existing music provider in the `studio/club/tests/venuedance.luau:142–198,358–365,692–703` offline harness with 120 arrived dancers, HANMADANG's Full count. One stable lock called it once. A BPM change called it 241 times and a song-key change 241 times. That is 1 + 2N reads for N retimed dancers. At the nominal five locks per second (`studio/build/Kit.luau:6912,7408,10154–10160`), a continuously changing rate affecting every dancer could cause 1,205 reads/s for this controller. I counted provider calls, not live attribute bytes or CPU. In house mode the read instead searches for the placed player at `studio/club/ClubLifeMusic.luau:130–148`.

**Direction.** Carry one raw song sample and its speed-adjusted tempo and grid through the lock pass. Keep record publication per dancer and retain fresh reads for standalone actions. Compare provider counts and server frame time during tempo changes, verifying per-dancer lag and beat phase. Medium complexity because records use raw song seconds and placement uses heard seconds.

## Coverage

The letters denote a deep trace (D), a sampled contract, path or focused test (S), or mechanical inspection (M). All 1,104 files had the byte, header and token checks described at the top. I update the depth letters as further passes finish.

```text
M studio/club/B2B.luau
M studio/club/ClubAnim.luau
M studio/club/ClubCrowdThrow.luau
S studio/club/ClubDance.luau
M studio/club/ClubFront.luau
M studio/club/ClubLife.meta.json
S studio/club/ClubLife.server.luau
M studio/club/ClubLifeAside.luau
M studio/club/ClubLifeB2BLoop.luau
M studio/club/ClubLifeBooth.luau
M studio/club/ClubLifeCast.luau
M studio/club/ClubLifeDancer.luau
M studio/club/ClubLifeDeck.luau
M studio/club/ClubLifeDeps.luau
M studio/club/ClubLifeDj.luau
M studio/club/ClubLifeDoors.luau
M studio/club/ClubLifeExit.luau
M studio/club/ClubLifeExtras.luau
M studio/club/ClubLifeFrontRow.luau
M studio/club/ClubLifeGeo.luau
M studio/club/ClubLifeGuest.luau
S studio/club/ClubLifeHold.luau
M studio/club/ClubLifeLevel.luau
S studio/club/ClubLifeMusic.luau
M studio/club/ClubLifeNames.luau
M studio/club/ClubLifeRules.luau
S studio/club/ClubLifeSetup.luau
M studio/club/ClubLifeSight.luau
M studio/club/ClubLifeSpawn.luau
M studio/club/ClubLifeSpeech.luau
M studio/club/ClubLifeSpots.luau
M studio/club/ClubLifeState.luau
M studio/club/ClubLifeStint.luau
M studio/club/ClubLifeTrip.luau
M studio/club/ClubLifeVenue.luau
S studio/club/ClubLifeVenues.luau
D studio/club/ClubLights.luau
M studio/club/ClubLookData.luau
M studio/club/ClubLooks.luau
M studio/club/ClubMoments.luau
M studio/club/ClubStick.luau
S studio/club/ClubStickTool.luau
M studio/club/ClubStickToolRules.luau
S studio/club/ClubThrow.luau
M studio/club/ClubThrowConfig.luau
S studio/club/ClubThrowRules.luau
M studio/club/ClubberLookData.luau
M studio/club/CrowdFlow.luau
M studio/club/CrowdLevel.luau
M studio/club/CueClock.luau
S studio/club/DanceCrowd.luau
S studio/club/DanceRecord.luau
S studio/club/DanceStint.luau
D studio/club/DeckOnAir.luau
D studio/club/DjHold.luau
M studio/club/DjMix.luau
M studio/club/DjOnAirChange.luau
M studio/club/DjRoster.luau
M studio/club/DjRotation.luau
M studio/club/DjSwapRoute.luau
D studio/club/DjSwaps.luau
M studio/club/DoorHold.luau
M studio/club/EarlyDjs.luau
M studio/club/EventLooks.luau
M studio/club/FloorSpots.luau
M studio/club/GuestSet.luau
M studio/club/GuestSetFlag.luau
M studio/club/RaveLookData.luau
M studio/club/StadiumDoorHolds.luau
D studio/club/StadiumDoorPass.luau
M studio/club/StadiumDoorState.luau
M studio/club/StadiumDoors.meta.json
M studio/club/StadiumDoors.server.luau
D studio/club/VenueBuilds.luau
M studio/club/VenueConfig.luau
D studio/club/VenueCrowd.luau
D studio/club/VenueDance.luau
D studio/club/VenueDeckSource.luau
D studio/club/VenueDjs.luau
D studio/club/VenueFloor.luau
M studio/club/VenueGeometry.luau
M studio/club/VenueHold.luau
D studio/club/VenueHoldWire.luau
M studio/club/VenueLooks.luau
M studio/club/VenueRun.luau
D studio/club/VenueSignals.luau
S studio/club/VenueStage.luau
D studio/club/VenueStageCrowd.luau
S studio/club/VenueStageDjActs.luau
S studio/club/VenueStageDjs.luau
M studio/club/VenueStageMix.luau
S studio/club/VenueStageParts.luau
S studio/club/VenueStageSetup.luau
S studio/club/VenueStageSwaps.luau
M studio/club/client/BeamCast.luau
M studio/club/client/BeamLimit.luau
D studio/club/client/BlastsPeakStep.luau
M studio/club/client/BusColour.luau
D studio/club/client/ClubAir.luau
M studio/club/client/ClubBeat.luau
M studio/club/client/ClubBeatPlace.luau
M studio/club/client/ClubBlasts.luau
M studio/club/client/ClubBlastsConfig.luau
M studio/club/client/ClubBlastsJets.luau
M studio/club/client/ClubBlastsLayout.luau
M studio/club/client/ClubBlastsNames.luau
D studio/club/client/ClubBlastsWire.client.luau
M studio/club/client/ClubBlastsWire.meta.json
M studio/club/client/ClubClientNames.luau
M studio/club/client/ClubCues.luau
M studio/club/client/ClubFixtures.luau
S studio/club/client/ClubLightsConfig.luau
D studio/club/client/ClubLightsNames.luau
M studio/club/client/ClubLightsRead.luau
D studio/club/client/ClubLightsRig.client.luau
M studio/club/client/ClubLightsRig.meta.json
D studio/club/client/ClubLightsRules.luau
S studio/club/client/ClubMusic.luau
M studio/club/client/ClubNames.luau
M studio/club/client/ClubNpcSticks.client.luau
M studio/club/client/ClubNpcSticks.meta.json
M studio/club/client/ClubNpcThrow.luau
S studio/club/client/ClubPeaks.luau
M studio/club/client/ClubRave.luau
M studio/club/client/ClubRigBus.luau
M studio/club/client/ClubRigConfig.luau
S studio/club/client/ClubRigDrops.luau
M studio/club/client/ClubRigFixtures.luau
M studio/club/client/ClubRigHalo.luau
M studio/club/client/ClubRigHaze.luau
M studio/club/client/ClubRigHeads.luau
M studio/club/client/ClubRigHook.luau
M studio/club/client/ClubRigInlay.luau
M studio/club/client/ClubRigLasers.luau
M studio/club/client/ClubRigLed.luau
M studio/club/client/ClubRigLevels.luau
M studio/club/client/ClubRigLocator.luau
M studio/club/client/ClubRigLook.luau
M studio/club/client/ClubRigNames.luau
M studio/club/client/ClubRigPars.luau
M studio/club/client/ClubRigState.luau
M studio/club/client/ClubShake.client.luau
M studio/club/client/ClubShake.meta.json
M studio/club/client/ClubStickFloor.luau
M studio/club/client/ClubSweep.luau
M studio/club/client/ClubThrowFlight.luau
M studio/club/client/ClubThrowNames.luau
M studio/club/client/ClubWarn.luau
M studio/club/client/ClubZone.luau
M studio/club/client/ConePlaces.luau
M studio/club/client/ConeShape.luau
D studio/club/client/CoordVenue.luau
M studio/club/client/CoordVenueHeads.luau
M studio/club/client/CoordVenueLamps.luau
M studio/club/client/CoordVenueOrders.luau
M studio/club/client/CoordVenueSites.luau
M studio/club/client/CueMaps.luau
M studio/club/client/DanceBeats.luau
S studio/club/client/DanceBounce.client.luau
M studio/club/client/DanceBounce.meta.json
M studio/club/client/DanceHud.client.luau
M studio/club/client/DanceHud.meta.json
M studio/club/client/DanceHudConfig.luau
M studio/club/client/DanceHudControls.luau
M studio/club/client/DanceHudDance.luau
M studio/club/client/DanceHudLayout.luau
M studio/club/client/DanceHudLook.luau
M studio/club/client/DanceHudNames.luau
M studio/club/client/DanceHudRules.luau
M studio/club/client/DanceHudSheet.luau
M studio/club/client/DanceHudSlider.luau
M studio/club/client/DanceHudVenue.luau
M studio/club/client/DanceHudView.luau
M studio/club/client/DanceHudWidgets.luau
S studio/club/client/DanceTempo.luau
S studio/club/client/DjGear.client.luau
M studio/club/client/DjGear.meta.json
M studio/club/client/DjGearConfig.luau
M studio/club/client/DjGearTimes.luau
M studio/club/client/DjGearVenue.luau
M studio/club/client/DjHandsUp.luau
M studio/club/client/DjLight.luau
M studio/club/client/DjPlan.luau
M studio/club/client/DjPlanGrid.luau
M studio/club/client/DjScreenLevels.luau
M studio/club/client/DjScreens.client.luau
M studio/club/client/DjScreens.meta.json
M studio/club/client/EclipseAnalysis.luau
M studio/club/client/EclipseLaserStops.luau
S studio/club/client/EclipseLasers.luau
M studio/club/client/EclipseManifest.luau
M studio/club/client/EclipseRoom.luau
M studio/club/client/EclipseRoomGeometry.luau
M studio/club/client/EclipseShadow.client.luau
M studio/club/client/EclipseShadow.meta.json
M studio/club/client/EclipseShadowRules.luau
M studio/club/client/EclipseShadowStats.luau
M studio/club/client/EclipseShow.luau
M studio/club/client/EclipseShowNames.luau
S studio/club/client/EngineLaserPass.luau
M studio/club/client/FixturePose.luau
M studio/club/client/GlassHold.luau
M studio/club/client/HallTrackData.luau
M studio/club/client/HaloShow.luau
M studio/club/client/HazeSwell.luau
M studio/club/client/InlayTiles.luau
M studio/club/client/LandingRig.luau
M studio/club/client/LaserAims.luau
M studio/club/client/LaserClearance.luau
S studio/club/client/LaserFan.luau
M studio/club/client/LaserLatch.luau
M studio/club/client/LaserScan.luau
M studio/club/client/LaserSystem.luau
D studio/club/client/PlayerOnAir.luau
S studio/club/client/PreparedNumerics/EclipseEclipseAcidWasteland.luau
S studio/club/client/PreparedNumerics/EclipseEclipseDarkHouse.luau
S studio/club/client/PreparedNumerics/EclipseEclipseDarkMatter.luau
S studio/club/client/PreparedNumerics/EclipseEclipseDarkTechno.luau
S studio/club/client/PreparedNumerics/EclipseEclipseGravityPulse.luau
S studio/club/client/PreparedNumerics/EclipseEclipseHardstyle.luau
S studio/club/client/PreparedNumerics/EclipseEclipseIndustrialHeartbeat.luau
S studio/club/client/PreparedNumerics/EclipseEclipseMinimalTechno.luau
S studio/club/client/PreparedNumerics/EclipseEclipseTechnoPulse.luau
S studio/club/client/PreparedNumerics/EclipseMusicEclipse.luau
S studio/club/client/PreparedNumerics/Freeze.luau
S studio/club/client/PreparedNumerics/HanmadangEclipseAcidWasteland.luau
S studio/club/client/PreparedNumerics/HanmadangEclipseDarkHouse.luau
S studio/club/client/PreparedNumerics/HanmadangEclipseDarkMatter.luau
S studio/club/client/PreparedNumerics/HanmadangEclipseDarkTechno.luau
S studio/club/client/PreparedNumerics/HanmadangEclipseGravityPulse.luau
S studio/club/client/PreparedNumerics/HanmadangEclipseHardstyle.luau
S studio/club/client/PreparedNumerics/HanmadangEclipseIndustrialHeartbeat.luau
S studio/club/client/PreparedNumerics/HanmadangEclipseMinimalTechno.luau
S studio/club/client/PreparedNumerics/HanmadangEclipseTechnoPulse.luau
S studio/club/client/PreparedNumerics/HanmadangMusicEclipse.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumBigRoomHouseD.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumCelestialDance.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumDreamySynthHouse.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumEarthriseTrance.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumEtherealHardstyle.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumEuphoriaRide.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumFrostLine.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumGlassHorizon.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumHardstyle.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumIgniteTheHorizon.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumLegendaryHardstyle.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumMelodicProgressive.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumOverdriveRave.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumPeakTimeTechno.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumPlainHardstyle.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumRave.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumReactorSurge.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumRisingBeyondTheStars.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumTechnoRave.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumTribalTechno.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumUndergroundMelodic.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumUndergroundRave.luau
S studio/club/client/PreparedNumerics/HanmadangStadiumVoltageEuphoria.luau
D studio/club/client/PreparedNumerics/Index.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene1d9b326bb4c9f346.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene247a855739e5007e.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene33e2387d744ce122.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene4ea9298a8d08d417.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene60d05598832f14dc.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene6f7cdaa7c47249b7.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene73a683114a2179b3.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene8888b66131e0c422.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene889a9428cba5ab90.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene998e8a41b8556f32.luau
S studio/club/client/PreparedNumerics/SharedFamilyScene9cee01b7b76d8c50.luau
S studio/club/client/PreparedNumerics/SharedFamilySceneb0fc53cec29fe9d7.luau
S studio/club/client/PreparedNumerics/SharedFamilySceneb6511bd41ce3936d.luau
S studio/club/client/PreparedNumerics/SharedFamilyScened375bd52d9835285.luau
S studio/club/client/PreparedNumerics/SharedFamilyScened4f26cfaef5e6ef3.luau
S studio/club/client/PreparedNumerics/SharedFamilyScened57831f3c898478a.luau
S studio/club/client/PreparedNumerics/SharedFamilySceneda8f4c53cb9d6412.luau
S studio/club/client/PreparedNumerics/SharedFamilyScenede34bd164efc1778.luau
S studio/club/client/PreparedNumerics/SharedFamilyScenee07d4c7774275ff9.luau
S studio/club/client/PreparedNumerics/SharedFamilyScenee85ef399a5a8108d.luau
S studio/club/client/PreparedNumerics/SharedFamilySceneebc6dde7d8f71879.luau
S studio/club/client/PreparedNumerics/SharedFamilyScenef2f44eddd19ec57c.luau
S studio/club/client/PreparedSceneData.luau
M studio/club/client/PreparedTrackTypes.luau
D studio/club/client/PreparedTracks.luau
M studio/club/client/RaveBus.luau
M studio/club/client/RaveBuses.luau
M studio/club/client/RaveClock.luau
M studio/club/client/RaveCones.luau
M studio/club/client/RaveDj.luau
M studio/club/client/RaveFrame.luau
M studio/club/client/RaveHaze.luau
M studio/club/client/RaveHeadCues.luau
M studio/club/client/RaveLasers.luau
M studio/club/client/RaveLevel.luau
M studio/club/client/RaveMoments.luau
M studio/club/client/RaveNames.luau
M studio/club/client/RaveParams.luau
S studio/club/client/RaveRig.client.luau
M studio/club/client/RaveRig.meta.json
M studio/club/client/RaveRigBeat.luau
M studio/club/client/RaveRigCones.luau
M studio/club/client/RaveRigDj.luau
M studio/club/client/RaveRigHaze.luau
M studio/club/client/RaveRigLoop.luau
M studio/club/client/RaveRigNames.luau
M studio/club/client/RaveRigRoom.luau
M studio/club/client/RaveRigState.luau
S studio/club/client/RaveRigVenue.luau
M studio/club/client/RaveSection.luau
M studio/club/client/RaveShared.luau
M studio/club/client/RaveShow.luau
M studio/club/client/RigCache.luau
S studio/club/client/RigClub.luau
M studio/club/client/RigFamilies.luau
M studio/club/client/RigRows.luau
D studio/club/client/RigSession.luau
S studio/club/client/RigSight.luau
S studio/club/client/RigStadium.luau
S studio/club/client/RigStadiumSetup.luau
M studio/club/client/RigTypes.luau
D studio/club/client/RigWatch.luau
M studio/club/client/RingRipple.luau
S studio/club/client/RoomBlasts.luau
M studio/club/client/RoomBus.luau
M studio/club/client/RoomHaze.luau
M studio/club/client/RoomLed.luau
S studio/club/client/RoomLights.luau
M studio/club/client/RoomRoles.luau
M studio/club/client/RoomSettings.luau
M studio/club/client/RoomStrobe.luau
M studio/club/client/RoomVip.luau
M studio/club/client/RoomWash.luau
M studio/club/client/SavedFrame.luau
M studio/club/client/SeoulManifest.luau
S studio/club/client/SeoulRoom.luau
M studio/club/client/ShakeMath.luau
M studio/club/client/Show/Aim.luau
M studio/club/client/Show/ArchFields.luau
M studio/club/client/Show/ArchLooks.luau
M studio/club/client/Show/Assignment.luau
S studio/club/client/Show/Atmosphere.luau
M studio/club/client/Show/BaselineScan.luau
M studio/club/client/Show/Beat.luau
D studio/club/client/Show/BeatMap.luau
M studio/club/client/Show/BreathingCrownFamily.luau
S studio/club/client/Show/Comfort.luau
M studio/club/client/Show/Compositor.luau
M studio/club/client/Show/ConvergingSpiralFamily.luau
M studio/club/client/Show/Coord/CoordNames.luau
M studio/club/client/Show/Coord/CoordPatterns.luau
M studio/club/client/Show/Coord/CoordResolve.luau
M studio/club/client/Show/Coord/CoordSites.luau
M studio/club/client/Show/Coord/CoordStub.luau
M studio/club/client/Show/Coord/CoordTestPattern.luau
M studio/club/client/Show/Coord/CoordTypes.luau
M studio/club/client/Show/Coord/FixtureOrders.luau
M studio/club/client/Show/Coord/HeadLooks.luau
M studio/club/client/Show/Coord/LandingLights.luau
M studio/club/client/Show/Coord/MovePlan.luau
M studio/club/client/Show/Coord/PatternSlot.luau
M studio/club/client/Show/Coord/Patterns/Burst.luau
M studio/club/client/Show/Coord/Patterns/Canopy.luau
M studio/club/client/Show/Coord/Patterns/Carousel.luau
M studio/club/client/Show/Coord/Patterns/KickWave.luau
M studio/club/client/Show/Coord/Patterns/PatternParts.luau
M studio/club/client/Show/Coord/Patterns/PatternValues.luau
M studio/club/client/Show/Coord/Patterns/Riser.luau
M studio/club/client/Show/Coord/Patterns/Runway.luau
M studio/club/client/Show/Coord/PhaseRule.luau
M studio/club/client/Show/Coord/SongGrid.luau
M studio/club/client/Show/CueFrame.luau
M studio/club/client/Show/DriftingArcsFamily.luau
M studio/club/client/Show/Energy.luau
M studio/club/client/Show/Envelopes.luau
D studio/club/client/Show/EventCursor.luau
M studio/club/client/Show/FamilyDataTypes.luau
D studio/club/client/Show/FlashGuard.luau
M studio/club/client/Show/Groupings.luau
M studio/club/client/Show/Hammer.luau
M studio/club/client/Show/HeadOnsets.luau
M studio/club/client/Show/HoldFamily.luau
M studio/club/client/Show/HoldFanFamily.luau
M studio/club/client/Show/KeyedRandom.luau
M studio/club/client/Show/Laser/EnergyStep.luau
M studio/club/client/Show/Laser/LaserAimWorld.luau
M studio/club/client/Show/Laser/LaserChaseCommon.luau
M studio/club/client/Show/Laser/LaserChaseFalls.luau
M studio/club/client/Show/Laser/LaserChaseRuns.luau
M studio/club/client/Show/Laser/LaserChaseShapes.luau
M studio/club/client/Show/Laser/LaserCoordEclipse.luau
M studio/club/client/Show/Laser/LaserCoordEpoch.luau
M studio/club/client/Show/Laser/LaserCoordFigures.luau
M studio/club/client/Show/Laser/LaserCoordOverlap.luau
M studio/club/client/Show/Laser/LaserCoordStadium.luau
S studio/club/client/Show/Laser/LaserDraw.luau
S studio/club/client/Show/Laser/LaserEngine.luau
M studio/club/client/Show/Laser/LaserFanMoves.luau
S studio/club/client/Show/Laser/LaserField.luau
M studio/club/client/Show/Laser/LaserFieldLayout.luau
M studio/club/client/Show/Laser/LaserFieldPut.luau
S studio/club/client/Show/Laser/LaserFieldTiming.luau
S studio/club/client/Show/Laser/LaserFieldTypes.luau
S studio/club/client/Show/Laser/LaserFire.luau
M studio/club/client/Show/Laser/LaserFit.luau
D studio/club/client/Show/Laser/LaserForce.luau
D studio/club/client/Show/Laser/LaserFrame.luau
M studio/club/client/Show/Laser/LaserGroupShapes.luau
M studio/club/client/Show/Laser/LaserHeadroom.luau
M studio/club/client/Show/Laser/LaserHost.luau
M studio/club/client/Show/Laser/LaserNames.luau
D studio/club/client/Show/Laser/LaserPlan.luau
M studio/club/client/Show/Laser/LaserPlanEpochs.luau
M studio/club/client/Show/Laser/LaserPlanFallbacks.luau
M studio/club/client/Show/Laser/LaserPlanLayers.luau
D studio/club/client/Show/Laser/LaserPlanOnsets.luau
M studio/club/client/Show/Laser/LaserPlanRig.luau
M studio/club/client/Show/Laser/LaserPlanSteps.luau
M studio/club/client/Show/Laser/LaserScore.luau
S studio/club/client/Show/Laser/LaserSnapShapes.luau
M studio/club/client/Show/Laser/LaserSync.luau
D studio/club/client/Show/Laser/LaserVenueInput.luau
M studio/club/client/Show/Laser/LaserVenueShapes.luau
D studio/club/client/Show/Laser/SectionMap.luau
M studio/club/client/Show/LaserLooks.luau
M studio/club/client/Show/Lasers.luau
M studio/club/client/Show/Manifest.luau
M studio/club/client/Show/MechanicalMarchFamily.luau
M studio/club/client/Show/Mirror.luau
M studio/club/client/Show/Motion.luau
M studio/club/client/Show/Orbit.luau
M studio/club/client/Show/OrbitFamily.luau
M studio/club/client/Show/PathRate.luau
M studio/club/client/Show/Patterns.luau
M studio/club/client/Show/Pendulum.luau
M studio/club/client/Show/PendulumFamily.luau
S studio/club/client/Show/PreparedShow.luau
M studio/club/client/Show/RadialCrownFamily.luau
M studio/club/client/Show/RingPath.luau
M studio/club/client/Show/RoomCue.luau
S studio/club/client/Show/RoomEvents.luau
M studio/club/client/Show/RoomMath.luau
M studio/club/client/Show/RoomNames.luau
S studio/club/client/Show/RoomShow.luau
M studio/club/client/Show/RoomTypes.luau
M studio/club/client/Show/SceneExtras.luau
M studio/club/client/Show/ScenePlan.luau
M studio/club/client/Show/SceneRules.luau
M studio/club/client/Show/SceneTypes.luau
M studio/club/client/Show/Scenes.luau
M studio/club/client/Show/Semantic.luau
S studio/club/client/Show/ShowCompile.luau
S studio/club/client/Show/ShowCore.luau
M studio/club/client/Show/ShowNames.luau
M studio/club/client/Show/ShowTypes.luau
M studio/club/client/Show/StepMoves.luau
M studio/club/client/Show/TidalFamily.luau
M studio/club/client/Show/Tide.luau
M studio/club/client/Show/TrackCodec.luau
M studio/club/client/Show/TrackCues.luau
S studio/club/client/Show/TrackData.luau
M studio/club/client/Show/Transitions.luau
S studio/club/client/Show/Transport.luau
M studio/club/client/Show/Vec.luau
S studio/club/client/StadiumBlasts.luau
M studio/club/client/StadiumBlastsPlan.luau
M studio/club/client/StadiumCones.luau
S studio/club/client/StadiumDjLights.luau
M studio/club/client/StadiumDjStands.luau
M studio/club/client/StadiumDoorClient.client.luau
M studio/club/client/StadiumDoorClient.meta.json
M studio/club/client/StadiumDoorLeaves.luau
M studio/club/client/StadiumDoorNames.luau
M studio/club/client/StadiumDoorRules.luau
S studio/club/client/StadiumFixtures.luau
M studio/club/client/StadiumHaze.luau
M studio/club/client/StadiumHazePlan.luau
M studio/club/client/StadiumHeadCap.luau
S studio/club/client/StadiumHeads.luau
S studio/club/client/StadiumLaserStops.luau
D studio/club/client/StadiumLasers.luau
M studio/club/client/StadiumLedPatterns.luau
M studio/club/client/StadiumLedSeams.luau
D studio/club/client/StadiumLightsCues.luau
D studio/club/client/StadiumLightsRules.luau
M studio/club/client/StadiumMoments.luau
S studio/club/client/StadiumRig.luau
S studio/club/client/StadiumRigNames.luau
S studio/club/client/StadiumRings.luau
S studio/club/client/StadiumStrips.luau
S studio/club/client/StadiumStrobes.luau
M studio/club/client/StepTint.luau
S studio/club/client/StickColor.client.luau
M studio/club/client/StickColor.meta.json
M studio/club/client/StickTone.luau
M studio/club/client/UndersideMap.luau
M studio/club/client/VenueAt.luau
M studio/club/client/VenueBeams.luau
M studio/club/client/VenueColours.luau
M studio/club/client/VenueEvent.luau
S studio/club/client/VenueFrame.luau
S studio/club/client/VenueHeadLevels.luau
M studio/club/client/VenueHeadLimits.luau
M studio/club/client/VenueHeard.luau
S studio/club/client/VenueHere.luau
M studio/club/client/VenueHereRules.luau
M studio/club/client/VenueLevel.luau
S studio/club/client/VenueLists.luau
S studio/club/client/VenueMusic.luau
M studio/club/client/VenueNames.luau
M studio/club/client/VenuePlans.luau
S studio/club/client/VenueRigs.luau
M studio/club/client/VenueSets.luau
S studio/club/client/VenueShow.luau
M studio/club/client/VenueShowNames.luau
S studio/club/client/VenueShows.luau
D studio/club/client/VenueStep.luau
M studio/club/client/VenueStickWash.luau
S studio/club/client/VenueTrack.luau
S studio/club/tests/KitReads.luau
S studio/club/tests/KitShim.luau
M studio/club/tests/LookChecks.luau
S studio/club/tests/RaveMock.luau
S studio/club/tests/RaveRoblox.luau
M studio/club/tests/RaveSuite.luau
M studio/club/tests/StadiumFixture.luau
M studio/club/tests/b2b.luau
M studio/club/tests/b2bbeat.luau
M studio/club/tests/blasts.luau
S studio/club/tests/blasts_room.luau
M studio/club/tests/club_frame.luau
M studio/club/tests/club_music.luau
M studio/club/tests/club_rig_locator.luau
M studio/club/tests/clubbeat.luau
M studio/club/tests/clubclient.luau
M studio/club/tests/clublifeaside.luau
M studio/club/tests/clublifecast.luau
M studio/club/tests/clublifedeps.luau
M studio/club/tests/clublifeexit.luau
M studio/club/tests/clublifefrontrow.luau
M studio/club/tests/clubliferules.luau
M studio/club/tests/clublifestint.luau
M studio/club/tests/clublifevenue.luau
S studio/club/tests/clublights.luau
S studio/club/tests/clublightsread.luau
M studio/club/tests/clubnames.luau
M studio/club/tests/clubthrow.luau
M studio/club/tests/coneplaces.luau
M studio/club/tests/crowdflow.luau
M studio/club/tests/cueclock.luau
M studio/club/tests/cuemaps.luau
M studio/club/tests/cues.luau
M studio/club/tests/dance.luau
M studio/club/tests/dance_sheet.luau
M studio/club/tests/dancebeat.luau
M studio/club/tests/dancehud.luau
M studio/club/tests/dancerecord.luau
M studio/club/tests/dancestint.luau
M studio/club/tests/deckonair.luau
M studio/club/tests/djbeat.luau
M studio/club/tests/djgear.luau
M studio/club/tests/djgear.sh
M studio/club/tests/djhold.luau
M studio/club/tests/djmix.luau
M studio/club/tests/djonairchange.luau
M studio/club/tests/djplan.luau
M studio/club/tests/djplangrid.luau
M studio/club/tests/djroster.luau
M studio/club/tests/djrotation.luau
M studio/club/tests/djscreens.luau
M studio/club/tests/djswaproute.luau
S studio/club/tests/djswaps.luau
M studio/club/tests/doorhold.luau
M studio/club/tests/early.luau
M studio/club/tests/eclipse_lasers.luau
M studio/club/tests/eclipseshadowrules.luau
M studio/club/tests/floorspots.luau
M studio/club/tests/glasshold.luau
M studio/club/tests/golden_compare.py
M studio/club/tests/guest.luau
M studio/club/tests/halo.luau
M studio/club/tests/inlaytiles.luau
M studio/club/tests/laser_aims.luau
M studio/club/tests/lookchecker.luau
M studio/club/tests/pitframe.luau
S studio/club/tests/prepared_freshness.sh
M studio/club/tests/rave.luau
M studio/club/tests/rave.sh
M studio/club/tests/rave_bus.luau
M studio/club/tests/rave_bus.sh
M studio/club/tests/rave_golden.luau
M studio/club/tests/rave_golden.sh
M studio/club/tests/rave_hook.luau
M studio/club/tests/rave_hook.sh
M studio/club/tests/rave_pure.sh
M studio/club/tests/rave_room.luau
M studio/club/tests/rave_room.sh
S studio/club/tests/rave_runner.luau
M studio/club/tests/rave_runner.sh
M studio/club/tests/ravelooks.luau
M studio/club/tests/savedframe.luau
M studio/club/tests/shakebeat.luau
M studio/club/tests/show/CoordHarnessEclipseCases.luau
M studio/club/tests/show/CoordHarnessEclipseChecks.luau
M studio/club/tests/show/CoordHarnessEclipseRead.luau
M studio/club/tests/show/CoordHarnessEclipseWorld.luau
M studio/club/tests/show/CoordHarnessHandover.luau
D studio/club/tests/show/CoordHarnessStadiumChecks.luau
S studio/club/tests/show/CoordHarnessStadiumModules.luau
D studio/club/tests/show/CoordHarnessStadiumRead.luau
M studio/club/tests/show/CoordHarnessStadiumRig.luau
S studio/club/tests/show/CoordHarnessStadiumRoblox.luau
S studio/club/tests/show/CoordHarnessStadiumSamples.luau
M studio/club/tests/show/CoordHarnessStadiumSchedule.luau
D studio/club/tests/show/CoordHarnessStadiumWorld.luau
M studio/club/tests/show/CoordOracle.luau
M studio/club/tests/show/CoordOracleParts.luau
M studio/club/tests/show/CoordOracleRig.luau
M studio/club/tests/show/CoordPatternSites.luau
M studio/club/tests/show/EclipseClearance.luau
M studio/club/tests/show/PatternChecks.luau
M studio/club/tests/show/StadiumClearance.luau
M studio/club/tests/show/aim.luau
M studio/club/tests/show/archfields.luau
S studio/club/tests/show/atmosphere.luau
M studio/club/tests/show/baselinerate.luau
M studio/club/tests/show/beam_cast.luau
M studio/club/tests/show/beam_limit.luau
M studio/club/tests/show/beat.luau
M studio/club/tests/show/bus_colour.luau
S studio/club/tests/show/clock.luau
S studio/club/tests/show/comfort.luau
M studio/club/tests/show/compositor.luau
M studio/club/tests/show/cone_shape.luau
M studio/club/tests/show/coord_drop_heads.luau
M studio/club/tests/show/coord_harness_eclipse.luau
M studio/club/tests/show/coord_harness_eclipse_calm.luau
M studio/club/tests/show/coord_harness_eclipse_entry.luau
M studio/club/tests/show/coord_harness_eclipse_handover.luau
M studio/club/tests/show/coord_harness_eclipse_kick.luau
M studio/club/tests/show/coord_harness_eclipse_landing.luau
M studio/club/tests/show/coord_harness_eclipse_track1.luau
M studio/club/tests/show/coord_harness_eclipse_track2.luau
M studio/club/tests/show/coord_harness_eclipse_track3.luau
M studio/club/tests/show/coord_harness_eclipse_track4.luau
M studio/club/tests/show/coord_harness_eclipse_track5.luau
M studio/club/tests/show/coord_harness_stadium_aims.luau
D studio/club/tests/show/coord_harness_stadium_entry.luau
M studio/club/tests/show/coord_harness_stadium_figures.luau
M studio/club/tests/show/coord_harness_stadium_handover.luau
M studio/club/tests/show/coord_harness_stadium_heads.luau
M studio/club/tests/show/coord_harness_stadium_hit.luau
S studio/club/tests/show/coord_harness_stadium_late_handover.luau
M studio/club/tests/show/coord_harness_stadium_midtrack_handover.luau
M studio/club/tests/show/coord_harness_stadium_reduce.luau
M studio/club/tests/show/coord_heads.luau
M studio/club/tests/show/coord_lamps.luau
M studio/club/tests/show/coord_landing.luau
M studio/club/tests/show/coord_landing_window.luau
M studio/club/tests/show/coord_oracle.luau
M studio/club/tests/show/coord_oracle_expected.txt
M studio/club/tests/show/coord_orders.luau
M studio/club/tests/show/coord_pattern_burst.luau
M studio/club/tests/show/coord_pattern_canopy.luau
M studio/club/tests/show/coord_pattern_carousel.luau
M studio/club/tests/show/coord_pattern_drop_orders.luau
M studio/club/tests/show/coord_pattern_kickwave.luau
M studio/club/tests/show/coord_pattern_riser.luau
M studio/club/tests/show/coord_pattern_runway.luau
M studio/club/tests/show/coord_patternslot.luau
M studio/club/tests/show/coord_phase.luau
M studio/club/tests/show/coord_play_recipe.luau
M studio/club/tests/show/coord_prep.luau
M studio/club/tests/show/coord_recipe_windows.luau
M studio/club/tests/show/coord_resolve.luau
M studio/club/tests/show/coord_semantics.luau
M studio/club/tests/show/coord_sites.luau
M studio/club/tests/show/coord_skeleton.luau
M studio/club/tests/show/coord_songgrid.luau
M studio/club/tests/show/coord_spec_caps.luau
M studio/club/tests/show/coord_venue_heads.luau
M studio/club/tests/show/coord_venue_orders.luau
M studio/club/tests/show/coord_venuetrack.luau
M studio/club/tests/show/crowns.luau
M studio/club/tests/show/driftingarcs.luau
M studio/club/tests/show/eclipse_analysis.luau
M studio/club/tests/show/eclipse_dump.luau
M studio/club/tests/show/eclipse_manifest.luau
M studio/club/tests/show/eclipse_nodata.luau
M studio/club/tests/show/eclipse_proofs.sh
M studio/club/tests/show/eclipse_spans.luau
M studio/club/tests/show/energy_step.luau
M studio/club/tests/show/envelopes.luau
M studio/club/tests/show/extras.luau
M studio/club/tests/show/fixture_pose.luau
S studio/club/tests/show/fixtures/clock.luau
M studio/club/tests/show/fixtures/compositor.luau
M studio/club/tests/show/fixtures/eclipseheads.luau
M studio/club/tests/show/fixtures/familyrig.luau
M studio/club/tests/show/fixtures/geometry.luau
M studio/club/tests/show/fixtures/hash.luau
D studio/club/tests/show/fixtures/laserengine.luau
M studio/club/tests/show/fixtures/laserenginevenue.luau
M studio/club/tests/show/fixtures/laserrig.luau
M studio/club/tests/show/fixtures/lasershapes.luau
M studio/club/tests/show/fixtures/motion.luau
M studio/club/tests/show/fixtures/patterns.luau
M studio/club/tests/show/fixtures/planner.luau
M studio/club/tests/show/fixtures/ringscenes.luau
M studio/club/tests/show/fixtures/roommath.luau
M studio/club/tests/show/fixtures/roomspecs.luau
M studio/club/tests/show/fixtures/roomvenue.luau
M studio/club/tests/show/fixtures/sampletracks.luau
M studio/club/tests/show/fixtures/scenespecs.luau
M studio/club/tests/show/fixtures/specextras.luau
M studio/club/tests/show/fixtures/topology.luau
M studio/club/tests/show/fixtures/trackkeys.luau
M studio/club/tests/show/fixtures/wavescenes.luau
S studio/club/tests/show/flash_cap.luau
S studio/club/tests/show/flash_probe.luau
S studio/club/tests/show/flashguard.luau
M studio/club/tests/show/groupings.luau
S studio/club/tests/show/hallkeys.luau
M studio/club/tests/show/hash.luau
M studio/club/tests/show/haze_swell.luau
M studio/club/tests/show/headonsets.luau
M studio/club/tests/show/hold.luau
M studio/club/tests/show/holdfan.luau
M studio/club/tests/show/laser_aim_world.luau
M studio/club/tests/show/laser_chase_shapes.luau
M studio/club/tests/show/laser_clearance.luau
M studio/club/tests/show/laser_coord_figures.luau
S studio/club/tests/show/laser_coord_overlap.luau
S studio/club/tests/show/laser_engine.luau
M studio/club/tests/show/laser_engine_eclipse.luau
D studio/club/tests/show/laser_engine_fire.luau
M studio/club/tests/show/laser_engine_named.luau
M studio/club/tests/show/laser_fan.luau
M studio/club/tests/show/laser_fan_moves.luau
S studio/club/tests/show/laser_fire.luau
M studio/club/tests/show/laser_fit.luau
D studio/club/tests/show/laser_force.luau
M studio/club/tests/show/laser_group_shapes.luau
M studio/club/tests/show/laser_groups.luau
M studio/club/tests/show/laser_headroom.luau
S studio/club/tests/show/laser_rig.luau
M studio/club/tests/show/laser_score.luau
S studio/club/tests/show/laser_sectionmap.luau
M studio/club/tests/show/laser_shape_wiring.luau
M studio/club/tests/show/laser_snap_shapes.luau
M studio/club/tests/show/laser_stadium.luau
M studio/club/tests/show/laser_sync.luau
M studio/club/tests/show/laser_system.luau
M studio/club/tests/show/laser_venue_shapes.luau
M studio/club/tests/show/lasers.luau
M studio/club/tests/show/manifest.luau
M studio/club/tests/show/march.luau
M studio/club/tests/show/mirror.luau
M studio/club/tests/show/motion.luau
M studio/club/tests/show/patterns.luau
M studio/club/tests/show/pendulum.luau
M studio/club/tests/show/planner.luau
S studio/club/tests/show/prepared_families.luau
M studio/club/tests/show/prepared_parity_fixture.luau
M studio/club/tests/show/prepared_parity_probe.luau
S studio/club/tests/show/prepared_runtime_core.luau
M studio/club/tests/show/rate_reference.luau
M studio/club/tests/show/rave_head_cues.luau
M studio/club/tests/show/rave_show.luau
M studio/club/tests/show/rig.luau
M studio/club/tests/show/rig_families.luau
M studio/club/tests/show/ring_ripple.luau
M studio/club/tests/show/room_bus.luau
M studio/club/tests/show/room_haze.luau
M studio/club/tests/show/room_led.luau
M studio/club/tests/show/room_lights.luau
M studio/club/tests/show/room_strobewash.luau
M studio/club/tests/show/room_vip.luau
M studio/club/tests/show/roomcue.luau
S studio/club/tests/show/roomevents.luau
M studio/club/tests/show/roommath.luau
M studio/club/tests/show/roomshow.luau
M studio/club/tests/show/roomspecs.luau
M studio/club/tests/show/roomtypes.luau
M studio/club/tests/show/scenectx.luau
M studio/club/tests/show/scenerules.luau
M studio/club/tests/show/scenes.luau
M studio/club/tests/show/semantic.luau
M studio/club/tests/show/seoul_manifest.luau
M studio/club/tests/show/showcore.luau
M studio/club/tests/show/showspecs.luau
M studio/club/tests/show/specs.luau
M studio/club/tests/show/spiral.luau
M studio/club/tests/show/stadium_blasts.luau
M studio/club/tests/show/stadium_haze.luau
M studio/club/tests/show/stadium_head_cap.luau
M studio/club/tests/show/stadium_led_patterns.luau
S studio/club/tests/show/stadium_lights.luau
M studio/club/tests/show/stick_venues.luau
M studio/club/tests/show/tidal.luau
S studio/club/tests/show/trackcodec.luau
M studio/club/tests/show/trackcues.luau
S studio/club/tests/show/trackdata.luau
M studio/club/tests/show/transitions.luau
M studio/club/tests/show/types.luau
M studio/club/tests/show/venue_at.luau
M studio/club/tests/show/venue_beams.luau
M studio/club/tests/show/venue_colours.luau
M studio/club/tests/show/venue_head_levels.luau
M studio/club/tests/show/venue_head_limits.luau
M studio/club/tests/show/venue_level.luau
S studio/club/tests/show/venue_show.luau
S studio/club/tests/show/venue_wire.luau
S studio/club/tests/show/venuekeys.luau
M studio/club/tests/show/venuelists.luau
M studio/club/tests/show/venuenames.luau
M studio/club/tests/show/venues.luau
M studio/club/tests/stadium_dj_stands.luau
S studio/club/tests/stadium_e2e.luau
D studio/club/tests/stadium_strips_stream.luau
S studio/club/tests/stadiumdoors.luau
M studio/club/tests/stick.luau
M studio/club/tests/sticktool.luau
S studio/club/tests/venuebuilds.luau
M studio/club/tests/venueconfig.luau
S studio/club/tests/venuecrowd.luau
D studio/club/tests/venuedance.luau
D studio/club/tests/venuedjs.luau
D studio/club/tests/venuefloor.luau
M studio/club/tests/venueframe.luau
M studio/club/tests/venuegeometry.luau
M studio/club/tests/venuehold.luau
M studio/club/tests/venuerun.luau
M studio/club/tests/venuesets.luau
S studio/club/tests/venuesignals.luau
S studio/services/ReplicatedStorage/DalbitMix/DeckMath.luau
S studio/services/ReplicatedStorage/DalbitMix/DeckPlaying.luau
M studio/services/ReplicatedStorage/DalbitMix/HallPulseRules.luau
D studio/services/ReplicatedStorage/DalbitMix/ListenerClock.luau
M studio/services/ReplicatedStorage/DalbitMix/MixAirRule.luau
S studio/services/ReplicatedStorage/DalbitMix/MixAudioRules.luau
M studio/services/ReplicatedStorage/DalbitMix/MixBeat.luau
M studio/services/ReplicatedStorage/DalbitMix/MixBind.luau
M studio/services/ReplicatedStorage/DalbitMix/MixBrakeRules.luau
S studio/services/ReplicatedStorage/DalbitMix/MixConfig.luau
S studio/services/ReplicatedStorage/DalbitMix/MixCrate.luau
M studio/services/ReplicatedStorage/DalbitMix/MixFadeRules.luau
M studio/services/ReplicatedStorage/DalbitMix/MixGridRules.luau
M studio/services/ReplicatedStorage/DalbitMix/MixHallRelease.luau
M studio/services/ReplicatedStorage/DalbitMix/MixJogRules.luau
M studio/services/ReplicatedStorage/DalbitMix/MixJudge.luau
M studio/services/ReplicatedStorage/DalbitMix/MixKeyHints.luau
M studio/services/ReplicatedStorage/DalbitMix/MixKnobAimRules.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLayoutCtx.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLayoutDeck.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLayoutFull.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLayoutOverlays.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLayoutParts.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLayoutPlace.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLayoutTabs.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLeaveConfirm.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineAbsence.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineB2b.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLineConfig.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineData.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLineDisc.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLineDiscFlow.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineHolds.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLineNames.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLinePanel.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLinePanelLayout.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLinePresence.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLinePress.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineQueue.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineRules.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineSeat.luau
M studio/services/ReplicatedStorage/DalbitMix/MixLineSpot.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineTurn.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineView.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineVote.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLocal.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLocalSession.luau
S studio/services/ReplicatedStorage/DalbitMix/MixNames.luau
M studio/services/ReplicatedStorage/DalbitMix/MixOnAirLocal.luau
M studio/services/ReplicatedStorage/DalbitMix/MixOnAirRules.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelAccess.luau
S studio/services/ReplicatedStorage/DalbitMix/MixPanelAir.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelClientConfig.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelConfig.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelDeckView.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelFit.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelHeader.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelInk.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelInputRules.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelLayout.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelNames.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelPieces.luau
M studio/services/ReplicatedStorage/DalbitMix/MixPanelReopen.luau
M studio/services/ReplicatedStorage/DalbitMix/MixScrubPredict.luau
M studio/services/ReplicatedStorage/DalbitMix/MixScrubRules.luau
M studio/services/ReplicatedStorage/DalbitMix/MixShowDeck.luau
M studio/services/ReplicatedStorage/DalbitMix/MixShowDeckFeed.luau
M studio/services/ReplicatedStorage/DalbitMix/MixShowStands.luau
S studio/services/ReplicatedStorage/DalbitMix/MixState.luau
M studio/services/ReplicatedStorage/DalbitMix/MixStripArrow.luau
M studio/services/ReplicatedStorage/DalbitMix/MixStripAxis.luau
M studio/services/ReplicatedStorage/DalbitMix/MixStripConfig.luau
M studio/services/ReplicatedStorage/DalbitMix/MixStripLayout.luau
M studio/services/ReplicatedStorage/DalbitMix/MixStripMarks.luau
M studio/services/ReplicatedStorage/DalbitMix/MixStripPhase.luau
M studio/services/ReplicatedStorage/DalbitMix/MixStripState.luau
M studio/services/ReplicatedStorage/DalbitMix/MixTrackList.luau
D studio/services/ReplicatedStorage/DalbitMix/MixVenueLine.luau
M studio/services/ReplicatedStorage/DalbitMix/MixVenueNames.luau
S studio/services/ReplicatedStorage/DalbitMix/MixVenues.luau
M studio/services/ReplicatedStorage/DalbitMix/MixWaveRules.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/deck_math.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/deck_playing.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/fixtures/mix_panel_layout_presplit.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/hall_pulse_rules.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/listener_clock.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_air_rule.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_audio_rules.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_beat.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_bind.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_brake_rules.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_crate.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_fade_rules.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_grid_rules.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_hall_release.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_jog_rules.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_judge.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_knob_aim_rules.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_layout_deck.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_absence.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_disc.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_disc_flow.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_holds.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_hud.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_panel.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_panel_layout.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_press.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_spot.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_stand.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_local.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_local_session.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_names.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_on_air_local.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_on_air_rules.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_access.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_air.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_deck_view.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_fit.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_header.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_ink.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_input.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_knob.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_layout.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_reopen.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_strip.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_text.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_scrub_predict.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_scrub_rules.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_show_deck.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_show_deck_feed.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_show_stands.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_state.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_strip_arrow.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_strip_axis.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_strip_layout.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_strip_marks.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_strip_state.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_track_list.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_venue_line.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_venues.luau
M studio/services/ReplicatedStorage/DalbitMix/tests/mix_wave_rules.luau
S studio/services/ServerScriptService/DalbitMix/Mix.meta.json
D studio/services/ServerScriptService/DalbitMix/Mix.server.luau
D studio/services/ServerScriptService/DalbitMix/MixAbsenceWatch.luau
S studio/services/ServerScriptService/DalbitMix/MixClubFeed.luau
D studio/services/ServerScriptService/DalbitMix/MixDecks.luau
D studio/services/ServerScriptService/DalbitMix/MixDecksCore.luau
D studio/services/ServerScriptService/DalbitMix/MixDecksEnv.luau
S studio/services/ServerScriptService/DalbitMix/MixDecksFade.luau
D studio/services/ServerScriptService/DalbitMix/MixDecksRequests.luau
S studio/services/ServerScriptService/DalbitMix/MixDecksTypes.luau
D studio/services/ServerScriptService/DalbitMix/MixDecksWatch.luau
D studio/services/ServerScriptService/DalbitMix/MixLine.luau
S studio/services/ServerScriptService/DalbitMix/MixLineAct.luau
D studio/services/ServerScriptService/DalbitMix/MixLineApply.luau
S studio/services/ServerScriptService/DalbitMix/MixLineArgs.luau
S studio/services/ServerScriptService/DalbitMix/MixLineDecks.luau
S studio/services/ServerScriptService/DalbitMix/MixLinePay.luau
S studio/services/ServerScriptService/DalbitMix/MixLineProbe.luau
S studio/services/ServerScriptService/DalbitMix/MixLinePrompt.luau
D studio/services/ServerScriptService/DalbitMix/MixLinePublish.luau
S studio/services/ServerScriptService/DalbitMix/MixLineStand.luau
S studio/services/ServerScriptService/DalbitMix/MixLineTypes.luau
S studio/services/ServerScriptService/DalbitMix/MixPresence.luau
D studio/services/ServerScriptService/DalbitMix/MixVenue.luau
S studio/services/ServerScriptService/DalbitMix/MixVenuePresence.luau
S studio/services/ServerScriptService/DalbitMix/MixVenueProbe.luau
D studio/services/ServerScriptService/DalbitMix/MixVenueShare.luau
D studio/services/ServerScriptService/DalbitMix/tests/mix_decks.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_decks_echo.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_hall_claim.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line_cap.luau
D studio/services/ServerScriptService/DalbitMix/tests/mix_line_panel_server.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line_pay.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line_place.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line_rear.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line_venue.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_local_reconcile.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_presence.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_takeover.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_venue_presence.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_venue_share.luau
S studio/sound/Ambience.luau
S studio/sound/AmbienceRules.luau
D studio/sound/LoadRetry.luau
S studio/sound/PlacedChain.luau
S studio/sound/PlacedLevel.luau
D studio/sound/PlacedZones.luau
D studio/sound/PlaylistRules.luau
D studio/sound/Playlists.luau
D studio/sound/Shuffle.luau
S studio/sound/Sound.meta.json
S studio/sound/Sound.server.luau
S studio/sound/StreetAmbience.luau
S studio/sound/WallaRules.luau
S studio/sound/WeatherSound.server.luau
S studio/sound/client/BuskerSound.luau
D studio/sound/client/DroneHum.luau
D studio/sound/client/FootstepRoster.luau
D studio/sound/client/Footsteps.client.luau
S studio/sound/client/Footsteps.meta.json
D studio/sound/client/MusicFade.luau
D studio/sound/client/MusicFadeRules.luau
S studio/sound/client/MusicState.luau
D studio/sound/client/MusicSync.client.luau
S studio/sound/client/MusicSync.meta.json
S studio/sound/client/RoomAt.luau
D studio/sound/client/RoomTween.luau
S studio/sound/client/SoundNames.luau
S studio/sound/client/StreetSoundConfig.luau
S studio/sound/client/StreetSoundNames.luau
S studio/sound/client/StreetSoundRules.luau
D studio/sound/client/ThunderSound.luau
D studio/sound/client/Transport.luau
D studio/sound/client/WeatherAudio.luau
S studio/sound/client/WeatherPlace.luau
D studio/sound/client/WeatherSound.client.luau
S studio/sound/client/WeatherSound.meta.json
S studio/sound/client/WeatherSoundConfig.luau
S studio/sound/client/WeatherSoundNames.luau
S studio/sound/client/WeatherSoundRules.luau
D studio/sound/client/WetSteps.luau
S studio/sound/tests/ambiencerules.luau
S studio/sound/tests/footsteproster.luau
D studio/sound/tests/loadretry.luau
S studio/sound/tests/musicfaderules.luau
S studio/sound/tests/musicstate.luau
S studio/sound/tests/placedkit.luau
S studio/sound/tests/placedlevel.luau
S studio/sound/tests/placedzones.luau
S studio/sound/tests/playlistrules.luau
S studio/sound/tests/room_tween.luau
S studio/sound/tests/roomat.luau
S studio/sound/tests/shuffle.luau
S studio/sound/tests/soundnames.luau
S studio/sound/tests/streetsound.luau
D studio/sound/tests/transport.luau
S studio/sound/tests/wallarules.luau
S studio/sound/tests/weathersound.luau
S tools/rs/registersongs/Cargo.toml
D tools/rs/registersongs/src/keep.rs
D tools/rs/registersongs/src/keys.rs
D tools/rs/registersongs/src/lib.rs
D tools/rs/registersongs/src/main.rs
S tools/rs/registersongs/src/scratch.rs
D tools/rs/registersongs/src/summary.rs
S tools/rs/trackanalysis/Cargo.toml
D tools/rs/trackanalysis/src/analyse.rs
S tools/rs/trackanalysis/src/bars.rs
S tools/rs/trackanalysis/src/beats.rs
D tools/rs/trackanalysis/src/bundle.rs
S tools/rs/trackanalysis/src/config.rs
S tools/rs/trackanalysis/src/consts.rs
D tools/rs/trackanalysis/src/curves.rs
D tools/rs/trackanalysis/src/envelope.rs
S tools/rs/trackanalysis/src/error.rs
S tools/rs/trackanalysis/src/header.luau.txt
D tools/rs/trackanalysis/src/inputs.rs
S tools/rs/trackanalysis/src/lib.rs
D tools/rs/trackanalysis/src/log.rs
D tools/rs/trackanalysis/src/luau.rs
D tools/rs/trackanalysis/src/main.rs
D tools/rs/trackanalysis/src/py.rs
S tools/rs/trackanalysis/src/report.rs
D tools/rs/trackanalysis/src/run.rs
D tools/rs/trackanalysis/src/sections.rs
S tools/rs/trackanalysis/src/structure.rs
S tools/rs/trackanalysis/tests/hall_header.rs
```

## Further findings and progress

### SHOW-13 | Medium | Confirmed | Bug | A DJ already walking upstairs can enter a player's reserved stand

**HANMADANG NPC swaps.** The two inner stands must step back 1.5 studs when a player takes the decks (`studio/services/ReplicatedStorage/DalbitMix/MixVenues.luau:126–129`, `studio/club/VenueHoldWire.luau:61–68`). In `studio/club/VenueDjs.luau:328–334,349–370,375–401,478–520`, gather finishes the group's walks but moves only bodies already on a stand. It freezes the swap clock, leaving a separate swap walk active. Its asynchronous adapter in `studio/club/VenueStageSwaps.luau:121–143` completes because the missing-from-stand body was never reassigned. `studio/club/DjSwaps.luau:193–209,224–251` unconditionally walks the final leg onto the original stand and sets its counter. Neither code path rechecks room after the arrival.

**Reproduced offline.** With `studio/club/tests/venuedjs.luau:555–599,677–686`'s swapOpts, run length four, I queued the incoming body 5's walk callback instead of completing it synchronously. Signal a1 then b1, hold true with SPOT during its ascent, finish the group and then drain the incoming walk. The runner reported Held before and after. Body 5 became onStand at x 20.0562 instead of the stepped-back 21.5562, with zero warnings and no new group walk. No set change was necessary. Existing venuedjs (22) and djswaps (14) cases pass. The hold case at lines 792–811 begins before any swap starts.

**Direction.** Have an arriving swap reconcile against the current held set and room before settling, or explicitly coordinate it with gather. Regress holding and releasing mid-ascent, including when the main set changes, and check the doorway and counter. Medium complexity across the two walking controllers.

### SHOW-14 | Low | Confirmed | Quality | Thirty-one club files direct maintainers to missing tests

**Show and crowd verification.** I extracted literal studio paths ending in .luau from every assigned Luau file and checked each against this checkout. There are 33 references in 31 files to 13 absent test paths. The commands in `studio/club/client/RigStadium.luau:128`, `studio/club/client/RigStadiumSetup.luau:73`, `studio/club/client/StadiumDjLights.luau:43` and `studio/club/client/StadiumFixtures.luau:40` name missing stadium_render_session or stadium_render_fixtures files. `studio/club/tests/venuedance.luau:6` assigns stage wiring to a non-existent venuestage test. `studio/club/tests/show/laser_rig.luau:125` says laser_aim_windows checks the derivation of its constants. The only four occurrences of that filename in studio/club are comments.

**Consequence.** Following those headers cannot run the advertised checks. Maintainers can wrongly assume another suite verifies the values or integration they are omitting from their own test. Other suites do exercise parts of this area, for example `studio/club/tests/show/coord_harness_stadium_late_handover.luau:2–18` observes head movement. Their existence does not establish the specific claimed coverage.

**Direction.** Point each affected contract to a current test that checks the stated behavior or explicitly identify the coverage gap. Confirm the referenced files exist and inspect their assertions. Small documentation change, with more work if a behavioral guard was removed. No change to gate exceptions or generators.

**06:00:01 UTC** Reproduced the asynchronous DJ takeover gap with the venue swap harness and inspected the concurrent step-in and group walks. My exact path block now covers the full show assignment, with D/S depth updated in place as evidence accumulates. A Luau path cross-reference audit found missing advertised tests, with no claim that all related behavior is untested. Next tracing stadium and ECLIPSE show selection, prepared-data freshness and room rendering.

**06:03:01 UTC** Reconciled all 67 PreparedNumerics modules against docs/detail-notes/45-precomputed-shows/tools/numerics_manifest.json. Inventory, byte counts (20,734,001), SHA-256, Index digest and the three show_inputs.txt file hashes matched. Fourteen other recorded dependency bytes changed. tools/rs/numerics/src/check.rs:6–11 deliberately excludes those historical code digests. KitReads.evaluate over live KitShim matched all 2,803 recorded value hashes and returned no function rows. Loaded each configured pair through PreparedTracks.get in the Luau REPL. All 33 stadium and 10 club pairs matched analysis revision and duration and returned frozen records and scene maps. First-access sums were 267 ms stadium then 18 ms club in one local process, including shared-module reuse, excluding room compile. This is neither the official generator gate nor device timing. Kit-fed trackdata 9, venue_wire 14 and blasts_room 23 all passed. Forced room events intentionally do not replace RoomBlasts events (VenueShow header). Tracing the music source during a player DJ set.

### SHOW-15 | Medium | Confirmed | Bug | ECLIPSE's CO2 and confetti keep following the stopped house player during a DJ set

**Client show effects.** Brief 61 items 219c and 220 (`docs/prompts/61-monetization.md:1398–1404`) put all music-driven visuals on the listener's audio. Blasts are enabled at `studio/build/Kit.luau:9167–9178`. `studio/club/client/ClubBlastsWire.client.luau:48,102–131` looks up `DancePlay.musicOf()` and supplies that player's Track, TimePosition and PlaybackSpeed to BlastsPeakStep. `studio/player/client/DancePlay.luau:224–241` reads only the built rig's Music reference. The show uses a different source during a player set. `studio/club/client/RigClub.luau:616,743–762` publishes its selected deck through `studio/club/client/ClubAir.luau:24–26,48–73` as OnAirMusic with a separate OnAirTrack. The house reference remains unchanged and the player is stopped at handoff by `studio/sound/client/MusicSync.client.luau:73–89` and `studio/sound/Playlists.luau:767–777`.

**Repro and impact.** Hold the ECLIPSE decks and change from the house song to a different one. Cross an enabled jet cue or event-night peak in the new song. `studio/club/client/BlastsPeakStep.luau:63–75` advances both paths with the stopped house key and stationary position, so neither crosses the selected song's cue. Other drops at `studio/club/client/ClubRigDrops.luau:96–110` use ClubAir.deck as expected. This is a source-confirmed wiring defect. The 23 passing blasts_room checks supply frame inputs directly. I did not observe particles live.

**Direction.** Use the same resolved player and key as the rig and reset the cursor when that source changes. Test house, player A, B and release at different speeds with a known event boundary, including no replay on seek. Small to medium change with streaming and session-lifetime dependencies.

### SHOW-16 | Medium | Strong evidence | Reliability | Stadium fixture readers never rebind a replaced sibling model

**HANMADANG streaming.** `studio/club/client/RigWatch.luau:26–48,51–67` follows descendants but `whenChild` calls found only once, disconnecting from the parent when the first match appears. `studio/club/client/StadiumRings.luau:331–345` and `studio/club/client/StadiumStrips.luau:372–396` use this to watch the independent Frame sibling for the lifetime of the rig. `studio/club/client/StadiumFixtures.luau:243–255` does likewise for Sensors. The frame and sensors use default streaming, separate from the rig (`studio/context/seoul_production_rig.py:796–801`, `studio/context/seoul_production_fixtures.py:39–40,720–740`). A sibling can change identity without changing the watched rig. If that happens, newly arrived members cannot move with the rings or follow the lighting. An intact detached subtree can also leave old bindings live.

**Verification.** I drove the real RigWatch with `studio/club/tests/stadium_strips_stream.luau:117–182,228–266,341–348,394–405`'s fake tree. Leave the rig in place, add a Frame with one child, detach the whole Frame and insert a second Frame with a different child. Both immediate and deferred signals gave one found, one add, zero drops. The replacement was never seen. The existing 16 checks pass for replacing *descendants* under persistent readers. I have not established how often an entire independent sibling gets replaced under the place's specific streaming settings.

**Direction.** Scope each sibling subscription to that sibling's membership. On its removal release old bindings and return to watching the parent. Extend both fake signal modes to complete sibling swaps and count retained references and writes. Medium complexity because section lights, strips, rings and fixtures share this helper and some uses genuinely need only one callback.

**06:05:58 UTC** Reviewed RigSession start, rest, release and stop, plus venue visibility, the room registry, stream watches and the independent stadium sibling readers. Atomic membership of Rig excludes the partial-bounding-box lead. A direct stadium_strips_stream invocation hit the BuildNames symlink limitation. Following the bundle's dereferencing behavior in memory, I mapped that require to its actual studio/build/BuildNames target. All 16 existing checks passed. Replacing the complete Frame in the same mock confirmed one binding in immediate and deferred signal modes. Checking duplicate initial traversals and release/re-entry next.

### SHOW-17 | Medium | Confirmed | Performance | Stadium setup enumerates the same complete rig at least six times

**Client startup and re-stream.** `studio/club/client/RigStadium.luau:774–791,822–832` initializes StadiumRig and passes a shared watch to four subsystems. `studio/club/client/StadiumRig.luau:292–294` first scans all descendants. Each `RigWatch.add` at `studio/club/client/RigWatch.luau:40–48` connects shared signals once but still calls `w.rig:GetDescendants()` afresh. The normal setup registers bars at `studio/club/client/StadiumStrips.luau:295,448–449`, strobes at `studio/club/client/StadiumStrobes.luau:168`, wash and haze separately at `studio/club/client/StadiumFixtures.luau:273–285`, and riders at `studio/club/client/StadiumRings.luau:474`. The gates are at `studio/club/client/RigStadiumSetup.luau:457–473,498–507,522–532,547–553`.

**Scale.** The real Kit and SeoulShowPlan in Luau confirmed active families, Ripple, five rings, 24 LED bars and 376 fixture rows. The generator excludes two platform rows and makes one model for each of the other 374 before its parts and nested children (`studio/context/seoul_production_fixtures.py:275,688–699,720–740`). At least 6N descendant references enter six temporary arrays on each full rig arrival, N being the number of descendants. Even ignoring parts, 374 models alone yield 2,244 references, at least 1,870 repeat array entries. These are derived lower bounds for registration, not a per-frame charge or measured stall.

**Direction.** Batch initial discovery or pass the initial inventory through startup and retain only the live subscriptions afterward. The readers still each inspect relevant instances. Count GetDescendants calls and temporary allocation and compare first-frame startup timings and streaming churn. Medium complexity. Keep late registrations current, preserve initialization order and avoid retaining a stale complete array.

**06:08:29 UTC** Counted rig and Frame descendant scans against production setup, excluding the optional deferred pass from the lower bound. A second context rollover interrupted the panel and cue trace around 06:06:55–06:08:20 UTC. Resuming with ClubLightsRig, StadiumLightsCues, PanelLights and visibility transitions before the offline Rust tools. Tracking release versus full stop separately.

### SHOW-18 | Medium | Confirmed | Bug | Ending ECLIPSE's cue erases a different cue still running in the stadium

The STAFF LIGHTS pane is intended to indicate a cue this client is showing, or AUTO if none (studio/sky/client/PanelLights.luau:8–10,137–144,197–212). It deliberately aggregates momentary channels across venues. The issue here is losing the *only remaining* non-momentary cue. Each venue's server Configuration is independent (studio/club/ClubLights.luau:139–162, ClubLights.request). Both rigs publish to the same local player attribute (studio/club/client/ClubLightsNames.luau:25–26,94). ECLIPSE's running writes `player:SetAttribute(Names.Player.Running, kind)` unconditionally on its own transitions (studio/club/client/ClubLightsRig.client.luau:129–135,249–257). StadiumLightsCues.running guards its own clear by value, then deduplicates *all* frames on local `kind == h.running` (studio/club/client/StadiumLightsCues.luau:24–25,83–92,154–167).

With the stadium playing, request ECLIPSE STROBE, then stadium SWEEP, then ECLIPSE AUTO while the sweep is still active. ECLIPSE uses the server clock even if its track is nil (studio/club/client/ClubLightsRules.luau:113–130). The observed-by-code attribute sequence is Strobe, Sweep, nil. Subsequent stadium frames know Sweep but never restore it. The pane and rail say AUTO and LightsRow.pends suppresses feedback on an AUTO reset (studio/sky/client/LightsRow.luau:34–36,46–47). No physical loss of the stadium sweep is implied. The reverse ordering also loses a remaining cue when both are the same kind. The documented last-writer preference while two run provides no fallback when one ends.

Direction and check — one publisher should retain each venue's current cue and recompute after a change, clear or teardown. Reproduce the sequence above and both end orders with equal kinds, then end the survivor and assert AUTO. Medium complexity. Preserve the pane's aggregation semantics and independent fog, confetti and panel pending channels.

### SHOW-19 | Low | Confirmed | Reliability | Leaving stadium sight freezes the last reported LIGHTS cue

In studio/club/client/RaveRig.client.luau:193–200,251–262 a stadium receives the distance gate from studio/services/ReplicatedStorage/DalbitShared/KitClientGate.luau:27–32. Move the camera beyond the box plus 400 studs and hysteresis during a cue, keeping the model resident (studio/club/client/RigSight.luau:29–39). At the next half-second gate transition studio/club/client/RigSession.luau:128–150 calls `drive.release()` once and returns on every hidden frame. This bypasses both normal cue advancement and the idle rest path. In studio/club/client/RigStadium.luau:453–471,568,676–692,834–842, rest calls `StadiumLightsCues.clear(cues)`, full stop unregisters it, but release restores the physical rig without clearing the reported cue.

Even an AUTO while hidden only refreshes the rule inputs (studio/club/client/StadiumLightsCues.luau:94–110,154–167,203–215). With no other venue active, the STAFF rail keeps showing the expired cue until re-entry or full stop. This requires no concurrent venue writes. Check by keeping the rig loaded through a gate transition, a cue expiry, a server AUTO, then re-entry. The rail should show AUTO on release and retake a still-valid cue on re-entry. Small change to release the local cue contribution with the rig, preserving the live configuration and coordinating with SHOW-18. No live camera or streaming behavior measured.

### SHOW-20 | Medium | Confirmed | Reliability | An empty default registration leaves the receiver waiting forever

The documented default path (docs/ops/adding-music.md:51–66) runs registersongs, starts the relay and leaves the logger's KEYS empty for automatic selection. At this checkout I evaluated VenueLists.keys against live KitShim and Show/TrackData in Luau. All 33 listed keys have data. The exact one-tab regex in tools/rs/registersongs/src/keys.rs:10–28 also matches 33 entries. In tools/rs/registersongs/src/main.rs:103–127, register prints `nothing to log`, stops only for --dry-run, then calls receive. At lines 86–100 that waits synchronously for the child to exit on ALL-DONE.txt (tools/rs/registersongs/src/lib.rs:40–47).

The corresponding default logger returns `"nothing to log"` at docs/detail-notes/eclipse-cues/tools/log_tracks.client.luau:101–108, before postSummary at 377–419. The receiver at docs/detail-notes/eclipse-cues/tools/recv.py:40–43,54–55 therefore has no completion signal. This is a source trace of the current input, without launching any service. The operator has to interrupt the command. Empty work should end successfully.

Direction and check — provide an explicit empty completion handshake or a separate opt-in for re-logging when zero keys need data. Check the current checkout with default keys and an intentional manual re-log, verifying termination and unchanged sources on empty input. Small change across registration and its logger, with care to preserve re-log support.

### SHOW-21 | Medium | Confirmed | Reliability | An interrupted playback can replace a good band log with a truncated one

Registration promises to keep complete logs (tools/rs/registersongs/src/lib.rs:1–3,18–23). The logger has the expected length (docs/detail-notes/eclipse-cues/tools/log_tracks.client.luau:254–259) but `step` accepts any fall back by more than 0.05 s or stop after *any* advance as normal completion (268–284). runGroup logs the reached time to the console and sends only the lost packet count (342–375,378–389). A 180 s track stopped or reset after 60 s with every post acknowledged thus reports zero losses. There is no duration or completion check in tools/rs/registersongs/src/keep.rs:19–53, decide and keep_logs. The code executes `fs::copy(&src, &dst)` over the existing log before analysis (tools/rs/registersongs/src/main.rs:130–148).

tools/rs/trackanalysis/src/run.rs:140–177 skips logs of fewer than two rows but passes this shortened log through. tools/rs/trackanalysis/src/analyse.rs:90–96 takes `rows.last()` as its duration. The apparent 60 s run can be internally dense and valid. studio/club/tests/show/trackdata.luau:105–151 checks presence and internal bounds without knowing the original asset length. The earlier log has already been replaced even if later analysis fails. No current damaged asset inferred.

Direction and check — propagate incomplete playback separately from delivery loss. Require end coverage against the known length, allowing a bounded final sample gap for ordinary reset. Test a clean early stop, a full playback that resets just before the final sample, and an existing log on failure. Verify early stop keeps the old bytes and warns or re-logs. Medium complexity spanning logger and registration. Avoid rejecting normal end-of-track timing jitter.

### SHOW-22 | Medium | Strong evidence | Reliability | The registration relay can acknowledge rejected batches and declare a lost summary complete

In the registration dependency docs/detail-notes/eclipse-cues/tools/log_relay.server.luau:38–58,78–87, postOnce returns the result of `pcall` around RequestAsync. The retries and FireClient acknowledgment use that call-status boolean, ignoring the response's success and status fields even though line 106 reads StatusCode for the relay probe. For a returned unsuccessful HTTP response without an exception, a row batch is treated as delivered. The logger increments its loss count only on a false or absent acknowledgment (docs/detail-notes/eclipse-cues/tools/log_tracks.client.luau:342–353). tools/rs/registersongs/src/keep.rs:20–36 then accepts the partial file if present. The ordinary local receiver usually replies 200. The observed failure path here is the source branch under an unsuccessful response, without a network or engine run.

There is a second, unconditional end-of-run consequence even for thrown transport failures. In log_tracks.client.luau:378–398,418–419 the summary callback checks the file name alone, drops the negative result, and prints ALL DONE even if no success arrived. The operator is told to stop Play at this point (docs/ops/adding-music.md:69–73) while tools/rs/registersongs/src/main.rs:86–100 can still be waiting for that summary. Require a successful response end to end, with explicit failure and an actionable stop/retry path for the summary. Exercise a returned 5xx, a thrown post, a lost summary and a successful retry. Small to medium complexity across the relay, logger and command. Preserve ordered delivery and safe handling of repeated rows (tools/rs/trackanalysis/src/log.rs:29–63).

**06:11:07 UTC** Focused offline checks passed clublights 12, clublightsread 3, laser_force 17, stadium_lights 14 with Kit and ClubLights, venue_show 12 with Kit and NPC stubs, prepared_runtime_core parity and prepared_families 96 cases plus pendulum bounds. The panel aggregation of short fog and confetti channels is intentional. Traced song registration into the logger dependencies owned by ops. All 33 default keys currently have data. Repeated HTTP rows are discarded by log::parse, so identical data retries do not double their weight. No services started. Next examining generation validation, publication and scaling.

### SHOW-23 | Low | Confirmed | Reliability | Non-finite log times reach grid allocation before validation

tools/rs/trackanalysis/src/log.rs:29–64 accepts a row with present time and RMS via `py::float(x).map(Some)`. tools/rs/trackanalysis/src/py.rs:68–73,170–190 deliberately supports infinities and NaN for parity. The application boundary does not restrict the values. In a malformed log with otherwise valid rows and an infinite last time, tools/rs/trackanalysis/src/run.rs:151–170 passes the row-count check. tools/rs/trackanalysis/src/analyse.rs:90–95 uses the last time as duration and calls grid. At tools/rs/trackanalysis/src/envelope.rs:11–14 the saturating conversion followed by `+ 1` overflows with checked arithmetic. In a wrapping build that conversion can yield an empty grid while tools/rs/trackanalysis/src/curves.rs:17–25 still requests an unrepresentable vector capacity. tools/rs/trackanalysis/src/luau.rs:79–84 checks finite numbers much later.

This is a malformed-input failure, verified by following types and bounds. No large allocation attempted. All 39 current inputs had finite parsed values in an independent read. Reject non-finite times and unusable ranges with key/line context before sorting or allocating, preserving py::float's documented grammar for its other users. Exercise invalid time, negative time, non-finite levels and a normal log. Expect a bounded diagnostic and unchanged prior outputs. Small complexity, with a compatibility decision on skipping individual malformed levels.

### SHOW-24 | Medium | Confirmed | Performance | Track analysis creates two temporary strings per ordinary numeric field

Each regeneration or --check traverses the selected logs (tools/rs/trackanalysis/src/run.rs:140–170,338–357). tools/rs/trackanalysis/src/log.rs:33–49 invokes py::float for each nonblank field of each accepted row. In tools/rs/trackanalysis/src/py.rs:174–208, `unsigned.to_ascii_lowercase()` materializes an owned string to recognize special names and `String::with_capacity(unsigned.len())` creates another to strip separators. The ordinary decimal path then parses that copy. The parser also collects two vectors per row.

My read-only count selected exactly the keys in the two generated modules, discarded repeats and invalid rows per log::parse, and counted nonempty numeric fields. Across 33 venue and 6 hall logs there were 1,016,166 usable rows, 7,112,463 numbers, 43,717,896 field characters and no underscore-bearing row. This entails 14,224,926 source-level temporary string constructions on the normal path per combined run, linear in the field count. This counts operations on actual inputs, without allocator instrumentation or a timing claim.

Direction and measurement — borrow the common decimal slice for parsing, keep Python-compatible underscore/sign/special handling as fallback, and consider fixed-size fields. Compare allocation counts and release elapsed time on both folders before and after, including the parser's grammar tests and byte equality of generated output and report. Small to medium complexity. Avoid broadening accepted spellings or changing signed zero and rounding.

### SHOW-25 | Low | Confirmed | Performance | Analysis rebuilds identical time grids and scans every sample again for each section

In tools/rs/trackanalysis/src/analyse.rs:93–116,133–150,175–200 the RMS grid used for onset is rebuilt for bars. With sufficient bass, the same lag-adjusted bass grid feeds onset, pulse depth and bars via three separate `grid` calls. The earlier *unadjusted* bass grid used to determine lag is separate and excluded from this count. Each grid allocates totals, counts and result cells and traverses the sample array (tools/rs/trackanalysis/src/envelope.rs:11–55). Separately tools/rs/trackanalysis/src/sections.rs:95–106,123–132 filters the entire energy and RMS arrays for each disjoint section, giving S × (R+B) time where S is sections, R rows and B energy bins.

All 39 tracks currently satisfy the 0.5 bass coverage threshold. Counting parsed rows, last times, bass points, 0.01 s cells, 0.125 s bins and generated section calls per key gave 117 repeated grid builds, 2,624,754 redundant grid cells and 3,048,032 duplicate point visits per combined generation/check. The 293 sections account for 8,296,587 full-array predicate evaluations over 1,016,166 rows and 70,012 bins. Counts are derived, with no wall-time or frame-rate claim.

Direction and measurement — retain bounded references to the existing RMS and adjusted bass cells, and use ordered cursors or partition points to limit per-section slices. Measure release time and peak memory over both log folders and ensure byte parity, including samples exactly at section boundaries and tracks lacking bass. Medium complexity. Longer-lived vectors can increase peak memory. Preserve floating summation order and before/after lag semantics.

### SHOW-26 | Medium | Confirmed | Quality | The live Kit and the analyzer can disagree after an equivalent literal edit

The key printers in tools/rs/trackanalysis/src/bundle.rs:26–51 evaluate the Kit. The same run's KitValues::load uses unscoped first regex matches from raw source for quiet, phrase, bar and tempo constants, with no end-of-expression check (tools/rs/trackanalysis/src/inputs.rs:24–40,68–96,153–171). There are already two numeric `PhraseBeats` matches at studio/build/Kit.luau:6972,8053. Today they agree. Numbers from this second parser control the onset calculations in tools/rs/trackanalysis/src/analyse.rs:89–118, bar edges at 176 and the emitted beat spacing at tools/rs/trackanalysis/src/luau.rs:149–157.

Concrete check — in memory only, applying the source's CLUB_QUIET_PATTERN to studio/build/Kit.luau:2985 yielded 0.0001. Spelling the identical value 1e-4 in that string yielded 1. The Luau interpreter confirmed `1e-4 == 0.0001`. A generator run and its own --check can therefore agree on the wrong floor, changing analysis after a no-op Kit refactor. There is no current mismatch asserted.

Direction and check — consume the evaluated fields alongside the keys, or reject incomplete and ambiguous literal matches. Test a numerically identical exponent spelling and an unrelated earlier PhraseBeats literal. Require identical results or an explicit unsupported-form error. Medium complexity given the shared Luau bundle, field identity, numeric precision and byte-parity requirements.

### SHOW-27 | Low | Confirmed | Quality | Generated rerun instructions lose path boundaries

tools/rs/trackanalysis/src/main.rs:24–50 accepts one or two path arguments, including quoted folders with spaces. In tools/rs/trackanalysis/src/run.rs:97–119, header_source represents an in-repo path as a plain string and header_command joins arguments with spaces (`"{HEADER_RUN} {source} {hall}"`). tools/rs/trackanalysis/src/luau.rs:263–277 and tools/rs/trackanalysis/src/header.luau.txt:2–4 put that text in the generated rerun command.

For example, a single logs folder named `logs/band data` is emitted as two command arguments. Following the printed command then selects two different folders or fails. The two-folder case can produce three arguments and fail immediately. The check at tools/rs/trackanalysis/tests/hall_header.rs:35–45 covers only paths that need no quoting. The existing canonical folders are valid. Preserve shell argument boundaries in the recorded command or explicitly reject unsupported path forms. Test one and two paths containing spaces and verify the command recovers the original arguments while existing simple headers remain identical. Small change. Keep human-readable source text separate from command quoting.

**06:13:48 UTC** Completed a direct or sampled pass over all 29 assigned Rust paths. trackanalysis stages both generated outputs and preserves failed rollback backups in run.rs. Its partial-log warnings are documented. Across the 39 keyed log files (50,832,228 bytes), static per-row accounting found no negative or nonfinite numbers and no generated-duration discrepancy. Derived costs in SHOW-24/25 are counts, without a Rust profile. Luau trackcodec passed 6. No Rust build invoked. Checking remaining show runtime, input equivalence and test coverage next.

### SHOW-28 | Medium | Confirmed | Bug | A single staff laser press replays at the start of later tracks

docs/prompts/51-laser-geometry.md:56,70,124 and studio/club/client/Show/Laser/LaserForce.luau:8–18 define one snap to the next downbeat and a finite hold. The server retains the last press, including after a sweep has expired (studio/club/ClubLights.luau:139–175). On *each track key change* studio/club/client/StadiumLightsCues.luau:170–200 marks the force dirty and reads the old press again. This path omits the LIGHTS Until, and a LASERS press has no such field to check.

Both venues use studio/club/client/StadiumLasers.luau:106–118,201–210 (studio/club/client/EclipseLasers.luau:226 and studio/club/client/RigStadium.luau:573). Its conversion `BeatMap.beatAt(map, s.pos + (serverTime - s.now))` sends an old press to a negative song time. studio/club/client/Show/BeatMap.luau:96–104 clamps it to the first beat. LaserForce.read:144–169 then treats it as a fresh first-bar request. Expiration only clears the local cached result, leaving the same stamp available to the next track. This changes both the rendered pattern and the staff indicator.

Read-only Luau reproduction — loaded live Kit, the 33 generated show analyses, BeatMap, SectionMap and LaserForce. Applied StadiumLasers' conversion at position 0, now 1600, sweep stamped 1000, actual section starts and ClubLightsConfig.SweepBars (see studio/club/client/Show/Laser/LaserVenueInput.luau:159–161 and LaserPlan.luau:306–309). **33/33** reported a running force from a press ten minutes old. This exercised real pure functions, without a rig or network. Bind a press to its playback epoch or reject a pre-track time before the clamping map query, accounting for deck rate and seeks. Test a consumed stamp over two track changes and a late join during a valid hold. Medium complexity. Avoid breaking a pending press arriving near track start.

### SHOW-29 | Low | Confirmed | Bug | A track pickup is treated as a valid STAFF downbeat

A current, genuine press during a track's opening before its first downbeat is a separate case. studio/club/client/Show/Laser/SectionMap.luau:117–134,303–326 explicitly prepends the pickup to `starts`, correctly for section rendering. studio/club/client/Show/Laser/LaserPlan.luau:188,234–242 exposes that array as barStarts. studio/club/client/StadiumLasers.luau:204–206 passes it as `force.downbeats`. studio/club/client/Show/Laser/LaserForce.luau:128–135,154–169 accepts equality as a downbeat. BeatMap.beatAt at or before the first knot yields firstBeat (studio/club/client/Show/BeatMap.luau:96–104).

The same live Kit/SectionMap check classified **9/33** generated analyses with starts[1] earlier than analysis.downbeats[1], by 1 beat for two tracks, 2 for two and 3 for five. A press at song start in these tracks starts early and counts the partial opening against its hold, contrary to docs/prompts/51-laser-geometry.md:124. Supply the validated downbeats for staff quantization independently of the pickup-inclusive section starts. Test exact beat zero on a pickup track, a press after the last playable downbeat and a track opening on a genuine downbeat. Small change with care at the track's final partial bar.

### SHOW-30 | Medium | Confirmed | Bug | A pending laser force cancels coordination before its downbeat

studio/club/client/Show/Laser/LaserForce.luau:144–176 returns scheduled forces ahead of their start. The existing passing check in studio/club/tests/show/laser_force.luau:88–94 requires this. studio/club/client/StadiumLasers.luau:204–210 sets ctx.force immediately and uses LaserForce.running only to publish the indicator. A request made between downbeats while a coordinated pattern is running therefore has a non-nil force but no running indicator.

studio/club/client/Show/Laser/LaserFrame.luau:688–705 takes the coordinated path only when `coord ~= nil and ctx.force == nil`. It also disables the ordinary light hits when any force exists. The fallback drawForce at 417–422 *correctly* refuses the scheduled shape until its start. This leaves an intervening slice of unrelated ordinary laser output while the other fixtures stay coordinated. The documented window is atBeat to untilBeat (same file:8–10, docs/prompts/51-laser-geometry.md:124).

Direction and check — retain the schedule in the receiver but evaluate the frame using only a currently active force. Compare coordinated beams and ordinary hit/flare output with and without a pending request at beat 5.5, then immediately before and at beat 8 on a four-beat grid. Expect exact agreement until beat 8 then the requested override. Small change. Retain reduced-motion precedence and the ability to cancel a pending press.

**06:16:41 UTC** luau-compile --null succeeded over all 1,044 assigned Luau paths in nine batches. EventCursor bisects both endpoints and resets on seeks as specified. Verified the current per-emitter rate in briefs 76/85 supersedes 55's original value. Pure Luau queries against all 33 show tracks reproduced stale sweep reuse and counted 9 pickup openings. The force test's future-release case is intentional at the scheduler boundary. The render switch consumes that future value too early. Next distinguishing real-time and song-time flash checks and reviewing remaining mixer and UI integration.

### SHOW-31 | Medium | Strong evidence | Bug | Fast deck playback shortens laser intervals below the requested wall-clock gap

docs/prompts/76-laser-patterns.md:54–55 requires a strict 0.05 s between flashes per laser, carried forward by docs/prompts/85-coordinated-firing.md:54. The DJ tempo reaches +8% and a held nudge adds 4% (studio/services/ReplicatedStorage/DalbitMix/MixConfig.luau:196,241–249 and DeckMath.luau:105–111). studio/club/client/RigStadium.luau:497–516,523–530 reads the source player's PlaybackSpeed and supplies it for the head cap (studio/club/client/VenueHeadLevels.luau:207–210,294) but the laser pass at RigStadium:573 takes only the song position. In studio/club/client/StadiumLasers.luau:194–211 the gate is the room's song-time plan, built from beat-derived times (studio/club/client/Show/Laser/LaserPlanOnsets.luau:236–253 and studio/club/client/Show/RoomShow.luau:468,558).

With the existing pure fixture setup (studio/club/tests/show/fixtures/laserengine.luau:145–167,182–197) I queried all 43 configured pairs. The stadium's 281,544 adjacent same-emitter planned intervals included 54 shorter than 0.05 s after division by 1.08. ECLIPSE's 36,822 included none. A second check used the actual LaserEngine.evaluate output and the same dark-to-lit transition criterion as studio/club/tests/show/laser_engine_fire.luau:238–258. On StadiumEarthriseTrance, sample song time `186.29 + frame * speed / 144` over roughly 0.09 s before to 0.11 s after, reduced motion off, no staff or coordination override. Emitter index 69 relit on frames 1 and 8 at 1.08× (48.61 ms), versus frames 1 and 9 at 1× (55.56 ms). It also fell below 50 ms at 165 Hz. I discarded the first observation if already lit, which removed spurious short readings in an exploratory pass. At 120 and 240 Hz the same offsets did not reproduce it.

This demonstrates the ungated-by-speed ordinary engine path offline. The final live pattern slot, occlusion, client frame cadence and resulting displayed light were not measured. No claim about screen luminance or health. Check accelerated, nudged, reduced and ordinary decks through the actual venue selection and final writer, with an independent per-emitter elapsed-time trace. Direction — use effective speed or a final elapsed-time guard for actual rising edges. Medium complexity. Preserve the song's phase, existing holds and brief 85 coordination.

### SHOW-32 | Low | Confirmed | Quality | The laser engine fixture uses a different staff sweep duration

studio/club/tests/show/fixtures/laserengine.luau:2–6,145–167 describes setup like the game but sets `sweepBars = ENGINE.Score.ShapeBars.Default`. The production adapter at studio/club/client/Show/Laser/LaserVenueInput.luau:159–161 sets ClubLightsConfig.SweepBars (studio/club/client/ClubLightsConfig.luau:29). I evaluated both values in the same Kit-fed Luau fixture, getting 4 and 8 bars respectively. studio/club/client/Show/Laser/LaserPlan.luau:306–309 returns this value for the venue sweep. The separate test in studio/club/tests/show/laser_force.luau:43–45 supplies its own bars callback.

The fixture therefore cannot validate the production staff hold length by compiling its ordinary engine. It can remain green with a half-duration sweep or drift when unrelated shape defaults change. Use the production input builder or the owning duration, and assert forceBars for a real venue sweep alongside the pure scheduling checks. Small test-fixture scope. Keep intentionally synthetic force clocks separate. This discrepancy does not affect the unforced timings in SHOW-31.

**06:19:49 UTC** Ran the laser_engine_fire, laser_fire and laser_coord_overlap checks in memory with Kit and NPC stubs. The results were 28, 725 and 30 passes, respectively. The firing suite also printed a warning summary for 5,016 empty layer draws retaining the previous shape. A first wrapper invocation failed in JavaScript before running a suite and was corrected. Scanned all configured laser plans, with no accepted-ID versus family-gate discrepancies on the fixture onsets. Rechecked accelerated engine transitions without counting first-frame already-lit beams. Next examining coordinated overrides and final report evidence.

**06:20:45 UTC — qualification on SHOW-31.** Replayed the three sampled windows on StadiumEarthriseTrance in the existing CoordHarnessStadiumChecks world, recording actual Enabled transitions per laser across 460 mock beams with the source rate set to 1.00, 1.08 and 1.12. In all nine, BURST held the slot. There were no short intervals from two genuine rising edges in those windows. This disproves the ordinary-path example *as a current full-stack reproduction*. Treat SHOW-31 as a latent issue in the ordinary fallback path, pending the full slot check below. The pure fixture measurements still stand. The position difference is explained by studio/club/client/CoordVenue.luau:350–390 and studio/club/client/Show/Laser/LaserFrame.luau:688–693. The harness uses studio/club/tests/show/CoordHarnessStadiumWorld.luau:299–307,334–355 and CoordHarnessStadiumRead.luau:246–257 in that directory.

**06:22:25 UTC — stronger integration evidence for SHOW-19, SHOW-28 and SHOW-30.** Ran the existing coord_harness_stadium_entry via its full header source list through Luau stdin. All 6 checks passed. Used its CoordHarnessStadiumChecks.new world, real rig modules and a mock clock, with mock signal delivery via env.fire as documented in studio/club/tests/show/CoordHarnessStadiumRoblox.luau:17–25. An exploratory SetAttribute without this explicit event does not wake the mock handlers (studio/club/tests/RaveRoblox.luau:580–590). Only the corrected probes below are used.

- SHOW-19 — starting a Strobe, toggling the injected sight function, publishing AUTO and advancing beyond expiry yielded Running = Strobe while lit, Strobe immediately after release, Strobe after hidden AUTO and expiry, then nil on return.
- SHOW-28 — on StadiumEarthriseTrance the sweep's laser level was venue at positions 4 and 8, then nil at 25 and 35. Changing only the music track to StadiumTribalTechno and resetting position yielded venue again at 0, 0.12, 2, 4 and 9, then nil by 18. No new press. The LIGHTS Running attribute was nil throughout the second track.
- SHOW-30 — at StadiumEarthriseTrance position 186.23 the same two frames had 40 enabled mock beams of 460. Stamping FAN, signaling its attribute and repeating that position produced 0 then 0 while the force indicator was still nil and the rig's pattern remained BURST. Samples through position 186.70 still had 0. At position 187 the indicator read fan and 40 beams were lit. A pending command changes the actual mock writers before the scheduled onset.

**SHOW-31 disposition — exclude from confirmed current defects.** Subsequent mock checks over the other two tracks with close planned intervals, StadiumRisingBeyondTheStars (sampled windows around 67.17, 68.92 and 70.18) and StadiumUndergroundRave (around 2.213), showed BURST or CAROUSEL and no sub-50 ms pairs across repeated dark-to-lit observations at 144 Hz. Retesting the original track while a fan request pended also showed no short intervals. KitShim confirmed both coordination flags enabled as in the harness. Keep the ordinary-engine result only as a fallback regression risk. The full current path did not reproduce it in the sampled windows.

**06:22:43 UTC** The stadium harness resolved the timing ambiguity and reproduced three staff-lighting defects against the integrated mock writer. Downranking SHOW-31 as recorded above. Checking exact report coverage, path citations, open edge cases and the remaining inventory limits before the deadline.

### SHOW-33 | Low | Confirmed | Quality | Weather audio's stop handles do not release the full graph they own

studio/sound/client/ThunderSound.luau:12,36–49,121–131 returns a stop callback. makeChain parents a device output and three wires directly in the supplied folder. The callback destroys the players and filter but has no references to that output or those wires. studio/sound/client/DroneHum.luau:10,32–58,112–129 similarly leaves the player-to-fader and per-emitter wires. The parent is explicit in studio/sound/client/WeatherAudio.luau:49–51 and studio/build/Kit.luau:6704–6709 (`w.Parent = parent`). Destroying the points and players does not remove sibling instances.

The current caller at studio/sound/client/WeatherSound.client.luau:8,30–32,44–67 deliberately starts each once for the client lifetime. There is no evidence of per-frame growth today. The maintenance risk is teardown or restart against a shared folder, such as re-binding a replaced publisher or isolating an audio component in a test. Each stop/start retains obsolete graph nodes, and destroying the shared folder would also affect unrelated audio. Keep references to the components' own nodes or give each an owned subfolder. Verify start/stop twice in one shared folder returns its node inventory to baseline and leaves the busker untouched. Small complexity. Preserve mixer discovery through the folder.

**06:25:09 UTC** Rechecked PanelMusic's per-zone buttons against Mix.server's single hall.line.remove callback, plus MixLineArgs, MixLinePay, MixDecksFade, presence, audio graph ownership and cleanup. Additional focused existing tests passed 95 checks in 10 server mixer files, 200 in 16 replicated mixer files, 16 Kit-backed mix_venues cases, and 48 in 8 sound files including the Kit-backed placedkit and placedlevel tests. No engine profiling. Compared the report with inventory.tsv and verified 1,104 unique owner path lines, zero missing or extra paths and all 212 machine-recognized path and line references within their files. Final cross-checks on report limits and test evidence remain.

## Verification appendix

**SHOW-14 cross-references.** I repeated the literal path scan against all assigned Luau files. Each line below lists the missing target followed by the current references, for all 13 missing targets and 33 references in 31 files.

- `studio/club/tests/show/eclipse_room.luau` — `studio/club/client/EclipseRoom.luau:44`, `studio/club/client/EclipseRoomGeometry.luau:31`, `studio/club/client/RoomSettings.luau:27`, `studio/club/tests/inlaytiles.luau:4`
- `studio/club/tests/show/eclipse_show.luau` — `studio/club/client/EclipseShadowStats.luau:19`, `studio/club/client/EclipseShow.luau:90`
- `studio/club/tests/show/laser_aim_windows.luau` — `studio/club/tests/show/laser_fan_moves.luau:86`, `studio/club/tests/show/laser_group_shapes.luau:62`, `studio/club/tests/show/laser_rig.luau:125`, `studio/club/tests/show/laser_venue_shapes.luau:66`
- `studio/club/tests/show/seoul_room.luau` — `studio/club/client/RoomSettings.luau:27`, `studio/club/client/SeoulRoom.luau:44`
- `studio/club/tests/stadium_render_fixtures.luau` — `studio/club/client/DjLight.luau:17`, `studio/club/client/StadiumDjLights.luau:43`, `studio/club/client/StadiumFixtures.luau:40`
- `studio/club/tests/stadium_render_heads.luau` — `studio/club/client/StadiumCones.luau:81`, `studio/club/client/StadiumRigNames.luau:38`
- `studio/club/tests/stadium_render_lasers.luau` — `studio/club/client/StadiumLaserStops.luau:35`
- `studio/club/tests/stadium_render_latch.luau` — `studio/club/client/EngineLaserPass.luau:28`, `studio/club/client/LaserLatch.luau:23`
- `studio/club/tests/stadium_render_leds.luau` — `studio/club/client/StadiumLightsCues.luau:28`, `studio/club/client/StepTint.luau:15`, `studio/club/client/UndersideMap.luau:17`, `studio/club/tests/show/stadium_led_patterns.luau:18`
- `studio/club/tests/stadium_render_moment.luau` — `studio/club/tests/show/venue_head_levels.luau:22`
- `studio/club/tests/stadium_render_rings.luau` — `studio/club/client/StadiumRigNames.luau:39`, `studio/club/client/StadiumRings.luau:46`
- `studio/club/tests/stadium_render_session.luau` — `studio/club/client/RigStadium.luau:128`, `studio/club/client/RigStadiumSetup.luau:73`, `studio/club/client/StadiumBlasts.luau:28`, `studio/club/client/VenuePlans.luau:11`, `studio/club/tests/rave_runner.luau:5`
- `studio/club/tests/venuestage.luau` — `studio/club/tests/venuedance.luau:6`

## Ownership and integration

- The server's venue line owns a DJ turn, its voters and outcomes. MixDecks provides audible-deck changes and house fills. MixLineApply bridges these to DalbitWork and the profile's earnings. The payout and vote failures cross these seams. The staff panel in DalbitSky independently owns the selected venue and its pending feedback.
- Playlists owns handoff, per-zone pause and list state (studio/sound/Playlists.luau:748–818). A client listener's deck ownership is shared via studio/services/ReplicatedStorage/DalbitMix/ListenerClock.luau:22–29 with MixEngine setting and clearing it at studio/player/client/MixEngine.luau:555,618. The venue session registry uses identity when clearing a session (studio/club/client/VenueShows.luau:23–38). The local staff cue attribute instead has two direct publishers, with the collision and stale release cases above.
- The runtime `shared` accesses in studio/services/ServerScriptService/DalbitMix/MixVenue.luau:206–208 use an explicitly typed argument. I found no evidence of a new undeclared global state channel from the token scan. This is a limited static check. The server Configuration, client rig-local mutable state and frozen generated data have different lifetimes.
- Registration owns copying the complete logs. The logger and relay are ops dependencies. trackanalysis owns both output modules. The two-output backup and rollback path at tools/rs/trackanalysis/src/run.rs:225–286 does not include the earlier raw-log copy. Movement data and its Rust gate are cross-scope consumers.

## Scope result and limits

**Changes required.** SHOW-01 through SHOW-04 have the largest player impact. A running vote can pay out or lose its original DJ, a staff action can penalize the wrong venue, and the same fill can be credited twice. Passing isolated line, deck and panel tests do not cover these combined transitions.

Of 33 numbered observations I retain **32 findings** after withdrawing SHOW-31 from current defects, as qualified above. The retained set has 4 High, 19 Medium and 9 Low. There are 30 Confirmed by source or offline execution and 2 Strong evidence (SHOW-16 and SHOW-22). By category there are 11 Bug, 9 Reliability, 7 Performance and 5 Quality. This is the independent reviewer assessment for director adjudication.

| Primary area | Deep | Sampled | Mechanical |
| --- | ---: | ---: | ---: |
| Club server | 14 | 18 | 62 |
| Other club client | 15 | 40 | 175 |
| Prepared numerics | 1 | 66 | 0 |
| Show core including coordination and lasers | 9 | 16 | 102 |
| Club tests and fixtures | 11 | 41 | 264 |
| Shared mixer and tests | 14 | 31 | 97 |
| Server mixer and tests | 14 | 28 | 0 |
| Sound and tests | 19 | 38 | 0 |
| Registration and analysis | 16 | 13 | 0 |
| Total | 113 | 291 | 700 |

The exact path block above is authoritative. Generated module sampling refers to the digest and runtime data checks. It does not mean line-by-line inspection of numerical payloads. For test files, sampled coverage includes focused execution or reading the relevant expectations. The fixture-dependent checks used source arguments in memory to avoid writing temporary bundles. The final focused checks passed flashguard 10, laser_sectionmap 16, comfort 11, clock 23, roomevents 15, atmosphere 21 and mix_local_reconcile 5.

The 700 mechanically checked files include 264 club tests and fixtures, 102 core show modules and 175 other club client files. The deepest remaining uncertainty is choreography outside the sampled windows, followed by unsampled test assertions and player-input behavior in the live engine. No real joins, networking, persistence, device audio, asset loading, rendering, streaming or screenshots were exercised. Source-derived operation counts are distinguished from local elapsed times and neither is a live frame budget. I did not launch registration, invoke a Rust build, run the whole workspace, regenerate content or start any Studio, Rojo or network service. The only written file is this report.

**Retained findings by rank**

- High — SHOW-01, SHOW-02, SHOW-03, SHOW-04
- Medium — SHOW-05, SHOW-06, SHOW-07, SHOW-08, SHOW-09, SHOW-11, SHOW-12, SHOW-13, SHOW-15, SHOW-16, SHOW-17, SHOW-18, SHOW-20, SHOW-21, SHOW-22, SHOW-24, SHOW-26, SHOW-28, SHOW-30
- Low — SHOW-10, SHOW-14, SHOW-19, SHOW-23, SHOW-25, SHOW-27, SHOW-29, SHOW-32, SHOW-33

**06:27:02 UTC** Final readback matched all 1,104 primary paths exactly once and the per-area sums of 113 deep, 291 sampled and 700 mechanical. The retained rank list excludes SHOW-31. All 244 unique machine-recognized path and line ranges resolved within 164 existing files. Main HEAD remained 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78 with no tracked changes.

Finished 2026-12-26 06:27:16 UTC. Verified 32 distinct IDs on the three retained rank lines.
