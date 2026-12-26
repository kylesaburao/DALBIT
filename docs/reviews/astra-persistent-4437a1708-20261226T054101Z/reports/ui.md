# UI review

Start 2026-12-26 05:42:30 UTC. Minimum end 2026-12-26 06:27:30 UTC (+2700 seconds).
Assignment — player, client and display. Main at 4437a1708. Offline review only.

## Progress

- 05:42:30 UTC — Started reviewer preflight and confirmed assignment.

### UI-01 | Medium | Confirmed | Reliability | The loading screen can exceed its maximum wait before the timeout starts being checked

ReplicatedFirst startup. `studio/services/ReplicatedStorage/DalbitShared/KitLoading.luau:25-27` explicitly limits the black screen from client start, `MaxWait = 30`. In `studio/first/LoadingScreen.luau:110-124,129-132,271-275`, `firstFrame` replaces the default screen with an opaque sheet and `awaitKit` calls `game.Loaded:Wait()` with no deadline. The only check, `os.clock() < deadline` at lines 333–337, is unreachable throughout that wait. The hold loop does bound a stalled spawn **after** game load.

A client whose initial replication takes 45 seconds still has a solid black sheet at second 31, although the contract calls for revealing the world as it streams. If Loaded never fires the sheet stays indefinitely. This is a static timing trace, not a measured join time. `studio/first/tests/loading_rules.luau:71-92,176-179` covers readiness and reduced-motion transitions but never delays Loaded. Direction — make the single timeout available at bootstrap and allow startup cleanup to run while replication is pending. Exercise Loaded after the deadline and never firing, plus ordinary fast loads. Moderate complexity because the owner of MaxWait currently arrives through the same replication dependency. Guard late callbacks and avoid requiring HUD modules before replication.

- 05:44:01 UTC — Verified HEAD 4437a1708 and UI routing via inventory.tsv. Counted 482 assigned files, 3,598,321 bytes, 91,004 lines. Screened the full set with awk for headers, sizes, remote handlers, frame hooks, loops and global access. All house runtime Luau files have strict headers. The only middle dot was an assertion in tests/events.luau. Checked startup, display ownership, and unbounded Loaded before the world-ready loop. Reading settings persistence and client view next. No Studio or runtime measurements.

### UI-02 | Medium | Strong evidence | Reliability | A delayed settings save can erase a newer session’s unrelated preference

The persistence contract in `docs/prompts/18-qol.md:12` covers each player's choices. `studio/player/Settings.server.luau:79-93` keys by UserId, then `save` calls `UpdateAsync` with a callback that ignores the current value and unconditionally does `return stored`. The snapshot includes **every** volume, toggle and flash flag (`studio/player/client/SettingsRules.luau:182-190`). A new session loads independently by `GetAsync` at `Settings.server.luau:116-143`. The scheduler serializes writes only on one State. `finalSave` detaches it before the yielding write (195–208).

Trace a quick rejoin while server A's last change to REDUCE MOTION is still saving. Server B reads the old record, then A commits successfully. Change only MUSIC on B. B's successful save now restores the stale motion setting. A per-venue flag that can only be set true by a request (SettingsRules:133-135) can similarly revert. Both writes can succeed with no warning. The relative timing of two sessions is conditional, no live DataStore used. `luau studio/player/tests/settings.luau` passed 33 tests, including the single-scheduler coroutine at lines 279–321. It does not model two states sharing one key.

Direction — merge only the session's changed fields against the current record, preserving seen flags and handling stale same-field updates. Exercise both completion orders with two sessions, a disjoint change and one in-flight retry. Moderate complexity, tied to scheduler acknowledgements, schema versions and shutdown retries.

### UI-03 | High | Strong evidence | Bug | Portrait screens can repeatedly hide the first-entry flashing-lights notice

Brief 46 items 61 and 72 (`docs/prompts/46-stadium-lights-lasers.md:363-369,429-431`) require a visible notice and supply shorter words for narrow screens. `studio/player/client/MoonToast.luau:30-40,80-108` chooses by `Metrics.width(forms.full, style.Name)`, measuring the mixed-case strings in `studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau:43-46`. But `studio/player/client/HudSlotPill.luau:129-151,218-226` supplies no keep-case flag, so `studio/player/client/HudType.luau:98-124` autosizes to capitals via `studio/player/client/HudText.luau:249-253`. `studio/player/client/HudRegions.luau:169-177,408-420` requires the measured row inside the usable area. Its Band moves down only, so moving it cannot fix excess width.

Source-based verification — take the initial venue entry with motion enabled, an unseen flag, no panel, a 375 × 812 phone and zero side insets. From `studio/build/Kit.luau:445-457,509,730`, `studio/services/ReplicatedStorage/DalbitShared/HudLayout.luau:37-40` and `studio/player/client/HudViewport.luau:331-340`, the area is 338.91 px wide, with 306.91 after pill padding. I summed the advances in `studio/player/client/HudFontMetrics.luau:101-108,118-132` at the compact 16 px size. Full mixed-case is estimated at 298.66, so it wins. Full capitals need 335.68 before padding, or 367.68 total, while tight capitals need only 279.84 total. These are font-table estimates, not measured engine bounds. When that full pill cannot be placed, `holder.Visible = box ~= nil` hides it. `studio/player/client/MoonStatusView.luau:30-49` correctly does not count it. `studio/player/client/FlashNotice.luau:92-105,115-128` requeues the identical form on expiry. At unchanged width the user can see no notice at all.

Direction — select with the exact rendered casing, tier and padding and fall back on an actual failed width fit. Low-to-moderate complexity, avoid feedback loops with the host. Cover this viewport and both tight forms with the actual screen selector and region solver. `studio/player/tests/flash_notice.luau:305-318,400-431` tests a different scaled chip/label calculation and misses the runtime mismatch.

- 05:45:50 UTC — Settings scheduler test returned 33/33. The local state drain handles a timed write overlapping leave, but each next session has an independent snapshot. Compared HUD sizing against the FlashNotice and MOON tests. Recomputed widths from the font data and found the title casing conflict. Rejected the theory that a hidden notice automatically marks seen because MoonStatusView checks placement. Continuing with mixer wiring, photo state and movement.

### UI-04 | Medium | Confirmed | Bug | The hall DJ cheer follows MUSIC when it is configured as EFFECTS

`studio/player/client/DecksCheer.luau:5-7,38-59` promises “Effects group” and wires each cheer to `MusicFade.outputs(music)`. `studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau:109-115` lists HypeCheer under effects. The hall path is live — `studio/services/ReplicatedStorage/DalbitMix/MixVenues.luau:226` enables HYPE, `studio/services/ServerScriptService/DalbitWork/Decks.luau:75-86` stamps the event, and `studio/player/client/DecksHud.client.luau:10` starts the watcher.

In the authored graph, `studio/build/Kit.luau:1489-1495,6776-6785` and `studio/build/Build/Sound.luau:189-208` put MusicDj through a room AudioFader before its emitter. `studio/sound/client/MusicFade.luau:37-38,65-77,89` traverses filter and echo only. Its output is that **shared room fader**. The cheer therefore joins the music upstream of the listener's group control. `studio/player/client/MixerGraph.luau:266-278,353-383` gives the shared source a single fader where “music” wins. The cheer wire only triggers node refresh and never gets its own effects gain. With MUSIC up, EFFECTS muted, a nearby hall listener can still hear HYPE. With MUSIC muted it disappears even with EFFECTS up. This is a source graph trace, no playback. The passed `studio/player/tests/settings.luau:692-729` actually enforces music priority for a shared deck source.

Direction — separate the cheer's group control while preserving venue attenuation. Test independent zero/full slider combinations using the hall's actual player → room fader → emitter topology. Moderate complexity across sound routing and mixer ownership. Avoid a parallel unattenuated output or changing the decks' music priority.

### UI-05 | Medium | Confirmed | Bug | Turning on HEADPHONE before loading a deck assigns its cue to AMBIENCE

DJ monitoring has an order-dependent volume control. On a fresh takeover, `studio/services/ServerScriptService/DalbitMix/MixDecks.luau:259-266` loads A only and assigns both decks to the owner. HEADPHONE remains available on empty B (`studio/services/ReplicatedStorage/DalbitMix/MixPanelAccess.luau:65-92`, `studio/services/ReplicatedStorage/DalbitMix/MixPanelDeckView.luau:35-53`, `studio/player/client/MixPanelInput.luau:300-315`). Turn it on, let the local connections form, then load a playlist track on B and play it.

`studio/player/client/MixEngine.luau:285-315,404-424,427-457` starts with a blank untagged AudioPlayer, wires the shifter into a private device output even before the ready check, and later sets `chain.player.Asset` without replacing that wire. `studio/player/client/Mixer.client.luau:123-131,171-184,229-237` samples the asset when classifying but only watches **wire endpoints and the music tag**. Blank initially selects `return map.DefaultGroup` at `studio/player/client/MixerGraph.luau:102-110`, which is Ambience per `studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau:71-76`. No asset change reaches `regroup`. The private branch has no other tagged music source. With AMBIENCE muted and MUSIC up, preselecting the cue silences it. Switching headphones off and back on rebuilds the route with a recognized asset and changes the result for the same controls. This differs from the shared hall routing in UI-04.

I traced both toggle orders. The direct Luau mix_panel_access suite passed 8/8 and settings passed 33/33. Neither covers an asset appearing after a direct branch. Direction — give deck players a stable music classification independent of asset readiness, without marking them as zone playlist players. Low-to-moderate complexity, with MusicState tag semantics and mixer reclassification as dependencies. Test both toggle orders and blank → track → blank on the same deck.

### UI-06 | Medium | Confirmed | Bug | A HYPE event that arrives before the listener buffer expires never plays

The hall event is server-stamped by `studio/services/ServerScriptService/DalbitWork/Decks.luau:75-86` using `workspace:GetServerTimeNow()`. `studio/player/client/DecksCheer.luau:74-81` checks it only in the attribute change callback, via `DeckRules.fired(at, ListenerClock.now(), T.HypeGap)`. For a non-DJ, `studio/services/ReplicatedStorage/DalbitMix/ListenerClock.luau:25-26,41-42` subtracts the delay in `studio/services/ReplicatedStorage/DalbitMix/MixConfig.luau:236`. `studio/services/ReplicatedStorage/DalbitWork/DeckRules.luau:38-44` requires `age >= 0`. The callback never schedules a later check.

For example, a hall listener receiving stamp 100 at synchronized time 100.05 sees 99.85. Age −0.15 returns nil. At listener time 100, no attribute changes, so the device gets no cue. The DJ or a listener receiving it later can hear it. Unlike UI-04, this fails before constructing an audio path, independent of volume. Brief 61 items 219–221 require delayed synchronization. I ran `luau studio/services/ReplicatedStorage/DalbitMix/tests/listener_clock.luau` (9/9). The deck test at `studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau:128-132` explicitly expects a future stamp to be rejected by the rule. The caller must hold it until due.

Direction — schedule early stamps once on the listener timeline, revalidating the current stamp and lifetime at wakeup. Low complexity. Cover early, exactly due, expired and superseded stamps for a DJ and listener.

- 05:48:49 UTC — Traced mixer ownership from Kit.Audio.chain through hall room fader, MusicFade.outputs, MixerGraph and private headphone branches. Checked booking, live hall HYPE, disabled show-venue HYPE, and listener time. Rejected a missing late tail-tag listener because MusicFade tags its ghost before wiring. Direct mix_panel_access and listener_clock suites passed 8/8 and 9/9. Investigating idle deck costs and control movement. 52 assigned files sampled or traced so far.

### UI-07 | Low | Confirmed | Performance | Empty decks still run the full audio update on every bound client

`studio/player/client/MixAudio.client.luau:9` starts the engine per client. `studio/player/client/MixBound.luau:85-106,150-156` and `studio/services/ReplicatedStorage/DalbitMix/MixBind.luau:6-12,24-28` select a venue even for a new arrival outside all venues. A fresh server publishes valid empty decks (`studio/services/ServerScriptService/DalbitMix/MixDecksCore.luau:49`, `studio/services/ServerScriptService/DalbitMix/MixDecks.luau:161,372`). In `studio/player/client/MixEngine.luau:692-700,545-601,455-474`, the listener loop calls `apply()` and then `setNodes` **before** the empty track check.

At `studio/services/ReplicatedStorage/DalbitMix/MixConfig.luau:231`’s 0.25 s interval, that is nominally four idle passes per second. `studio/services/ReplicatedStorage/DalbitMix/MixLocalSession.luau:188-198,228` builds targets even when neither deck can play. `studio/services/ReplicatedStorage/DalbitMix/MixAudioRules.luau:85-136` creates at least ten target-related tables a pass (two indexes and four per deck). MixEngine:324–330 writes ten properties per deck. Thus roughly 40 tables and 80 property assignments per connected client per idle second, excluding routing, playback decisions and attributes. These are static counts. Unchanged writes may cost less than engine state changes, and no frame cost was measured.

Direction — skip repeated deck work for stable, empty, unowned state. Measure calls and allocations over a minute idle and a subsequent takeover. Keep publication, readiness and handoff wakeups (MixEngine:624–684), route recovery, pending operations and active clock correction intact. Moderate complexity, missed wakeups would delay the first beat.

- 05:51:53 UTC — Verified MixEngine idle work at the configured 0.25 s interval and counted assignments, excluding actual device performance. Checked TopStack, HudHost, HudToastStackHost, GoalsHud, the live WorkHud and legacy WorkPills. Rejected an apparent passing WorkLine displacement because WorkPills has no caller. The direct topstack suite passed 14/14. Checking which replacement claims still hide FIRST NIGHT with the DJ console and which rail claims are live. A context refresh resumed without an audit stop.

### UI-08 | Low | Strong evidence | Bug | FIRST NIGHT survives the DJ console opening when the screen is wide enough

