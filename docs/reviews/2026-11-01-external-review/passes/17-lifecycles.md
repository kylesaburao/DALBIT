# Pass 17: Lifecycles

Most systems clear their per-player state on PlayerRemoving and their per-NPC state on Destroying. The system reviewers had already found most of the gaps; about 60 of their IDs are cited below.

Three gaps show only when you trace across systems:
- A meal that ends because the diner leaves the game hands its MOON to Profile from inside Food's PlayerRemoving handler. Profile has its own PlayerRemoving handler, which may already have dropped the player (X17-01).
- A departed Player is held by four modules at once, so no single fix frees it (X17-02).
- An unpoured tower is owned by a Player who is gone (X17-03).

Tracing the celeb guest-set hand-off showed that F4-06's unbounded "lent" hold has concrete triggers (F7-07, F7-01). Once triggered it locks DJ-star visits for the life of the server. The weak-table class is summarised once at the end.

## Lifecycle listing

### Player join
| System | What happens (file:line) | What is not cleaned / goes wrong | Finding IDs |
|---|---|---|---|
| Food server | FoodMeals.joined connects CharacterAdded, and per character a SipAt watch, storing neither (FoodMeals.luau:572-590). Eat.watch connects CharacterRemoving and CharacterAdded per player, unstored; on each character it waits up to 10 s for the Humanoid, then connects Died:Once and Seated (Eat.luau:589-617). ToolServer.joined keeps a player Scope and a character Scope, watches StowFood and defers a reissue (ToolServer.luau:299-331). | FoodMeals' and Eat's per-player connections are never disconnected. ToolServer is the correct pattern. | F1-31, X17-02 |
| Food client | HandClient keeps a session Scope and watches CharacterAdded (HandClient.client.luau:816). FoodClient binds the Animator and reads the Eat config once. Hotbar disables the core Backpack. TableDetailClient builds every table on its first scan. | The first scan builds all near tables' full detail in one frame. | F2-09 |
| Bars / profile | Profile.join: GetAsync with LoadTries, then retryLoad (Profile.server.luau:484-520). track() connects CharacterAdded, CharacterAppearanceLoaded and the STAFF attribute signal per player, unstored (:857-878). | No session lock. track()'s connections are never disconnected. | F3-03, X17-02 |
| NPCs | Nothing per player until the host desk (reached, groupOf). SeatClient watches the character (SeatClient.client.luau:95-96). | none | — |
| Celeb | HeldCards clients watch each player (HeldCards.client.luau:158-183). The server keeps nothing. | Card_<star> isn't restored and disagrees with the album after a rejoin. | F5-06 |
| Player features | Settings.load (Settings.server.luau:113-176). Emotes.watch per character, which also gives the glowsticks (Emotes.server.luau:535-575). Updraft state is lazy. The loading screen starts as a black sheet. | The loading screen is unguarded after its require. | F6-08 |
| Club | ClubStickTool.give per character (ClubStickTool.luau:150, from Emotes). DanceHud reads its attributes once. The club clients wait on ClubLife with no timeout. | A client waits forever if ClubLife never publishes. | F7-19 |
| Lifts | Server: nothing per player. LiftWorld waits on Config with no timeout. The HUD's about 187 text measures run before the doors and prompts exist. | The HUD build delays everything after it. | F8-14 |
| Sky | SkyStaff.joined calls IsInGroupAsync, caches it and retries every 30 s (SkyStaff.luau:134-142). Sky clients WaitForChild(SkySync), which resolves because it is parented complete. | Staff is any group rank. | F9-19 |
| Sound | MusicSync seeks late joiners (MusicSync.client.luau:138-143). Footsteps starts sampling. | none at join | — |
| Streets | A player's root counts only once it is on the ground, at the next StreamTick (Streets.server.luau:866-874). | The street fills in view. | F11-02 |
| Build runtime templates | Ambient, MusicRooms and ClubRig wait on DalbitShared/BuildNames and ClubLife with no timeout. | Same class as F7-19. | F7-19 |

