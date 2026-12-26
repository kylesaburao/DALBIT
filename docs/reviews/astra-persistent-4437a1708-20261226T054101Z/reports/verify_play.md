# Independent verification of player and server integration (VP)

Start 2026-12-26 05:53:32 UTC. Deadline 2026-12-26 06:38:32 UTC.

Assigned to verify_play at main 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78. Scope covers player and server integration, UI and onboarding, movement, NPCs and world interactions, club, audio, shows, DJ votes, shifts and venue routing. Read-only offline verification.

## Evidence and findings

### VP-01 | High | Confirmed | Bug | An empty DJ queue pays a turn before its skip vote settles

DJ turn and shift settlement across DalbitMix, DalbitWork and DalbitProfile. The accepted workflow in `docs/detail-notes/61/dj-workflow.md:173,345-348` says “Each turn is its own shift” and “a vote already running finishes. If it passes, it still forfeits SHIFT and bars the DJ.” Brief 61 items 71 and 78 tie the loss to the voted turn.

With an unlocked DJ, three eligible listeners and an empty queue, start a vote 20 seconds into the third louder track after the two-minute mark. Let that track count, switch the louder deck, then collect the two remaining yes votes within the vote's 30 seconds. The clocks in `studio/services/ReplicatedStorage/DalbitMix/MixConfig.luau:295-311` allow that order. `studio/services/ReplicatedStorage/DalbitMix/MixLineVote.luau:49-64,162-190` admits the start when the third song has yet to count. `studio/services/ServerScriptService/DalbitMix/MixLine.luau:376-383` passes the new louder deck to onAir.

The occupied-queue path in `studio/services/ReplicatedStorage/DalbitMix/MixLineTurn.luau:74-89` reserves a completed shift with “Kind.TurnPending”. In the empty queue, count and onAir at lines 183-200 and 218-223 reach rollover at lines 97-125, emitting “outcome = Outcome.Completed” and “carryOn = true” before assigning “vote.turn = fresh”. `studio/services/ServerScriptService/DalbitMix/MixLineApply.luau:381-409` grants good-set credit where earned and calls renewShift. `studio/services/ServerScriptService/DalbitWork/DeckSeats.luau:103-109` and `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:246-259` close Completed and clock in again. `studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau:87-91,177-185` and `studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau:83-108` credit SHIFT and one role shift. A pass then forfeits the fresh turn through MixLineVote.check at lines 127-158. The voted turn's pay and progression remain. Failure also spends the fresh turn's vote.

Direction — Keep the ballot and pending settlement with the voted turn through rollover. Medium complexity given seat renewal, ratings and B2B pay. Regress both vote outcomes across an empty-queue rollover, asserting the old shift and new turn's voting eligibility separately. Static event trace with existing Luau tests for rollover and votes separately passing. No synthetic test written.

### VP-02 | High | Confirmed | Bug | The same house fill counts twice or completes a handover

DJ deck-to-line integration. `docs/detail-notes/61/dj-workflow.md:171-172,329-333` assigns one ROUGH song to a fill during a turn and no song during a handover. In `studio/services/ServerScriptService/DalbitMix/MixDecksWatch.luau:175-211` a successful player-held fill sets “core.state.louder = id”, calls “deps.onFilled(id)” and then “deps.onLouder(id)” while active. The house-only guard at 202-207 correctly suppresses both when the house already owns the decks. For an active player, `studio/services/ServerScriptService/DalbitMix/MixVenue.luau:325-334` forwards both and `studio/services/ServerScriptService/DalbitMix/MixLine.luau:376-388` treats the second as a normal song start.

After one counted song, leave both decks inaudible until the first fill, then let the filled track stay audible for 30 seconds. `studio/services/ReplicatedStorage/DalbitMix/MixLineTurn.luau:211-242` immediately calls “countSong(t, true, events)” for song two. Its onAir at 183-201 sets “t.onAirSince = now” again. Count at 218-223 and `studio/services/ReplicatedStorage/DalbitMix/MixLineRules.luau:230-237` then reach three after just one player song and the fill. With a waiting listener this prematurely calls them and grants eligibility for a completed shift. In the separate incoming-DJ case, fill itself correctly skips counting but onAir at 187-192 immediately finishes the outgoing shift and starts the incoming player's song clock without that player ever mixing in.

Direction — Preserve the origin of an automatic fill when reporting the louder deck, so the line applies only its fill transition. Medium complexity given listener state, release timing and callback order. Regress a real deck watcher feeding a real line, ticking past the song threshold with a sustained audible fill and separately an incoming player. Existing `studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau:212-229` checks fill alone. `studio/services/ServerScriptService/DalbitMix/tests/mix_decks.luau:204-205,575-589` counts callbacks with a fake consumer. Both tests pass separately. Verification was a source trace across that boundary.

#### Progress 05:56:09 UTC

Confirmed clean tracked main at the assigned revision with git rev-parse, branch and status. The inventory has 482 UI, 360 motion, 296 life and 1,104 show rows before filtering by file kind. I used owner and path only for routing. Reviewed the binding rules, current DJ requirements and shift contracts. The server owns one line per venue, MixVenueShare counts the single Work claim and MixLineSeat ignores a reentrant close in Ending. Duplicate votes, insufficient eligible listeners, early starts and late ballots are guarded. Rejected a suspected unconditional DJ payout because DeckSeats checks mayRole again. Ran luau individually on the four test files below. Respectively 45, 52, 17 and 38 passed, zero failed. They exercise seats, shifts, votes and deck fills in isolation. Still tracing the boundaries between a queued venue and current presence, and pair changes during a ballot. No interruption.

```text
S CLAUDE.md
S docs/ops/rules.md
S docs/DECISIONS.md
S docs/prompts/61-monetization.md
S docs/detail-notes/61/dj-workflow.md
S studio/Workspace.README.lua
D studio/services/ReplicatedStorage/DalbitMix/MixLineTurn.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineVote.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineSeat.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineRules.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineB2b.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineQueue.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLinePresence.luau
D studio/services/ReplicatedStorage/DalbitMix/MixVenueLine.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLineData.luau
S studio/services/ReplicatedStorage/DalbitMix/MixConfig.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLineConfig.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLineView.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLinePanel.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLineDiscFlow.luau
D studio/services/ServerScriptService/DalbitMix/Mix.server.luau
D studio/services/ServerScriptService/DalbitMix/MixVenueShare.luau
D studio/services/ServerScriptService/DalbitMix/MixVenuePresence.luau
D studio/services/ServerScriptService/DalbitMix/MixLine.luau
D studio/services/ServerScriptService/DalbitMix/MixLineApply.luau
D studio/services/ServerScriptService/DalbitMix/MixDecksWatch.luau
S studio/services/ServerScriptService/DalbitMix/MixVenue.luau
S studio/services/ServerScriptService/DalbitMix/MixDecks.luau
S studio/services/ServerScriptService/DalbitMix/MixLinePublish.luau
S studio/services/ServerScriptService/DalbitMix/MixLineAct.luau
S studio/services/ServerScriptService/DalbitMix/MixLineArgs.luau
D studio/services/ServerScriptService/DalbitWork/DeckSeats.luau
S studio/services/ServerScriptService/DalbitWork/WorkShifts.luau
S studio/services/ServerScriptService/DalbitWork/DeckHooks.luau
S studio/services/ServerScriptService/DalbitWork/WorkAccess.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau
S studio/player/client/MixLineHud.client.luau
S studio/player/client/DjLine.client.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line.luau
S studio/services/ServerScriptService/DalbitWork/tests/deckseats.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_decks.luau
```

### VP-03 | Medium | Confirmed | Bug | A listener in another DJ queue counts toward a vote they cannot see or cast

Venue routing and DJ LINE panel. Brief 61 items 70, 71, 81 and 148.4 allow one minute away from a queue and freeze a ballot to the venue's listeners. `docs/detail-notes/61/dj-workflow.md:209-210` promises each voter YES and NO. Have a waiting hall listener enter ECLIPSE just before a vote starts there, as the third eligible listener. Keep the hall turn active and queue place intact. The ballot lasts only half the queue grace. With all three YES needed, the vote cannot pass without the listener giving up that place.

In `studio/services/ServerScriptService/DalbitMix/Mix.server.luau:307-316,334-344,368-370` presence puts this listener in ECLIPSE, while every request uses “venueOf(player.UserId)”. `studio/services/ReplicatedStorage/DalbitMix/MixLineVote.luau:31-39,170-181` counts the listener in “line.hall”. But `studio/services/ReplicatedStorage/DalbitMix/MixVenueLine.luau:28-41` returns the held queue before current presence, including Waiting. `studio/services/ServerScriptService/DalbitMix/MixLinePublish.luau:148-162` gates the ECLIPSE attributes on “isOwned(id)”. `studio/player/client/MixBound.luau:85-105`, `studio/services/ReplicatedStorage/DalbitMix/MixBind.luau:24-28` and `studio/player/client/DjLine.client.luau:323-337` follow the held hall line. An ECLIPSE ballot cannot reach either consumer for that listener. This also hides B2B invitations accepted by ECLIPSE's presence check.

Direction — Give listeners venue-specific access to their current ballot while keeping queue and deck ownership separate. Medium complexity because both the published panel state and request routing need the same identity. Regress a waiting listener entering a second venue with exactly three voters, including a negative case where the listener only arrives after the freeze. Existing mix_bind and mix_venue_line tests pass and deliberately assert held-line precedence. The ballot cross-check is absent.

### VP-04 | High | Confirmed | Bug | Leaving before handover cancels or redirects an active skip vote

DJ line moderation. “A vote already running finishes” and “both are barred” in `docs/detail-notes/61/dj-workflow.md:344-348` apply while the pair is still playing. Start an eligible ballot with two YES votes during song two, before handover, and have the host press LEAVE before the deciding ballot. `studio/services/ServerScriptService/DalbitMix/MixLineAct.luau:34-35` sends SeatEnd.Asked into `studio/services/ReplicatedStorage/DalbitMix/MixLineSeat.luau:94-121` and leaveDecks.

In `studio/services/ReplicatedStorage/DalbitMix/MixLineTurn.luau:64-86,245-265`, “t.handover” gates recording the departing member. A solo early departure takes Outcome.Left, emits VoteFailed and clears “line.vote = nil” before the final YES. A pair departure mutates “t.dj, t.guest = guest, nil” or clears the guest. `studio/services/ReplicatedStorage/DalbitMix/MixLineVote.luau:103-114,121-140,173-181` retains “turn = t” by reference. A passing ballot can now bar only the remaining DJ and even a replacement guest while omitting the departed subject. The former DJ is free to rejoin because `studio/services/ReplicatedStorage/DalbitMix/MixLineQueue.luau:96-105` checks bars and current membership only. This failure precedes a completed shift and needs no rollover.

Direction — Keep the ballot's original subjects through pre-handover departures without granting an early leaver SHIFT. Medium complexity due to guest promotion and replacement. Regress both solo and B2B LEAVE before final count, assert the bar by original user ID on pass, and retain the failure path. The positive test in `studio/services/ServerScriptService/DalbitMix/tests/mix_line_panel_server.luau:247-265` starts the departure after final count with handover active. I traced the opposite branch and ran that file successfully.

### VP-05 | Medium | Confirmed | Performance | DJ line publication rebuilds listener profiles and repeatedly scans the queue

Server DJ HUD. Even when nobody is DJing or interacting, `studio/services/ServerScriptService/DalbitMix/Mix.server.luau:452-458` ticks all built venues once per configured second (`studio/services/ReplicatedStorage/DalbitMix/MixLineConfig.luau:27`). Every action also publishes. A successful prompt can do so twice via `studio/services/ServerScriptService/DalbitMix/MixLineAct.luau:63-69` and `studio/services/ServerScriptService/DalbitMix/MixLine.luau:143-148,175-205,264-269,367-372,393-396`. Every player in the room gets “ctx.deps.hooks.may(id)” for the locked indicator before ownership filtering or checking if the panel is open.