Brief 61 items 155.2 and 180.2 (`docs/prompts/61-monetization.md:800-801,1034-1035`) explicitly hide the goal even where space permits. On a new player's hall turn with any First Night step incomplete and no HIDE request, `studio/services/ServerScriptService/DalbitGoals/GoalsText.luau:29-46` supplies text. `studio/player/client/GoalsHud.client.luau:65-98` registers that row directly with HudHost. The only exclusion there is `not gui.Enabled or Fusion.peek(spec) == nil or size.X <= 0`.

Opening DECKS publishes a rectangle (`studio/player/client/MixPanel.client.luau:459-467,786-809`). `studio/player/client/HudHost.luau:49-80` constructs a pinned LegacyPanel without `hides`, so `studio/player/client/HudRegions.luau:349-369` does not suppress TopStack. At a 3840 px desktop width, chat closed, the centered goal has ample room beside the right-aligned 840 px console (2 × 392 + 8 + 2 × 24, `studio/build/Kit.luau:736-745`, `studio/player/client/MixConsoleView.luau:107-117`, `studio/player/client/HudLayout.luau:311,327-337`). The older `studio/player/client/TopStack.luau:68-87` checks the attribute only for its own rows. GoalsHud never claims one.

I checked the registration paths and ran `luau studio/player/tests/topstack.luau` (14/14). `studio/player/tests/dj_panel_clear.luau:130-137,397` simulates the older hidden rule rather than this runtime claim. Direction — enforce the DECKS hide contract on actual HudHost claims. Small change, with a risk of hiding the goal for unrelated panels. Verify wide and compact open, swap and close with a visible goal and HIDE still respected.

### UI-09 | Medium | Confirmed | Quality | Retired UI owners still define the dependency list and layout tests

Three modules mapped to ReplicatedStorage by `default.project.json:103-104` account for 1,141 lines. `studio/player/client/MoonPanel.luau:2-6,422,824-876` says “MoonHud makes it once” but no production source invokes its constructor. `studio/player/client/MoonHud.client.luau:20-23` does require its **presence**, via `studio/player/client/MoonNames.luau:96-161` and its unconditional `WaitForChild`. That list omits MoonBrowser, MoonEdge and MoonSheet, all used at MoonHud:78–80,141–162,191. `studio/player/client/MoonEdge.luau:14,61` mounts MoonSheetView. Deleting only the apparently unused MoonPanel would block the panel, toast and warning bootstrap indefinitely. Changing its layout would deliver no player change.

Similarly `studio/player/client/HudToastStack.luau:2-15,109-138` says it owns top messages and `studio/player/client/HudToastStackHost.luau:11-26` has no production starter or claimants. `studio/player/tests/hud_toast_stack.luau:85-108,194-201` constructs that unused owner, while `studio/player/client/MoonToast.luau:80-101` and `studio/sky/client/Banner.client.luau:51-60` make their own Band claims. I checked direct references, name-table iterations and runtime entrypoints. The names test passes 11/11 (`luau studio/player/tests/player_names.luau`), checking name agreement but missing this drift.

Direction — align the boot manifest and ownership tests with the actual constructors and remove obsolete owners with their references. Moderate complexity. Preserve shared pure helpers and Kit.MoonPanel data. A dependency check should flag boot waits for retired modules and a layout case should run the actual claim shapes together.

### UI-10 | Medium | Confirmed | Bug | A brief gamepad tap can erase a hot cue half a second later

Brief 61 item 211 (`docs/prompts/61-monetization.md:1356-1359`) calls for a hold to clear on gamepad. On the face of an owned loaded deck, focus an existing hot cue (pad row at `studio/services/ReplicatedStorage/DalbitMix/MixPanelNames.luau:288-304`). Press A at t=0, then LB at 0.08, release A at 0.12 and LB at 0.15. Neither a hold nor a modifier at press occurred.

`studio/player/client/MixPanelInput.luau:113-132,845-878` evaluates `not clearHeld()` separately on both edges. A down schedules the 0.5 s timer. With LB down, A up goes to `endButton` instead of `endPadHold` (321–342), so the timer survives. It calls `beginPad(target, true)` (233–240) even though both buttons are up. `studio/services/ReplicatedStorage/DalbitMix/MixPanelInputRules.luau:410-426` captures the name only. Its lines 275–282,550–559 choose HotCueErase, and `studio/services/ReplicatedStorage/DalbitMix/DeckMath.luau:397-403,416-424` removes the cue on either a playing or a paused deck. This is a lost cue, independent of any missed input event.

`luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_input.luau` passed 28/28. Its hold case at 118–123 checks elapsed time only. Direction — capture the hold mode with the target at A down and release or cancel the same hold on A up, panel close or teardown. Test both LB orderings, two successive pads and closing before 0.5 s. Low complexity. Preserve deliberate modifier clears.

- 05:55:44 UTC — Traced HudFocus, EdgeSlot, HudRail, JumpHold and Sprint with actual modal releases. Hud focus, jump hold and hud modal direct tests passed. Verified the DJ console uses frame AbsolutePosition during drags and cancels a pad pan past slop. The controller instead resamples LB on release. The direct mix_panel_input suite passed 28/28. Checking settings focus release, then player/server emotes, camera, effects and lift. No live input simulation.

### UI-11 | Low | Strong evidence | Reliability | A slider can keep changing after the mouse leaves the window

`studio/player/client/HudInputs.luau:274-337` starts two service connections on press. While a stored drag is a mouse button, **any** MouseMovement calls `move(input.Position.X)`. The drag ends on InputEnded, owner destruction or explicit stop. There is no window-focus or cancellation path. `studio/player/client/HudSlider.luau:64-80` stops on an active-state change, but `studio/player/client/Settings.client.luau:204-211` bases it solely on the visible row and panel. Neither changes on an ordinary focus switch. Nearby HousePrompts.client.luau:145–172 and Sprint.client.luau:148 handle focus loss explicitly.

A user dragging MUSIC who changes windows and releases outside the game can miss InputEnded. In that sequence, returning and moving over other controls continues to change volume until another release. Settings.client:94–125,139–154 applies and sends those unintended changes for persistence. This is a deterministic event trace **if** release is missed. How often this happens across desktop systems was not tested.

Direction — include window focus loss in the shared drag cleanup. Check that after press → focus loss → no InputEnded → mouse motion there are no updates or lingering handlers, then verify a new drag, section switch and normal release. Low complexity. Specify final-value behavior for legacy callers such as HudInputs:470–484 so cancellation cannot double-send.

### UI-12 | Low | Confirmed | Reliability | A delayed dance callback can apply two switches inside one ReportGap

`studio/services/ReplicatedStorage/DalbitShared/KitEmotes.luau:149-155` sets a 0.25 s minimum. In `studio/player/EmoteLimits.luau:65-72,87-112`, `latest` returns Apply once enough time has elapsed even when an earlier timer remains pending. The Apply branch advances `rec.at` but leaves `rec.waiting` true. The older `due` unconditionally consumes the latest held report without checking the **new** gap. `studio/player/Emotes.server.luau:353-363,381-387` keeps that timer on immediate apply and forwards its result into DanceSession.

Trace four dance selections on a loaded server. A applies at 0. B at 0.10 schedules a look for 0.25. Before that task resumes, C arrives at 0.251 and applies. D at 0.252 is held with no new timer. The overdue callback at 0.26 applies D only 9 ms after C. In `studio/player/DanceSession.luau:126-141`, each switch drops its prior state and can rebuild a JOIN prompt. This is an ordering case, with no scheduler rate measured. `luau studio/player/tests/emote_limits.luau` passed 13/13. Its simulator at 147–150 always fires due callbacks before an incoming event and at the exact due time, excluding the failing case.

Direction — let a single pending callback own the next application or recheck the elapsed gap when it actually runs. Exercise late timers interleaved with switches and a stop. Low complexity. Preserve immediate stop and latest selection semantics.

#### Coverage update

Later depth entries supersede earlier ones for the same path.

```
D studio/display/Display.meta.json
D studio/display/Display.server.luau
D studio/first/Loading.model.json
D studio/first/LoadingRules.luau
D studio/first/LoadingScreen.luau
D studio/first/tests/loading_rules.luau
D studio/player/BodyGroups.server.luau
D studio/player/DanceSession.luau
D studio/player/EmoteFood.luau
D studio/player/EmoteLimits.luau
D studio/player/EmoteList.luau
D studio/player/Emotes.server.luau
D studio/player/Settings.server.luau
S studio/player/Sprint.server.luau
D studio/player/ThrowConfig.luau
D studio/player/ThrowRules.luau
S studio/player/client/DancePlay.luau
D studio/player/client/DecksCheer.luau
S studio/player/client/DecksHud.client.luau
S studio/player/client/EdgeDisc.luau
S studio/player/client/EdgeSlot.luau
D studio/player/client/EmoteWheel.client.luau
D studio/player/client/FlashNotice.luau
D studio/player/client/FlashNoticeRules.luau
D studio/player/client/GoalsHud.client.luau
S studio/player/client/HousePromptRules.luau
S studio/player/client/HousePrompts.client.luau
D studio/player/client/HudFocus.luau
D studio/player/client/HudFocusRules.luau
D studio/player/client/HudFontMetrics.luau
D studio/player/client/HudHost.luau
S studio/player/client/HudInputs.luau
S studio/player/client/HudLayout.luau
S studio/player/client/HudLook.luau
D studio/player/client/HudModal.luau
D studio/player/client/HudModalRules.luau
D studio/player/client/HudRail.luau
D studio/player/client/HudRailLayout.luau
D studio/player/client/HudRegions.luau
D studio/player/client/HudReservations.luau
D studio/player/client/HudSlider.luau
D studio/player/client/HudSlotPill.luau
D studio/player/client/HudSlotPillRules.luau
S studio/player/client/HudText.luau
S studio/player/client/HudToastStack.luau
D studio/player/client/HudToastStackHost.luau
S studio/player/client/HudType.luau
D studio/player/client/HudTypeRules.luau
S studio/player/client/HudViewport.luau
D studio/player/client/InstanceGone.luau
D studio/player/client/JumpHold.luau
D studio/player/client/MixAudio.client.luau
D studio/player/client/MixBound.luau
D studio/player/client/MixConsole.luau
D studio/player/client/MixConsoleView.luau
D studio/player/client/MixEngine.luau
S studio/player/client/MixPanel.client.luau
D studio/player/client/MixPanelChat.luau
S studio/player/client/MixPanelEdge.luau
D studio/player/client/MixPanelInput.luau
S studio/player/client/MixPanelJog.luau
S studio/player/client/MixPanelKnobAim.luau
S studio/player/client/MixPanelView.luau
D studio/player/client/MixScrubShot.luau
D studio/player/client/Mixer.client.luau
D studio/player/client/MixerGraph.luau
D studio/player/client/MoonEdge.luau
S studio/player/client/MoonHud.client.luau
D studio/player/client/MoonNames.luau
S studio/player/client/MoonPanel.luau
S studio/player/client/MoonRules.luau
S studio/player/client/MoonSheetView.luau
D studio/player/client/MoonStatus.luau
D studio/player/client/MoonStatusView.luau
D studio/player/client/MoonToast.luau
D studio/player/client/MoonToastRules.luau
S studio/player/client/PlayerNames.luau
S studio/player/client/PromptGate.luau
D studio/player/client/Settings.client.luau
D studio/player/client/SettingsNames.luau
D studio/player/client/SettingsRules.luau
D studio/player/client/SettingsView.luau
D studio/player/client/Sprint.client.luau
D studio/player/client/SprintRules.luau
D studio/player/client/TipsyMuffle.luau
D studio/player/client/TipsyMuffleChains.luau
D studio/player/client/TopStack.luau
D studio/player/client/TopStackRules.luau
S studio/player/tests/dance.luau
S studio/player/tests/dance_client.luau
S studio/player/tests/dj_panel_clear.luau
S studio/player/tests/emote_food.luau
S studio/player/tests/emote_limits.luau
S studio/player/tests/flash_notice.luau
S studio/player/tests/house_prompts.luau
S studio/player/tests/hud_focus.luau
S studio/player/tests/hud_modal.luau
S studio/player/tests/hud_regions.luau
S studio/player/tests/hud_toast_stack.luau
S studio/player/tests/jump_hold.luau
S studio/player/tests/kit_arg.luau
S studio/player/tests/moon_toast.luau
S studio/player/tests/player_names.luau
S studio/player/tests/settings.luau
S studio/player/tests/sprint.luau
S studio/player/tests/throw.luau
S studio/player/tests/topstack.luau
```

### UI-13 | Medium | Confirmed | Reliability | A dance report remains authoritative for goal credit after playback stops

`studio/player/Emotes.server.luau:147-183,346-388` accepts a listed dance for any living, unseated player. It explicitly includes shop entries without checking ownership. `studio/player/DanceSession.luau:126-142` and Emotes.server:309–317,338–341 set the character's Dancing flag. Subsequent server monitoring at 689–696 looks only at pair participants. A solo entry has no playback-end monitor, server seating cancellation or expiry. The client normally checks entitlement and sends stop on state changes (`studio/club/client/DanceHudDance.luau:186-203,282-295,395-409`).

This now crosses a points boundary. If client playback terminates without a stop report, or a client reports an ineligible selection, the server continues asserting Dancing. `studio/services/ServerScriptService/DalbitGoals/GoalsDanceWatch.luau:44-57` feeds that value to `GoalsDance.luau:31-50` in the same directory. On each track change it counts a song and seeds the **next** song as already seen while the player remains in ECLIPSE. `Goals.server.luau:179-186` and `GoalsRun.luau:346-348` forward to the two-song goal (`studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:182`). Server venue and track checks are real. Neither proves continued dancing. A shop item is not granted by this report.