### Player leave
| System | What happens (file:line) | What is not cleaned / goes wrong | Finding IDs |
|---|---|---|---|
| Food server | **Food.server PlayerRemoving** (Food.server.luau:178-187): runs endMeal (closeTab, then closeMeal, which fires MealComplete and calls Kitchen.drop at the meal's key, then endKept; FoodMeals.luau:181-241), then grill.forgetPlayer, notice.forget, Setting.equip(nil) and Setting.leave (Setting.luau:1340-1347).<br>**ToolServer:** tools.forget destroys each Tool and consumes its entry (ToolActs.luau:639-650). items.forget destroys DalbitCarried/<UserId> (CarriedItems.luau:154-159). It also forgets its limiter (ToolServer.luau:337-341).<br>**Other limiters:** HandServer (:448-450) and MenuServer (:309).<br>**Eat:** CharacterRemoving runs forget and restore (Eat.luau:590-599). | MealComplete is fired into a Profile that may already have dropped the player (X17-01). `warned[player]` is kept when there is no meal (F1-31). Only endMeal is guarded (F1-27). A lifted grill strip is stranded (F1-11). EatDrinks `jobs` is never cleared (F1-03). ToolDrop's per-dropper lists are never pruned (F1-66). The CHECK bill stays queued (F4-31). Tickets at a split key leak (F4-03). | X17-01, F1-31, F1-27, F1-11, F1-03, F1-66, F4-31, F4-03 |
| Food client | Client scripts end with the client. Others' hands are dropped on AncestryChanged(nil) (HandClient.client.luau:869-902). | none | — |
| Bars / profile | Profile clears `states`, then saves once (Profile.server.luau:885-895). Bars has no PlayerRemoving; a tower record keeps its owner Player (Tower.luau:42-47). | One try at the leave save. A gift is charged even when it never lands. An unpoured tower can no longer be poured. | F3-01, F3-06, X17-03 |
| NPCs | **HostDesk.release:** Claims.releaseAll, bookedSeat cleared, clearRoom then Setting.unassign (HostDesk.luau:742-772). HostDesk also clears reached, groupOf, lastInvite, lastMessage, busy, FriendCache and invites (:1128-1138).<br>**LifeHost:** clears inCore and calls Staff.leave and StaffBus.clockOut (LifeHost.luau:72-79).<br>**HostTrail** (HostTrail.luau:367-369) and **SeatPrompts** lastPress (SeatPrompts.server.luau:359-361) are cleared too. | lastMessage grows within a session (raw action keys). RELEASE while the TABLE FOR N party is walking leaves its table unclaimed. | F4-01, F4-24 |
| Celeb | No PlayerRemoving anywhere in the DalbitCeleb server code. `pressed[player]` is created on every press (CelebRuntime.luau:94, 420-421). The HeldCards client cleans up (:183-189). | `pressed` grows and retains departed Players. | F5-03 |
| Player features | Settings flushes, then saves once (Settings.server.luau:183-191). Emotes clears the session (the partner goes Solo), stow, the gap tables and its connections (Emotes.server.luau:576-591). Updraft clears `state[p]` (Updraft.server.luau:211-213). TipsyTracker forgets on Destroying and AncestryChanged. | One try at the save, never retried. | F6-09 |
| Club | ClubStickTool removes the record, reports off and releases the Tool (ClubStickTool.luau:111-118). ClubThrow drops `last` and any pending throw (ClubThrow.luau:115-130). | none | — |
| Lifts | requests.forget (Lifts.luau:1197). The arrival wait drops the player. `carried[player]` is held until that car's next RideStart (:610-614). | bounded | — |
| Sky | SkyStaff clears member, moving and warned (SkyStaff.luau:93-97). Sky.server forget cancels the player's queued threads (Sky.server.luau:521-530). | A request processed after leave could re-create `turns`. 9a judged this speculative and didn't file it; not verified. | — |
| Sound | No per-player server state. Every client keeps the leaver's Footsteps record. | Grows for the session. | F10-01 |
| Streets | No per-player state. | none | — |

**Trace: a player leaves mid-meal while holding tools and a booking.** The handlers are in different scripts and their order is not defined.
1. Food: endMeal fires MealComplete with the meal's bites, checked state and CHEF tally. It drops the meal's tickets (Kitchen.drop at that key only) and ends the places (Setting.leave). An open CHECK Bill stays on the staff queue (F4-31). Tickets left at a key split by rekey stay (F4-03).
2. ToolServer: each food tool is destroyed and its carried entry consumed. The DalbitCarried folder goes. A strip lifted from the grill is stranded at the grill's centre (F1-11).
3. HostDesk: the booking is released, the room cleared and Setting.unassign run, so seat claims and holds end.
4. Profile: the state is removed and saved once (F3-01). The MEAL and CHEF grant from step 1 lands only if step 1 ran before this and BindableEvents run immediately; otherwise it is dropped silently (X17-01).
5. Celeb `pressed` (F5-03), FoodMeals `warned` (F1-31) and the unstored connections in FoodMeals, Eat and Profile (F1-31, X17-02) keep the Player.

### Shutdown (BindToClose)
| System | What happens (file:line) | What is not cleaned / goes wrong | Finding IDs |
|---|---|---|---|
| Profile | Spawns a save for each remaining state and waits while `inflight > 0`. Leave saves count in `inflight` (Profile.server.luau:169, 399, 411, 897-904). | No retry. StoreRetry is unused. | F3-01, F12-02 |
| Settings | Counts `states` only and waits for those saves (Settings.server.luau:194-215). | It doesn't wait for leave saves already in flight. At a shutdown that can be every player's save, not only the last one's (see Corrections). No retry. | F6-06, F6-09 |
| Food (MOON source) | No BindToClose. Every seated diner's meal ends in Food's PlayerRemoving handler. | X17-01 hits every diner at once. | X17-01 |
| Everything else | Nothing persistent (the celeb album lives in Profile). | none | — |

### Character respawn/death
| System | What happens (file:line) | What is not cleaned / goes wrong | Finding IDs |
|---|---|---|---|
| Food server | Eat: Died:Once and CharacterRemoving run forget and restore (Eat.luau:589-605). ToolServer: charScope is cleaned and the Tools reissued (ToolServer.luau:316-321; ToolActs.luau:627-637). FoodMeals adds a SipAt watch per new character (FoodMeals.luau:587-589). | A lifted strip is stranded on death. A stowed tool survives the respawn. A Backpack timeout leaves items with no Tool. Old characters keep their SipAt connections. The hold pose is loaded as a new track at every equip. | F1-11, F1-45, F1-57, F1-31, F1-59 |
| Food client | HandClient cleans charScope on AncestryChanged(nil) and in stop() (HandClient.client.luau:807-812, 671-683). FoodClient rebinds (FoodClient.client.luau:486-490). MenuPanel closes (MenuPanel.client.luau:478-491). | The hotbar's slot order resets. The panel's connection list grows. The tool-gesture cache and its untilClock carry over. | F2-24, F2-19, F2-34 |
| Bars / profile | dressCharacter on CharacterAdded and on CharacterAppearanceLoaded (Profile.server.luau:848-866). MoonHud rewatches. | The connections are unstored. | X17-02 |
| NPCs | Holds and LedTable persist. SeatClient shows the prompts again on CharacterRemoving. A death mid-slide ends the slide and runs releaseAll(humanoid) (SeatPrompts.server.luau:204-220). | none | — |
| Celeb | The card Model is a child of the character and goes with it. CelebHeld's Destroying hook disconnects its watchers (CelebHeld.luau:60-67). | WaitForChild with no timeout in the hold script. | F5-10 |
| Player features | Emotes runs session:gone and stow:gone. The wheel, photo camera and sprint unbind. TipsyTracker starts the new character sober (TipsyTracker.server.luau:250-270). | TipsyWalk's watch race. 6b noted untimed WaitForChild in EmoteWheel, Sprint and PhotoCamera; not a defect, since a new character gets its Humanoid. | F6-27 |
| Club | ClubStickTool is remade per character. A pending throw ends on AncestryChanged. DanceHudDance.bind drops the old hooks. | A dance can start on a dead or seated character. | F7-05 |
| Lifts | The rumble stops on Died, CharacterRemoving and CharacterAdded (LiftRide.luau:108-126). A dead body counts aboard until respawn (8a). | Bounded by the respawn time; not a defect. | — |
| Sky | Teleport is refused while dead. The GUIs have ResetOnSpawn false. | none | — |
| Sound | Footsteps makes a new record per model and keeps the old one (Footsteps.client.luau:117-131). | Old records are never freed. | F10-01 |
| Streets | n/a | — | — |

### Seat and stand
| System | What happens (file:line) | What is not cleaned / goes wrong | Finding IDs |
|---|---|---|---|
| Food server | FoodSittings runs Setting.seat each pass while a seat is occupied or a place is held (FoodSittings.luau:142-163). Seated(false) calls api.stand (Eat.luau:578-586). Tools stay in hand (answer 76). | A placeless diner shares an away diner's place. A strip is stranded. A bottle stays in hand. A MENU opened from the tablet while standing can never order. An old meal ending closes the new MENU. | F1-05, F1-11, F1-14, F1-08, F1-33 |
| Food client | The hand is rebuilt on SeatPart, HandOn and HandKey changes (HandClient.client.luau:788-806). PlaceClient closes the card when the player leaves the chair. | A seat with no table falls back to the nearest table anywhere. A MENU opened standing never closes. PlaceClient's draw yields. FoodClient copies SeatResponse's occupied rule. | F2-10, F2-37, F2-39, F2-25 |
| Bars | Tower.sweep goes by occupancy (Tower.luau:86-100). | An occupied booth keeps a dead tower. | X17-03 |
| NPCs | Parties claim whole tables (LifeSeek.luau:136-138). The seat slide claims, then releases (SeatPrompts.server.luau:204-220). SeatClient hides sit prompts while seated. | none new | — |
| Celeb | An AUTOGRAPH while seated puts held food back (CelebHeld.luau:35-42). | none | — |
| Player features | Poses end on standing. Seated is a stop state for the wheel. The updraft carry skips seated players. | none | — |
| Club | trySeat claims, then releases on failure (ClubLifeDancer.luau:258). standUp releases the seat claim (ClubLifeSpots.luau:115-120). ClubShake drops to its seated strength. | none | — |
| Lifts, streets | n/a | — | — |
| Sky | Teleport is refused while seated (SkyStaff.luau:71). | silent (known, parked) | — |
| Sound | NPC footsteps stop while Sit. The walla follows seated counts. | none | — |
| Build runtime templates | SeatResponse tweens on each Occupant change (SeatResponse.server.luau:102-104). Ambient's Ember polls Occupant. | Seat lists reconnect a DescendantAdded per stream cycle. | F13-03 |

### Table/place release (CHECK, RELEASE, hold expiry, SWITCH)
| System | What happens (file:line) | What is not cleaned / goes wrong | Finding IDs |
|---|---|---|---|
| Food server: CHECK | onCheck marks the meal checked, then Setting.release, clearFinished and the bill once (FoodHooks.luau:139-158; Setting.luau:1298-1312). | Ordering again after CHECK leaves the meal checked and billed. A failed bill is never retried. The Bill job outlives a stand or leave. | F1-09, F1-29, F4-31 |
| Food server: RELEASE | HostRules.clearRoom calls Setting.unassign (Setting.luau:1371-1386; HostDesk.luau:767). | RELEASE while the party walks leaves its table unclaimed. BOOK and RELEASE are throttled separately. Known: DIRECTOR-HANDOFF brief 29 item 9. | F4-24, F4-25 |
| Food server: hold expiry | Place.Hold, then vacate. runOut closes the meal (FoodMeals.luau:417-421, 478-482), kept for carried tools by MealMoon.keeps. | An Open table's clearing job wipes it after the diner is back. A kept meal's MealComplete is lost if the diner leaves the game first. | F1-28, X17-01 |
| Food server: SWITCH | FoodMoves relay and move. | The hand spots stay behind. Plate pieces move back. Stale Spot and Seat attributes. No limiter. A split batch breaks Kitchen.drop. A ticket's filled trays land twice. | F1-01, F1-19, F1-53, F1-22, F4-03, F4-07 |
| Food server: sitting end | Setting.clear and FoodGrill.clearTable (FoodSittings.luau:154-157). Carried entries in ServerStorage are untouched (answer 75). | Spills stay until this clear, because WipeSpill and ReplaceWater never finish. | F1-03 |
| NPCs (parties, staff) | Seek, the gather and boarding free claims (LifeSeek.luau:87; LifeLeave.luau:161, 349). removeParty drops claims, jobs and tickets (LifeParties.luau:250-290). | An empty party still pays. A split batch lowers the cap for good. An unreachable job is retried forever. | F4-12, F4-03, F4-04 |
| Food client | When Dine is destroyed, setDine(nil) drops the lines, the disc and the card (PlaceClient.client.luau:683-688). | Minor: Dine's refs read nil while their Seat is streamed out (2d note). | — |
| Bars | A tower goes once its seats have stood empty for Clear (Tower.luau:86-100). This isn't tied to CHECK. | A dead tower stays at an occupied booth. | X17-03 |
| Celeb | The house owns the visits' tables. | A visit waiting for a table never expires. | F5-01 |
| Player features, club, lifts, sky, sound, streets | n/a | — | — |

### NPC spawn and despawn (house, club, street, celeb)
| System | What happens (file:line) | What is not cleaned / goes wrong | Finding IDs |
|---|---|---|---|
| House guests | despawn frees claims, look counts and held food, then destroys the model (LifeParties.luau:92-104). Bodies go to the street via handOver (:79-90). Riders are despawned in the ride thread (LifeLeave.luau:237-255). Late guests are cut (LifeLeave.luau:108-133) and removed with the party (LifeParties.luau:285-289). LifeBodies disconnects on Destroying (LifeBodies.luau:177-181). | A slow arrival is deleted in view. Late guests' doors are let go. A walk keeps running on a despawned body. A failed look is never retried. Per-index assignments are reused after compaction. | F4-05, F4-15, F4-48, F4-09, F4-11 |
| House staff | Each body is spawned once (LifeStaff.luau:428-431). Every non-retired server is stepped (LifeController.luau:260-266). | A lost body is never replaced and keeps taking jobs. A serverStep error leaves it holding its job. | F4-51, F4-32 |
| Celeb visits (house, celeb, club) | Lend, then GuestSet.start (CelebRuntime.luau:722-728; GuestSet.luau:77-92). The club moves the body into its crowd folder (ClubLifeTrip.luau:152-157), anchors it on its scripted legs (:126, :209) and gives it back at the hand-over point (:309-328, 354-360). | A send-home mid-set takes the body back without checking `showing`. The lent hold has no bound and is reachable (see Corrections). Prompts stay on while the body rides out. A rail member keeps its spot. | F4-44, F4-06, F5-13, F5-07 |
| Club NPCs | spawnNpc adds to S.npcs (ClubLifeSpots.luau:36-44). endTrip calls leaveDjs, releases claims and destroys or gives back the body (ClubLifeTrip.luau:330-351). DanceCrowd prunes removed models (DanceCrowd.luau:561-566). | S.primary is left past the list. A failed B2B look is respawned every Tick. No Hina means no controller. A Leaving DJ stays Leaving. | F7-01, F7-29, F7-07, F7-06 |
| Street bodies | StreetStream gives and drops bodies (Streets.server.luau:851-887). Guests are counted out in dropGuests (:769-787; StreetGuests.luau:38-62). | A failed build is never retried. Umbrella tracks pile up. One error skips the whole pass, so dropGuests never runs and StreetGuests' count stays up: Life then removes leaving parties in the shut car. | F11-01, F11-08, F11-05 |
| Food server (NPC diners) | Diners are keyed by Model and dropped after SittingGrace. Eat watches an NPC after its first pick and forgets it on AncestryChanged (Eat.luau:618-628). | none new | — |
| Player features | TipsyTracker forgets a model on Destroying and AncestryChanged (TipsyTracker.server.luau:259-266). HousePrompts adopts and cleans. | none | — |
| Clients (sound, club) | Footsteps never drops a record. DjGear reloads tracks. RaveRig keeps streamed-out haze emitters. | Memory and work over the session. | F10-01, F7-34, F7-16 |
| Lifts | `occupied` and `npcs` refresh each Scan. | partyCalls stays if a depart thread errors inside its wait (8a; unverified, unfiled). | — |
| Sky | n/a | — | — |

**Cross-system traces:**
- **A celeb body lent to the club when the visit is sent home** (F4-44, F7-01).
  1. sendHome calls GuestSet.stop (CelebRuntime.luau:185-202).
  2. Life's next pass puts the party into Leave. Visit.takeBack clears `m.lent` at once (LifeCelebParty.luau:618-633), although the contract says the house drives the body again only once `showing` is false (GuestSet.luau:26-27).
  3. The club still has the body anchored. It hands the deck back only once the next DJ stands free (ClubLifeGuest.luau:181), then walks the body out.
  4. The house drives an anchored body (F4-44). If the body isn't in the lift hall by LeaveGatherLimit (Kit.luau:9467), it is cut as late and destroyed wherever it stands, possibly in ECLIPSE in view (LifeLeave.luau:108-133; LifeParties.luau:285-289). The club's trip then ends (ClubLifeTrip.luau:391).

  F7-01's crash needs the body still at the deck when it is removed. Here the deck is normally handed back first, so this path isn't a reliable F7-01 trigger. F4-44's fix (stay lent until `showing` is false) closes the path.
- **No club controller locks every DJ-star visit:** see Corrections (F4-06).
- **A staff body lost mid-job** (F4-51). The record still takes the best job, which can be a player's Deliver or Bill. Nothing walks it. The player's tickets keep counting as open orders until their meal closes (Kitchen.drop in closeMeal, FoodMeals.luau:208-212). With F4-04, nothing gives the job up.
- **A party despawned mid-walk** (F4-48). The walk runs to StuckTime and leaves a ghost in NpcSense.walking. LifeBodies, TipsyTracker and Eat clean up on Destroying or AncestryChanged. GuestSet isn't told about a despawned straggler (known, b1.md), late guests' doors are let go (F4-15), and every client keeps the body's Footsteps record (F10-01).
- **Body-build failure is handled five ways:** the house never retries (F4-09), staff are never replaced (F4-51), a B2B DJ is rebuilt every Tick (F7-29), no Hina means no controller (F7-07), and the street never retries (F11-01). This is a pass-20 theme.

### Long uptime (tables or Instances that grow)
| System | What happens (file:line) | What is not cleaned / goes wrong | Finding IDs |
|---|---|---|---|
| Food server | EatDrinks `jobs`, FoodMeals `warned`, ToolDrop `lists`. Kitchen batches leaked by a split. | Each grows. A leaked batch lowers a table's order cap for good. Food.server's SayOnce reason includes the player's name (:180), but only on the error path. | F1-03, F1-31, F1-66, F4-03 |
| Food client | The MenuPanel connection list. | It grows per respawn and per meal. | F2-19 |
| Bars / profile | Ledger entries are trimmed to 1,000. Towers are keyed by booth. | none | — |
| NPCs | HostDesk `lastMessage` keys. | Grows within a session. | F4-01 |
| Celeb | `pressed`; waiting visits. | `pressed` grows. A waiting visit holds its slot forever. | F5-03, F5-01 |
| Player features | HudText `estimated`, Settings' delay threads. | Bounded. The Mixer `watched` leak is speculative (6a). | — |
| Club | RaveRig machines; DjGear tracks. | Grow per stream-out and per lost cache entry. | F7-16, F7-34 |
| Lifts | ServiceLift `unbased`. | One entry per bad ticket id. | F8-05 |
| Sky | CityScreens redraw loops. | Duplicate loops run for the session. | F9-17 |
| Sound | Footsteps `states`; Playlists zone lists. | `states` holds every model seen. Zone lists only shrink. | F10-01, F10-02 |
| Streets | `failed` flags; NONE pieces; umbrella tracks. | All accumulate. | F11-01, F11-03, F11-08 |
| Build runtime templates | Ambient seat-list connections. | One more per stream cycle. | F13-03 |
| Retained departed Players | FoodMeals, Eat and Profile connections, CelebRuntime `pressed`, a tower's `owner`. | Each Player who joins stays referenced. | F1-31, X17-02, F5-03, X17-03 |
| Server Instances | DalbitCarried folders are destroyed on leave. Dropped tools expire after 120 s. Floor sticks are capped at 30. Towers are per booth. | none grow | — |

### Lifecycle theme: weak-keyed tables (summary, not re-reported)
There are 45 `__mode` declarations in 37 runtime files. Many of them stand in for a lifecycle signal ("a gone owner drops out"). They fail in two opposite ways.

**(A) The entry is lost while its Instance still lives,** because nothing else in Lua holds the proxy:
- F6-05: the Mixer's group faders;
- F13-03: Ambient's offsets and seat lists, plus a leaked DescendantAdded;
- F2-22: Interact.limiter, the food remotes' rate record;
- F2-34: the tool-gesture tracks;
- F7-34: about 33 LoadAnimation calls per lost DjGear entry;
- F1-55: the drinks' state;
- F9-20: SkyCycle's cached originals.

F6-32 was refuted: the Mixer holds those Wires strongly.

**(B) The entry is never freed,** because its value references its own key and Luau's weak keys aren't ephemerons (F10-01, Footsteps).

**Known and left by the team:**
- b2.md:104's DalbitFood list;
- b4 91df2afe (DjGear `loaded` and `warmed`, ClubShake `loaded`);
- b5 LiftDisplays `seen`.

ToolStore `lists` and `stowedOf`, ToolWorld and HandServer's `lastAim` key by Player, so the proxy is held elsewhere and they're low risk. The team's own fix pattern (SeatClient b28-3, HousePrompts 13b0a434) is a strong table cleared on PlayerRemoving, Destroying or a CollectionService remove; it should be the rule.

## Findings

### X17-01  A meal that ends because its diner leaves the game can lose its MEAL and CHEF MOON: Food fires MealComplete from its own PlayerRemoving handler after Profile may have dropped the player
- Severity: Medium
- Angle: Correctness
- Confidence: Likely. Two things the repo doesn't show decide it: script run order, and the place's SignalBehavior. Under Deferred signals the grant is lost every time. Under Immediate signals it is lost whenever Profile's handler runs first.
- Where:
  - studio/services/ServerScriptService/DalbitFood/Food.server.luau:178-182 (endMeal on leave);
  - studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:168-178 (complete fires MealComplete), :237-241 (endMeal), :38 (header: "endMeal ... (leaving)");
  - studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:885-895 (states cleared, then the save), :690-696 (the MealComplete handler returns when there is no state), :190-196 (stateOf).
- Scenario:
  1. A diner eats, presses CHECK, and quits the game while still seated. A checked meal stays open while they sit (Setting.luau:1302 re-takes a checked place; runOut still waits for Place.Hold, FoodMeals.luau:417-421). The same happens if they stand and quit within Place.Hold, or quit carrying a tool from the meal (MealMoon.keeps holds MealComplete back).
  2. Either way, the meal's only MealComplete is the one endMeal fires inside Food.server's PlayerRemoving handler.
  3. Profile.server's own PlayerRemoving handler removes `states[player]` and saves. The two handlers are in different scripts, so their order isn't defined.
  4. If Profile's handler runs first, the MealComplete handler's `stateOf(player)` is nil and it returns silently: no MEAL, no CHEF, no warning. Under Deferred signals, MealComplete's handler is queued behind Profile's PlayerRemoving handler even when Food's ran first, so the grant is always lost.
  5. At a server shutdown, every seated diner takes this path at once.
- Evidence:
  ```
  Food.server.luau:178     Players.PlayerRemoving:Connect(function(player: any)
  Food.server.luau:179     	xpcall(meals.endMeal, function(err: any)
  Profile.server.luau:887  	states[player] = nil
  Profile.server.luau:695  		local s = stateOf(player)
  Profile.server.luau:696  		if not s or type(mealId) ~= "string" or type(info) ~= "table" then
  ```
- Fix direction: let Profile accept grants for a leaver until its leave save starts. For example, clear `states[player]` and save from a `task.defer` in PlayerRemoving, so hooks fired in the same frame still land. Warn when a MOON hook arrives for a player with no state.
- Related: F3-01 (the same leave save is tried once); F1-27

### X17-02  A departed Player stays referenced by connections that Eat and Profile never disconnect, so fixing F1-31 alone frees nothing
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Likely. Like F1-31, it depends on the engine not destroying Players on leave. That is Workspace.PlayerCharacterDestroyBehavior, which lives in the place file; Rojo sets no Workspace properties here.
- Where:
  - studio/services/ServerScriptService/DalbitFood/Eat.luau:589-610 (watch: CharacterRemoving and CharacterAdded per player, not stored);
  - studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:857-878 (track: CharacterAdded, CharacterAppearanceLoaded and the STAFF attribute signal per player, not stored).
  - Correct pattern for contrast: ToolServer.luau:299-331 and Emotes.server.luau:559-591 keep and disconnect theirs.
- Scenario:
  - Each join adds five connections whose closures capture the Player: two in Eat and three in Profile. FoodMeals' own (F1-31) come on top.
  - Nothing disconnects them on PlayerRemoving. Unless the place destroys Players on leave, they keep the Player, and through it its last Character with its welded wearables, for the server's life.
  - CelebRuntime's `pressed` (F5-03) also holds the Player strongly.
  - With four modules holding it, fixing any one (such as F1-31's fix) frees nothing. The retained set grows with every player who joins over the uptime.
- Evidence:
  ```
  Eat.luau:590             		player.CharacterRemoving:Connect(function(char: Diner)
  Eat.luau:609             		player.CharacterAdded:Connect(added)
  Profile.server.luau:859  	player.CharacterAdded:Connect(function(character)
  Profile.server.luau:863  	player.CharacterAppearanceLoaded:Connect(function(character)
  Profile.server.luau:867  	player:GetAttributeChangedSignal(STAFF):Connect(function()
  ```
- Fix direction: keep per-player connections in a Scope cleaned on PlayerRemoving, as ToolServer.joined and Emotes.watch do, and fix F1-31 and F5-03 in the same change. Alternatively, enable PlayerCharacterDestroyBehavior in the place and record that in rules.md.
- Related: F1-31, F5-03

### X17-03  A CHAMPAGNE TOWER whose orderer leaves before POUR stands unpourable for as long as its booth stays occupied
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Confirmed
- Where:
  - studio/services/ServerScriptService/DalbitBars/Tower.luau:42-47 (the record keeps `owner`), :59-61 (only that Player may pour), :86-100 (sweep by occupancy);
  - studio/services/ServerScriptService/DalbitBars/Bars.server.luau:254-267 (the prompt carries the owner's UserId);
  - studio/services/ReplicatedStorage/DalbitBars/TowerClient.client.luau:15 (every other client hides it);
  - DalbitBars has no PlayerRemoving.
- Scenario:
  1. A guest orders the tower for a VIP booth and leaves the game before pressing POUR.
  2. Every client hides the prompt from everyone but the orderer's UserId. The server refuses anyone but the original Player instance. So nobody seated there can pour.
  3. sweep removes the tower only after every seat has stood empty for Clear. `occupant` counts any Humanoid, NPCs included, so a booth kept busy by friends or by NPC parties keeps a full, dead tower, and the record keeps the departed Player.
  4. If the orderer rejoins the same server, their client shows POUR again, but the server silently refuses the new Player instance.
- Evidence:
  ```
  Tower.luau:59                    		if player ~= rec.owner then
  Tower.luau:60                    			return false, "notOwner"
  Tower.luau:92                    				any = any or world.occupant(seat) ~= nil
  TowerClient.client.luau:15       	if prompt:IsA("ProximityPrompt") and prompt:GetAttribute(P.OwnerAttribute) ~= me then
  ```
- Fix direction: on PlayerRemoving, hand an unpoured tower's POUR to a player seated at its booth, or remove the tower. Compare the owner by UserId.
- Related: F3-05, F3-08

## Corrections to system findings

**F4-06 (Low, Speculative) is understated; suggest Likely / Medium.** Its trigger exists.
- ClubLifeGuest.step runs only inside the club's B2B controller loop (ClubLifeB2BLoop.luau:255).
- That loop never starts when Hina's body fails to build (F7-07, Confirmed path: ClubLifeSpawn.luau:51-62). It dies for good on F7-01's error.
- Without it, GuestSet.next never runs, so the `board.shown[star] = true` set by GuestSet.start (GuestSet.luau:90) is never cleared. GuestSet.showing returns false, not nil, so CelebRuntime still lends.
- CelebRuntime then stays in phase Lent while `showing` is true (CelebRuntime.luau:729-735). The house freezes the party's stay while a body is lent (LifePartyStep.luau:139-141) and never picks a visit's party as a leaver (Population.luau:199).
- Result: every DJ-star (HEXA) visit that reaches its ECLIPSE leg on that server stands at the hand-over point with no end, until STAFF sends it home. F7-07's "for its whole visit" and F7-01's "never taken up" understate this, because the visit itself then never ends.
- Fix it together with F7-07: CelebRuntime shouldn't lend when the club has no controller.

**F6-06 (Medium) scenario is understated.** It names "the last player's" changes. At a server shutdown, if PlayerRemoving fires before Settings' BindToClose runs, `states` is already empty for everyone (Settings.server.luau:185, 198-200). Every player's in-flight leave save can then be cut. This depends on engine shutdown order; severity unchanged, scope wider.

**Inventory line references (not a finding):** 7a's ClubLifeSpots.luau:164 and :235-241 are actually :36-44 (spawnNpc) and :104-120 (release, standUp).

## Coverage
- **Greps over studio/ (tests excluded):**
  - PlayerRemoving and PlayerAdded (all 33 sites);
  - CharacterAdded, CharacterRemoving and CharacterAppearanceLoaded (48);
  - BindToClose (2);
  - Destroying and AncestryChanged (per-file counts; all server sites read);
  - `[player|p|who|owner…] =` and `[character|model|humanoid|animator…] =` assignments (about 150);
  - per-player signal connections on the server (11);
  - `__mode` (45 in 37 files);
  - DataStore users (2: Profile and Settings).
- **Read directly (ranges):**
  - **Food:** Food.server.luau 150-200; FoodMeals.luau 117-245, 417-515, 540-595; FoodHooks.luau 1-20, 136-175; Setting.luau 1290-1315, 1340-1347, 1371-1373, 1732-1743; ToolServer.luau 290-345; ToolActs.luau 630-650; CarriedItems.luau 1-30, 80-161; ToolStore.luau 55-140; ToolWorld.luau 388-390; Eat.luau 570-635; HandServer.luau 363-379, 440-450; MealMoon.luau 1-40; FoodRules.luau 166-168.
  - **Profile and Settings:** Profile.server.luau 160-200, 350-466, 480-520, 600-720, 840-904; ProfileRules.luau 457-493; Settings.server.luau 75-125, 176-216.
  - **Bars:** Bars.server.luau 240-300; Tower.luau 1-110; TowerClient.client.luau:15.
  - **NPCs:** HostDesk.luau 742-772, 1110-1145; LifeHost.luau 60-80; HostTrail.luau 240-265, 295-372; SeatPrompts.server.luau 195-225, 350-365; LifeParties.luau 75-110, 250-300; LifeLeave.luau 108-133, 237-255, 320-370; LifePartyStep.luau 60-80, 130-150; LifeCelebParty.luau 535-640; LifeController.luau 258-266; LifeBodies.luau 175-182; NpcWalk.luau 738-751; LifeStaff.luau 428-431; LifeSeek.luau 85-88; HouseRules.luau 153-164.
  - **Club:** GuestSet.luau 1-121; ClubLifeGuest.luau 55-250; ClubLifeTrip.luau 1-40, 143-192, 309-394; ClubLifeSpawn.luau 58-63; ClubLifeB2BLoop.luau 250-281; ClubLifeSpots.luau 36-44, 104-120; ClubStickTool.luau 111-118; ClubThrow.luau 115-122; DanceCrowd.luau 561-564.
  - **Celeb:** CelebRuntime.luau 94, 180-202, 418-422, 690-760; CelebHeld.luau 25-80; Celeb.luau 255-266.
  - **Streets:** StreetGuests.luau 1-62; Streets.server.luau 740-800, 860-900.
  - **Other:** Lifts.luau 469, 506, 530-560, 612, 724-770, 1197; Emotes.server.luau 576-591; Updraft.server.luau 205-213; Sky.server.luau 515-532; SkyStaff.luau 93-97; TipsyTracker.server.luau 250-270; Footsteps.client.luau 64-68.
  - **Kit:** LeaveGatherLimit and the tower prompt keys.
  - **Known items:** DIRECTOR-HANDOFF.md 55-134; b2.md 95-115; b4.md 10-20.
- **Taken from inventories, not re-verified:**
  - most client-side rows (2a-2d, 6a, 6b, 7b, 7c, 8b, 9b, 10s, 13a, 13b) and their line numbers;
  - NPC walking internals (4d);
  - 8a's lift ticket paths;
  - 9a's speculative turns re-creation.
- **Not reached:**
  - Edit-time rebuild lifecycles (13a-13c) and the gates;
  - the place's SignalBehavior and PlayerCharacterDestroyBehavior, which aren't in the repo (both affect X17-01 and X17-02 confidence);
  - Studio and engine shutdown ordering, so the F6-06 correction is Likely.