`studio/services/ServerScriptService/DalbitMix/MixVenue.luau:150-156`, `studio/services/ServerScriptService/DalbitWork/Work.server.luau:296-302` and `studio/services/ServerScriptService/DalbitWork/WorkAccess.luau:61-83` reach ProfileApi.read for each non-staff listener with a locked role definition. `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:183-219` sorts the album, copies the owned set, scans “d.Catalogue.List” for titles and builds ranks regardless of whether a single role changed. `studio/services/ServerScriptService/DalbitMix/MixLinePublish.luau:32-36` suppresses duplicate attribute writes after this work.

Queue positions are also computed twice per view at `studio/services/ReplicatedStorage/DalbitMix/MixLineView.luau:151-154` and `studio/services/ReplicatedStorage/DalbitMix/MixLinePanel.luau:221-225` via “table.find(line.queue, id)” in `studio/services/ReplicatedStorage/DalbitMix/MixLineQueue.luau:145-166`. For P visible players including Q queue members, that is Q(Q+1) + 2Q(P−Q) element comparisons at source level, plus P profile projections for ordinary loaded listeners. For P=20 and Q=10 this gives 310 comparisons and 20 projections per unchanged publication. These are operation counts, with no timing claim.

Direction — Compute positions once per line revision and use a narrow role query for the displayed lock while preserving authoritative checks at join and payout. Medium complexity due to changes in profile loading, passes and staff access. Verification would count role projections and queue searches for idle and changed views with existing fake dependencies, also checking lock freshness on a role change. More cached state trades less repeated work for invalidation risk.

### VP-06 | High | Confirmed | Bug | Staff can remove and bar the wrong venue's DJ

Staff MUSIC panel, sky, work and DJ lines. `studio/build/Kit.luau:1913-1915,13028-13038` includes ECLIPSE and HANMADANG. Both player venues are enabled at `studio/services/ReplicatedStorage/DalbitMix/MixVenues.luau:230-258`. `studio/sound/Playlists.luau:200,748-769` publishes a per-zone Handed flag. With a hall DJ and an ECLIPSE DJ playing, choose ECLIPSE and REMOVE AND BAR. The displayed zone should identify the affected DJ. Instead the hall DJ loses the shift and receives the bar, while ECLIPSE continues. With no hall DJ the control has no effect.

`studio/sky/client/PanelMusic.luau:74-86,198-200,236-240` draws a row per handed zone. It watches “reads.handed(zone)” but sends only “ui.ask(N.Request.Dj, if index == 1 then HallDj.Value.Remove else HallDj.Value.Bar)”. `studio/sky/client/HallDj.luau:20-37` accepts only the two unqualified values. `studio/sky/Sky.server.luau:876,942-966` verifies staff membership and admission. `studio/sky/SkyDj.luau:52-56` passes “seam.remove(player, HallDj.bars(value))” to `studio/services/ServerScriptService/DalbitWork/DeckHooks.luau:177-183`. The bound handler in `studio/services/ServerScriptService/DalbitMix/Mix.server.luau:393-395` unconditionally calls “hall.line.remove(bar)”. MixLineVote.remove at `studio/services/ReplicatedStorage/DalbitMix/MixLineVote.luau:216-228` forfeits that turn.

Direction — Carry and validate the selected venue through the staff request to the bound line. Medium complexity given chat compatibility, the action limiter and pending indicators. Regress simultaneous hall and show DJs, asserting the unselected pair and its pay are untouched, plus an empty selected venue. The existing pure `studio/sky/tests/halldj.luau` passed four checks on command values and handed-state refusal. I traced the routing beyond those checks.

#### Progress 05:58:42 UTC

Compared the server routing contract against active venue entries, staff zone selection, Sky request admission and the DJ client binding. All three DJ venues are enabled. The line chip and moderator request carry separate authority. Sky checks membership before the target runs. Retired a suspected duplicate hall release because MixVenueShare.counted has a per-holder release guard. The deferred handover test covers an outgoing pair after final count and protects the next DJ. Ran seven individual luau files below, with 9, 5, 8, 6, 12, 10 and 4 checks passing respectively. Source-level workload counts distinguish the per-second clock from event-triggered publications. Next I am checking cross-venue player audio, playlist hand-back and show-state lifetimes. Live sound, character positions and timing remain unobserved.

```text
D studio/services/ReplicatedStorage/DalbitMix/MixBind.luau
D studio/player/client/MixBound.luau
S studio/services/ReplicatedStorage/DalbitMix/MixVenues.luau
S studio/services/ServerScriptService/DalbitMix/MixLinePrompt.luau
S studio/services/ServerScriptService/DalbitMix/MixVenueProbe.luau
S studio/services/ServerScriptService/DalbitMix/MixLineProbe.luau
S studio/services/ServerScriptService/DalbitWork/Work.server.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkRules.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileApi.luau
S studio/build/Kit.luau
D studio/sky/SkyDj.luau
D studio/sky/client/HallDj.luau
D studio/sky/client/PanelMusic.luau
S studio/sky/Sky.server.luau
S studio/sound/Playlists.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_bind.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_venue_line.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_venue_share.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_venue_presence.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line_venue.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line_panel_server.luau
S studio/sky/tests/halldj.luau
```

### VP-07 | High | Confirmed | Bug | Player DJ audio follows the control venue even when another venue should be audible

Client music routing. `studio/build/Kit.luau:1642-1675` defines a nonzero ECLIPSE spill through the open HWA door, tapering over 24 studs. `studio/build/Build/Sound.luau:273-281` attaches that door to HWA. `studio/build/Build/MusicRooms.client.luau:146-161,179-198` applies the spill through the zone fader. Approach from the hall via HWA with a player DJ already in ECLIPSE. Stay immediately outside the open door. HWA is no DJ venue and `studio/services/ReplicatedStorage/DalbitMix/MixBind.luau:24-28` uses “else seen.bound”, retaining the hall. An otherwise identical listener who just exited ECLIPSE retains ECLIPSE.

`studio/player/client/MixEngine.luau:349-365,384-399,725-746` constructs and wires only one venue's chain via “MixBound.watch”, cleaning the previous session. Meanwhile `studio/sound/Playlists.luau:194-200,767-777` hands over the zone globally. Every client's `studio/sound/client/MusicSync.client.luau:73-84,127-135,149-163` stops the corresponding house player at HandAt, using `studio/sound/client/Transport.luau:112-125`. The first listener therefore has no ECLIPSE audio source to feed its open fader. Likewise a listener in the club retaining a hall queue gets no player mix inside the club until the queue expires or is left. This is independent of voting and happens without any ballot. The server's house audio does not cover the gap.

Direction — Select audible playback independently of controller ownership, including actually audible neighboring zones. Medium complexity given headset isolation, listener clocks, streaming and the cost of multiple active chains. Regress opposite approaches to the same open door and a queue holder crossing venues with a live DJ. The transport, binding and audio-rule tests passed individually. The source graph proves the missing connection, with no claim about measured loudness.

### VP-08 | Medium | Confirmed | Bug | Pausing a playlist after preload can discard its next song

House music. `studio/build/Kit.luau:1677-1683` requires “plays all of it before any repeats”. `studio/sound/Shuffle.luau:11-15,35-50,78-81` deals with “table.remove(bag, i)”. `studio/sound/Playlists.luau:218-226,251-268,344-378` passes the live `z.bags` when carryOn prepares its successor, ahead of playback. A successful load waits for its scheduled transition. A valid pause at `Playlists.luau:562-586` increments “z.token += 1”, so the pending path destroys its probe. Resume at `:589-602` restarts the current song and schedules another draw. No cancelled reservation goes back in the bag.

In an ordinary hall cycle with no party override, pause during the penultimate song after the final song is ready, resume the same song, and let it end. The next draw can legally repeat an earlier track from a newly filled bag before anyone has heard the final one. No skip or load error is necessary. `studio/sound/tests/shuffle.luau:40-45,86-100` treats every draw as played. Its 12 checks pass, as do the 17 playlist-rule checks.

Direction — Retain the prepared choice through pause or separate reservation from consumption. Medium complexity given explicit skips, zone handoff and failed probes. Regress a deterministic bag plus a token change between successful preload and scheduled playback, checking both heard order and next-song metadata.

#### Progress 06:02:06 UTC

Compared server presence, per-venue decks, client listener ownership, room fade and spill, house handover and playlist cancellation. HandAt and epoch guards suppress obsolete house playback, and the engine checks source length before restarting at a target time, so I dropped a natural-end restart lead. VP-07 and VP-08 survive those checks. Read-only direct Luau tests passed for presence (15), audio rules (13), local session (10), transport (14), music state (6), playlist rules (17) and shuffle (12). Runtime loudness, room traversal and streaming remain unmeasured. Automatic context continuation preserved timing and work.

```text
D studio/player/client/MixEngine.luau
S studio/player/client/MixAudio.client.luau
D studio/sound/client/MusicSync.client.luau
S studio/sound/client/Transport.luau
D studio/sound/Playlists.luau
D studio/sound/Shuffle.luau
D studio/sound/PlaylistRules.luau
D studio/build/Build/MusicRooms.client.luau
S studio/build/Build/Sound.luau
S studio/build/Build/OnFrame.luau
D studio/services/ServerScriptService/DalbitMix/MixPresence.luau
D studio/services/ServerScriptService/DalbitMix/MixVenueProbe.luau
S studio/services/ServerScriptService/DalbitMix/MixDecksFade.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLocalSession.luau
S studio/services/ReplicatedStorage/DalbitMix/MixAudioRules.luau
S studio/services/ReplicatedStorage/DalbitMix/DeckMath.luau
S studio/services/ReplicatedStorage/DalbitMix/MixVenues.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_presence.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_audio_rules.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_local_session.luau
S studio/sound/tests/transport.luau
S studio/sound/tests/musicstate.luau
S studio/sound/tests/playlistrules.luau
S studio/sound/tests/shuffle.luau
```

### VP-09 | Low | Confirmed | Bug | A silence fill can replay the song that just ended