The direct dance suite passed 54/54, testing declared state transitions. Direction — use server-validated eligibility and lifecycle evidence for goal-bearing dance state. Verify a stopped or unavailable track, an ineligible item, sitting, continuous legitimate playback and a pair handoff through two track boundaries. Moderate complexity with animation replication latency, shop entitlements and food-stow ownership as dependencies.

- 05:57:52 UTC — Appended 107 traced or sampled inventory paths and verified each against inventory.tsv. Reviewed Emotes.server, DanceSession and the GoalsDanceWatch consumer. Traced a delayed limiter callback overtaken by two reports. Direct emote_limits, dance, dance_client, emote_food and throw tests passed 13, 54, 6, 11 and 9. The seated JOIN path is intentional per Emotes.server and a failed client replay sends a stop. Next are updraft, tipsy, camera and profile UI.

### UI-14 | Low | Confirmed | Performance | Every updraft scan resolves the same Building path at least sixty times

`studio/player/Updraft.server.luau:237-257,323-326,401-404` refreshes edge liveness before checking for players. For **each edge** it calls `built(U[e.owner])`, splits the same string and walks the same Workspace path. `studio/build/Kit.luau:15765-15882,15914,15953-15957` supplies eight GUST rail polylines, a 0.1 s scan and the two-part Building path. I counted 14, 3, 14, 3, 14, 3, 14, 3 vertices from that source. `studio/player/client/UpdraftRing.luau:34-54` makes one edge per consecutive pair, all with the same owner. `studio/player/client/UpdraftRules.luau:182-191` always includes those 60 edges.

For the built house, that means nominally 600 path splits and 1,200 FindFirstChild calls per server second just for the ring, whether players are falling or absent. Only ten such checks are needed for that owner. The park and stand faces add more. Complexity scales with edges × path length instead of owners × path length. These are code counts, no CPU measurement.

Direction — resolve once per distinct owner per scan, preserving per-edge live changes and the configured scan rate. Small complexity. Count lookups with and without the Building and park, timing the liveness phase separately from avatar checks. A cache lasting beyond a scan needs invalidation on replacement.

### UI-15 | Medium | Confirmed | Bug | Sloped GUST rails switch to the safety net at the first vertex’s elevation

Brief 30 item 5 (`docs/prompts/30-updraft.md:26-29`) and `studio/Workspace.README.lua:7470-7477,7514-7523` put the stronger gust about ten studs below the local floor. `studio/player/client/UpdraftRing.luau:53-70` stores the start floor and slope separately. `studio/player/client/UpdraftEdge.luau:69-71` returns `z - e.floor`. `studio/player/client/UpdraftRules.luau:300-315` tests that raw height against NetDepth. Its own `floorAt` accounts for slope and steps (252–264) but is used for set-down, not the band/net boundary. Both client and server use this classifier (`studio/player/client/Updraft.client.luau:246-252`, `studio/player/Updraft.server.luau:346-365`).

I computed coordinates from `studio/build/Kit.luau:43-49,15739-15749,15786-15792`. On NorthEast1, 82% along the 58.743-stud run, the floor is 18.814. At plate z=5.812 the root is 13.002 below it. Nine studs outward (335.784, 330.101) gives Band at h=−6. Thirty studs outward (352.679, 342.573) gives no ring catch at all because BandOut is 24 and h has not dropped below −10. The expected net set-down is 36.40 studs away, inside GustReach. I checked all 60 rail sectors against the hub. Only NorthEast1 contains either point. This is a delayed or weaker catch, not proof a player will fall to street level.

Direction — use height relative to the local floor for the threshold while retaining the current coordinate origin for motion. Moderate complexity. Pair ascending and descending samples with steps and level spans. `studio/player/tests/updraft.luau:319-323` checks the threshold on a level run.

UI-15 reference correction — the brief path is `docs/prompts/30-updraft-edges.md:26-29`.

#### Coverage update

Includes mechanically screened paths. Later depth entries supersede earlier ones for the same path.

```
M studio/player/BodyGroups.meta.json
M studio/player/Emotes.meta.json
M studio/player/Events.meta.json
M studio/player/Events.server.luau
M studio/player/Moon.meta.json
M studio/player/Moon.server.luau
M studio/player/PhotoMode.meta.json
M studio/player/PhotoMode.server.luau
M studio/player/Settings.meta.json
M studio/player/Sprint.meta.json
M studio/player/TipsyTracker.meta.json
M studio/player/TipsyTracker.server.luau
M studio/player/Updraft.meta.json
D studio/player/Updraft.server.luau
M studio/player/client/Amount.luau
M studio/player/client/AmountRules.luau
M studio/player/client/BarHud.client.luau
M studio/player/client/BarHud.meta.json
M studio/player/client/ButtonRoles.luau
M studio/player/client/DanceClient.luau
M studio/player/client/DecksHud.meta.json
M studio/player/client/DjLine.client.luau
M studio/player/client/DjLine.meta.json
M studio/player/client/DjLinePages.luau
M studio/player/client/DjLinePanelView.luau
M studio/player/client/DjLineScreen.luau
M studio/player/client/EdgeBox.luau
M studio/player/client/EdgeDiscRules.luau
M studio/player/client/EdgeIcons.luau
M studio/player/client/EmoteNames.luau
M studio/player/client/EmotePages.luau
M studio/player/client/EmoteSheet.luau
M studio/player/client/EventsRules.luau
M studio/player/client/GlassDaylight.luau
M studio/player/client/GoalsHud.meta.json
M studio/player/client/GoalsInvite.luau
M studio/player/client/GoalsPillRules.luau
M studio/player/client/GoalsRowText.luau
M studio/player/client/GoalsSheet.luau
M studio/player/client/GoalsStore.luau
M studio/player/client/HallPulse.client.luau
M studio/player/client/HallPulse.meta.json
M studio/player/client/HallPulseFixtures.luau
M studio/player/client/HostHud.client.luau
M studio/player/client/HostHud.meta.json
M studio/player/client/HousePrompts.meta.json
M studio/player/client/HudActionStack.luau
M studio/player/client/HudActionStackRules.luau
M studio/player/client/HudAmount.luau
M studio/player/client/HudAmountRules.luau
M studio/player/client/HudButton.luau
M studio/player/client/HudCard.luau
M studio/player/client/HudCardRules.luau
M studio/player/client/HudChips.luau
M studio/player/client/HudControlRules.luau
M studio/player/client/HudEdgePanel.luau
M studio/player/client/HudEndCap.luau
M studio/player/client/HudIconShapes.luau
M studio/player/client/HudIcons.luau
M studio/player/client/HudLines.luau
M studio/player/client/HudList.luau
M studio/player/client/HudListRules.luau
M studio/player/client/HudNames.luau
M studio/player/client/HudNotice.luau
M studio/player/client/HudNoticeRules.luau
M studio/player/client/HudOverlapRules.luau
M studio/player/client/HudPane.luau
M studio/player/client/HudPaneHeader.luau
M studio/player/client/HudPaneHeaderRules.luau
M studio/player/client/HudPaneRules.luau
M studio/player/client/HudPriceBlock.luau
M studio/player/client/HudPriceBlockRules.luau
M studio/player/client/HudPrompt.luau
M studio/player/client/HudProps.luau
M studio/player/client/HudPulse.luau
M studio/player/client/HudToggle.luau
M studio/player/client/HudTrack.luau
M studio/player/client/HudTrackRules.luau
M studio/player/client/HudTracks.luau
M studio/player/client/HudTypes.luau
M studio/player/client/HudViewportRules.luau
M studio/player/client/LeftStackRules.luau
M studio/player/client/LineGlint.luau
M studio/player/client/LineHud.client.luau
M studio/player/client/LineHud.meta.json
M studio/player/client/LineHudLook.luau
M studio/player/client/LineHudView.luau
M studio/player/client/LineRim.luau
M studio/player/client/LineWhenChild.luau
M studio/player/client/MixAudio.meta.json
M studio/player/client/MixDanger.luau
M studio/player/client/MixDeckFade.luau
M studio/player/client/MixKeyRow.luau
M studio/player/client/MixLeaveAsk.luau
M studio/player/client/MixLeaveConfirmView.luau
M studio/player/client/MixLineCardView.luau
M studio/player/client/MixLineHud.client.luau
M studio/player/client/MixLineHud.meta.json
M studio/player/client/MixLineHudView.luau
M studio/player/client/MixListHeaderRules.luau
M studio/player/client/MixOnAir.luau
M studio/player/client/MixPanel.meta.json
M studio/player/client/MixPanelFocus.luau
M studio/player/client/MixPanelLists.luau
M studio/player/client/MixPanelMake.luau
M studio/player/client/MixPanelMoveHold.luau
M studio/player/client/MixPanelMoveHoldRules.luau
M studio/player/client/MixPanelPads.luau
M studio/player/client/MixPanelPage.luau
M studio/player/client/MixPanelReopenPrompt.luau
M studio/player/client/MixPanelStack.luau
M studio/player/client/MixPanelText.luau
M studio/player/client/MixPendRules.luau
M studio/player/client/MixReopenState.luau
M studio/player/client/MixWave.luau
M studio/player/client/MixWaveArrow.luau
M studio/player/client/MixWaveLabels.luau
M studio/player/client/MixWaveLane.luau
M studio/player/client/MixWaveMarks.luau
M studio/player/client/MixWavePhase.luau
M studio/player/client/Mixer.meta.json
M studio/player/client/MoonAlbumFace.luau
M studio/player/client/MoonAlbumPane.luau
M studio/player/client/MoonAlbumParts.luau
M studio/player/client/MoonAlbumTab.luau
M studio/player/client/MoonBrowser.luau
M studio/player/client/MoonCard.luau
M studio/player/client/MoonCommerce.luau
M studio/player/client/MoonContentRules.luau
M studio/player/client/MoonDirectory.luau
M studio/player/client/MoonEventsTab.luau
M studio/player/client/MoonFactTab.luau
M studio/player/client/MoonFade.luau
M studio/player/client/MoonGlass.luau
M studio/player/client/MoonGoalsGrid.luau
M studio/player/client/MoonGoalsTab.luau
M studio/player/client/MoonHeadings.luau
M studio/player/client/MoonHomeTile.luau
M studio/player/client/MoonHud.meta.json
M studio/player/client/MoonHudState.luau
M studio/player/client/MoonInput.luau
M studio/player/client/MoonItemPane.luau
M studio/player/client/MoonItemPaneRules.luau
M studio/player/client/MoonItemPaneView.luau
M studio/player/client/MoonLayout.luau
M studio/player/client/MoonLook.luau
M studio/player/client/MoonOwnedTab.luau
M studio/player/client/MoonPane.luau
M studio/player/client/MoonPaneChrome.luau
M studio/player/client/MoonPaneCompact.luau
M studio/player/client/MoonPaneExtras.luau
M studio/player/client/MoonPaneRules.luau
M studio/player/client/MoonParts.luau
M studio/player/client/MoonPreview.luau
M studio/player/client/MoonPreviewRules.luau
M studio/player/client/MoonRequests.luau
M studio/player/client/MoonRing.luau
M studio/player/client/MoonScroll.luau
M studio/player/client/MoonScrollRules.luau
M studio/player/client/MoonScroller.luau
M studio/player/client/MoonSheet.luau
M studio/player/client/MoonShopRules.luau
M studio/player/client/MoonShopTab.luau
M studio/player/client/MoonStatsTab.luau
M studio/player/client/MoonStoreRules.luau
M studio/player/client/MoonStoreTab.luau
M studio/player/client/MoonTabFit.luau
M studio/player/client/MoonTabResults.luau
M studio/player/client/MoonTabs.luau
M studio/player/client/MoonType.luau
M studio/player/client/MoonVenueEvents.luau
M studio/player/client/MoonWallet.luau
M studio/player/client/PhotoCamera.client.luau
M studio/player/client/PhotoCamera.meta.json
M studio/player/client/PhotoControls.luau
M studio/player/client/PhotoExtras.luau
M studio/player/client/PhotoExtrasRules.luau
M studio/player/client/PhotoHold.luau
M studio/player/client/PhotoNames.luau
M studio/player/client/PhotoRules.luau
M studio/player/client/PhotoSheet.luau
M studio/player/client/ProfileState.luau
M studio/player/client/PromptGateRules.luau
M studio/player/client/SeatPoseNames.luau
M studio/player/client/SeatPosePlayer.luau
M studio/player/client/SeatPoseRules.luau
M studio/player/client/SeatPoses.luau
M studio/player/client/Settings.meta.json
M studio/player/client/Sprint.meta.json
M studio/player/client/SprintNames.luau
M studio/player/client/Tipsy.luau
M studio/player/client/TipsyClient.luau
M studio/player/client/TipsyFx.client.luau
M studio/player/client/TipsyFx.meta.json
M studio/player/client/TipsyFxRules.luau
M studio/player/client/TipsyIndicator.client.luau
M studio/player/client/TipsyIndicator.meta.json
M studio/player/client/TipsyIndicatorRules.luau
M studio/player/client/TipsyIndicatorView.luau
M studio/player/client/TipsyLook.luau
M studio/player/client/TipsyMuffleRules.luau
M studio/player/client/TipsyMuffleSound.luau
M studio/player/client/TipsyWalk.client.luau
M studio/player/client/TipsyWalk.meta.json
D studio/player/client/Updraft.client.luau
M studio/player/client/Updraft.meta.json
D studio/player/client/UpdraftEdge.luau
S studio/player/client/UpdraftNames.luau
D studio/player/client/UpdraftRing.luau
S studio/player/client/UpdraftRules.luau
D studio/player/client/UpdraftStand.luau
M studio/player/client/Wheel.luau
M studio/player/tests/amount.luau
M studio/player/tests/amount_scan.sh
M studio/player/tests/edge.luau
M studio/player/tests/edge_box.luau
M studio/player/tests/edge_disc.luau
M studio/player/tests/events.luau
M studio/player/tests/glass_daylight.luau
M studio/player/tests/goals_client.luau
M studio/player/tests/goals_pill_clear.luau
M studio/player/tests/hud_action_stack.luau
M studio/player/tests/hud_amount.luau
M studio/player/tests/hud_button.luau
M studio/player/tests/hud_card.luau
M studio/player/tests/hud_controls.luau
M studio/player/tests/hud_font_metrics.luau
M studio/player/tests/hud_icons.luau
M studio/player/tests/hud_icons.sh
M studio/player/tests/hud_layout.luau
M studio/player/tests/hud_list.luau
M studio/player/tests/hud_notice.luau
M studio/player/tests/hud_overlap.luau
M studio/player/tests/hud_pane.luau
M studio/player/tests/hud_pane_header.luau
M studio/player/tests/hud_price_block.luau
M studio/player/tests/hud_rail_layout.luau
M studio/player/tests/hud_roles.luau
M studio/player/tests/hud_slot_pill.luau
M studio/player/tests/hud_track.luau
M studio/player/tests/hud_type.luau
M studio/player/tests/hud_viewport.luau
M studio/player/tests/left_stack.luau
M studio/player/tests/line_rim.luau
M studio/player/tests/mix_console.luau
M studio/player/tests/mix_leave_ask.luau
M studio/player/tests/mix_list_header.luau
M studio/player/tests/mix_panel_move_hold.luau
M studio/player/tests/mix_pend.luau
M studio/player/tests/mix_reopen_state.luau
M studio/player/tests/moon.luau
M studio/player/tests/moon_album.luau
M studio/player/tests/moon_content.luau
M studio/player/tests/moon_directory.luau
M studio/player/tests/moon_item_pane.luau
M studio/player/tests/moon_layout.luau
M studio/player/tests/moon_pane.luau
M studio/player/tests/moon_pane_compact.luau
M studio/player/tests/moon_parts.luau
M studio/player/tests/moon_preview.luau
M studio/player/tests/moon_review.luau
M studio/player/tests/moon_scroll_rules.luau
M studio/player/tests/moon_sheet.luau
M studio/player/tests/moon_shop.luau
M studio/player/tests/moon_shop_detail.luau
M studio/player/tests/moon_store.luau
M studio/player/tests/moon_tab_fit.luau
M studio/player/tests/moon_tab_results.luau
M studio/player/tests/photo.luau
M studio/player/tests/photo_extras.luau
M studio/player/tests/photo_matrix.luau
M studio/player/tests/photo_sheet.luau
M studio/player/tests/prompt_gate.luau
M studio/player/tests/screen_matrix.luau
M studio/player/tests/seat_poses.luau
M studio/player/tests/settings_view.luau
M studio/player/tests/text_width.luau
M studio/player/tests/tipsy.luau
M studio/player/tests/tipsy.sh
M studio/player/tests/tipsy_fx.luau
M studio/player/tests/tipsy_indicator.luau
M studio/player/tests/tipsy_muffle.luau
M studio/player/tests/tipsy_muffle_chains.luau
M studio/player/tests/tipsy_muffle_sound.luau
S studio/player/tests/updraft.luau
M studio/player/tests/updraft.sh
S studio/player/tests/updraft_ring.luau
S studio/player/tests/updraft_skycar.luau
M studio/player/tests/wheel.luau
M studio/player/tests/work.luau
M studio/player/tests/work_hold_press.luau
M studio/player/tests/work_pills_clear.luau
M studio/player/tests/work_sheet.luau
M studio/player/tests/work_tools.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Animation/ExternalTime.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Animation/Spring.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Animation/Stopwatch.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Animation/Tween.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Animation/getTweenDuration.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Animation/getTweenRatio.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Animation/lerpType.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Animation/packType.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Animation/springCoefficients.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Animation/unpackType.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Colour/Oklab.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Colour/sRGB.luau
M studio/services/ReplicatedStorage/Packages/Fusion/External.luau
M studio/services/ReplicatedStorage/Packages/Fusion/ExternalDebug.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Graph/Observer.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Graph/castToGraph.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Graph/change.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Graph/depend.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Graph/evaluate.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/Attribute.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/AttributeChange.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/AttributeOut.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/Child.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/Children.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/Hydrate.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/New.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/OnChange.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/OnEvent.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/Out.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/applyInstanceProps.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Instances/defaultProps.luau
M studio/services/ReplicatedStorage/Packages/Fusion/LICENSE.txt
M studio/services/ReplicatedStorage/Packages/Fusion/Logging/formatError.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Logging/messages.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Logging/parseError.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/checkLifetime.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/deriveScope.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/deriveScopeImpl.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/doCleanup.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/innerScope.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/legacyCleanup.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/needsDestruction.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/poisonScope.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/scopePool.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/scoped.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Memory/whichLivesLonger.luau
M studio/services/ReplicatedStorage/Packages/Fusion/RobloxExternal.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/Computed.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/For/Disassembly.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/For/ForTypes.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/For/init.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/ForKeys.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/ForPairs.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/ForValues.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/Value.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/castToState.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/peek.luau
M studio/services/ReplicatedStorage/Packages/Fusion/State/updateAll.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Types.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Utility/Contextual.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Utility/Safe.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Utility/isSimilar.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Utility/merge.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Utility/nameOf.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Utility/never.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Utility/nicknames.luau
M studio/services/ReplicatedStorage/Packages/Fusion/Utility/xtypeof.luau
M studio/services/ReplicatedStorage/Packages/Fusion/VERSION.txt
M studio/services/ReplicatedStorage/Packages/Fusion/init.luau
M tools/rs/hudicons/Cargo.toml
M tools/rs/hudicons/src/geometry.rs
M tools/rs/hudicons/src/lib.rs
M tools/rs/hudicons/src/luau.rs
M tools/rs/hudicons/src/main.rs
M tools/rs/hudicons/src/path.rs
M tools/rs/hudicons/src/pyexpr.rs
M tools/rs/hudicons/src/shapes.rs
M tools/rs/hudicons/src/spec.rs
M tools/rs/hudicons/src/svg.rs
M tools/rs/hudicons/tests/generate.rs
M tools/rs/hudicons/tests/wrapper_test.rs
```

