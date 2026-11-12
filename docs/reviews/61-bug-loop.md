# Brief 61 item 143: the bug-fix loop log

Reviewer: bug-review (Opus, read-only). Fixer: builder g2. The director commits this file.
Probes are offline, on copies of the suites in the reviewer's scratch clone; none are in the repo.

## Area 1: the player DJ

Round accounting: a partial landing is re-reviewed under the round that is open, and a round closes when its whole batch has landed.

### Round 1 (origin/main 123aece04)

The Fable review (docs/reviews/61-dj-review.md), checked again:
- B1 to B5: fixed on main, confirmed by reading the code and running the suites.
- B6: still open, sent again as DJ-R1-3.
- B7 to B12: fixed by reading. The panel's corners come from MixPanelPieces. Chat and KeyRow are Kind.Region, never drawn. Titles go through displayTitle with TextTruncate. The DECKS disc is placed by EdgeSlot.place, and the hotbar hides under the EdgeBox. routeIntact treats an empty output list as not intact.
- B13: changed by design. The list stays open only in the full panel; the comment at MixPanel.client.luau's onPick gives the reason.

| Id | Sev | Where | Bug | Status |
|---|---|---|---|---|
| DJ-R1-1 | High | MixLineApply.luau:318-335, MixDecks.luau:197-199,220 | The hand-back fade never runs: settle releases in the same act as fadeToHouse, and release stops the tick. Strip, faders and loop freeze; a looped deck plays forever under the house music | fixed b78b4b4b8 (5d1bb51d8) for a louder deck; reopened as DJ-R2-1 when no deck is louder |
| DJ-R1-2 | Medium | MixLineApply.luau:139,149 | In a B2B handover, the outgoing guest or host leaving takes the decks back from the incoming DJ | fixed b78b4b4b8 (re-reviewed: probe P3) |
| DJ-R1-3 | Medium | HallPulse.client.luau ~196-216 | The house branch is unreachable, so the lights never follow the house music (B6) | fixed 7d0138542 (re-reviewed: decks only while SoundSync Handed_ is true) |
| DJ-R1-4 | High | MixLineApply.luau:246,324-334 | The second fill releases the house at once (heldDeck is the stale louder, nil) while the fill track plays at full: two tracks overlap | fixed 1442b54fc (re-reviewed: probe P6 releases at the fill's end) |
| DJ-R1-5 | Medium | MixDecksRequests.luau:267, Limiter | Transport is limited by a 125 ms minimum gap across both decks, not 8 a second, so a cut (PAUSE A, PLAY B 80 ms later) drops PLAY B and the hall goes silent | fixed 8a8d1f909, 5af7d0201 (re-reviewed: probe P5 now lands PLAY B; mix_decks 22/22) |
| DJ-R1-6 | Medium | MixLineApply.luau:100-113, MixDecks.luau:121-130 | A take refused by Playlists.hand (no current track) still seats the DJ, who owns nothing and has no panel (g2's open item) | fixed bd2399309 (re-reviewed: probe R1-6, the player is unseated and called again) |
| DJ-R1-7 | Medium | MixDecksWatch.luau:226 | While the house holds with a line waiting, an ended track is never filled: up to 45 s of silence (g2's open item) | fixed 38e387f21 (re-reviewed: probe R1-7, the house fills A while it holds) |
| DJ-R1-8 | Medium | MixDecksWatch.luau:114-130, MixLineApply.luau:348-367 | Each re-blend of the same loaded pair is rated, paid (up to 3 JOBs), hyped and counted toward the set word; loadSerial is never read | fixed 2aca7f5e5 (re-reviewed: probe R1-8, one rating per load, and a new LOAD is rated again) |
| DJ-R1-9 | Medium | MixPanel.client.luau (no EdgeSlot.panel) | The DJ panel ignores the one-open-edge-panel rule (EdgeOpenAttribute), so MOON, emote, settings or photo mode open over it | fixed 366b1b7e0, 4649c24f1 (re-reviewed: MixPanelEdge over EdgeSlot.panel; taking a deck opens it, losing it closes it) |

Landed outside the loop: 21b9262df (F2 from the director's Play run: the waveform beat ticks no longer hide and re-show every beat). Re-reviewed (markChanges, poolLast, clearView resets the ranges): no bug found.

Also landed by g2 outside the loop: f92a78c75 (item 145: TopStack's Control and Message kinds; the goals pill no longer hides under the staff banner). Read it: no bug found. A slot missing from TopStackRules.KindOf would never show; all four current slots are listed.

### Round 2 (origin/main b78b4b4b8)

Re-reviewed b78b4b4b8 (item 142, F1(b), DJ-R1-1, R1-2, R1-4), 5af7d0201 (R1-5) and 7d0138542 (R1-3). Item 142's Keep path was checked by reading: a hand while still handed cancels the pending handBack (token) and MixDecks re-takes the decks as they stand. Suites: mix_decks 22/22, mix_line 30/30, mix_takeover 10/10.

| Id | Sev | Where | Bug | Status |
|---|---|---|---|---|
| DJ-R2-1 | High | MixLineApply.luau onTurnEnd/onIncomingLeft (heldDeck = louder()), settle | With no louder deck at the turn's end (a breakdown, a closed filter), heldDeck is nil and the house is released at once, while fadeToHouse's own target deck is faded back up and plays to its end under the house track | fixed 0c1a51d51 (re-reviewed: probe P1 releases at A's loop exit plus its end, 1203) |
| DJ-R2-2 | Medium | WorkShifts.seat/nameFor, WorkRules.lineHeld, MixLineApply.onTookDecks | Before the hall's first take, a player clocked into HALL DJ through WORK holds the chip's only name, so every line take's seat is refused and rolled back. The line is blocked for as long as that player stays on shift | fixed b2c3ddf68 (item 148, option a: the line chip reads Line from a fresh book; re-reviewed by reading the diff and the work.luau test) |
| DJ-R2-3 | Medium | MixJudge.luau stepBlend :388-405, stepIdle :451-476; MixDecksWatch louderOf | No hysteresis at Silence.Audible: during one gradual crossfade the judge closes and reopens blends as levels wobble around 0.1, rating the outgoing deck as incoming (probe: B:ROUGH, A:ROUGH, B:ROUGH in 1.5 s; louder flipped 10 times) | fixed c5ac5d945, 362ade222 (re-reviewed: probe P9, one rating and one louder change) |
| DJ-R2-4 | Medium | MixWave.luau:428, MixPanelView.luau:519, MixPanel.client.luau:338, MixPanelInputRules.readoutBpm :204-211 | The client adds the raw nudge (±1) to the BPM, not nudge x Nudge.Bend as the server does, so a held NUDGE+ reads 238 for 119 and the phase meter picks x2 while the DJ nudges | fixed c366b988e (re-reviewed: effectiveBpm applies Nudge.Bend for every caller; the probe now reads 123.76) |
| DJ-R2-5 | Medium | MixLineApply.luau onHandoverBegan/lockOutgoing (host only), MixDecksWatch.lockIdleDeck | In a B2B pair the handover's idle-deck lock and the cap lock fall on the host only: the guest's deck never reads NEXT DJ, and the guest can LOAD, PLAY and LOOP 8 through the cap (probe) | fixed bfe4f161c, d4d599c51 (re-reviewed: probe P10, the guest's deck reads NEXT DJ and LOAD is refused) |

Also read: aad5d4ca6 (item 145: the ON SHIFT goal row is reserved, and the DJ strip row is kept empty). No bug found.

Low, not sent for a fix: MixLineData.setLongestTrack is never called at runtime, so the turn cap uses the 300 s fallback (18 min) rather than the analysis' longest hall track (256.4 s, about 15.8 min; dj-workflow "The turn cap").

Low, not sent for a fix: a fill during a handover with an incoming DJ is now louder at once and ends the outgoing turn as Completed on the fill. The next tick did the same before, so this is not new.

Round 2 (re-review of ad40ddfb7 to 9ddadf8a0): JOB-R1-2 to R1-5 and item 150.2 are fixed, with no new High. **Area 3 ends at round 2.** The implementer's own gaps are logged as Medium or lower, not sent: an out-of-reach closing Do doesn't tell LineHooks; the bell rings only for PASS workers; CALL trusts any kitchen ticket id (JOB-R1-6).

Spec gap, area 3: the bell rang only after this player's own MATCH (WorkToolsRules ~:202-207). Decided in item 150 (b7be27a67): any tool rings the bell. With g2.

### Round 3 (origin/main d4d599c51): re-review

I re-reviewed 1a79f2f25 to d4d599c51: item 147.1, DJ-R1-6, R1-7, R1-8, R2-1, R2-3 and R2-5 with their follow-ups, plus 366b1b7e0, c366b988e, 4649c24f1, be10a9303 and b2c3ddf68. Every probe (P1 to P10, R1-6/7/8, 147.1) now shows the expected behaviour. 147.1 was checked both ways: a pause of an audible deck gives no fill for 30 s, then a fill; a track end fills at 4 s. Suites: mix_decks 23/23, mix_line 30/30, mix_takeover 21/21.

The re-review found no new High or Medium bug, so **area 1 ends at round 3**. Still open in area 1: the Lows above and the questions below.

Questions for the director (spec gaps and design calls, not sent to g2):
- Hall presence is still not wired. MixLineProbe.presence returns true for everyone (MixLineProbe.luau, the "its shape is not wired here yet" branch), although RoomAt is on main. So item 70's 60 s drop, the SKIP DJ voter set (item 71) and the B2B guest list (item 72) all count the whole server, not the hall (Fable G1). This is a build task, not a one-line fix.
- The hall stays claimed for the rest of the server's life once anyone first takes the decks (MixDecks.luau:138-140; released only by destroy). After that first take, the WORK panel's HALL DJ chip always reads Line and FrontJobs' DROP stays off, even with no player DJ. The header says "once", so this looks deliberate; please confirm.
- The outgoing DJ's panel closes when the incoming DJ takes the decks. dj-workflow.md says it "turns read-only", but MixPanel opens only while the player owns a deck (MixPanel.client.luau ownsDeck/relayout), and no read-only mode exists. So the outgoing DJ loses the view of their last song and the panel's LEAVE. Is a read-only panel wanted, or is closing it acceptable?
- Taking the decks doesn't place the DJ at DJ_SPOT, nor a B2B guest 3 studs beside it (dj-workflow.md section 1 "Taking the decks places you at DJ_SPOT"; section 1 B2B). Nothing in DalbitMix or DalbitWork moves the player, so a DJ who takes from across the hall stays there, and MixLine.stampBusy's 12-stud on-air stamp never runs for them. A missing feature, not a fix.
- Fable G3 (the empty-deck crescent, item 117) and G5 (tabs "at real size", item 129) are still open; see mb2.md open item 0.

## Area 2: the MOON panel, DalbitWork, DalbitProfile, WorkAccess

Breadth read by a reviewer subagent; findings rechecked by bug-review (finding 1's probe rerun). Suites run: the DalbitProfile and DalbitWork tests and the player moon_* tests all pass. My own reads (Store receipts and intents, ProfileResultRuntime, ProfileRoles, DeckSeats, WorkShifts, WorkAccess, DeckHooks) found no further bug.

| Id | Sev | Where | Bug | Status |
|---|---|---|---|---|
| MOON-R1-1 | Medium | ProfileShop.luau:100,113,121-123; Profile.server.luau:712-720,764; ProfileResultRuntime.luau:215 | A held MOON gift isn't in the recipient's view until the giver's save lands, so a second gift (or the recipient's own BUY) of the same item passes the owned check, and deliver adds it with no refund (probe: 600 MOON spent for one item). Item 123's gift list misses it too | fixed 71750b66e, 35037c67b (re-reviewed: the probe's second gift is now refused; profile 51/51, profile_result_rules 14/14; a delivery onto an owned item refunds the giver and schedules its save) |
| MOON-R1-2 | Low | MoonPaneRules.luau targetsAnswer :473-479, buy :331, TRY AGAIN :433-438 | A failed GiftTargets answer while a Buy is in flight sets the pane to Failed (the real Ok is then dropped), and TRY AGAIN after a failed list buys for yourself | logged, not sent |
| MOON-R1-3 | Low | MoonPane.luau:415-417, MoonStoreTab.luau:362-367, MoonPaneRules.answer :507 | A tab switch resets the shared pane, so a pending gift's SENT/LEFT/FAILED answer is dropped. A held gift's Pending clears the deadline, so BUYING can sit for minutes | logged, not sent |

Round 2 (re-review of 71750b66e and 35037c67b): MOON-R1-1 is fixed, and nothing new at High or Medium turned up. **Area 2 ends at round 2.** The Lows MOON-R1-2 and MOON-R1-3 stay open for the user.

Suspected: giftTo uses stateOf (ready only), so a MOON gift can be held for a recipient who is leaving; not traced through ProfileLeave.settle.

## Area 3: tool jobs slice 1

Round 1: JOB-R1-1 was found during area 1 and sent early; JOB-R1-2 to R1-6 came from a reviewer subagent's breadth read, and I checked each code path before sending.

| Id | Sev | Where | Bug | Status |
|---|---|---|---|---|
| JOB-R1-1 | Medium | JobPress.luau pressCarry (from == nil accepts any Carry), JobRules carryOffers (the untargeted prompt) | A bar lane's untargeted TAKE TRAY prompt, pressed with no tool, takes the oldest ready Carry of any kind. That can be a kitchen pass or rack tray, which then goes into the player's tray hand (StaffBus.carry). This bypasses the TRAY requirement and leaves the drink. Probe: a pass tray (6) and a bar drink (12) open, the prompt pressed, and ticket 6 is taken and carried | held |
| JOB-R1-2 | Medium | Jobs.luau:217-218 playerTickets, LifeHands tick, JobPress DELIVER | A bar-lane Carry fills a drink tray in the hand of any player who once held a kitchen tray (hands are never forgotten at clock-out), and DELIVER never lays it: duplicate drinks for a tick, a NotLaid warning (probe, reviewer subagent) | fixed ad40ddfb7 (JobRules.handTickets: pass and lift trays only; re-reviewed by reading, jobs 21/21) |
| JOB-R1-3 | Medium | WorkGear.drop ~:416-432 | Taking the kit back with a tool in hand never runs putAway, so the looped hold pose keeps playing after clock-out | fixed cada608b1 (drop runs putAway for a welded tool; workgearplan 8/8) |
| JOB-R1-4 | Medium | WorkTools.luau:277-280, WorkToolsPress.release | On touch, any other finger's InputEnded (UserInputType Touch) ends a held step early | fixed 0a3ab59c4 (a touch hold is keyed by its own InputObject; work_tools 13/13) |
| JOB-R1-5 | Medium (SUSPECTED) | WorkTools ~:306-308, JobPress.toolPasses | A held step's closing Do, sent as the tool goes away, is refused (no tool out), so holdAt and the simmer cues stay on | fixed a9e542a37 (item 150.1: a closing Do skips the tool check while holdAt is set; jobpress 12/12). Known gap, logged: an out-of-reach closing Do clears holdAt without telling LineHooks |
| JOB-R1-6 | Low | JobPress doCall ~:436-452 | Call accepts any existing ticket id, with no Ready/pass or tool check | open (Low; item 150.2 at 9ddadf8a0 lets any PASS worker in reach ring, and marks a tray called only for a real ticket) |
| JOB-R1-7 | Low (SUSPECTED) | WorkTools.luau onCharacter | l.root is read from Humanoid.RootPart at CharacterAdded and updated only when a Humanoid child is added. If the HumanoidRootPart arrives after the Humanoid, the root stays nil, and every aim (pickAt, inReach) returns nothing until the next respawn. Needs Play to confirm | held |