DJ and house integration. `docs/detail-notes/61/dj-workflow.md:329-333` calls for “the next shuffle track”. The usual zone dealer in `studio/sound/Shuffle.luau:35-50,53-81` carries a bag and checks the last track across a round. Instead, `studio/services/ServerScriptService/DalbitMix/MixVenue.luau:266-284` reads `Sound.Playlists[zone]` and unconditionally selects “keys[math.random(#keys)]” from a nonempty list. `studio/services/ServerScriptService/DalbitMix/MixDecksEnv.luau:163-165` forwards that function. `studio/services/ServerScriptService/DalbitMix/MixDecksWatch.luau:175-200,214-229` checks silence, grace and track availability, then loads and plays the result without a last-track check.

Let a base hall song end on the player decks with the other deck stopped, then let the normal silence grace elapse. Each of the four base hall keys in `studio/build/Kit.luau:1687-1691`, including that same song, is eligible again. This probability (one in four for an eligible hall song) is analytical. No cancelled preload is involved. `studio/services/ServerScriptService/DalbitMix/tests/mix_decks.luau:131,179,575-589` injects the answer, bypassing the production selector.

Direction — Source fills from the venue's rotation with the last audible key and active list considered. Medium complexity given playlist ownership while handed, zone analysis coverage and release timing. Exercise actual selection at track end, an exhausted bag and a single-key list with a deterministic random source.

### VP-10 | High | Confirmed | Reliability | The celebrity timeout resumes house control while ECLIPSE still owns the same body

Club, celebrity visits and NPC walkers. `docs/prompts/70-quality-fixes-and-playkit.md:41-42` requires the lent celebrity back after ten minutes, `studio/services/ReplicatedStorage/DalbitShared/KitCeleb.luau:175-177` sets “LentLimit = 600”. Lend a visiting DJ during a sustained player set. While the player keeps an audible loop, `studio/club/ClubLifeGuest.luau:166-189,292-295` waits on the hand and keeps the guest flag set. `studio/club/ClubLifeTrip.luau:130-135,186-199` has the actual NPC under the crowd, held at the booth with an active DJ loop. This can exceed 600 s. The flag closes the line (`studio/services/ServerScriptService/DalbitMix/MixClubFeed.luau:18-23`), so `studio/services/ReplicatedStorage/DalbitMix/MixLineQueue.luau:40-43` and `MixLineTurn.luau:42-53` never begin a new handover. `MixLineHolds.luau:75-83` only applies the cap during handover. The nearby owner stays active (`studio/services/ServerScriptService/DalbitMix/MixLine.luau:208-226`).

After the limit, `studio/npc/LifePartyStep.luau:122-149` calls `Visit.reclaim` during Stay. `studio/npc/LifeCelebParty.luau:594-615,647-655,670-675` calls “Visit.back(p, m.star)” and clears “m.lent = nil”, enabling house actions (`studio/npc/LifeWalkerTick.luau:64-75`) and the party clock. This sends no revocation to the club. `studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau:775-794` still sees the set as Lent, and `studio/club/ClubLifeDj.luau:185-191` can keep driving that body. Only the club's later giveBack and done at `studio/club/ClubLifeTrip.luau:298-315,342-346,379-384` clear DJ state, release the root and mark it returned. House movement or departure can therefore overlap an active club trip and the DJ line can remain closed.

Direction — Make expiry a coordinated, idempotent revocation of the same loan before house movement resumes. Medium to high complexity across house, visit and club lifetimes, including late completion and removed bodies. Regress at 600 and 601 s with a guest in the booth, asserting a single movement owner, club flag, rail release and no late overwrite. `studio/npc/tests/life.luau:1145-1158,1170-1175` verifies only which bodies are due.

Additional VP-10 teardown exposure. The owner's Destroying handler, `studio/club/ClubLifeVenues.luau:92-98`, invokes `studio/club/ClubLifeSetup.luau:164-177`. Its first operation “S.crowd:Destroy()” includes a lent model reparented at `ClubLifeTrip.luau:134`. There is no prior hand-back. A later giveBack on this path skips restoration when Parent is nil (`:312-315`). This can lose a borrowed house NPC if that teardown runs during a loan. Include owner removal in the same ownership regression. I did not simulate Roblox signal delivery or assert its frequency.

#### Progress 06:04:58 UTC

Checked the production selector through house fill, the paused DJ line's queue and cap projection, club guest admission and the ten-minute hand-back through celebrity visits, walker and trip ownership. Outstanding calls are withdrawn on closure, an existing incoming DJ can finish the takeover, and a normal club exit restores the lent body. The timeout and teardown paths diverge (VP-10). I discounted missing cap enforcement for an actually empty open line because the workflow expressly exempts it. Direct read-only Luau tests passed for house life (58), venue hold (3), DJ hold (3), venue runner (6), decks (38), line cap (2) and line holds (10). Kit-bundled guest and celebrity runtime tests were only sampled. Remaining gaps include show consumer timing, player movement and UI.

```text
D studio/services/ServerScriptService/DalbitMix/MixDecksWatch.luau
S studio/services/ServerScriptService/DalbitMix/MixDecksEnv.luau
S studio/services/ServerScriptService/DalbitMix/MixDecksRequests.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineQueue.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineHolds.luau
D studio/services/ServerScriptService/DalbitMix/MixClubFeed.luau
D studio/club/ClubLifeGuest.luau
D studio/club/ClubLifeTrip.luau
D studio/club/GuestSet.luau
D studio/club/ClubLifeDeck.luau
D studio/club/ClubLifeHold.luau
D studio/club/VenueHoldWire.luau
S studio/club/VenueHold.luau
S studio/club/ClubLifeDj.luau
S studio/club/ClubLifeVenues.luau
S studio/club/ClubLifeSetup.luau
S studio/club/ClubLifeMusic.luau
S studio/club/ClubLife.server.luau
S studio/club/VenueStage.luau
S studio/club/VenueStageMix.luau
S studio/club/VenueDeckSource.luau
S studio/services/ReplicatedStorage/DalbitShared/KitCeleb.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau
S studio/services/ServerScriptService/DalbitCeleb/Celeb.luau
D studio/npc/LifeCelebParty.luau
D studio/npc/LifePartyStep.luau
D studio/npc/LifeWalkerTick.luau
S studio/npc/HouseRules.luau
S studio/npc/LifeController.luau
S studio/npc/tests/life.luau
S studio/club/tests/venuehold.luau
S studio/club/tests/djhold.luau
S studio/club/tests/venuerun.luau
S studio/club/tests/guest.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/runtime.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_decks.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line_cap.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_holds.luau
```

### VP-11 | Low | Confirmed | Performance | Each show consumer recomputes the same local deck prediction

DJ client and show readers. `studio/club/client/ClubShake.client.luau:115-135` and `studio/club/client/DjGear.client.luau:479-484` both construct ECLIPSE at startup (`studio/club/client/DjGearVenue.luau:68-81`). Nearby screens build another reader (`studio/club/client/DjScreens.client.luau:68-78,226-234`). Each `studio/club/client/VenueMusic.luau:70-84` call follows `studio/club/client/PlayerOnAir.luau:43-63` to a separate `MixOnAir.new`. Each has its own feed and subscription to the same “deckEngine.changed” (`studio/player/client/MixOnAir.luau:85-98,112-127,138-149`).

With both decks loaded, move a fader at this booth. `studio/player/client/MixPanel.client.luau:475-484` separates local changes from wire stamping. `studio/player/client/MixEngine.luau:159-162,178-189,624-644` fires on each accepted local value and each decoded publication burst. Each bound reader makes two tables and reads four attributes before checking for prediction. While pending, `studio/services/ReplicatedStorage/DalbitMix/MixOnAirLocal.luau:109-123,157-169,179-189` samples directly on every change. The time guard applies only to later lit reads. `studio/services/ReplicatedStorage/DalbitMix/MixShowDeckFeed.luau:47-55` loops both decks and `MixShowDeck.luau:95-113` reevaluates position, curves, level and gain. With those three readers, ten local changes imply 30 feed evaluations and 60 deck calculations versus 10 and 20 for one shared view. These are code counts, not frame-time measurements. Unbound readers skip this path. Passive listeners skip prediction after building the published snapshot.

Direction — Share the predicted view per active chain while keeping each consumer's preparation and teardown scoped. Medium complexity given late subscriptions, carry-over timing and immediate local feedback. Compare sample counts, allocations and frame times for a fixed two-deck drag with one and multiple readers, asserting equivalent deck switches through server echo and rebinding.

### VP-12 | High | Confirmed | Reliability | The initial black screen can outlive the 30-second limit indefinitely

Onboarding. `studio/services/ReplicatedStorage/DalbitShared/KitLoading.luau:25-28` promises “seconds from the client's start at most”, MaxWait 30. `studio/Workspace.README.lua:4294-4320` specifies the same deadline. `studio/first/LoadingScreen.luau:110-124,271-275` installs a non-resetting black ScreenGui and removes Roblox's loader before `awaitKit`. At `:129-146` “game.Loaded:Wait()” has no deadline. The fallback for missing modules and the protected HudText require at `:276-296` only run after Loaded. Only the later floor and wordmark loop checks “os.clock() < deadline” (`:332-347`). A client whose initial load takes 60 seconds still sees the sheet at 31 seconds, and if Loaded never arrives this code never destroys it. The seat and floor checks cannot intervene.

Direction — Bound the whole sheet lifetime independently of game load, with single-owner cleanup and a late-result guard. Medium complexity because Kit is currently available only after loading and bootstrap must avoid a second source of timing values. Regress late and absent Loaded, a late HudText require, ordinary floor and seat spawns and reduced motion. `studio/first/tests/loading_rules.luau:61-91` checks readiness facts, including loaded false, without exercising the outer wait.

### VP-13 | Medium | Confirmed | Bug | A withdrawn pair offer can still move a joiner

DANCE, player movement and server prompts. Pick JUMPSTYLE PAIR and quickly choose another unlocked animation. `studio/club/client/DanceHudDance.luau:334-347,395-410` starts it immediately and sends only a replacement report. A non-nil report inside the 0.25 s gap (`studio/services/ReplicatedStorage/DalbitShared/KitEmotes.luau:149-155`) is held at `studio/player/Emotes.server.luau:367-387` and `studio/player/EmoteLimits.luau:87-112`. The old prompt stays live. An already-near player pressing JOIN before the timer runs passes `Emotes.server.luau:232-245`. `studio/player/DanceSession.luau:146-164` checks the old offer and “self.fx.dropHeld(joiner)” only, then calls start. `Emotes.server.luau:278-292` places that joiner and starts the pair.

The owner is already on the new animation, so `DanceHudDance.luau:424-437` ignores the pair start. The joiner alone plays the mirror. The owner's delayed report (`Emotes.server.luau:353-364`) then breaks the server pair and offers a new prompt on the joiner (`DanceSession.luau:98-114,126-141`). A cancelled offer should move nobody. Nil stops are handled immediately and are excluded from this case.

Direction — Invalidate an offer immediately when its owner supersedes it, or check the latest pending intent before placing. Low to medium complexity across the prompt and limiter. Exercise offer at 0, different move at 0.1, JOIN at 0.2 and flush at 0.25, asserting no relocation and the new move retained. The individual dance and limiter checks pass.

#### Progress 06:08:08 UTC

Traced the server lit-deck switch into local view selection, prediction, clock and rig watchers. Natural track expiry is clamped in MixDecksWatch. A missing reader warns before falling back. Direct tests for club music (ALL PASS), local on-air state (14), on-air rules (1), show deck (14), feed (8), deck playing (6), air rule (5) and stands (4) passed. Checked loading, display publication and HUD dependencies against Workspace §15, then server pairing, report pacing and client replacement. Death and nil stops clear the timer and holder. Positive direct tests passed for dance (54), client (6), emote food (11), limits (13), poses (14) and viewport (9). The direct loading_rules invocation stopped at kit_arg:9 (missing Kit and stubs arguments), so no claim of execution of those assertions. Its bundle runner writes a temporary copy and was excluded. A current-spec keyword search incidentally returned some historical document matches; those are excluded from evidence and follow-up. No interruption. Next gaps include focus, photo, settings, movement and NPC routes.

```text
D studio/player/client/MixOnAir.luau
D studio/services/ReplicatedStorage/DalbitMix/MixOnAirLocal.luau
D studio/services/ReplicatedStorage/DalbitMix/MixOnAirRules.luau
D studio/services/ReplicatedStorage/DalbitMix/MixShowDeckFeed.luau
S studio/services/ReplicatedStorage/DalbitMix/MixShowDeck.luau
S studio/services/ReplicatedStorage/DalbitMix/MixAirRule.luau
S studio/services/ReplicatedStorage/DalbitMix/DeckPlaying.luau
S studio/club/DeckOnAir.luau
D studio/club/client/PlayerOnAir.luau
D studio/club/client/ClubMusic.luau
D studio/club/client/VenueMusic.luau
S studio/club/client/VenueHeard.luau
S studio/club/client/ClubShake.client.luau
S studio/club/client/DjGear.client.luau
S studio/club/client/DjGearVenue.luau
S studio/club/client/DjScreens.client.luau
S studio/club/client/ClubLightsRig.client.luau
S studio/club/client/RaveRig.client.luau
S studio/club/client/VenueShow.luau
S studio/club/client/DanceBounce.client.luau
S studio/player/client/MixPanel.client.luau
S studio/club/tests/club_music.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_on_air_local.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_on_air_rules.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_show_deck.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_show_deck_feed.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/deck_playing.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_air_rule.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_show_stands.luau
D studio/first/Loading.model.json
D studio/first/LoadingScreen.luau
S studio/first/LoadingRules.luau
S studio/first/tests/loading_rules.luau
D studio/services/ReplicatedStorage/DalbitShared/KitLoading.luau
S studio/display/Display.server.luau
S studio/player/client/HudText.luau
S studio/player/client/HudLook.luau
S studio/player/tests/kit_arg.luau
S studio/gates/luau_bundle.py
D studio/player/Emotes.server.luau
D studio/player/DanceSession.luau
D studio/player/EmoteLimits.luau
D studio/club/client/DanceHudDance.luau
S studio/club/client/DanceHud.client.luau
S studio/player/client/DanceClient.luau
S studio/services/ReplicatedStorage/DalbitShared/KitEmotes.luau
S studio/player/tests/dance.luau
S studio/player/tests/dance_client.luau
S studio/player/tests/emote_food.luau
S studio/player/tests/emote_limits.luau
S studio/player/tests/seat_poses.luau
S studio/player/tests/hud_viewport.luau
```

### VP-14 | Low | Confirmed | Bug | Gamepad Back loses the active photo session when controls are hidden

Photo and HUD focus. Enter PHOTO on a gamepad from an otherwise empty HUD. The hint in `studio/player/client/PhotoCamera.client.luau:223-225` advertises “X HIDE/SHOW    B BACK”. Press X and wait for layout. `:464-470,167-181,189-192` hide the overlay, retaining the active camera, held character and hidden HUD. Selecting a filter or stamp can also enter this preview. `studio/player/client/PhotoControls.luau:99-102,158-171,198-223,231-239` runs “Focus.leave(top, true)”, returns zero height and gets no new focus surface. `studio/player/client/HudFocus.luau:96-108,193-210` delivers B only to the top registered surface. The PHOTO input handler has no separate B path. With no other surface, B now does nothing. X then B works. This is a recoverable loss of the announced back action.

Direction — Keep Back scoped to the active camera during preview without selecting hidden controls. Low complexity given the distinction between preview, choices and home. Regress X → B and a chosen filter → B with and without a previous focus owner, including restoration of character movement. The direct photo-sheet and focus-history tests passed, neither integrates preview with the live stack.

### VP-15 | Medium | Confirmed | Quality | Flashing-light warning tests exercise a different layout from the live toast

Accessibility and test coverage. `studio/Workspace.README.lua:7131-7151` specifies a shortened warning beside the open MOON panel when needed. `studio/player/tests/flash_notice.luau:307-320,392-397,466-480` verifies `MoonRules.toastRoom` with a panel edge and `MoonRules.toastX`. The same 568 × 320 snapshot expects tight words open and full words closed. Production `studio/player/client/MoonToast.luau:30-40,80-109,143-145` instead measures “Regions.area(screen, Kit.Display).w - 2 * Kit.Display.SectionGap”. `studio/player/client/HudRegions.luau:169-177` subtracts safe insets and margins only. The panel-open boolean at `studio/player/client/FlashNoticeRules.luau:59-77` matters only after both full and tight words already fail. For an identical viewport the tested full-to-tight change is impossible on this path. The actual Band claim can slide down or be hidden by the solver. It never invokes the tested horizontal placement.

The time-in-view guard in `studio/player/client/MoonStatusView.luau:30-52` prevents a hidden toast from being credited. It does not help a player who could have read a shorter warning in the available strip. Direction — Exercise the same available-space decision and final claim used by the live warning in the phone matrix. Medium complexity due to competing banner, rail, panel and PHOTO holds. Verify visible duration and eventual delivery at 568 × 320 and a covered portrait screen, including panel close. This is a demonstrated coverage mismatch, without claiming a measured clipping rate.

#### Progress 06:11:09 UTC

Checked PHOTO through camera takeover, input, held GUI release, jump holds and focus stack. Verified one writer for Jumping across Ride, Cover and Photo, the subject-lifetime guard, and that a hidden work target clears its Adornee. The buried-photo Back route fails even with no other surface. Checked Settings client/server synchronization, coalesced final save and notice flags. Hidden flags are separate from editable controls, nonfinite volume is rejected and the panel does not undo flash marks. Traced flash exposure, retry and conflicting allocation rules. Direct runs of photo_sheet, hud_focus, hud_controls, settings all reported pass, along with jump_hold (2), prompt_gate (5), tipsy_muffle_chains (5), tipsy_muffle_sound (6). The loading invocation error was at loading_rules:9, with the helper raising at kit_arg:22. No runtime input, GUI or data-store measurements. Movement, carrier and remaining audio lifetimes are next.

```text
D studio/player/client/PhotoCamera.client.luau
D studio/player/client/PhotoControls.luau
D studio/player/client/PhotoHold.luau
S studio/player/client/PhotoSheet.luau
S studio/player/client/PhotoRules.luau
S studio/player/PhotoMode.server.luau
D studio/player/client/HudFocus.luau
D studio/player/client/HudFocusRules.luau
S studio/player/client/EdgeSlot.luau
S studio/player/client/HudHost.luau
S studio/player/client/HudRegions.luau
S studio/player/client/HudSlotPill.luau
D studio/player/client/JumpHold.luau
S studio/player/client/Sprint.client.luau
S studio/player/client/WorkToolsWord.luau
S studio/player/client/LineHudView.luau
S studio/player/client/TipsyFx.client.luau
S studio/player/client/MixPanelMoveHold.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/TravelSlot.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarTravel.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarClient.client.luau
S studio/sky/client/Banner.client.luau
S studio/sky/client/SkyPanel.client.luau
D studio/player/client/Settings.client.luau
D studio/player/Settings.server.luau
D studio/player/client/SettingsRules.luau
S studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau
D studio/player/client/FlashNotice.luau
D studio/player/client/FlashNoticeRules.luau
D studio/player/client/MoonToast.luau
D studio/player/client/MoonStatus.luau
D studio/player/client/MoonStatusView.luau
S studio/player/client/MoonRules.luau
S studio/player/client/MoonHud.client.luau
S studio/player/client/MoonToastRules.luau
S studio/player/client/MoonGlass.luau
S studio/player/tests/photo_sheet.luau
S studio/player/tests/photo_matrix.luau
S studio/player/tests/hud_focus.luau
S studio/player/tests/hud_controls.luau
S studio/player/tests/jump_hold.luau
S studio/player/tests/settings.luau
S studio/player/tests/prompt_gate.luau
S studio/player/tests/flash_notice.luau
S studio/player/tests/tipsy_muffle_chains.luau
S studio/player/tests/tipsy_muffle_sound.luau
```

### VP-16 | Medium | Strong evidence | Bug | Preparing headphones before loading a deck routes music through Ambience

Settings, local DJ audio. `studio/services/ServerScriptService/DalbitMix/MixDecks.luau:259-266` assigns both decks to one owner with only A loaded. `studio/services/ReplicatedStorage/DalbitMix/MixPanelAccess.luau:65-92` allows the owner's channel, including PHONES on B. `studio/player/client/MixPanelInput.luau:228-231,314-315` toggles it. `studio/player/client/MixEngine.luau:284-315,353-364,404-424,427-458,586` builds an untagged player and connects the shifter directly to a private output, even with no asset. A later LOAD sets `chain.player.Asset = ASSET_URI .. asset.id` on the existing chain. It retains the output while PHONES stays on.

`studio/player/client/Mixer.client.luau:124-132,165-198,222-237` classifies by tag and asset but observes wire ends and the music tag. `studio/player/client/MixerGraph.luau:266-300,328-347,353-383` captures the group on first output wiring. No asset observer regroups that branch. Unlike the house branch, it has no tagged playlist source upstream. `studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau:68-76,100-108` specifies Music for playlist assets and Ambience as the default.

With Music muted and Ambience up, enable PHONES before loading B, wait a frame, load and cue a playlist track. Its private route can remain audible despite the mute. Invert the sliders to lose the cue. Compare against enabling after LOAD, and inspect the inserted fader group before and after. Existing shared-source Music precedence coverage in `studio/player/tests/settings.luau:692-729` misses reuse of an initially empty isolated source. No device playback verified.

Direction (small) — classify local DJ deck players as music for their whole lifetime using a marker that cannot register them as house playlist players. Test both operation orders, muting, ownership transfer and cleanup.

#### Progress 06:14:07 UTC

Traced local audio output discovery, wire endpoint changes, fader grouping on shared and isolated paths, deferred regrouping and headphone ownership. Checked the apparently vulnerable Hanmadang fade path against PlacedLevel's drive fader, which separates its fanout from emitters. Did not count that as broken. Direct mix_panel_access passed 8/8. Device routing, muffle timing and frame cost remain unmeasured. Automatic context compaction during active work, no manual pause or loss of report state.

```text
D studio/player/client/Mixer.client.luau
D studio/player/client/MixerGraph.luau
S studio/player/client/MixPanelInput.luau
S studio/player/client/MixScrubShot.luau
S studio/services/ReplicatedStorage/DalbitMix/MixPanelAccess.luau
S studio/services/ReplicatedStorage/DalbitMix/MixPanelDeckView.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_access.luau
S studio/sound/client/MusicFade.luau
S studio/context/SeoulProductionSound.luau
S studio/sound/PlacedLevel.luau
S studio/sound/tests/placedlevel.luau
```

### VP-17 | Low | Confirmed | Performance | Each new processor wire walks every unrelated settings fader

Local audio graph. `studio/player/client/Mixer.client.luau:94-112,165-198,222-227` feeds every added Wire under Workspace and SoundService and each endpoint change into consider. `studio/player/client/MixerGraph.luau:226-241,328-347,353-368` calls `refresh(self, to)` on processor inputs and loops `for source, made in self.faders do`. It recursively walks upstream wires in unrelated chains to find affected outputs. The depth bound (16 at line 96) protects against infinite descent. Deferred retry coalesces pending work, not this initial search.

A single local mix session created by `studio/player/client/MixEngine.luau:276-315,350-365,732-744` wires six processor links on each of two newly created decks. With F other faders steady throughout, those edges alone trigger at least 12F top-level reachability checks, plus recursive work on each chain, even though no old fader can yet reach these fresh intermediate nodes. This occurs on creation, venue swaps and rebinds, not per audio frame. Interleaving F independent processor/output pairs at startup would give F(F−1)/2 unrelated probes. These are structural counts, no measured hitch.

Direction (medium) — restrict regrouping to downstream consumers of changed nodes via a reverse adjacency index, trading additional teardown and rewire bookkeeping for less graph traversal. Compare callback duration and source visits for repeated venue changes with 10, 100 and 500 background chains. Retain shared-root, late-input, foreign source, tag-change and instance removal cases from `studio/player/tests/settings.luau`.

### VP-18 | Medium | Confirmed | Reliability | A late OPEN press delays the 20-second rider rescue while freeing the car for other calls

Lift dispatch. `docs/DECISIONS.md:1763` (ls-3) requires a Strand event at 20 s from full opening for an arrived car with a rider and no remaining calls. A rider's floor or close request, or stepping out, cancels the keep. Opening does not. `studio/build/Kit.luau:10943-10946,11016` sets a 20 s timeout and 5 s dwell.

In `studio/lifts/Dispatch.luau:483-504,636-645,689-698,854-866,1090`, the keep expires on time, but `Strand` fires only when the Open state ends. `return math.max(car.deadline, self:_holdEnd(car) or car.deadline)` makes a longer dwell win. `studio/lifts/LiftLoop.luau:87-88,288-305` forwards a valid aboard rider's OPEN to doorOpen without overrule. Press it at t+19 and the deadline becomes t+24. At t+20 there is no Strand, yet `_kept` is false and `_placeHall` (Dispatch lines 704-718) can assign or extend the stop. Repeated presses or doorway restarts (lines 884-899) can defer removal further. `LiftCars.setOut` at `studio/lifts/LiftCars.luau:201-210` never runs until the event.

Direct dispatch test passed 54/54. Its timing case at `studio/lifts/tests/run.luau:1145-1168` presses early enough for the dwell to expire before the keep. Extend it with OPEN one second before KEEP_END, a doorway occupant at expiry and a simultaneous hall call. Require exactly one set-out on time while preserving obstruction protection and the existing floor/close overrides. Direction (medium) — schedule rider expiry independently of door closure. Preserve deterministic event ordering across large step intervals.

### VP-19 | Low | Confirmed | Performance | Lift occupancy queries the same cab twice per scan

`studio/lifts/LiftLoop.luau:194-228,310-316` scans every car every `L.Scan` (0.1 s, `studio/build/Kit.luau:11024`). Even parked empty cars call `studio/lifts/LiftState.luau:147-160` → `studio/lifts/LiftBodies.luau:165-174,186-198,204-235`. Both rootsIn and bodiesIn execute `workspace:GetPartBoundsInBox(cf, size, overlap)` with identical cab CFrame, size and filter. One extracts direct NPC root hits and the other follows ancestor chains for player overlaps. It additionally enumerates all players per car to check jumps. Moving cars in flight have the boarded shortcut. The separate doorway box in `studio/lifts/LiftCars.luau:68-70` is necessary.

For C stationary cars and P players the main scan issues 3C overlap queries and CP player checks per tick before incidental work. With just six passenger cars and a service car that is nominally 210 queries/s, including 70 duplicate cab requests/s. These are call counts assuming ten scans/s, not measured engine time. Towers, park and synchronous ride/request checks add work.

Direction (small) — classify the two occupant sets from a single returned cab part list, preserving the root-only NPC rule, accessory overlap, mid-jump fallback and distinct doorway timer. Measure overlap calls, allocations and p95 server scan time on empty and congested banks. Cross-check occupant identities on turned banks and moving rides. Avoid caching occupancy between user requests because the authoritative position can change.

### VP-20 | Low | Strong evidence | Reliability | Catching up across a whole lift ride bypasses arrival loading

Lift streaming and NPC settle. `studio/lifts/Dispatch.luau:597-609,657-684,772-805` advances through every due transition in `self:_settle(now, true)` before returning events. RideStart only emits. At RideEnd, `car.pending` must already be true to land shut. `studio/lifts/LiftLoop.luau:57-68,78-86,310-327` consumes the batch later. It calls `studio/lifts/LiftCars.luau:232-259` to arm the wait only while consuming RideStart. DoorsOpening clears that wait and disables collisions at `LiftLoop.luau:52-55`.

Consider a 150→151 call with a rider, pending false, doors almost closed, then no server step across closure and the four-second trip (`studio/build/Kit.luau:11013-11014`). On resumption the dispatcher queues RideStart, RideEnd and DoorsOpening together. Late loading(true) cannot retract the opening. No Loaded report or cargo settle is awaited, although the physical move has just occurred. A short stall during an already armed ride normally retains protection. This requires a substantial server stall or clock jump. Frequency and live streaming impact unknown.

`studio/lifts/tests/run.luau:1097-1135,1234-1248` explicitly sets loading at the scheduled departure. Compare a single large step with incremental steps using the actual event-consumer ordering and check that a rider or cargo delays opening after the physical move. Direction (medium) — let the runtime establish ride readiness before dispatch can advance through landing, keeping the 10 s cap and the empty-car fast path.

#### Progress 06:17:01 UTC

Read the lift runtime contract (Workspace §22, brief 18 items 43–44, ls-3/5/6). Traced server requests through validation, dispatch, arrival, removal, void and moving-car recovery. Loaded requires the current ride ID and that waiting player. Departures validate service stops, unreserve on overruling and time out. A delayed rider outside a moving park cab remains covered by the boarded snapshot while alive. Direct checks passed dispatch 54, liftrules 17, lift_holds 6, liftwake 15, liftread 13, glide 4. Crossed into sky car trips and NPC cancellation, checking task start and teardown next. Physical collision, server hitch frequency, engine ordering and bundled fixtures remain unverified.

```text
S docs/prompts/18-qol.md
D studio/lifts/Dispatch.luau
D studio/lifts/LiftLoop.luau
D studio/lifts/LiftBodies.luau
D studio/lifts/LiftCars.luau
D studio/lifts/LiftState.luau
S studio/lifts/LiftRules.luau
S studio/lifts/Lifts.luau
S studio/lifts/LiftBanks.luau
D studio/lifts/LiftArrive.luau
D studio/lifts/LiftDepart.luau
D studio/lifts/client/LiftLoad.luau
S studio/lifts/client/LiftGlide.luau
S studio/lifts/client/LiftWorld.luau
S studio/lifts/client/LiftRide.luau
S studio/lifts/client/LiftClient.client.luau
S studio/lifts/tests/run.luau
S studio/lifts/tests/liftwake.luau
S studio/lifts/tests/liftread.luau
S studio/lifts/tests/glide.luau
S studio/lifts/tests/lift_holds.luau
S studio/lifts/tests/liftrules.luau
S studio/lifts/tests/arrival.luau
S docs/prompts/68-sky-car.md
S studio/services/ServerScriptService/DalbitSkyCar/SkyCar.server.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarFleet.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarTrips.luau
S studio/npc/LifeSkyCar.luau
S studio/npc/tests/skycarlife.luau
```

### VP-21 | Medium | Confirmed | Reliability | The departure cleanup task exits before its NPC car is assigned

`studio/npc/LifeSkyCar.luau:532-539,543-579` calls `task.spawn(holdWatch, p, car)` inside bookOut. The caller assigns `p.skyCarLeave` only after bookOut returns. Spawn immediately resumes the watcher, whose loop and cleanup both require `p.skyCarLeave == car`. The field is still nil. There is no first yield and no live watcher. Normal BoardLimit, failed-go and successful departures still finish via leaveStep and rideOut, masking this.

Book an outbound party and remove it while walking to board, e.g. replace the building during that walk or take the per-party error path at `studio/npc/LifeController.luau:78-83,296-301`. `studio/npc/LifeParties.luau:252-290` removes the party and releases lift tickets but never finishes its sky car. No further party step will enforce BoardLimit. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarTrips.luau:84-115,124-131,182-184,238-249` excludes Waiting from follow, so neither the open trip, its BindableEvent nor the held car is released. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarRiders.luau:267-281` offers zero available seats while held. Repetition can exhaust that bay.

Direction (small) — publish ownership before starting the watch or let party removal explicitly finish its still-boarding reservation. Respect the transfer to rideOut after Go. Exercise immediate task scheduling, party removal before Go, building replacement and normal transfer, asserting exactly one finish and a reusable car. `studio/npc/tests/skycarlife.luau:2-8` tests substitute effects and excludes this runtime order.

### VP-22 | Medium | Confirmed | Bug | A host shift earns credit for a greeting whose guest has left

NPC host → WORK. `studio/npc/StaffBus.luau:14-17` promises the next arrival still waiting. Take the Host shift during the NPC's three-second greeting. `studio/npc/LifeClock.luau:104-138` allows the takeover and retires the NPC without clearing its current greeting. `studio/npc/LifeHost.luau:80-85` stops the timer during retirement. A party proceeds to Seek after six seconds (`studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:70,106`, `studio/npc/Machine.luau:238-253,303-310`). A player may instead walk away or disconnect. Neither path clears current. `studio/npc/Staff.luau:519-525` and `LifeHost.luau:51-63,109-115,200-204` remove queued items only.

Press GREET at the desk after that timeout or disconnect. `studio/npc/LifeHost.luau:131-152` picks `m.current or table.remove(m.queue, 1)` and ignores whether Machine.handle accepted the event. Even a missing party returns 0, a valid player-greeting result. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:354-361` treats any non-nil result as success. `studio/services/ServerScriptService/DalbitWork/Work.server.luau:108-115` resets idle and emits Job with the guestsSeated stat (`studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:236-242,279`). The actual waiting arrival gets skipped on this press. This is one stale credit per interrupted greeting, not unlimited repeated credit.

Direction (small) — validate current with the queue's liveness rules before consuming the next guest, and distinguish a failed party transition from a live player greeting. Extend the queued-leaver case in `studio/npc/tests/run.luau:1128-1141` to active greetings, timeout, departure, another valid guest and a player returning to the NPC post. Verify emitted job count and bow.

### VP-23 | High | Confirmed | Reliability | Above 800 studs pilot loss can strand passengers or eject them into open air

Player sky car recovery, `docs/prompts/69-player-sky-car.md:64-65,95-96,158-160` (items 18, 31, 59). Fly with a passenger at hall height out over a street with no nearby roof below. The main floor is 2,032 studs above the street (`studio/Workspace.README.lua:100-101`), inside a flight envelope extending above the tallest tower (`studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlight.luau:723`). The height readout ray is only 800 studs (`studio/build/Kit.luau:16564`).

In `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau:193-202,205-243` emergency descent also uses `glue.probe.below(car.root.Position, F.HeightProbe, true)`. A miss returns false (`SkyCarPilotProbe.luau:100-116` in that directory) even above perfectly good ground. On pilot death or reset the car is held, sink ignores failure and supplies no alternate descent. `SkyCarPilotBoard.luau:234-248,275-288` re-seats passengers trying to leave high up. A waiting car's reserve timer is stopped while occupied (`studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilots.luau:214-223,314-327`). They can be stuck until outside intervention. On owner disconnect (`studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau:407-415`) or send-away, setDown instead calls `setOut(car)` after that same failure, placing riders beside the airborne car (SkyCarPilotApply lines 147-171, 224-226), then sends it off. Other fall-recovery systems do not supply the promised safe set-down.

Direction (medium) — find and verify a safe descent or fallback landing across the full vertical envelope before releasing riders. Check the unobstructed path and supported exits. Repeat with floor distances 799, 801, 2,000 and no hit for reset and disconnect. Assert low unlocked passengers before fly-off or reserved rest. `studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilots.luau:331` checks the Sink effect, and `studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_pilot_glue.luau:272-290,633-634` checks a known destination and prompt state. Neither proves a successful long-range recovery. Static trace, no live ride.

#### Progress 06:19:54 UTC

Traced ticket reservation, departure task order and Life removal, then host ownership, player shift credit and desk proximity. Sky-car parties move to their own host queue before greeting and main-host player presses, so the initial shared queue alone does not misroute them. Checked flight constraints, pad locking, collision-group changes, owner disconnect and high passenger exit. A booked Docked car carries a separate booked flag into the pilot gate. Direct skycar_rider_lock 4, skycar_pilot_state 6, skycar_pilot_remote 6 and skycarjoin 2 passed. No flight, player-device, network ownership or terrain observations.

```text
D studio/npc/LifeSkyCar.luau
S studio/npc/LifeParties.luau
S studio/npc/LifeController.luau
S studio/npc/LifeLeave.luau
D studio/npc/LifeHost.luau
S studio/npc/LifeClock.luau
S studio/npc/LifeWalkerTick.luau
S studio/npc/Staff.luau
S studio/npc/StaffBus.luau
S studio/npc/Machine.luau
S studio/npc/LifePartyStep.luau
S studio/npc/SkyCarPartyRules.luau
S studio/npc/tests/run.luau
S studio/npc/tests/skycarjoin.luau
S studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau
S studio/services/ReplicatedStorage/DalbitWork/JobRules.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/jobs.luau
S studio/services/ServerScriptService/DalbitWork/JobPress.luau
S studio/services/ServerScriptService/DalbitWork/Jobs.luau
S studio/services/ServerScriptService/DalbitWork/Work.server.luau
S docs/prompts/69-player-sky-car.md
S docs/prompts/75-sky-car-exit.md
S studio/player/BodyGroups.server.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarRiders.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarCar.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodies.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarLeavers.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodyGroups.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotBoard.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarLimits.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarCity.luau
S studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_pilot_glue.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlight.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilots.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMachine.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_rider_lock.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_remote.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_state.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilots.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_trip.luau
```

### VP-24 | Medium | Strong evidence | Bug | A passenger's jump stays enabled while a player flies high

Brief 69 item 18 and `docs/prompts/75-sky-car-exit.md:25-29` require jump to do nothing high up. In `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotFlights.luau:53-59,68-78`, a resting or held car publishes `STATE.Landed`. Starting manual flight at `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotBoard.luau:260-270` changes mode and network ownership. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau:313-322` sets Piloted, not a fleet flight state.

`studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRide.luau:162-182` locks only Holding or Flying. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarClient.client.luau:174-212,336-358,410-418` adds a jump hold for the pilot. For a different passenger the held expression is false throughout a manual climb. The passenger height reading in `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHud.client.luau:179-184` only updates UI. Jump can stand them up, releasing prompt and camera holds, before the server reactively tries to sit them back at `SkyCarPilotBoard.luau:275-288`. This permits a dismount/reseat interruption. Permanent ejection is not established.

Direction (medium) — include airborne player-car passenger status in the existing Ride hold and keep the authoritative reseat fallback. Verify SeatPart, camera, prompt gate and jump state across low → high → low with two players and latency. Preserve explicit low pilot EXIT (brief 69 item 44), fleet SKIP, death cleanup and independent Photo/Cover holds. Direct rider-lock and JumpHold tests pass 4 and 2 cases respectively. They supply hold inputs, omitting this decision.

### VP-25 | Low | Confirmed | Performance | Updraft repeats an identical hierarchy lookup for every segment of a live guard

Movement and fall recovery. `studio/player/Updraft.server.luau:237-257,323-346,401-405` calls `built(U[e.owner])` in refresh for every edge, every 0.1 s (`studio/build/Kit.luau:15914`). Each call splits the same path into a new table and follows FindFirstChild. The changed-only write avoids redundant replication, not lookup. Counted 13, 2, 13, 2, 13, 2, 13, 2 intervals in the eight Rail rows at `studio/build/Kit.luau:15765-15884`. `studio/player/client/UpdraftRing.luau:34-48` emits one edge per interval, all with the same owner. That is 60 identical building path checks per scan or nominally 600/s even with zero players, against 10/s needed for that owner.

Additional scan work scales with live players × edges. `studio/player/client/UpdraftRules.luau:275-301,493-536` visits the edges separately to corroborate pastGuard, atRow and choose a zone. For an interior position with no guard or row match, 180 top-level ring iterations per player per scan before park or stand faces. Stand faces can also repeat the same owner/point query through `studio/player/client/UpdraftStand.luau:237-247`. No wall-clock or heap savings measured.

Direction (small) — evaluate each owner's liveness once per scan, retaining changed-only publication. If profiling warrants, share same-scan owner predicates without carrying geometry results across frames. Compare path splits, lookup calls, allocations and p95 scan time with 0/20/50 players. Verify owner disappearance/replacement, simultaneous owners, exemptions and Direct-request history. Scope any cache to the scan to preserve rebuild detection.

### VP-26 | Medium | Confirmed | Bug | A table reservation prevents the slide from protecting its destination

Player seating and host reservations. `studio/npc/HostDesk.luau:367-371` claims the table's seats with a player hold. `studio/npc/SeatPrompt.luau:38-42,63-70` deliberately allows that owner in both the visible prompt and bench path checks. `studio/npc/SeatPrompts.server.luau:210-233` sits A at the open end and calls `Claims.claim(s, humanoid)` for each slide seat without checking results. `studio/npc/Claims.luau:48-58` refuses every seat whose holder differs. No ownership change hides those prompts.

While A is sliding into a held booth's inner seat, B can press that still-empty target. Because A occupies the open end, pathFree fails for B and the script directly sits B at the target. `studio/npc/NpcSlide.luau:103-130` checks A's starting seat and weld, then unseats A and requests the occupied destination. Its false result is discarded by SeatPrompts. This risks a lost seat or visual overlap. Unreserved benches take the protective claims correctly.

Direction (medium) — reserve the physical slide path separately from the continuing player booking and honor it in both prompt visibility and server validation. Test two players pressing during a held-table slide, cancellation on jump and booking expiry mid-slide. Require no second occupancy and no loss of booking. `studio/npc/tests/seatprompts.luau:164-176` exercises the path decision without that ownership sequence.

#### Progress 06:22:53 UTC

Followed flight startup, exit, jump lock and passenger state. Pilot Space is explicitly EXIT in brief 69 item 44, so retained that as intended. Server flight achievement samples check occupancy, displacement, speed and grounded height. Read the updraft contract, traced seat exemptions, gust corroboration and root cleanup. A fall request by itself cannot move a player. Tested jump_hold 2/2, seatprompts 24/24. Traced held-seat claims against physical slide waits (one second per seat per Kit:6936 and KitNpc:1131). A tag search returned two generated plan filenames, excluded from evidence. No physical jump, ray, seat or engine event sequencing reproduced.

```text
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotCheck.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotSeats.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotFlights.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarClient.client.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRide.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotInput.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotLink.client.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPassenger.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHud.client.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRiderLock.luau
D studio/player/Updraft.server.luau
D studio/player/client/Updraft.client.luau
D studio/player/client/UpdraftRules.luau
S studio/player/client/UpdraftEdge.luau
S studio/player/client/UpdraftRing.luau
S studio/player/client/UpdraftStand.luau
S studio/player/tests/updraft.luau
S studio/player/tests/updraft_ring.luau
S studio/player/tests/updraft_skycar.luau
D studio/player/client/JumpHold.luau
S studio/player/tests/jump_hold.luau
D studio/npc/SeatPrompts.server.luau
D studio/npc/SeatPrompt.luau
D studio/npc/Claims.luau
D studio/npc/NpcSlide.luau
S studio/npc/HostDesk.luau
S studio/npc/tests/seatprompts.luau
```

### VP-27 | Medium | Confirmed | Quality | Client cleanup registrations pass scopes the shared helper cannot release

`studio/services/ReplicatedStorage/DalbitShared/Scope.luau:20-29,36-74` accepts any item, but its only table protocols are Disconnect and Destroy. A Scope has neither. Registering one directly takes the `"Scope: an item with no Disconnect or Destroy was not released"` branch. No recursive clean occurs.

Active sites include `studio/npc/client/SeatClient.client.luau:84-102` (`session:add(character)`) and `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSeatWatch.luau:29-31,60-79,98-100` (`life:add(Scope.new())`). Destroying a watch with a live character releases the outer signals but skips the current Humanoid SeatPart connection. Character replacement does explicitly clean it. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotLink.client.luau:160-181,211-213` repeats this for every spawned car. Even a normally destroyed car cleans its own list but leaves an empty scope in the parent until teardown, growing with cumulative spawns. The chat helper at `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarChatBox.luau:66-83` contains the same pattern. No active caller found for that one.

Direction (small) — use explicit child cleanup callbacks, as `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHud.client.luau:133-140` does, and manage transient cars in a removable live set. Enforce the accepted item protocol at the API boundary. Direct `studio/services/ReplicatedStorage/DalbitShared/tests/scope.luau` passed 4 cases. Add a nested-lifetime check for parent cleanup once, no warning or callback after destroy, and stable parent storage after repeated car churn.

### VP-28 | Low | Strong evidence | Reliability | VIP booth registrations outlive their prompt and building

`studio/npc/VipBooths.server.luau:40-44,109-155,158-164,197-208` stores booths by chunk and seats by instance. Removal re-derives the seat from `prompt.Parent.Parent`. Destroy the prompt's Attachment as `studio/npc/SeatPrompts.server.luau:117-129,376-404` does during root replacement. Once detached, the prompt no longer resolves to a seat. With a deferred removal signal, forget cannot release watches, claims or attributes. Even when the hierarchy is still readable and forget succeeds it never drops `booths[chunk]` on last seat. QueueAll thus revisits retired chunks on subsequent VIP presence changes. Old keys survive until the service stops. The same registry keeps a session-level connection item per joined player at lines 223-233, released only at script end.

Direction (small) — retain prompt-to-seat identity through removal, retire empty chunks, and remove per-player watchers on departure. Test both immediate and deferred removal, prompt destruction with an intact seat, full booth swap and repeated joins, checking claim ownership and registry sizes. Direct `studio/npc/tests/vipbooth.luau` passed 11 eligibility cases. It uses plain seat records. No deferred signal or engine retention measurements.

The paired prompt service has a separate teardown omission. `studio/npc/Claims.luau:27-46` owns a strong list of callbacks and returns an unsubscribe function. `studio/npc/SeatPrompts.server.luau:314-321,410-418` discards it, unlike `VipBooths.server.luau:216-221`. Restart the prompt service against the same Claims module and every claim change calls one stale closure per restart. The emptied prompt map prevents a duplicate write but leaves the callback retained. Include the returned unsubscribe in prompt shutdown and check watcher count after restart.

#### Progress 06:25:56 UTC

Verified the VIP selection, occupancy and tag-loss paths and traced the Scope API through the pilot and seat binders. Registered functions are released, and the service-lifetime desk binding is intentional. Nested ownership and picked-booth replacement are distinct client lifetime issues. Direct no-write tests passed 11 VIP rules checks and 4 Scope checks, neither a live generation-swap check. Followed house departures through ticket closure, delayed landing, count, step-out, culling and StreetDodgePass. Examining whether the guest cap survives interleaved rides. Automatic context compaction occurred again during this interval, without any work suspension.

```text
D studio/npc/VipBooths.server.luau
S studio/npc/client/VipBooth.luau
S studio/npc/client/VipBoothClient.client.luau
S studio/npc/tests/vipbooth.luau
D studio/npc/client/SeatClient.client.luau
D studio/services/ReplicatedStorage/DalbitShared/Scope.luau
S studio/services/ReplicatedStorage/DalbitShared/tests/scope.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSeatWatch.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotLink.client.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarChatBox.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHud.client.luau
D studio/streets/Streets.server.luau
D studio/streets/StreetGuests.luau
S studio/streets/StreetDodgePass.luau
S studio/npc/LifeLeave.luau
S studio/streets/StreetGuestWalk.luau
```

### VP-29 | Medium | Strong evidence | Reliability | Two departing parties can overfill the street or transfer after shutdown

**Server NPC ownership and lifts.** `studio/streets/StreetGuests.luau:9-14,43-54,73-78` promises at most GuestMax bodies and only while running. Its read-only `room` tests `ready and count + n <= Kit.Streets.GuestMax`, while `hand` unconditionally does `count += 1`. The limit is 12 at `studio/services/ReplicatedStorage/DalbitShared/KitStreets.luau:39`. `studio/npc/LifeLeave.luau:141-166,228-258,314-323` releases the boarding party into its own task, checks room once, then yields in `pcall(ticket.landed, C.LiftWait)`. `studio/lifts/LiftDepart.luau:180-202,245-260` supports other parties, including a second ticket on the same car, and waits for the destination to open. `studio/npc/LifeParties.luau:79-98` checks body validity but clears `m.npc` before handing the guest over, with no admission check left.

**Verification.** With ten nearby street guests retained, two valid pairs each read room for two before landing. Both transfers succeed, producing 14 guests even if their callbacks run sequentially. Alternately `studio/streets/Streets.server.luau:174-191` can reset false and stop taking between room and landing. The handed body then has no active walker and the Life member lost its reference. Sequential queue/count and reset checks at `studio/streets/tests/streetguests.luau:145-190` omit that ordering. No concurrent ride or Studio timing measured.

**Direction and test.** Reserve admission per ride against a running street generation, releasing unused reservations on every aborted or partial transfer. Medium complexity across Life, lifts and Streets. Interleave two landed callbacks and a reset, check the hard cap and exactly one owner for every body, preserving the no-room removal inside a shut car and the door hold on real transfers.

### VP-30 | Medium | Confirmed | Bug | A misspelled staff event command reverses the house event

**Staff chat to server.** `studio/Workspace.README.lua:4132-4141` and `studio/sky/Sky.server.luau:95-112` specify `/event [on|off]` with the bare command alone flipping the event. `studio/sky/SkyCommands.luau:41-47` sends the suffix to the target. `studio/sky/StaffRules.luau:113-129` gives nil for both an unrecognised word and no word. `studio/sky/Sky.server.luau:857-870` turns *both* into `if mode.kept ~= nil then E.off else E.on`. The invalid input has become a valid remote value before admission.

**Verification and effect.** While manually on with no automatic lock, a staff sender's `/event onn` passes `request` and `applyRequest` at lines 910-914 and 942-967. It restores sky, lists, crowd and club at 658-694, unexpectedly stopping the event across the server. From off the same typo enables it. A nonstaff sender and an automatic lock are still refused. Existing state tests at `studio/sky/tests/staff.luau:169-195` exercise real on/off values, missing this normalization.

**Direction and regression.** Distinguish an empty suffix from a malformed nonempty suffix before constructing the request. Low complexity. Check blank, whitespace, mixed-case valid, typo and extra-word forms from both states without changing panel requests or automatic locks.

### VP-31 | Medium | Strong evidence | Reliability | An older staff banner can overwrite its correction after filtering

**Staff broadcast.** `studio/Workspace.README.lua:4121-4131` says a new banner replaces the old one. In `studio/sky/client/PanelBanner.luau:40-53,101-104` and `studio/services/ReplicatedStorage/DalbitShared/LatestReply.luau:11-25`, matching sequences correctly protect the sender's field. They do not protect the shared text. `studio/sky/Sky.server.luau:610-614,847-855,942-981` paces *start* of work, with a new callback after the gap, while `studio/sky/SkyBanner.luau:17-33` yields twice during filtering and then does `publishBanner(shown)` without checking order. Only the response carries the sequence.

**Verification.** Admit a staff announcement A, then correction B a gap later while A is still waiting for TextService. Return successful filters in B, A order. B clears the right field, but A then replaces B for every viewer with a fresh timestamp. The same ordering can republish a stale result after departure. Both strings were filtered, so this is an ordering issue. Filter failure correctly refuses publication. No live latency measurements.

**Direction and test.** Track the latest successfully published server submission order at the shared writer and reject superseded completions, including a consistent sender verdict. Medium complexity. Simulate reversed successful replies, a newer refusal and sender departure. Preserve unsequenced chat and define precedence alongside timed event banners.

### VP-32 | Low | Confirmed | Quality | Staff chat and panel have different admission boundaries

**Request contract and tests.** `studio/sky/Sky.server.luau:78-86` and `studio/Workspace.README.lua:4005-4012` describe a cheap type, length and pace gate before staff parsing on either input. Remote calls do this at `studio/sky/Sky.server.luau:942-957`. Chat calls `deps.chat` before `deps.request` at `studio/sky/SkyCommands.luau:41-47`, even before testing whether player resolution succeeded. The music adapter at `studio/sky/Sky.server.luau:578-580,843-845` therefore runs `StaffRules.chatMusic` (`studio/sky/StaffRules.luau:173-217`) before that gate. A title lookup fetches the zone list (`studio/sound/Playlists.luau:818-820` clones it) and normalizes titles, keys and the supplied text in a loop. Unmatched input never even enters the request limiter.

**Verification and impact.** Trace a valid zone/verb and an unknown title from a nonstaff chat sender. The control cannot be applied, but the ostensibly protected parser runs. This makes the shared contract and `studio/sky/tests/staff.luau:742-804` unreliable guides to where future parsing or service lookups can safely be added. Engine chat limits may bound the cost. No bypass of staff authorization or measured server slowdown is claimed.

**Direction and regression.** Move admission before expensive chat translation while keeping one pace charge and correct raw versus canonical length limits. Low to medium complexity. Instrument parser/list calls at both real entry adapters for unauthorised, unavailable, paced and legitimate senders and retain chat aliases.

#### Progress 06:28:39 UTC

Confirmed the two-party departure ordering and checked server event requests through target validation, playback, broadcast, staff membership and locks. The per-venue clock correctly excludes Hanmadang from the house party list. A list replacement during release can redraw, and a handed zone refuses normal transport. The automatic event lock explicitly protects Crowd and Event and allows independent venue changes. Teleport rechecks living, seated and lift state after streaming. No proven lower-level fade failure. Rejected small once-per-second house list clones as a standalone material finding. Direct tests passed for venuecrowd 8, moments 12, halldj 4, latest_reply 3, nights 20, panellayout 16, pendingrules 11, showlights 4 and storm 13. The latest-reply test covers pending replacement and field clearing, leaving filter completion and publication order untested. Street guest, staff and teleport bundle tests require writing, so only sampled. Next checking movement and animation ownership.

```text
D studio/npc/LifeLeave.luau
S studio/npc/LifeParties.luau
D studio/lifts/LiftDepart.luau
S studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau
S studio/services/ReplicatedStorage/DalbitShared/KitStreets.luau
S studio/streets/tests/streetguests.luau
D studio/sky/SkyVenueCrowd.luau
D studio/sky/SkyVisit.luau
D studio/sky/Sky.server.luau
D studio/sky/SkyStaff.luau
D studio/sky/SkyCommands.luau
D studio/sky/SkyBanner.luau
D studio/sky/StaffRules.luau
D studio/sky/SkyMoments.luau
D studio/sky/SkyShowLights.luau
S studio/sky/SkyDrones.luau
S studio/sound/Playlists.luau
S studio/sky/client/VenueCrowdRules.luau
D studio/sky/client/PanelBanner.luau
S studio/sky/client/SkyPanel.client.luau
S studio/sky/client/PanelTeleport.luau
D studio/services/ReplicatedStorage/DalbitShared/LatestReply.luau
S studio/services/ReplicatedStorage/DalbitShared/tests/latest_reply.luau
S studio/sky/tests/venuecrowd.luau
S studio/sky/tests/moments.luau
S studio/sky/tests/halldj.luau
S studio/sky/tests/nights.luau
S studio/sky/tests/panellayout.luau
S studio/sky/tests/pendingrules.luau
S studio/sky/tests/showlights.luau
S studio/sky/tests/storm.luau
S studio/sky/tests/staff.luau
S studio/sky/tests/teleport.luau
```

### VP-33 | Medium | Strong evidence | Bug | A completed DJ walk can overwrite the final pose when a body streams in

**Club and NPC presentation.** `studio/club/ClubAnim.luau:166-206` publishes each leg with the direction of travel, then sets only `w.path = nil` at normal completion. The replicated slot survives. Even subsequent cancel calls `clearPath` only while the local path is non-nil (`studio/npc/NpcAnimSlots.luau:226-237`). The swap's travel orientation is `run.Unit` at `studio/club/VenueStageSwaps.luau:87-109`, then `studio/club/DjSwaps.luau:193-219,245-251` requests stand or spot yaw, applied by a separate pivot at `studio/club/VenueStageSwaps.luau:140-144`. Later placements or changed-set walks also call cancel (`studio/club/VenueStageDjs.luau:69-84,110-124`, `studio/club/VenueStageDjActs.luau:133`). The intended outcome is the latest position and facing.

**Verification.** Complete a swap, move a DJ to another set or settle it facing away from the last leg's travel direction, then stream that model into a new viewer. `studio/npc/client/NpcAnimBody.luau:157-179,278-285` reads the retained Path at bind and pivots the model even on an expired record. `studio/npc/client/NpcAnimPathRun.luau:55-66` returns `path.to` exactly once, overriding the current transform. Existing viewers can also receive the server turn before their delayed clock reaches the endpoint. Matching yaw and feet mask it. `studio/npc/tests/npcanimrun.luau:672-685` positively asserts reapplying the expired endpoint. Its 32 checks and 14 DJ swap checks pass independently. The combined late-stream behavior needs a live check.

**Direction and regression.** Retire or supersede completed Path records when transferring pose ownership while letting buffered clients finish their last leg. Medium complexity across server slots, DJ adapters and client placement. Verify cancellation, post-swap turns, later movement and fresh stream-in with a 0.2 s listener buffer.

### VP-34 | Medium | Confirmed | Reliability | Skipped musical drops can stay queued until a later play of the same song

**DJ and dancer shots.** `studio/club/VenueDance.luau:278-315,540-545` and `studio/club/ClubLifeMusic.luau:390-427` publish a lagged one-shot keyed to song and position, with cancellation for movement. `studio/club/client/VenueHeard.luau:145-155` supplies key and seconds. `studio/npc/client/NpcAnimSlotRun.luau:109-125,134-149,225-265,288-291` keeps every Shot record on later writes. A mismatched song returns nil from `clockOf`, and `if not due ... then return WAIT` precedes setting a deadline. The load timeout covers missing animation Length only after a due clock. Sequence numbers for publishing are not a song occurrence check.

**Verification and impact.** Keep the DJ stationary. Publish a shot at song A's next beat and skip to B before the listener reaches that point. The A record stays through B, including any B shots. If A returns from the start, last play's action is eligible again when that time arrives. Otherwise each such record stays until a slot clear or body removal, with a per-Heartbeat scan of all waiting shots per body. `studio/npc/tests/npcanimrun.luau:169-175,328-350,450-457` checks waiting, failed loads, queueing and explicit stop separately. No measured latency or frame impact.

**Direction and regression.** Tie queued musical one-shots to their playback occurrence with bounded allowance for listener lag. Medium complexity. Test a skip before the lagged start, A → B → A, a late same-occurrence update, and paused/resumed music. Preserve legitimate overlapping shots while bounding retained records.

### VP-35 | Low | Confirmed | Performance | Rendering every streamed NPC polls a walk slot used by scripted DJs

**Client render path.** `studio/npc/NpcBody.luau:361-362` tags each body. `studio/npc/client/NpcAnimPlayer.client.luau:85-121` keeps all tagged models and visits the entire table on both Heartbeat and RenderStepped. The second pass calls `NpcAnimBody.move` (`studio/npc/client/NpcAnimBody.luau:278-285`) purely for `NpcAnimPathRun.step` (`studio/npc/client/NpcAnimPathRun.luau:43-65`). Absent or completed paths return nil after checking the next leg. Walk publication from `studio/club/ClubAnim.luau:166-183` concerns scripted walks. Guests, walking pedestrians driven by server physics and stationary dancers have no interpolated pose to render. Path changes already signal the body at `studio/npc/client/NpcAnimBody.luau:168-179`.

**Cost and verification.** Per viewer, N streamed bodies at F render frames produce N × F move/step calls per second even with zero paths. For example 100 bodies at 60 Hz give 6,000 such calls and no pivot writes. This is an illustrative operation count, not measured frame cost. A nil guard avoids expensive work, so the saving is bounded.

**Direction and measurement.** Maintain a render set for active and pending legs only, preserving the separate gait and animation pass. Low to medium complexity. Compare visits, pivots and render p95 across idle and swapping crowds and stream churn. Account for extra registration bookkeeping and ensure end poses, cancellation and the next leg are never skipped.

#### Progress 06:31:32 UTC

Character bindings, touch sprint and speed ownership were traced against seat, cover, focus and tipsy effects. Sprint preserves a third-party speed and checks that the character survived its wait. A valid limited CHEERS ask still gets an Empty response, so no missing-reply finding on that branch. Seat pose readiness and hand-change cleanup support the intended behavior. Followed tag, body, path, Shot and beat-record lifetimes from the club adapters to client display. A stop's optional fade is intentionally ignored by the slot publisher. Ordinary matching-endpoint walks and ready shots behave as specified. Late or superseded records have distinct lifetime issues. Direct tests passed 14 seat poses, 32 NPC animation runner and 14 DJ swap cases. Cross-system timing, deferred signals and live stream churn remain unmeasured.

```text
D studio/player/Sprint.server.luau
D studio/player/client/Sprint.client.luau
D studio/player/client/SprintRules.luau
D studio/player/client/TipsyWalk.client.luau
S studio/player/tests/sprint.luau
D studio/player/client/SeatPosePlayer.luau
S studio/player/client/SeatPoseRules.luau
S studio/player/tests/seat_poses.luau
D studio/player/client/EmoteWheel.client.luau
S studio/player/client/DancePlay.luau
D studio/npc/client/NpcAnimPlayer.client.luau
D studio/npc/client/NpcAnimBody.luau
D studio/npc/client/NpcAnimPathRun.luau
D studio/npc/client/NpcAnimSlotRun.luau
S studio/npc/client/NpcAnimLock.luau
D studio/npc/NpcAnimSlots.luau
S studio/npc/NpcBody.luau
S studio/npc/tests/npcanimrun.luau
D studio/club/ClubAnim.luau
D studio/club/ClubLifeDj.luau
S studio/club/ClubLifeTrip.luau
S studio/club/ClubLifeBooth.luau
S studio/club/ClubLifeMusic.luau
S studio/club/ClubThrow.luau
S studio/club/DanceRecord.luau
S studio/club/client/VenueHeard.luau
S studio/club/VenueDance.luau
S studio/club/VenueDjs.luau
D studio/club/VenueStageSwaps.luau
S studio/club/VenueStageDjs.luau
S studio/club/VenueStageDjActs.luau
S studio/club/DjRotation.luau
S studio/club/DjSwapRoute.luau
D studio/club/DjSwaps.luau
S studio/club/tests/djswaps.luau
```

### VP-36 | High | Strong evidence | Bug | The DJ bar ends at the venue boundary

**Server moderation and line admission.** Brief 61 items 71, 147.4 and 148.2–4 say “that player can't DJ for 15 minutes”, give all three venues one DJ role and localize the *voters*. I interpret the 900 s player restriction as server-wide. The implementation is unambiguously per line. `studio/services/ServerScriptService/DalbitMix/Mix.server.luau:256-293`, `MixVenue.luau:374,414-421` and `MixLine.luau:99-101,229-230` in that directory create a fresh line per venue. `studio/services/ReplicatedStorage/DalbitMix/MixLineRules.luau:81` uses `MixLineData.new` whose `bars = {}` and `line.bars[id]` belong to just that line (`MixLineData.luau:94-101,162-164`). `MixLineVote.luau:93-112` stamps the same local map. No bar is shared by the cross-venue check, which sees only state and seat phase (`Mix.server.luau:210-211,222-250`).

**Verification.** After an ordinary successful hall vote, with the former DJ fully unseated and no queue entry, join the ECLIPSE line at its booth ten seconds later. `studio/services/ReplicatedStorage/DalbitMix/MixVenueLine.luau:44-56` permits it, and `MixLineQueue.luau:96-105` and `MixLineB2b.luau:28-48` check only the new venue's map. The same player can immediately DJ again in another room, solo or as a guest. The opposite trip can also lose the new queue place. A hall WORK join calls `mayJoin`, which leaves the other line *before* `MixLine.luau:272-281` reaches the hall bar refusal. The test `studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau:262-295` proves same-line refusal, and all five `tests/mix_venue_line.luau` checks pass without a bar.

**Direction and regression.** Check a common per-user expiry before committing queue, seat or invitation changes, preserving one visible expiry across venues. Medium complexity. Exercise normal pass, staff remove with and without bar, same-server rejoin, attempted transfer to an ineligible line and expiry at 900 s. If each room is intentionally an independent disciplinary boundary, clarify the contract and keep a refused transfer from dropping its source position.

### VP-37 | Medium | Confirmed | Bug | A guest unlocked before accepting can lose blend pay and see the wrong SHIFT amount

**DJ eligibility across the line and WORK.** Brief 61 items 78–79 say a B2B guest with the unlock earns JOBs. Invite while the guest's DJ entitlement has yet to load, then let the role become available before ACCEPT. `studio/services/ServerScriptService/DalbitWork/WorkAccess.luau:64-83` returns false without a profile and true once a held role appears, also supporting a late staff mark. `studio/services/ServerScriptService/DalbitMix/MixLine.luau:300-308` captures eligibility at INVITE through `MixVenue.luau:150-156`. `studio/services/ReplicatedStorage/DalbitMix/MixLineB2b.luau:45-62` copies that snapshot through ACCEPT. `studio/services/ServerScriptService/DalbitMix/MixLineApply.luau:267-276` uses `event.may == true and ctx.deps.hooks.may(guest)`, so a false invite skips the fresh check, even if true now.

**Verification.** The seat's stale false value suppresses the guest's later CLEAN job and set credit, and the card displays zero SHIFT (`MixLineApply.luau:116-131,292-298,332-341,544-551`). At completion `studio/services/ServerScriptService/DalbitWork/DeckSeats.luau:59-64,81-109` instead checks the live role, sending Completed via `WorkShifts.luau:226-231` and paying the shift (profile path in VP-01). The issue persists on an otherwise valid invitation if a DJ pass or unlock resolves while it is open. `studio/services/ServerScriptService/DalbitMix/tests/mix_line.luau:497-519` holds the guest locked throughout.

**Direction and regression.** Use the same eligibility authority at acceptance, job award, renewal and card settlement. Medium complexity given pending entitlements and a role change mid-turn. Check delayed profile and unlock before acceptance, permanently locked and always unlocked guests, comparing job events, actual balance and card.

#### Progress 06:34:34 UTC

Rechecked the high-severity line traces against brief 61 items 71, 78–81, 147–148 and brief 86 section 7. A frozen vote electorate and a per-venue attendance check are deliberate. A completed turn with an incoming DJ does preserve the ballot, in contrast to a rollover. Cross-venue admission refuses active seats, but the per-player bar and earning authority diverge across instances. Brief 86 item 7.5 explicitly retains the out-of-area grace for waiting and called players, so I did not separately flag overlap with a call window. Verified the booth and WORK chip entry paths, invitation and acceptance through shift completion and same-line versus other-line checks. Reran the five passing venue-line tests. Remaining checks focus on sky recovery boundaries and evidence consistency.

```text
D studio/services/ServerScriptService/DalbitMix/Mix.server.luau
D studio/services/ServerScriptService/DalbitMix/MixVenue.luau
D studio/services/ServerScriptService/DalbitMix/MixLineAct.luau
S studio/services/ServerScriptService/DalbitMix/MixLinePrompt.luau
D studio/services/ServerScriptService/DalbitMix/MixLineApply.luau
D studio/services/ServerScriptService/DalbitMix/MixLine.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineSeat.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineData.luau
D studio/services/ReplicatedStorage/DalbitMix/MixVenueLine.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineB2b.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineTurn.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineVote.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLineQueue.luau
D studio/services/ReplicatedStorage/DalbitMix/MixLinePresence.luau
D studio/services/ServerScriptService/DalbitWork/DeckSeats.luau
D studio/services/ServerScriptService/DalbitWork/WorkAccess.luau
S studio/services/ServerScriptService/DalbitWork/WorkRequests.luau
S studio/services/ServerScriptService/DalbitWork/DeckHooks.luau
S studio/services/ServerScriptService/DalbitWork/WorkShifts.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_venue_line.luau
S studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau
S studio/services/ServerScriptService/DalbitMix/tests/mix_line.luau
S docs/prompts/86-bug-fixes.md
```

#### Additional boundary checks for VP-23 and VP-30

**VP-23.** Even a hit inside the 800-stud probe does not guarantee supported exits. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau:193-201` requests any slope at the centre only (`SkyCarPilotProbe.luau:100-105`). A narrow elevated ledge under that point may end before the boarding points. `SkyCarPilotPlace.luau:222-229` adds a horizontal outward displacement without checking those feet. `studio/lifts/LiftBodies.luau:252-260,381-399` resolves a seat hold then pivots at that supplied coordinate with a rig-height offset, with no terrain search. Exit arithmetic is covered at `studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_pilot_glue.luau:320-322,354-356`, not this edge. Include the ledge, slope and outer exit footprints in the same safe set-down test. The pilot HUD separately reads altitude, so no claim that the HUD caps that value at 800 follows from the recovery depth.

**VP-30.** The same empty-versus-malformed suffix issue also affects `studio/sky/Sky.server.luau:889-905`. A misspelled drone-stop word defaults to `DroneConfig.On`, which begins a show while idle. An already-live show is guarded. Include these candidates in the same parser regression.

### VP-38 | Medium | Strong evidence | Bug | Cancelling a pending CHEERS with a shop selection can keep food stowed

**Emote wheel and food tools.** Brief 37 answer 87 stows food only until the emote ends. Start a regular emote that stows food, then choose CHEERS TO ALL. Before a slow reply arrives, reopen the wheel and choose a locked priced emote. `studio/player/client/EmoteSheet.luau:88-99` enables such picks. `studio/player/client/EmoteWheel.client.luau:143-170,261-269,319-335` stops the first track with `current, playing = nil, nil` and postpones a new report until CHEERS resolves. The previous Stopped callback correctly sees no current track and sends nothing. The locked pick at lines 351-371 executes `LatestReply.clear(asked)` and opens the shop. The late reply then returns at 327-328 without sending the outstanding stop. Heartbeat at 304-312 checks only while a track is current.

**Verification.** With no dance, death, state change or intervening playable selection, the server still has the old emote flag (`studio/player/Emotes.server.luau:295-306,392-410`, `studio/player/EmoteFood.luau:45-66`). The food hand continues to refuse re-equipping in `studio/services/ServerScriptService/DalbitFood/ToolHold.luau:257` via `ToolWorld.luau:187`. A genuine reply normally resolves the state, and respawn or another emote cycle can release it. Direct emote_food passed 11 cases for balanced tracker events and toast variants. No latency simulation.

**Direction and regression.** End the outstanding report when a pending substitution is discarded without another track. Low to medium complexity. Delay either CHEERS verdict, select a locked item and verify food re-equips, while retaining an independent dance hold, a real drink and newer playable selections.

#### Progress 06:37:11 UTC

Rechecked high-altitude pilot loss, passenger jump state, seat release and exit placement. Height/display and safe ground use different inputs. A successful low check or centre ray does not establish outer exit support. Combined the separate timer, landing and exit failure paths under VP-23. Traced a pending CHEERS through locked-item selection, profile shop event, stow tracker and food equip rules. The shop open only fires a client event. A stale reply cannot consume a fresh draft, but cancellation after a substitution can miss the stow-release report. Direct emote_food passed 11 checks. Confirmed assigned Git HEAD and clean tracked status. Checking report references, strengths and timing, with no live access or broadened permissions.

```text
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotBoard.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau
S studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_pilot_glue.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilots.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlight.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarProbe.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMotion.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHudView.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRide.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarClient.client.luau
S studio/lifts/LiftBodies.luau
S docs/prompts/37-food-tools.md
S studio/player/client/ProfileState.luau
D studio/player/client/EmoteSheet.luau
D studio/player/EmoteFood.luau
S studio/player/Emotes.server.luau
S studio/player/tests/emote_food.luau
S studio/services/ServerScriptService/DalbitFood/ToolHold.luau
S studio/services/ServerScriptService/DalbitFood/ToolWorld.luau
S studio/services/ServerScriptService/DalbitFood/ToolServer.luau
S studio/services/ReplicatedStorage/DalbitFood/ToolRules.luau
```

## Verification assessment

The largest risks are lost control during travel and load (VP-23, VP-12), incorrect turn ownership and settlement (VP-01, VP-02, VP-04, VP-06, VP-36), lost source routing at room boundaries (VP-07) and competing ownership of a visiting character (VP-10). There are 38 distinct findings. Nine rank High, 19 Medium and 10 Low. By category there are 19 bugs, 10 reliability issues, six performance issues and three quality issues. Of these, 29 are confirmed from executable rules or source paths and nine have strong evidence. A confirmed source transition does not establish how often players encounter it. VP-36's cross-room disciplinary scope is an explicit reading of the accepted brief. The stated per-room implementation and ordering of a refused transfer can be verified independently of that interpretation.

**Ownership.** Each venue's line, deck watcher and vote are local, while the job book, current role, published player attributes and some staff actions are shared. A single writer for each state does not keep those snapshots consistent when a turn crosses an asynchronous boundary. On the client, controller selection, playback, UI holds, delayed replies and streaming lifetimes can diverge. On the server, unacknowledged body transfers, capacity observations before yielding and unsupported landings are the principal world-interaction risks.

**Inspection totals.** Using the strongest logged depth per literal path and inventory columns one and two only for this calculation gives 405 unique paths, 132 deep and 273 sampled. All match inventory entries. The four principal owner groups account for 352 of them.

| Inventory grouping | Deep | Sampled | Total inventory |
| --- | ---: | ---: | ---: |
| UI | 35 | 54 | 482 |
| Motion | 30 | 67 | 360 |
| Life | 17 | 20 | 296 |
| Show | 43 | 86 | 1,104 |

Additional dependencies span shared, work, profile, dining and operational contracts. The inspection is selective. No assertion of full inventory coverage, live rendering or frame metrics follows. Measured evidence is limited to existing, direct, offline checks and static counts. I did not run writable bundlers, full suites, Studio, network calls or gameplay. The evidence excludes real streaming, engine signal ordering, actual audio, device input, concurrent rides and cross-client timing. The report's tests and correction directions are scoped verification notes. No project changes were made apart from this report.

**Integrity.** All 267 backtick-quoted, fully qualified studio or docs path-and-line citations in the findings resolved to existing files with ranges within bounds. Short same-directory follow-on citations and interpretation still require the surrounding evidence. The tracked checkout remained clean at the assigned revision. Two automatic context compactions occurred during active work. Neither suspended the review or broke the progress cadence. No manual pauses or blockers. The directory README's director-checked runtime records report gpt-6.3-astra and persistent for verify_play.

Coverage validation found 60 paths reviewed at multiple checkpoints. The counts above deduplicate those by repository path. All coverage rows sit inside the recorded blocks. The longest interval was independently recomputed from the report timestamps.

## Completion log

Started 2026-12-26 05:53:32 UTC. Deadline 2026-12-26 06:38:32 UTC. End 2026-12-26T06:38:33Z. Fifteen progress records. The longest interval was 204 seconds, from 05:58:42 to 06:02:06 UTC. Heading and coverage checks passed for 38 consecutive finding IDs and 15 coverage blocks. Two automatic context compactions, no manual interruption.