- 06:00:37 UTC — Traced updraft rail construction, server and client classification, and the level-run regression tests. Verified that sector exclusion and horizontal GustReach do not rescue the sloping-rail sample. Coverage now records all mechanical screens and reviewed paths, with upgrades to follow. Next are tipsy effects, camera restoration, MOON navigation, DJ controls, Fusion and HUD icon tooling.

### UI-16 | Medium | Confirmed | Bug | Returning to a half-finished glass charges a second quick-drink multiplier

The drink contract (`docs/detail-notes/6b/6b3-c5-tipsy.md:16-18,42-43`) fixes the multiplier on the **first** sip of each fill. `studio/player/client/Tipsy.luau:197-213` keeps only the last drink ID and factor. `event.drink == state.drink` therefore fails on A → B → A. A glass can be put back (`studio/services/ServerScriptService/DalbitFood/EatHand.luau:431-441`) and sipped again. Its ID still combines the entry and pour count (`studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:290-316`). `studio/services/ServerScriptService/DalbitFood/EatDrinkWorld.luau:74-80` passes it to `studio/player/TipsyTracker.server.luau:308-316`.

Using current values in `studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1209` and `studio/build/Kit.luau:13914-13939`, take one beer sip at 0 s, one full soju shot at 8 s and a second sip from the original beer at 16 s. The intended total is 2/3 + 1.5 + 2/3 = 2.833 shots. The actual last sip is quick again, giving 3.167. The server publishes TIPSY early. This is a source calculation. `studio/player/tests/tipsy.luau:166-187` covers consecutive sips.

Direction — keep first-sip factors for unfinished fills by diner, with a bounded lifecycle tied to fill identity. Moderate complexity because refill, disposal and character replacement must release state. Regress the interleaving and a refill of A which should qualify as a new drink.

### UI-17 | Low | Confirmed | Quality | The invalid-time test starts with no drink state to lose

`studio/player/tests/tipsy.luau:205-213` calls the case “bad events are ignored” and includes a NaN timestamp, but only uses a fresh sober state. It misses a real mutation in `studio/player/client/Tipsy.luau:182-201`. `Tipsy.drink` calls `Tipsy.settle(state, rules, event.at)` before checking that the time is finite. With a previously counted drink and a NaN timestamp, `now - clock < period` is false for every iteration. The entire balance is therefore cleared, the clock becomes nil and the malformed event is then reported as ignored. The tracker accepts numeric timestamps, reports the change and re-schedules from that empty state (`studio/player/TipsyTracker.server.luau:297-316`). The normal food producer uses `world.now()` (`studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:263-285`), so this is a defensive contract and test gap, with no observed player path to an invalid clock.

Direction — reject non-finite times before settlement. Low complexity. Seed a nonzero level, send NaN and positive infinity, and compare shots, clock, reported level, changed flag and next drop with an untouched state. Preserve legitimate decay on finite times.

### UI-18 | Low | Confirmed | Performance | The tipsy meter invalidates all 48 bar bindings on each frame of a slow drain

While active and visible, `studio/player/client/TipsyIndicator.client.luau:63-77` publishes the continuously changing `Tipsy.amount()` each Heartbeat. The only view consumer snaps that value to a count, then creates one visibility binding per segment (`studio/player/client/TipsyIndicatorView.luau:42-58`, `studio/player/client/TipsyIndicatorRules.luau:103-108`). There are 48 segments (`studio/build/Kit.luau:14079-14085`).

Fusion only skips equal **input** numbers (`studio/services/ReplicatedStorage/Packages/Fusion/State/Value.luau:67-76`). Each changed value walks the downstream graph and sorts the eager observers before re-evaluating dependencies (`studio/services/ReplicatedStorage/Packages/Fusion/Graph/change.luau:35-78`, `studio/services/ReplicatedStorage/Packages/Fusion/Graph/evaluate.luau:24-50`). Each Visible binding installs an eager observer (`studio/services/ReplicatedStorage/Packages/Fusion/Instances/applyInstanceProps.luau:88-95`, `studio/services/ReplicatedStorage/Packages/Fusion/Graph/Observer.luau:31`).

One ordinary shot drains over 90 s, from 6 segments to zero. At 60 Hz that means about 5,400 fan-outs, around 259,200 observer entries sorted across those frames. Those are derived traversal counts, **not** GUI writes or measured time. Equal intermediate counts can suppress property changes. Hidden meters disconnect.

Direction — publish the integer segment count from the controller. Low complexity, same sampling precision, one count calculation per tick. Compare graph updates and client CPU over one drain and assert identical visible bars across a sip, decay, photo hide and restore.

#### Coverage update

Later depth entries supersede earlier ones for the same path.

```
D studio/player/PhotoMode.server.luau
S studio/player/TipsyTracker.meta.json
D studio/player/TipsyTracker.server.luau
S studio/player/client/LineHud.client.luau
S studio/player/client/LineHudView.luau
S studio/player/client/MixLineHud.client.luau
D studio/player/client/PhotoCamera.client.luau
D studio/player/client/PhotoControls.luau
D studio/player/client/PhotoExtras.luau
S studio/player/client/PhotoExtrasRules.luau
D studio/player/client/PhotoHold.luau
S studio/player/client/PhotoNames.luau
S studio/player/client/PhotoRules.luau
D studio/player/client/PhotoSheet.luau
D studio/player/client/Tipsy.luau
D studio/player/client/TipsyClient.luau
D studio/player/client/TipsyFx.client.luau
S studio/player/client/TipsyFx.meta.json
D studio/player/client/TipsyFxRules.luau
D studio/player/client/TipsyIndicator.client.luau
S studio/player/client/TipsyIndicator.meta.json
D studio/player/client/TipsyIndicatorRules.luau
D studio/player/client/TipsyIndicatorView.luau
D studio/player/client/TipsyLook.luau
D studio/player/client/TipsyMuffleRules.luau
S studio/player/client/TipsyMuffleSound.luau
D studio/player/client/TipsyWalk.client.luau
S studio/player/client/TipsyWalk.meta.json
D studio/player/tests/tipsy.luau
S studio/player/tests/tipsy_fx.luau
S studio/player/tests/tipsy_indicator.luau
S studio/player/tests/tipsy_muffle.luau
S studio/player/tests/tipsy_muffle_chains.luau
S studio/player/tests/tipsy_muffle_sound.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Graph/Observer.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Graph/change.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Graph/evaluate.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Instances/applyInstanceProps.luau
S studio/services/ReplicatedStorage/Packages/Fusion/State/Computed.luau
D studio/services/ReplicatedStorage/Packages/Fusion/State/Value.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Utility/isSimilar.luau
```

- 06:03:08 UTC — Traced drink identity through EatHand, EatDrinks and TipsyTracker, checked state cleanup and examined Fusion graph invalidation. The direct tipsy_indicator (8), tipsy_muffle_chains (5) and tipsy_muffle_sound (6) cases passed. The muffle intentionally bypasses photo mode. A detached line ring drops its anchor, so restoring its Enabled flag alone does not prove a ghost marker. Checking the photo controls, HUD host and store handoff next. MOON panes, other DJ controls and icon tooling remain.

### UI-19 | Low | Confirmed | Quality | The photo pass tests and server still support an obsolete purchase path

The current design in `docs/ui-spec/88/social.js:304-310` takes a non-holder to the store. `studio/player/client/PhotoSheet.luau:54-75` offers PHOTO EXTRAS only with a store callback. `studio/player/client/PhotoCamera.client.luau:183-188,242` rechecks purchase policy, leaves the camera and calls `Tabs.openStore`. The pass remains available through that path.

Meanwhile `studio/Workspace.README.lua:6444-6451` describes dimmed chips and a direct request. `studio/player/PhotoMode.server.luau:28-37,59-62` still publishes a separate Robux price. The only calls I found to the former pricing and disabled-state helpers (`studio/player/client/PhotoExtrasRules.luau:63-68,77-84`) are tests, including the explicit “R$ 149” assertion (`studio/player/tests/photo_extras.luau:133-140,149-154`). These can pass if the actual shop handoff breaks. `studio/player/tests/photo_sheet.luau:18-39` omits the store callback, covering a policy-hidden non-holder and staff.

Direction — make the documented route and test exercise an eligible non-holder opening the PhotoExtras item, including policy loss before activation. Check for readers before retiring the separate price contract. Low complexity. Preserve a single store request owner and the existing purchase gate.

### UI-20 | Medium | Strong evidence | Reliability | A late Humanoid leaves DJ movement unlocked until the next character

The DJ must stay still while controls are up (`docs/prompts/61-monetization.md:1360-1363`). `studio/player/client/MixPanel.client.luau:124-127,751-755` creates one movement owner for the session and tells it when the panel opens. At character bind, `studio/player/client/MixPanelMoveHold.luau:85-107` only calls `FindFirstChildOfClass` once. If the Humanoid arrives after that read, `alive` stays false for this character, even if they open DECKS minutes later. Both the action sink and touch override depend on that flag (56–83). In contrast `studio/player/client/Sprint.client.luau:87-92` awaits the Humanoid and checks the character again. Each successful bind also appends a Died connection to a session scope, with no per-character release.

Source-sequence verification — deliver CharacterAdded with no Humanoid, attach a healthy one, then set the panel open. Neither movement bind runs. Actual arrival frequency is unverified. All 4 direct `studio/player/tests/mix_panel_move_hold.luau` tests pass for supplied booleans. They cannot exercise the capture of those booleans.

Direction — own a replaceable character subscription, watch for the Humanoid, and reject superseded callbacks. Moderate complexity. Regress both arrival orders, death while open, replacement and cleanup. Confirm the new character gets exactly one hold and the camera and panel input retain control.

### UI-21 | Medium | Strong evidence | Reliability | A redraw can strand an unanswered purchase past the eight-second timeout

`studio/services/ReplicatedStorage/DalbitShared/KitMoonPanel.luau:426-431` specifies an eight-second fallback until the **first** answer. In `studio/player/client/MoonPane.luau:338-371`, only the timer callback calls `MoonPaneRules.tick`. Every `schedule` increments `timerGen` before checking the next wake. The wake helper accepts only `t > now` (`studio/player/client/MoonPaneRules.luau:515-545`). The presenting and result hooks call schedule again, including for an unrelated result (MoonPane 405–414, 521–531).

Repro by call order — wait for an unanswered buy's deadline, then process a profile redraw or unrelated Result before the delayed callback runs. The new schedule invalidates the callback but finds no future wake. The expired action survives. Backing out retains this action and selecting another item shows the waiting page (`studio/player/client/MoonBrowser.luau:59-77,146-155`). A matching eventual result can rescue it. A dropped request leaves the purchase browser blocked. No frequency inferred. A genuine Pending answer intentionally removes the deadline and is separate.

Direction — settle elapsed deadlines before replacing a wake or schedule an immediate tick for overdue active requests. Moderate complexity. Exercise both orders at 8 s, including another item's Result and a real Pending answer. `studio/player/tests/moon_pane.luau:205-213,228-238` tests direct ticks, bypassing the scheduling race.

#### Coverage update

Later depth entries supersede earlier ones for the same path.

```
D studio/player/client/MixPanelMoveHold.luau
D studio/player/client/MixPanelMoveHoldRules.luau
D studio/player/client/MoonBrowser.luau
S studio/player/client/MoonCommerce.luau
D studio/player/client/MoonHudState.luau
S studio/player/client/MoonItemPaneRules.luau
S studio/player/client/MoonItemPaneView.luau
D studio/player/client/MoonPane.luau
D studio/player/client/MoonPaneRules.luau
D studio/player/client/MoonRequests.luau
S studio/player/client/MoonStoreRules.luau
S studio/player/client/MoonTabResults.luau
S studio/player/client/MoonTabs.luau
D studio/player/client/PhotoExtrasRules.luau
D studio/player/client/PhotoRules.luau
D studio/player/client/ProfileState.luau
D studio/player/client/PromptGateRules.luau
S studio/player/client/SeatPoseNames.luau
D studio/player/client/SeatPosePlayer.luau
D studio/player/client/SeatPoseRules.luau
D studio/player/client/SeatPoses.luau
S studio/player/tests/mix_panel_move_hold.luau
S studio/player/tests/moon_pane.luau
S studio/player/tests/photo.luau
S studio/player/tests/photo_extras.luau
S studio/player/tests/photo_matrix.luau
S studio/player/tests/photo_sheet.luau
S studio/player/tests/prompt_gate.luau
S studio/player/tests/seat_poses.luau
```

- 06:06:02 UTC — Traced photo → shop routing, camera replacement, jump and prompt holds, seated animation lifetime, DJ movement binding and MOON purchase deadlines. Direct photo_sheet, prompt_gate (5), seat_poses (14) and mix_panel_move_hold (4) passed. Considered a missing store section on policy change but MoonBrowser returns home first and MoonStoreRules always builds three groups. Next are delivery result matching, recipient selection, profile updates and preview churn. No Studio timings or live replication evidence.

### UI-22 | Medium | Confirmed | Bug | Two MOON packs replace the Robux price with a bonus and send formatting bytes to labels

Open MOON → STORE → PACKS with an eligible profile. The current board (`docs/ui-spec/88/social.js:203-207`) shows reference prices even before activation. `studio/services/ReplicatedStorage/DalbitShared/KitStore.luau:103-125` prices 1,650 and 6,250 MOON at 249 and 699 Robux. `studio/player/client/MoonStoreRules.luau:139-143,181-196` creates a bonus mark for each and a marked description for all packs. `studio/player/client/MoonCommerce.luau:99-105` uses `tile.mark or tile.chip` in the price column, replacing those two prices, then repeats the bonus in the description.

Both strings contain private formatting runs. `studio/player/client/AmountRules.luau:34-36,63-72` encodes words, sign and number separately. For +150 that is byte 1, “+150”, byte 2, “+”, byte 2, “150”, byte 3. `studio/player/client/MoonSheetView.luau:95-105` routes labels through `studio/player/client/HudType.luau:89-95,118-124` and `studio/player/client/HudText.luau:215-219,249-254` without decoding. The raw text includes duplicated figures even if control glyphs are invisible. The same line reaches pack details via `studio/player/client/MoonBrowser.luau:227-229`. Actual clipping unmeasured. No claim of a wrong charge.

Direction — retain the price column and use the shared amount renderer or decoded words for the pack description. Low complexity. Extend `studio/player/tests/moon_store.luau:516-527` past the decoded data model to the actual sheet cells, asserting prices, no encoded bytes in plain labels and one bonus per pack.

### UI-23 | High | Confirmed | Bug | SHOP offers MOON gifts that the persistent server always refuses

Gifting an ordinary MOON item to another diner is part of `docs/prompts/25-6c-progression-and-roles.md:30-32,80-81`. Open SHOP with sufficient MOON, choose an item with a MOON price, press GIFT, select an eligible non-owner and confirm. `studio/player/client/MoonShopRules.luau:104-125,337-344` makes these items giftable unconditionally. `studio/player/client/MoonItemPaneView.luau:186-195` enables the action with enough balance. `studio/player/client/MoonPaneRules.luau:297-302,330-332` asks for targets then sends Gift. The query can return candidates (`studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau:225-245`).

With a DataStore handle, `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:135,170-173,732-736` refuses every such request with NotReady. The production constructor `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:123-154` never supplies either flag required by `studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau:45-47`. I found no production initializer for them. `studio/services/ServerScriptService/DalbitProfile/tests/store.luau:89-91` explicitly adds both. Session-only play also bypasses the refusal. The player sees a generic failed action they can retry indefinitely. No debit at this guard. This is distinct from missing premium product IDs.

Direction — surface actual settlement availability in the shop and suppress the unavailable action until the account owner verifies the durable path. Do not bypass the guard. Moderate cross-system complexity. Regress the unmodified production constructor with a persistent-store double, including GiftTargets, action availability and the final recipient result. Compare session-only behavior.

#### Coverage update

Later depth entries supersede earlier ones for the same path.

```
D studio/player/client/AmountRules.luau
D studio/player/client/MoonCommerce.luau
D studio/player/client/MoonItemPaneView.luau
D studio/player/client/MoonSheet.luau
D studio/player/client/MoonShopRules.luau
S studio/player/client/MoonShopTab.luau
D studio/player/client/MoonStoreRules.luau
S studio/player/client/MoonStoreTab.luau
D studio/player/client/MoonTabResults.luau
S studio/player/tests/amount_scan.sh
S studio/player/tests/goals_client.luau
S studio/player/tests/moon_album.luau
S studio/player/tests/moon_directory.luau
S studio/player/tests/moon_review.luau
S studio/player/tests/moon_sheet.luau
S studio/player/tests/moon_shop.luau
S studio/player/tests/moon_shop_detail.luau
S studio/player/tests/moon_store.luau
S studio/player/tests/moon_tab_results.luau
```

- 06:09:18 UTC — Compared live sheet construction with the current HUD board and followed the purchase request/result wiring through Profile.server, ProfileRules, ProfileResultRuntime, Store and the settlement gate. Production gift availability differs from the test setup. A hypothetical retry losing its result inside the disabled settlement path is excluded as a current player issue. Direct moon_album (13), moon_directory, moon_sheet, moon_shop_detail, moon_tab_results and goals_client (8) passed. Next are active preview lifetime, profile-adjacent adapters and UI utilities.

### UI-24 | Medium | Confirmed | Bug | A collected portrait beside a locked slot overflows its album row

Use the existing fixture in `studio/player/tests/moon_directory.luau:94-109`, a locked first slot and a collected second. The direct test passes, checking the button payload and activation only. `studio/player/client/MoonDirectory.luau:101-123` emits a plain tile for a lock, a card for a collection. Both row height and the narrow-screen split check only `row.cells[1].card` (`studio/player/client/MoonSheet.luau:76-99,200-212`). Neither card branch runs for this fixture.

At the house's target 44, gap 8 and radius 12 (`studio/build/Kit.luau:448-451,495,736-746`, `studio/player/client/HudLook.luau:212-214`), the row gets 44 px instead of the standard card's 100 px. `studio/player/client/MoonSheetView.luau:63-81` passes the short box to `Card.shop`. Its centered preview is 68 px tall (`studio/player/client/HudCard.luau:178-191,217-225`), 12 px above and below the row, crossing an 8 px gap by 4 px. Compact mode likewise gets 44 px instead of 76 px and can retain two columns even below the card width threshold. This proves inconsistent geometry independently of the final rendered glyphs.

Direction — classify card rows by any card or by the explicit album row type. Low complexity. Regress both orders, narrow splitting, lock privacy and preview containment in adjacent rows.

### UI-25 | Low | Confirmed | Bug | Any second finger can turn or end a shop preview drag

`studio/player/client/MoonPreview.luau:35-37` describes dragging across the pane. In the active detail path `studio/player/client/MoonBrowser.luau:410-424`, the mount uses the Pane role, including on phones. `MoonPreview.watch` saves only the mounted preview in `state.drag` (814–820). Its global handlers then accept movement and release from **any** touch (827–846). Visibility and destruction cleanup at 750–761 and 778–785 cannot distinguish fingers within a visible pane.

Reproduce by keeping finger A down on the preview, moving finger B across the thumbstick or sheet, then releasing B. B's horizontal deltas change the angle and its release clears the drag. Continuing A alone no longer turns the model. This follows from event identity, with no need to assume missed events. The camera controller already compares touch objects (`studio/player/client/PhotoCamera.client.luau:500-521`).

Direction — track the initiating touch until its own end or cancellation, retaining the separate mouse movement path. Low complexity. Check two interleaved touches, mouse release, focus loss, hiding the detail and reopening it.

### UI-26 | Low | Confirmed | Performance | EVENTS recreates the visible fact list twice per second to update a clock

`studio/services/ReplicatedStorage/DalbitShared/KitEvents.luau:44-58` sets three schedule rows and a 0.5 s refresh. While EVENTS is shown `studio/player/client/MoonEventsTab.luau:131-156` calls the browser invalidator on every tick. `studio/player/client/MoonBrowser.luau:378-380,447` sets a fresh page. `studio/player/client/MoonContentRules.luau:89-123` and `studio/player/client/MoonDirectory.luau:82-90` rebuild three headings, three scheduled nights when available, and four server facts before optional event details, each row using two cells.

`studio/player/client/MoonSheetView.luau:151-162,197-224,259-269` creates a fresh live-cell table for each page and cleans the previous scopes. Fusion replaces the inner scope even when the derived value compares equal (`studio/services/ReplicatedStorage/Packages/Fusion/State/Computed.luau:113-123`). With ten visible rows, that is 40 cell mounts per second plus their cleanups, even if the displayed minute did not change. Work scales with the visible rows plus overscan. Hidden tabs stop the timer. Counts are derived, frame time unmeasured.

Direction — keep the rows mounted and update the clock and weather labels in place until structure changes. Compare mount, cleanup, allocation and client frame traces on a stationary tab for 30 seconds. Check the half-second freshness bound, scroll position and live venue changes. Moderate complexity from preserving stable row identity.

#### Coverage update

Later depth entries supersede earlier ones for the same path.

```
S studio/player/client/EventsRules.luau
S studio/player/client/GlassDaylight.luau
S studio/player/client/GoalsInvite.luau
S studio/player/client/GoalsPillRules.luau
D studio/player/client/GoalsRowText.luau
D studio/player/client/GoalsSheet.luau
D studio/player/client/GoalsStore.luau
D studio/player/client/HudCard.luau
D studio/player/client/HudCardRules.luau
S studio/player/client/MoonAlbumFace.luau
S studio/player/client/MoonAlbumPane.luau
S studio/player/client/MoonAlbumParts.luau
D studio/player/client/MoonAlbumTab.luau
S studio/player/client/MoonCard.luau
D studio/player/client/MoonContentRules.luau
D studio/player/client/MoonDirectory.luau
D studio/player/client/MoonEventsTab.luau
S studio/player/client/MoonFactTab.luau
S studio/player/client/MoonFade.luau
S studio/player/client/MoonGlass.luau
D studio/player/client/MoonGoalsGrid.luau
D studio/player/client/MoonGoalsTab.luau
S studio/player/client/MoonHeadings.luau
S studio/player/client/MoonHomeTile.luau
D studio/player/client/MoonInput.luau
S studio/player/client/MoonItemPane.luau
S studio/player/client/MoonLayout.luau
S studio/player/client/MoonLook.luau
S studio/player/client/MoonOwnedTab.luau
S studio/player/client/MoonPaneChrome.luau
S studio/player/client/MoonPaneCompact.luau
S studio/player/client/MoonPaneExtras.luau
S studio/player/client/MoonParts.luau
D studio/player/client/MoonPreview.luau
S studio/player/client/MoonPreviewRules.luau
S studio/player/client/MoonRing.luau
S studio/player/client/MoonScroll.luau
S studio/player/client/MoonScrollRules.luau
S studio/player/client/MoonScroller.luau
S studio/player/client/MoonStatsTab.luau
S studio/player/client/MoonTabFit.luau
S studio/player/client/MoonType.luau
S studio/player/client/MoonVenueEvents.luau
S studio/player/client/MoonWallet.luau
S studio/player/tests/amount.luau
S studio/player/tests/events.luau
S studio/player/tests/goals_pill_clear.luau
S studio/player/tests/moon_content.luau
D studio/player/tests/moon_directory.luau
S studio/player/tests/moon_item_pane.luau
S studio/player/tests/moon_layout.luau
S studio/player/tests/moon_pane_compact.luau
S studio/player/tests/moon_parts.luau
S studio/player/tests/moon_preview.luau
S studio/player/tests/moon_scroll_rules.luau
S studio/player/tests/moon_tab_fit.luau
D studio/services/ReplicatedStorage/Packages/Fusion/State/Computed.luau
```

- 06:12:11 UTC — Worked through MOON preview and album geometry, current EVENTS redraws and their Fusion cleanup, and goals state. The selected goal is protected by the nil/empty-sections return and offer snapshot identity. LivingCard registers its active child and template subscriptions on handle-owned scopes. No independent leak established there. Remaining gaps include DJ wave/control adapters, display helper and test samples, other Fusion internals, and HUD icons.

### UI-27 | Medium | Strong evidence | Reliability | Returning to the same venue can strand DJ controls on the first streamed console

The server creates ordinary parts in a Workspace folder, each prompt initially reading JoinLine (`studio/services/ServerScriptService/DalbitMix/MixVenue.luau:424-442`, `studio/services/ServerScriptService/DalbitMix/MixLinePrompt.luau:18-37`). Streaming is enabled according to `studio/Workspace.README.lua:5333`. The client’s own lifecycle contract anticipates replacement Instances on stream-in (`studio/player/client/InstanceGone.luau:6-9`).

Visit a booth, leave streaming range without entering another venue, then return once the prompt part has been replaced. `studio/services/ReplicatedStorage/DalbitMix/MixBind.luau:24-28` falls back to `seen.bound`, so `studio/player/client/MixBound.luau:85-105` takes “if choice == now then return”. Both `studio/player/client/MixLineHud.client.luau:201-229` and `studio/player/client/MixPanelReopenPrompt.luau:80-97` use `studio/player/client/LineWhenChild.luau:9-23`, which returns immediately or calls “waiting:Disconnect()” upon the first match. Destroying can drop the local reopen prompt, never arm another wait. A replacement remains at JOIN even after joining and lacks local press handling. A holder closing their panel can lose OPEN DECKS, contrary to `studio/services/ReplicatedStorage/DalbitMix/MixPanelReopen.luau:10-15`.

Static replacement trace only. Test remove/re-add of both part names and the folder while holding the same venue, then take, close, reopen and request leave. Expect the current word, one action per press and no stale listeners. Use a scoped recurring watcher for these streamed descendants. Moderate complexity across both clients, preserve the once-only contract for stable remote callers and guard against duplicate bindings.

#### Coverage update

Later depth entries supersede earlier ones for the same path.

```
S studio/player/client/DjLine.client.luau
S studio/player/client/DjLinePages.luau
S studio/player/client/DjLinePanelView.luau
S studio/player/client/DjLineScreen.luau
D studio/player/client/LineGlint.luau
S studio/player/client/LineHudLook.luau
S studio/player/client/LineRim.luau
D studio/player/client/LineWhenChild.luau
S studio/player/client/MixDanger.luau
S studio/player/client/MixDeckFade.luau
S studio/player/client/MixKeyRow.luau
S studio/player/client/MixLeaveAsk.luau
S studio/player/client/MixLeaveConfirmView.luau
S studio/player/client/MixLineCardView.luau
D studio/player/client/MixLineHud.client.luau
D studio/player/client/MixLineHudView.luau
S studio/player/client/MixListHeaderRules.luau
S studio/player/client/MixOnAir.luau
S studio/player/client/MixPanelFocus.luau
S studio/player/client/MixPanelLists.luau
S studio/player/client/MixPanelMake.luau
S studio/player/client/MixPanelPads.luau
S studio/player/client/MixPanelPage.luau
D studio/player/client/MixPanelReopenPrompt.luau
S studio/player/client/MixPanelStack.luau
S studio/player/client/MixPanelText.luau
D studio/player/client/MixPendRules.luau
D studio/player/client/MixReopenState.luau
D studio/player/client/MixWave.luau
S studio/player/client/MixWaveArrow.luau
D studio/player/client/MixWaveLabels.luau
D studio/player/client/MixWaveLane.luau
S studio/player/client/MixWaveMarks.luau
S studio/player/client/MixWavePhase.luau
S studio/player/tests/line_rim.luau
S studio/player/tests/mix_leave_ask.luau
S studio/player/tests/mix_list_header.luau
S studio/player/tests/mix_pend.luau
S studio/player/tests/mix_reopen_state.luau
```

- 06:15:01 UTC — Reconstructed MixBound’s venue and prompt life cycle across MixLineHud, MixPanelReopenPrompt and server MixVenue, confirming one-shot waits despite retained venue (UI-27). Checked MixWave’s visible gating, pooled segment growth and per-frame labels. Hidden playback disconnects and bins advance incrementally, so dropped the full-redraw lead. mix_leave_ask, mix_list_header, mix_pend, mix_reopen_state and line_rim direct tests passed. Rechecked UI-15 correction against tracked filename. Next examining DJ answers, common HUD controls, remaining manifests, generator and Fusion.

### UI-28 | Medium | Confirmed | Reliability | Someone else joining can acknowledge the local DJ LINE request

The DJ LINE disc treats all observed changes as a response. `studio/player/client/DjLine.client.luau:312-335` feeds “Kind.Answer” even for `MixLineNames.PanelHall`. Its NextMore and NextName reflect the shared queue (`studio/services/ReplicatedStorage/DalbitMix/MixLinePanel.luau:205-218`, `studio/services/ServerScriptService/DalbitMix/MixLinePublish.luau:84-95`). `studio/services/ReplicatedStorage/DalbitMix/MixLineDiscFlow.luau:120-141` resets “s.press, s.pressed = MixLinePress.new(), nil”, bypassing the busy guard. The wait and refusal are both keyed on that verb (`studio/services/ReplicatedStorage/DalbitMix/MixLinePress.luau:44-68`).

Trace an eligible player pressing JOIN with latency. Before their own request is acknowledged, another player changes the queue count. The local state still offers JOIN (`studio/services/ReplicatedStorage/DalbitMix/MixLinePanel.luau:439-448`), permits a second send, and will never show the two-second refusal if the first request was dropped. The 0.3 s waiting cue and 2 s answer budget come from `studio/services/ReplicatedStorage/DalbitMix/MixLineConfig.luau:40-41`. Scope is missing feedback and duplicate requests, without implying duplicate server admission.

Distinguish redraw from a response tied to the local action. Moderate complexity because each verb has different completion attributes. Exercise a peer join at +0.1 s, a retry at +0.2 s and silence past +2 s, then verify a genuine local answer still clears pending immediately. Preserve resets on venue change.

### UI-29 | Low | Confirmed | Performance | Every departing Building descendant searches all hall fixture arrays

`studio/player/client/HallPulse.client.luau:388-397,445-459,544-549` gates the frame loop but installs the fixture tracker for the whole client session. In `studio/player/client/HallPulseFixtures.luau:54-70,85-111,187-206`, add filters by class and name while “building.DescendantRemoving” always invokes three removeLight scans and one removeStrip scan. Even a non-fixture leaving a different room searches every resident light and strip. This is event-driven, including streaming bursts while the player is outside the hall.

Cost is N × F equality checks for N unrelated removals with F fixture records. At full residency the design gives 27 (6 cans + 2 wash + 16 strips + 3 panels, `docs/detail-notes/61/hall-lights.md:178`, grid and strip counts cross-checked in `studio/services/ReplicatedStorage/DalbitShared/KitHallLights.luau:28-34`, `studio/build/Plan.luau:84`, `studio/build/tests/hall_gear.luau:312-315`). A hypothetical 1,000 such removals costs 27,000 comparisons. No live frequency or latency measured.

Restrict scans to tracked objects via a membership table. Low complexity and one extra entry per fixture, retain the dense arrays for frame writes. Compare removal counts, array probes and client script time across an identical stream-out/re-entry, verifying no stale or duplicate strips and all restored levels after exit.

### UI-30 | Low | Confirmed | Quality | The HUD generator’s short-command check can consume the next SVG command

The parser test `tools/rs/hudicons/src/path.rs:234-238` requires a short command to fail. In `tokenize` at 56–100, both “pats.token.find_at(d, pos)” and “pats.number.find_at(d, pos)” search forward, skipping unexpected content. Only an arc flag has an anchored pattern (11–17). Source trace for a typo in ICONS, `M1 1 L2 H3` — after reading 2 the required second L argument skips H and reads 3. Parsing succeeds with `L2 3`, an invented diagonal. A dangling command after a complete segment also escapes argument validation.

`tools/rs/hudicons/src/shapes.rs:55-63,116-132` emits this valid-looking segment, which satisfies the nonempty glyph check in `tools/rs/hudicons/tests/generate.rs:24-32`. After regeneration `tools/rs/hudicons/src/main.rs:92-106` compares the same interpretation. An icon author can ship a mistranslation without any error pointing at the malformed command. This is a future editing hazard, no such typo identified in the committed shapes. Static verification and 8/8 current Luau glyph checks, Rust tests not run.

Require tokens to begin after allowed separators, with all arguments present before another command or EOF. Low complexity. Add the short-middle and dangling-command cases alongside the existing compact arc, sign and fractional repeat cases to preserve byte parity on valid input.

#### Coverage update

Later depth entries supersede earlier ones for the same path.

```
S studio/player/BodyGroups.meta.json
S studio/player/Emotes.meta.json
S studio/player/Events.meta.json
D studio/player/Events.server.luau
S studio/player/Moon.meta.json
D studio/player/Moon.server.luau
S studio/player/PhotoMode.meta.json
S studio/player/Settings.meta.json
S studio/player/Sprint.meta.json
S studio/player/Updraft.meta.json
S studio/player/client/Amount.luau
D studio/player/client/BarHud.client.luau
S studio/player/client/BarHud.meta.json
S studio/player/client/ButtonRoles.luau
S studio/player/client/DanceClient.luau
S studio/player/client/DecksHud.meta.json
D studio/player/client/DjLine.client.luau
S studio/player/client/DjLine.meta.json
S studio/player/client/EdgeBox.luau
S studio/player/client/EdgeDiscRules.luau
S studio/player/client/EdgeIcons.luau
S studio/player/client/EmoteNames.luau
S studio/player/client/EmotePages.luau
S studio/player/client/EmoteSheet.luau
S studio/player/client/GoalsHud.meta.json
S studio/player/client/HallPulse.client.luau
S studio/player/client/HallPulse.meta.json
D studio/player/client/HallPulseFixtures.luau
D studio/player/client/HostHud.client.luau
S studio/player/client/HostHud.meta.json
S studio/player/client/HousePrompts.meta.json
S studio/player/client/HudActionStack.luau
S studio/player/client/HudActionStackRules.luau
S studio/player/client/HudAmount.luau
S studio/player/client/HudAmountRules.luau
S studio/player/client/HudButton.luau
S studio/player/client/HudChips.luau
D studio/player/client/HudControlRules.luau
D studio/player/client/HudEdgePanel.luau
S studio/player/client/HudEndCap.luau
S studio/player/client/HudIcons.luau
S studio/player/client/HudLines.luau
S studio/player/client/HudList.luau
S studio/player/client/HudListRules.luau
S studio/player/client/HudNames.luau
S studio/player/client/HudNotice.luau
S studio/player/client/HudNoticeRules.luau
S studio/player/client/HudOverlapRules.luau
S studio/player/client/HudPane.luau
S studio/player/client/HudPaneHeader.luau
S studio/player/client/HudPaneHeaderRules.luau
S studio/player/client/HudPaneRules.luau
S studio/player/client/HudPriceBlock.luau
S studio/player/client/HudPriceBlockRules.luau
S studio/player/client/HudPrompt.luau
S studio/player/client/HudProps.luau
S studio/player/client/HudPulse.luau
D studio/player/client/HudToggle.luau
D studio/player/client/HudTrack.luau
D studio/player/client/HudTrackRules.luau
S studio/player/client/HudTracks.luau
S studio/player/client/HudTypes.luau
S studio/player/client/HudViewportRules.luau
S studio/player/client/LeftStackRules.luau
S studio/player/client/LineHud.meta.json
S studio/player/client/MixAudio.meta.json
S studio/player/client/MixLineHud.meta.json
S studio/player/client/MixPanel.meta.json
D studio/player/client/MixPanelKnobAim.luau
S studio/player/client/Mixer.meta.json
S studio/player/client/MoonHud.meta.json
S studio/player/client/PhotoCamera.meta.json
S studio/player/client/Settings.meta.json
S studio/player/client/Sprint.meta.json
S studio/player/client/SprintNames.luau
S studio/player/client/Updraft.meta.json
S studio/player/client/Wheel.luau
S studio/player/tests/edge.luau
S studio/player/tests/edge_box.luau
S studio/player/tests/edge_disc.luau
S studio/player/tests/glass_daylight.luau
S studio/player/tests/hud_action_stack.luau
S studio/player/tests/hud_amount.luau
S studio/player/tests/hud_button.luau
S studio/player/tests/hud_card.luau
S studio/player/tests/hud_controls.luau
S studio/player/tests/hud_font_metrics.luau
S studio/player/tests/hud_icons.luau
S studio/player/tests/hud_icons.sh
S studio/player/tests/hud_layout.luau
S studio/player/tests/hud_list.luau
S studio/player/tests/hud_notice.luau
S studio/player/tests/hud_overlap.luau
S studio/player/tests/hud_pane.luau
S studio/player/tests/hud_pane_header.luau
S studio/player/tests/hud_price_block.luau
S studio/player/tests/hud_rail_layout.luau
S studio/player/tests/hud_roles.luau
S studio/player/tests/hud_slot_pill.luau
S studio/player/tests/hud_track.luau
S studio/player/tests/hud_type.luau
S studio/player/tests/hud_viewport.luau
S studio/player/tests/left_stack.luau
S studio/player/tests/mix_console.luau
S studio/player/tests/moon.luau
S studio/player/tests/screen_matrix.luau
S studio/player/tests/settings_view.luau
S studio/player/tests/text_width.luau
S studio/player/tests/tipsy.sh
S studio/player/tests/updraft.sh
S studio/player/tests/wheel.luau
S studio/player/tests/work.luau
S studio/player/tests/work_hold_press.luau
S studio/player/tests/work_pills_clear.luau
S studio/player/tests/work_sheet.luau
S studio/player/tests/work_tools.luau
S tools/rs/hudicons/Cargo.toml
D tools/rs/hudicons/src/lib.rs
D tools/rs/hudicons/src/main.rs
D tools/rs/hudicons/src/path.rs
D tools/rs/hudicons/src/shapes.rs
D tools/rs/hudicons/src/spec.rs
D tools/rs/hudicons/tests/generate.rs
```

- 06:17:59 UTC — Tracked the DJ disc’s shared queue updates, HallPulseFixtures’ stream-removal cost and HudTrack pagination. Touch-pad movement does cancel long press and HudLook caches both style tables, so rejected two leads. Checked all 30 assigned metadata files, sampled remaining UI test bodies or runner contracts and inspected the short SVG-command parser. Passed edge_box, hud_controls, hud_layout, hud_notice, hud_overlap, hud_pane_header, hud_track, hud_viewport, work_hold_press, work_tools and hud_icons directly. Remaining gaps are Rust geometry and expression parsing, generated shape consumption, Fusion internals and evidence cross-checks.

### UI-31 | Low | Confirmed | Bug | A reversing cubic can lose most of its length in generated HUD artwork

`tools/rs/hudicons/src/lib.rs:10-11` and `tools/rs/hudicons/src/geometry.rs:9-14` promise a 0.1-grid-unit flattening tolerance. For a valid 24-unit icon path `M1 12 C21 12 21 12 5 12`, `tools/rs/hudicons/src/path.rs:178-186` passes both control points to flatten_cubic. At `tools/rs/hudicons/src/geometry.rs:122-143` “far * CONTROL_BOUND <= FLATNESS” accepts the single segment from x=1 to x=5 because both perpendicular distances to the infinite line are zero. Neither test checks whether a control projects beyond the endpoint.

At t=0.5 the actual cubic reaches x=(1+3×21+3×21+5)/8=16.5, already 11.5 grid units beyond the displayed segment. This calculation and the termination branch give a reproducible counterexample without compiling the crate. The renderer draws only those emitted segments (`studio/player/client/HudIcons.luau:130-137`). Exposure is future artwork using this valid command, no current glyph claimed affected.

Bound deviation from the finite chord when deciding to stop subdividing. Low to moderate complexity, with potential extra segments for reversals. Verify the maximum point-to-polyline distance for this input, a nearly collinear variant and a monotone control, plus regeneration parity. Current geometry coverage checks a quarter-circle arc at 250–269.

### UI-32 | Low | Confirmed | Performance | A DJ LINE attribute burst solves the whole HUD once per field

`studio/player/client/DjLine.client.luau:312-335` subscribes separately to 38 fields (17 Mine + 8 PanelMine + 8 Strip + 5 PanelHall, `studio/services/ReplicatedStorage/DalbitMix/MixLineNames.luau:143-189`). Each callback runs feed → “refresh()” synchronously (265–273). With the disc panel open, draw rebuilds rows and calls view.show (173–223). `studio/player/client/WorkSurface.luau:331-346` calls “HudHost.flush()”. Each non-reentrant call clones the registry, measures every client, repacks the rail and applies boxes across the HUD (`studio/player/client/HudHost.luau:31-113`, `studio/player/client/HudRailLayout.luau:73-118`). The normal deferred schedule at DjLine:237–246 does not batch those signals.

At call-up, changing State, Action and CalledEndsAt together produces three refreshes and, while open, three whole-HUD solves for one state transition (`studio/services/ReplicatedStorage/DalbitMix/MixLineView.luau:146-175`, `studio/services/ServerScriptService/DalbitMix/MixLinePublish.luau:49-56`). This scales per changed field × live claim count plus packing work. Counts follow the callbacks, with no live timing or assertion that all 38 change at once.

Batch redraws for replicated state separately from synchronous input and response bookkeeping. Low to moderate complexity. Count feed, solve and full-frame script time during an open-panel call-up and a vote burst. Target one solve per batch while preserving immediate input focus and genuine answer timing (UI-28).

### UI-33 | Low | Confirmed | Performance | Resting Fusion tweens still allocate per rendered frame

`studio/player/client/TipsyIndicator.client.luau:26-31,60-78,142-154` gates its own sampler but creates a fade tween for the whole session, including sober and hidden states. A visible carry bar also creates one per slot (`studio/services/ReplicatedStorage/DalbitFood/CarryBar.luau:212-226`). In pinned Fusion, `studio/services/ReplicatedStorage/Packages/Fusion/Animation/Tween.luau:61-65,158-168` creates an ExternalTime and pauses its stopwatch on completion. `studio/services/ReplicatedStorage/Packages/Fusion/Animation/ExternalTime.luau:47-57,61-79` retains that timer until scope cleanup and calls “change(timer)” on every update. `studio/services/ReplicatedStorage/Packages/Fusion/RobloxExternal.luau:65-79` binds updates to RenderStep. Even without downstream dependencies, a timer reports change unconditionally, so `studio/services/ReplicatedStorage/Packages/Fusion/Graph/change.luau:30-61,73-77` constructs four work tables and sorts the empty eager list.

At 60 fps the one idle indicator accounts for 60 traversals and 240 table constructions per second, plus the same per mounted slot. Static counts, no measured frame cost. This differs from UI-18’s active amount signal.

Keep the vendor pin intact (`studio/services/ReplicatedStorage/Packages/Fusion/VERSION.txt:1-3`). Limit the lifetime of idle animation state in consumers or evaluate a supported version that unregisters dormant timers. Moderate complexity. Profile idle allocation and script time with zero, one and several carried tools, then check interrupted fades, hover and Reduce Motion. Avoid lifecycle churn that costs more than the idle calls.

#### Coverage update

Later depth entries supersede earlier ones for the same path.

```
D studio/player/client/EdgeDisc.luau
S studio/player/client/HudIconShapes.luau
D studio/player/client/HudIcons.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Animation/ExternalTime.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Animation/Stopwatch.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Animation/Tween.luau
S studio/services/ReplicatedStorage/Packages/Fusion/External.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Graph/depend.luau
S studio/services/ReplicatedStorage/Packages/Fusion/LICENSE.txt
S studio/services/ReplicatedStorage/Packages/Fusion/Memory/checkLifetime.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Memory/doCleanup.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Memory/innerScope.luau
D studio/services/ReplicatedStorage/Packages/Fusion/RobloxExternal.luau
S studio/services/ReplicatedStorage/Packages/Fusion/State/updateAll.luau
S studio/services/ReplicatedStorage/Packages/Fusion/VERSION.txt
D studio/services/ReplicatedStorage/Packages/Fusion/init.luau
D tools/rs/hudicons/src/geometry.rs
S tools/rs/hudicons/src/luau.rs
S tools/rs/hudicons/src/pyexpr.rs
S tools/rs/hudicons/src/svg.rs
S tools/rs/hudicons/tests/wrapper_test.rs
```

- 06:20:38 UTC — Verified the generated Luau Name table matches all 44 ICONS keys in order and examined the generator, cubic flatness and glyph rendering. Traced shared HudHost flush fan-out and Fusion timing through TipsyIndicator and the carry bar. Ruled out per-frame glyph tint churn in EdgeDisc.level because repeated level updates take paintLevel. Remaining work covers Fusion property and memory handling, lower-use APIs and citation checks.

### UI-34 | Low | Confirmed | Quality | Fusion cannot warn about a binding two scopes below its owner

The pinned lifetime diagnostic says it searches recursively (`studio/services/ReplicatedStorage/Packages/Fusion/Memory/whichLivesLonger.luau:15-48`). It marks “closedSet[scope] = true” at 29 and tests “closedSet[scope] == nil” at 37 in that same iteration. The child enqueue branch cannot run. The time-critical escape at 57 is separate and normally false (`studio/services/ReplicatedStorage/Packages/Fusion/External.luau:22,53-55`).

Trace an outer scope A containing B containing C through `studio/services/ReplicatedStorage/Packages/Fusion/Memory/innerScope.luau:15-31`. Bind a property of an A-owned frame to a C-owned Value. Any direct comparison between A and C returns “unsure” even though C can be cleaned before the frame. `studio/services/ReplicatedStorage/Packages/Fusion/Instances/applyInstanceProps.luau:80-90` calls the check, but `studio/services/ReplicatedStorage/Packages/Fusion/Memory/checkLifetime.luau:120-131` only warns on “definitely-a”. The missing diagnostic lets an invalid binding outlive its source unnoticed. No direct application call to innerScope found in the production search, so this is an exposed dependency diagnostic defect, with no current player failure asserted.

Retain the vendor pin and account for this gap when reviewing nested ownership or validating an upstream replacement (`studio/services/ReplicatedStorage/Packages/Fusion/VERSION.txt:1-3`). Low verification complexity, dependency upgrade risk. Verify direct, three-level and unrelated scopes produce the intended warnings without cycles.

### UI-35 | Low | Confirmed | Bug | Fusion applies its two sRGB transfer functions in reverse during HUD colour tweens

`studio/services/ReplicatedStorage/Packages/Fusion/Colour/sRGB.luau:18-53` routes “sRGB.toLinear” to the 1/2.4 power and “sRGB.fromLinear” to the 2.4 power. Compare the project’s linear-light conversion in `studio/club/tests/dancehud.luau:37-45`. A channel at 0.5 enters the linear calculation as 0.735357 instead of 0.214041. `studio/services/ReplicatedStorage/Packages/Fusion/Colour/Oklab.luau:18-37,42-67` and `studio/services/ReplicatedStorage/Packages/Fusion/Animation/lerpType.luau:32-39` use the pair to interpolate Color3. A plain round-trip check will tend to conceal this because the mistakes cancel at the endpoints.

An active path is the carried-tool slot going from rest to pressed, `studio/services/ReplicatedStorage/DalbitFood/CarryBar.luau:212-227` with `studio/build/Kit.luau:118,752-765`. I evaluated the two LMS transforms, cube roots and inverse at blend ratio 0.5 from RGB (17,19,22) to (174,187,201). Correct transfer gives about (89,96,104). The shipped formulas give about (58,64,71). This is offline arithmetic on the blend factor, independent of the easing-to-time mapping. Impact is darker intermediate feedback during the short transition, no claim of a rendered capture.

Verify a supported package correction or use a consumer interpolation with the intended transfer. Moderate integration risk due to the unedited pin and other colour consumers. Compare midpoints as well as endpoints against those fixtures.

#### Coverage update

Includes mechanically screened paths. Later depth entries supersede earlier ones for the same path.

```
D studio/player/client/HudType.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Animation/Spring.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Animation/getTweenDuration.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Animation/getTweenRatio.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Animation/lerpType.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Animation/packType.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Animation/springCoefficients.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Animation/unpackType.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Colour/Oklab.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Colour/sRGB.luau
D studio/services/ReplicatedStorage/Packages/Fusion/External.luau
S studio/services/ReplicatedStorage/Packages/Fusion/ExternalDebug.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Graph/Observer.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Graph/castToGraph.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Instances/Attribute.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Instances/AttributeChange.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Instances/AttributeOut.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Instances/Child.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Instances/Children.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Instances/Hydrate.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Instances/New.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Instances/OnChange.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Instances/OnEvent.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Instances/Out.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Instances/applyInstanceProps.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Instances/defaultProps.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Logging/formatError.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Logging/messages.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Logging/parseError.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Memory/checkLifetime.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Memory/deriveScope.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Memory/deriveScopeImpl.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Memory/legacyCleanup.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Memory/needsDestruction.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Memory/poisonScope.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Memory/scopePool.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Memory/scoped.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Memory/whichLivesLonger.luau
S studio/services/ReplicatedStorage/Packages/Fusion/State/For/Disassembly.luau
S studio/services/ReplicatedStorage/Packages/Fusion/State/For/ForTypes.luau
S studio/services/ReplicatedStorage/Packages/Fusion/State/For/init.luau
S studio/services/ReplicatedStorage/Packages/Fusion/State/ForKeys.luau
S studio/services/ReplicatedStorage/Packages/Fusion/State/ForPairs.luau
S studio/services/ReplicatedStorage/Packages/Fusion/State/ForValues.luau
D studio/services/ReplicatedStorage/Packages/Fusion/State/castToState.luau
D studio/services/ReplicatedStorage/Packages/Fusion/State/peek.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Types.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Utility/Contextual.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Utility/Safe.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Utility/merge.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Utility/nameOf.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Utility/never.luau
S studio/services/ReplicatedStorage/Packages/Fusion/Utility/nicknames.luau
D studio/services/ReplicatedStorage/Packages/Fusion/Utility/xtypeof.luau
```

#### Evidence cross-checks

UI-03 also runs through `studio/player/client/MoonStatus.luau:49-53` (Heading when full), `studio/player/client/HudTypeRules.luau:68-76` (Heading takes Name), `studio/player/client/HudSlotPill.luau:69-80` and `studio/player/client/HudSlotPillRules.luau:146-152` (SectionGap on each side for a word-only toast). UI-23 is consistent with `docs/DECISIONS.md:2411` retaining ordinary MOON cosmetic gifts. Search across production Luau found no initializer for settlement or settlementLimit. All 181 distinct explicit source citation paths extracted before this note were checked against file lengths. The only obsolete path was UI-15’s initial filename, corrected above.

- 06:23:14 UTC — Sampled the remaining Fusion utility, collection, animation, diagnostics and lifetime bodies. Confirmed the two directions of sRGB conversion are swapped and checked the blend arithmetic with Kit values. Both high-priority findings were retraced through the current view and configuration layers. Coverage now has 482 entries at D or S depth, including component-specific contract and lifecycle samples. Remaining work includes a final independent failure-path pass and a mechanical audit of the saved report.

#### Additional source excerpts

These short excerpts disambiguate branches cited above.

| Finding | Source | Expression |
| --- | --- | --- |
| UI-07 | `studio/player/client/MixEngine.luau:695-697` | `task.wait(MixConfig.Listener.CheckSeconds)` then `apply()` |
| UI-12 | `studio/player/EmoteLimits.luau:91,106-111` | `rec.at, rec.held = now, nil` on both paths |
| UI-13 | `studio/player/Emotes.server.luau:384,690` | `session:report(player, apply.key, apply.pair)`, then the heartbeat considers `session:paired(pairedNow)` |
| UI-14 | `studio/player/Updraft.server.luau:250-251` | `local live = built(U[e.owner])` inside `for _, e in edges do` |
| UI-18 | `studio/player/client/TipsyIndicatorView.luau:42-55` | `return Rules.lit(use(input.amount), input.segments)` and `return i <= use(count)` |
| UI-19 | `studio/player/client/PhotoCamera.client.luau:183-188` | `Tabs.openStore(Kit.PhotoMode.PassKey)` |
| UI-20 | `studio/player/client/MixPanelMoveHold.luau:85-93` | `character:FindFirstChildOfClass(PlayerNames.Roblox.Humanoid)` |
| UI-21 | `studio/player/client/MoonPane.luau:358-364` | `timerGen += 1` precedes `local at = MoonPaneRules.wake(m, now)` |
| UI-23 | `studio/player/client/MoonShopRules.luau:117`, `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:733-735` | `gift = true` versus `if store ~= nil and not ProfileRules.settlementEnabled(R) then` |
| UI-24 | `studio/player/client/MoonSheet.luau:82,203` | `row.cells[1].card ~= nil` |
| UI-25 | `studio/player/client/MoonPreview.luau:818,834,842-843` | `state.drag = m` until `kind == Enum.UserInputType.Touch` can clear it |
| UI-26 | `studio/player/client/MoonEventsTab.luau:131-147`, `studio/player/client/MoonSheetView.luau:151,197,219-224` | `ticker = task.delay(E.Refresh, tick)`, `local live: { [Sheet.Cell]: Props.Scope } = {}` inside the generation |

#### Coverage update

Later depth entries supersede earlier ones for the same path.

```
D studio/player/client/MoonSheetView.luau
```

## Cross-slice

- Account and food. SHOP state and visible options depend on profile replies and whether a transaction is available (UI-21–23). Activity goals consume Emotes’ server attributes (UI-13). EatDrinks and the player tracker must agree on drink identity across pickups (UI-16). CarryBar is an active consumer of Fusion colour and tween paths (UI-33, UI-35).
- Show and club. Hall audio routing crosses Kit.Audio, house playback, room faders, the per-venue engine and private headphone outputs (UI-04–07). DJ input and prompt state depend on the line owner, shared and personal attributes, and actual streamed console parts (UI-10, UI-20, UI-27, UI-28, UI-32).
- Motion and construction. Updraft consumes the constructed sloping rails, Building frames and a separate plate height (UI-14–15). Hall pulse consumes the builder’s tagged light and kerb geometry (UI-29). A tag or coordinate change can alter client behavior without changes in this slice.

## Ownership map

| Resource | Writer, readers and lifetime |
| --- | --- |
| Initial screen and shared display configuration | `studio/display/Display.server.luau:31-42` publishes the Display tree with its Loading child. `studio/first/LoadingScreen.luau:110-124` places the initial GUI before configuration has arrived. |
| Character collision and gust | `studio/player/BodyGroups.server.luau:14-26` owns player and character connections, delegates collision membership to SkyCarBodies. `studio/player/Updraft.server.luau:192-267,374-404` publishes edge configurations, accepts the request and chooses the gust. `studio/player/client/Updraft.client.luau:165-204` owns the local carry actuator. |
| Player-facing configuration | `studio/player/Sprint.server.luau:33-47` publishes sprint, client setting and sound grouping data. `studio/player/Events.server.luau:24-34` and `studio/player/Moon.server.luau:24-34` replace their own named configurations. `studio/player/PhotoMode.server.luau:43-62` publishes photo options and pass pricing. |
| Preferences and saved venue flags | `studio/player/Settings.server.luau:41,83-105,148-184` owns SettingsChange, persistence and replicated attributes. `studio/player/client/Settings.client.luau:113-125,395-409` writes local projections and reasserts its requested values against echoes. FlashNotice requests a monotonic seen mark. The platform record crosses server lifetimes. |
| Emote reports and drink state | `studio/player/Emotes.server.luau:140-172,305-317,367-392,460,601` owns the emote configuration, dance reports, emote, cheers and stick handlers, and Dancing and stow attributes. `studio/player/TipsyTracker.server.luau:193-208` owns level, drop time and shots. `studio/player/client/TipsyClient.luau:41-86` projects them into presentation. |
| HUD state | `studio/player/client/HudHost.luau:31-86` owns placement and EdgeJump, while EdgeSlot mediates EdgeOpen and cover writes at `studio/player/client/EdgeSlot.luau:177-227,467`. Each surface supplies a claim and applies its box. Classic TopStack, the Band and per-screen panes use different registries. |
| Prompt and input | `studio/player/client/PromptGate.luau:38-53` mediates holds by reason and `studio/player/client/JumpHold.luau:14-40` mediates humanoid jumping. DJ booth prompts originate on the server and MixLineHud overrides words locally. MixPanelReopenPrompt publishes local ownership through MixReopenState. |
| Artwork | The pinned SVG source defines 44 icons. The Rust generator owns the frozen shape module, HudIcons draws it and EdgeIcons supplies separate per-rail art. Equality of key lists and passing shape checks do not establish rendered parity. |

- 06:25:49 UTC — Verified the saved numbered findings and read back the source excerpts in the DJ, purchase, event, tipsy and movement traces. Recorded owner boundaries for configuration, presentation, profiles and streaming. Verified the selected source trees have no tracked changes. Finishing the shared-state and verdict sections, then rechecking saved coverage, severities, citations and HEAD.

## Global state found

No house runtime use of `_G` surfaced in the assigned scan. These shared values have explicit module owners, even where many feature scripts invoke them.

- `studio/player/client/HudHost.luau:2-4,23-26,115-125`, `studio/player/client/HudRail.luau:2-3,20-21,48` and `studio/player/client/TopStack.luau:2-6,27-28,146` document client-lifetime maps of claims and mounted discs. Claim release checks identity. A visible component outside that placement path can still conflict with another layer (UI-08).
- `studio/player/client/HudFocus.luau:2-4,18-22,85-115` owns the control map, focus exclusions and surface stack. `studio/player/client/HudModal.luau:5-10,46-67` owns a single session GUI and set of mouse holds. `studio/player/client/HudModalRules.luau:14-34` makes holds idempotent per key. HUD input and jump holds span panels and need paired release.
- `studio/player/client/ProfileState.luau:2-18,60-82,149` owns the client profile projection, latest server view and local change/shop events. Its Studio balance fixture is local. Account-side settlement readiness remains independent of balance and policy (UI-23).
- `studio/player/client/MixReopenState.luau:2-14` owns the listener list and current reopen state. The active venue can persist across distant travel, separately from streamed prompt lifetime (UI-27). `studio/player/client/MixLeaveAsk.luau:15-24` shares a local leave request event.
- `studio/services/ReplicatedStorage/Packages/Fusion/Animation/ExternalTime.luau:47-79` owns the live timer list. It is package state shared by consumers. Fusion’s pin and replacement rule are explicit in VERSION.txt. No vendored source was altered.

## Checks and limits

Ran read-only searches with `rg`, numbered source reads, inventory comparison, focused `luau <path>` tests as recorded in the progress entries, and independent arithmetic on glyph widths, rail sectors, album layout and colour blends. No failures in the direct tests I ran. A passing pure test does not prove the caller supplies the same live values. The recorded counters describe branch execution or estimates. No frame-rate, CPU or memory benchmark was run.

The inventory has 381 text files, 69 vendor files, 30 metadata files, one data file and one generated file. Final depth uses the last entry for each exact path. D means a deep trace through a contract or failure path, including small modules traced to callers. S ranges from narrow selection of functions, hooks, assertions or metadata to a partial body trace or direct suite run. Neither implies every branch was executed. Mechanical checks screened all files before the later passes. Dependencies outside this inventory were traced only where they affected these paths.

Limits include live text bounds, touch and gamepad timing, streaming object replacement, replication ordering, server overlap, actual audio output and deployed configuration. No Studio, network, Rust wrapper, fixture builder, full suite, generated output rewrite or code-quality gate. The wrapper and fixture tools can write temporary trees. The audit remained offline and report-only. Context refreshes resumed from the current investigation and report. No deliberate waits or unresolved execution blockers.

## Verdict

35 findings at main `4437a1708c81b31b9b2e2796e6b7eaf9553bcc78`. No Critical finding. Two High, 16 Medium and 17 Low. Of those, 28 are confirmed by source or deterministic checks and seven depend on runtime conditions. The distribution is 14 bugs, nine reliability findings, seven performance findings and five quality findings.

| Rank | Findings |
| --- | --- |
| High | UI-03, UI-23 |
| Medium | UI-01, UI-02, UI-04, UI-05, UI-06, UI-09, UI-10, UI-13, UI-15, UI-16, UI-20, UI-21, UI-22, UI-24, UI-27, UI-28 |
| Low | UI-07, UI-08, UI-11, UI-12, UI-14, UI-17, UI-18, UI-19, UI-25, UI-26, UI-29, UI-30, UI-31, UI-32, UI-33, UI-34, UI-35 |

UI-03 is the strongest visibility concern. The portrait notice is selected using mixed-case width but rendered in capitals, which can suppress every retry. The estimate needs live text bounds for confirmation. UI-23 is a confirmed client/server contract conflict. A buyer can enter a normal MOON gift flow whose final request is refused whenever the persistent store is present. The production flag check precedes the debit. Both issues have ordinary player triggers, with different evidence limits.

The other priority groups are startup and persistence, DJ audio and controls, movement and drink-state accuracy, and MOON commerce and layout. The performance findings identify avoidable operations and their scaling. No measurable device impact has been established.

The saved coverage ledger resolves to 185 D, 297 S and 0 M, totaling all 482 inventory paths with no unassigned additions. Citation verification covered 285 explicit source references across 201 path strings including the initial UI-15 filename. Its correction points to the tracked file. Every corrected reference resolves within file bounds.

#### Final verification

I independently joined the last coverage entry per path against the owner field of inventory.tsv using awk. No missing or extra paths. Counts by kind are below. I also matched every quoted fragment in the 12-row additional source table to its cited source range.

| Inventory kind | Deep | Sampled |
| --- | ---: | ---: |
| Text | 152 | 229 |
| Vendor | 31 | 38 |
| Metadata | 1 | 29 |
| Data | 1 | 0 |
| Generated | 0 | 1 |

The direct-test pass results above apply only to the paths named. The code under review was left unchanged. `git diff --quiet HEAD` was clean for studio/player, studio/display, studio/first, the Fusion package and tools/rs/hudicons. Only this report was written.

- 06:27:23 UTC — Final independent heading check found 35 consecutive IDs with 2 High, 16 Medium and 17 Low. Category, confidence and inventory counts match the saved verdict. The longest gap between progress entries was 231 seconds. Source comparison and all 12 supplementary excerpt checks passed.

End UTC 2026-12-26 06:27:34. Elapsed 2704 seconds. Completed the independent offline review at main 4437a1708.
