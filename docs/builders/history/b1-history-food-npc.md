# b1: NPCs, staff, animation, tipsy and celebrity visits

This file is b1's durable state (`docs/builders/README.md`).

- **Test place:** TestPlace, Rojo port 34874, served from the director-owned checkout `../k-bbq-roblox-testplace`, now at
  detached at main (the director moves it). Ask the director to move it; never check it out.
- **Written:** at brief 40's end (2026-11-02), by b1 (food and ordering). Read "Brief 40" first, then "Close-out";
  "This session (items 0-4)" below it is the earlier b1's state, and the sections after that are older still. Each is
  true unless a later section says otherwise.

## Brief 40, held tools (b1, 2026-11-01, latest; worktree ../k-bbq-roblox-b1-40, branch b1-40)

**Item 1, the cause (reproduced offline from the code and Kit, matching all four captures):**
- `EatHeldModel.gripModel` pivots a Tool's copy to `hand.CFrame * at`, with `at` a pure translation set at build time
  (`lead`: `CFrame.new(0, -height * Kit.Food.Eat.GripDown, -GripOut)`; the utensil copies `CFrame.new(0, 0, -GripOut)`
  with the chopsticks built along the hand's -Z). So the copy takes the RightHand's own axes: its up is the hand's up
  (along the forearm), its front the hand's -Z. That is right only with the arm hanging.
- While a tool is out, ToolWorld plays the hold pose (Kit.Food.Tools.Anims.Hold, HoldFoodChest: the forearm level in
  front of the chest). In it the hand is turned Kit.Celeb.Card.hold.hand = (104.39, 12.93, -40.14) degrees in the
  character's frame (HoldFoodChest's rest key; CelebGrip already turns the photocard by it). Turned by that, the
  copy's up points (0.63, -0.05, 0.78) in the character's frame: 93 degrees from vertical, out to the right and back,
  so a glass or bottle lies on its side (captures beer-glass-side, soju-bottle; beer-glass-close is the same lie seen
  from behind the shoulder). The hand's -Z points (-0.22, 0.94, 0.24): 0.94 up, so the chopsticks stand straight up
  out of the fist (chopsticks-meat-activate), and the piece, at their tips above the fist, is out of view.
- The fist inside the item: `at` only drops the copy half its height along the hand's axis and 0.15 studs out from the
  hand's centre. Nothing keeps it clear of the hand's or forearm's boxes (CelebGrip pushes the card clear; the tools
  don't), so a glass's or bottle's body is centred on the hand and the fist shows through its side.

**Item 7, the cause (reproduced offline in scratch copies of tests/hand_acts.luau and the client hand tests; the Play
run in item 6 confirms the reading "a second raw strip off the platter"):**
- A raw strip off the MeatPlate is held in the tongs (HandRules.lift: Meat to Strip, HeldKind Strip, Utensil Tongs); it
  is not a Tool, so the drop key has nothing to drop (HandTools.press returns false with no Tool out).
- Only the grill takes a Strip (Spots.ACCEPTS). A strip needs Kit.Food.Grill.Strip.Pieces (4) slots, and a Small or
  Trench grill has 4, so one strip fills it. EatHand.handPick never checks the grill has room for the strip.
- With the grill full, HandTarget.heldUnder finds no spot (Spots.nearest needs room > 0), so HandIntent sends nothing and
  plays no tick: the click is silent and the strip stays held. With 1-3 slots free, EatHand.room() asks for 1 slot,
  passes, and Grill.placeStrip refuses for want of 4 (a tick, still held).
- Right click works because HandIntent.back sends Return, and EatHand.handReturn puts the strip back on its platter.

**Item 9, the cause (the tablet display, read from the code; branch b1-40-tablet):** FoodDevices.tablet builds the
Screen part landscape, (W - 2 Bezel, GlowT, D - 2 Bezel) = (0.54, GlowT, 0.34) from Kit.Food.Models.Tablet, its Top the
lit face. A Top-face SurfaceGui's canvas runs its width along the part's local Z and its height along local X (recorded
in Build/init.luau and District.luau), so the canvas is portrait (0.34 by 0.54 studs). TabletDraw laid a landscape
layout (Size.X by Size.Z) straight onto it: the picture is turned a quarter, its 0.54-stud width runs 0.2 studs past
the face's top edge over the bowl behind (a SurfaceGui doesn't clip), and it covers only 0.34 of the face's 0.54
width. Runtime only; no Build or context constructor involved.

**The fixes (main 2a928538, full suite 220 passed and the gate green; Play on TestPlace by two new
playtest agents on Sonnet, at a464063c and 2a928538):**
- Play: soju bottle and beer glass upright (4-6 degrees, the seated sway), label ahead, 1.5x, clear of the fist; swig,
  sip and bite tilt and return; a banchan morsel on chopsticks forward and level; the second platter strip refused
  (Spot) at a Small grill; right click returns a held strip; LEFT-HANDED mid-hold moves the copy and the pose; a Tool
  replacing another keeps one hold track and the copy upright; the tablet display lies on its face, Rotation 90, the
  ring inset 8 px, header along the top edge, reading correctly.
- Items 2-5 (34c4e523, 1ccbf403): `ToolGrip` (pure, strict) seats the held copy by kind from Kit.Food.Tools.Grip:
  glass and cup upright; both bottles upright at yaw 90 (their label strips sit on the pivot's x axis), label ahead;
  food on its chopsticks or spoon pointing ahead, level, the piece at the tips; each clear of the hand and forearm boxes
  by the row's gap. The posed hand turn is Kit.Food.Tools.HoldPose (Kit.Celeb.Card.hold reads it), applied in
  `gripModel` when the hand is R15 and that side's hold id is uploaded. `HeldSize` builds the copy at
  Kit.Food.Tools.HeldScale (1.5): the utensil keeps its size, setFill's and the bites' records scale with the copy, and
  ToolDrop puts dropped items back at table size (`world.toolScale(model, 1)`). The hotbar needed no change (its camera
  fits the copy's extents). GripAttribute is now the copy's grip box centre in its pivot axes, beside
  GripSizeAttribute, GripKindAttribute and ScaleAttribute, all written once at build.
- Item 8 (1ccbf403, 243cfc26): a LEFT-HANDED player's copy welds to the left hand (Kit.Food.Eat.GripPartLeft), the grip
  mirrored (`ToolGrip.mirror`); switching LEFT-HANDED with a tool out re-grips it and restarts the hold pose at once
  (`ToolHold.regrip`, from ToolServer's player attribute signal).
- Item 7 (acd2b4a4): a platter strip's Pick is refused (Spot, the tick) when the grill has no room for a whole strip
  (Kit.Food.Grill.Strip.Pieces through the rules' cfg as stripSlots); EatHand.room asks for the strip's slots;
  HandTarget.heldUnder reports a full accepting spot, so a held food over a full spot ticks instead of a silent click.
  Right click only puts a raw strip back (the user).
- a464063c: ToolGrip and HeldSize recorded in the gate baseline at 0.
- The tool swap (9f2e2d52, found in item 6's Play run): one Tool replacing another left no hold pose (the new copy 61
  degrees off upright). ToolWorld.stopPoses counted a just-stopped hold track, still listed while it fades out, as
  playing, so the new equip's holdPose(true) returned early. A fading track (WeightTarget 0) no longer counts, and
  ToolHold sets the pose from the hand's state (a tool out) after every change.
- Item 9 (0b840e1b, abc6cc46): TabletDraw draws inside one Root frame turned to the face (TabletLayout.topFace, pure,
  QUARTER_TURN 90), filling the Screen face less Kit.Food.Tablet.FrameInset; covers the bars' tablet places too.

**Open from brief 40:** a cooked meat Piece Tool (and grill sides, the rice bowl) carries no chopsticks (external review
F1-15, ToolActs.adoptNow gives a whole copy no utensil; pre-existing; the director asked whether to fix it). a standing (on-foot) player holding a strip when the grill fills still gets a silent click
(HandStand.target untouched). A whole food carried without a utensil (a grill piece) stands in its build orientation
at the fist (relates to review finding F1). tests/tool_stage.luau's hand cfg lacks stripSlots (no test picks a platter
strip there). Settings loading a right-handed default (nil to false) with a tool out restarts the pose once, same hand.
CelebGrip and ToolGrip each carry their own box clearance math; a shared module would join them.

## This session (b1 owns every area, 2026-11-01, later)

One test place this session (TestPlace, placeId 135283198056591, Rojo 34874, checkout `../k-bbq-roblox-testplace`,
moved only by the director), so b1 owns every area in `docs/builders/README.md`; food, ordering and MOON (b2.md) is the
main one. This section is the session's state and is true over the older sections below. Later the same session the user
added a second builder, b2 (offline, no test place): b2 owns MOON and profile, remote rate limiting, player, sound, club,
lifts, sky, streets, display and the gate tools; b1 keeps food, ordering, NPCs, staff jobs and TestPlace. b1's four
review branches already running in b2's areas (gatecrash, leaks, moon) stay b1's to merge; follow-ups go to b2. b2 edits
the Party remote for F4-01 and reports its files; b1 tells b2 when b1-rv-moon merges (b2's F3-02 waits on it).

b3 (TestPlace3) owns ordering and tables this session and took F1-02, F1-01, F4-03, F1-05, F1-09 and F1-08. b2 owns
studio/build and studio/context this session (F13-04 handed to it for a context turn).

**On main (pushed), each with its full suite and gate:**
- **de25362e, F14-03** (b1-rv-gatecrash): a crashed or failed luau-lsp or selene run fails the gate (the user's one
  approved gate change). Gate tools are b2's from here.
- **d7b0de02, F1-03** (b1-rv-jobs): table job ids are Service's number end to end (FoodWire.JobId); WipeSpill and
  ReplaceWater finish.
- **da19732b, F1-04** (b1-rv-act): the legacy Act remote takes only the toast (Eat.REMOTE_ACT, Eat.remoteAct).
- **0e6150a3, F1-11** (b1-rv-strip): a raw strip held in tongs goes back on the grill on stand, death, leave or a failed
  held copy (EatHold ctx.onSettle/settle, EatHand backOnGrill); removed with a warning if the grill is full. Not seen in
  Play (no live grill piece in the run).
- **96a81b12, candidate b1-cand1**: the bottle tools (brief 37 answers 147-153; b1-bottle-tools 6e8dfbe5: Hand.ITEM.Bottle
  is the tool kind for SojuBottle and BrownBottle, the WaterBottle stays hand-held as Hand.ITEM.Water; swig = the tool's
  use, 7 swigs from Kit.Food.Pour; pour over the Hand remote's PourBegin through HandServer's checks; a drained or
  dropped bottle goes; players' Swig hand act removed), F4-04 (b1-rv-jobs f0bf0b52: Kit.Npc.JobGiveUp = 3 failed walks,
  then the next taker is set onto the stand point, one warning per job) and the leaks (b1-rv-leaks: F10-01 Footsteps
  roster, F7-01 B2B.leave; the user: Hina takes the deck when the deck DJ is removed). Play on TestPlace (playtest
  af1ef1a4): bottles picked as Tools, swig 1 -> 0.857, pour into a table glass 0.3 -> 1, both carried after standing;
  no Footsteps, club or food errors.

**In flight:**
- b1-rv-moon ee2909fc (F3-01, X17-01, F3-03, F3-04; green, baseline down only): splits Profile.server (ProfileSaves), so
  one Play run before main. b2 (MOON's owner now) waits on its main sha for F3-02.
- b1-rl-food (off b1-cand1): X15-01's food half (Tool equip flips) and F1-47 (PourEnd gap) on DalbitShared.Limiter,
  following b2's pattern.

**Also on main:** 38017be3, b1-cand2 (X15-01 food half, F1-47, adoptNow failed carry back on the grill, F3-01, X17-01,
F3-03 with NOT ENOUGH MOON, held gifts and the refund, F3-04, b2's F3-02 and F3-10; Play a61ed77c PASS); 960a889b, the
hotbar picture fix (HotbarItem.frame frames the slot on the held model's pivot; Play a6efb49d: 10 toggles, pose
identical every time; the bottle's angle in the hand was the same on every equip).

**Open items (2026-11-01, later):** F1-12 (a swig counts a whole beer serving) and F1-16 (Mix skips table access),
unpicked; NOT ENOUGH MOON shows no crescent glyph (MoonToastRules; a MOON client change, the user's call); ToolFlip
(b1-rl-food) duplicates b2's ClubStickToolRules.flip, one shared copy would go in DalbitShared; F1-47's other half
(unknown acts get a Gone reply before the limiter); a gift payment whose UpdateAsync commits but whose reply fails could
deliver a refused gift (rare, not hardened). In a Play run a Soju order at a table that already held two soju bottles
showed no new bottle within about 2 minutes (not looked into).

**Open items:** Frozen Piece entries at a grill table from Play start are designed: NPC parties' grill takes lay each
piece Frozen on an NPC seat's plate (FoodGrill.npcGrill -> Grill act.take -> onPlate) until the place or sitting ends;
a playtest picking them by grill pieceId gets Missed (pick by entry id). F1-12 (a swig counts a whole beer serving) and F1-16 (Mix skips table access) stand. ToolActs adoptNow
runs ctx.finish before world.carry, so a failed carry of a cooked grill piece can strand its entry. Kit.luau ~11893
still calls the swig the hand's (b2's Kit). A refused MOON purchase only warns on the server (question with the director).

## Close-out (replacement b1, 2026-11-01)

**On main (pushed), each with its suites, gate and one Play check:**
- **de39dbd9, NPC walks round 2** (nx-b1-npcwalk2): Greet fill order, the star last, WaitHold, GuardExits, the WalkFail
  line, the NpcWalk split. Play on TestPlace: no Stuck, guards out first, the star last.
- **46e74651, the servers' tidy** (nx-b1-tidy, brief 37 answers 29/81): TidyRules and LifeTidy, the CollectEmpties job.
  Play: empty glasses collected at a grill table in 13-15 s. The bar and the Sky Garden were not run (TestPlace has
  no Sky Garden).
- **0c6fd98c, the trays** (nx-b1-trays2), three faults behind "flying spazzing trays" and "food doesn't appear on the
  tray":
  1. The stack gap was measured once, from the lower tray's whole bounding box with its food, and never re-measured,
     so an emptied board floated 2.5-4 studs above the held one and swung (the orbit in the user's video). The stack
     is now re-measured after every lay, bounded by Kit.Npc.TrayRiseMax.
  2. Laid, emptied sets waited for an AtPost that a busy server never shows. They are now let go when the server
     stops acting on their ticket.
  3. The pieces were welded about 175 studs off the board: the hand Weld snapped the Board before the WeldConstraints
     took their offsets. Each tray is now pivoted to its hold before its welds go live (TrayCarry placeHeld/placeOn).
  Also on this merge: the party pace comes from the body's own speed, so it doesn't compound (4417661a).
  MOONLIGHT Play: pieces at most 1.69 studs from their board, gaps at most 0.43.
- **fe073667, the walk-failure log** (nx-b1-npcwalk3): one WalkFail line per walk, only on the final give-up, with
  floor, retries and step-out (`NpcWalk.reportFail`, `opts.quiet`, `NpcWalk.stepOut`). A walker in a pocket steps out
  before its first plan. b4 moved streets and the club onto it (e278e841).
- **84c3d8b2, the portrait ids:** the user's 11 uploads in Kit.Celeb.Living.Anim, and Kit.Celeb.Card.hold.anim reads
  Kit.Npc.Anim.HoldFoodChest. Play: a held card's LivingView plays its star's pose. The card's hold animation was not
  seen, because the Studio test avatar has no R15 right arm.
- **540a7724, the NPC efficiency findings** (docs/reviews/2026-11-01-npc-efficiency.md A2, A3, A4, B1, B4, B5; not A1):
  - NpcDrive writes speed, WalkSpeed and MoveTo only on change, with a MoveTo refresh;
  - CastFilter keeps one player snapshot per sense tick and excludes the NPC folders;
  - BenchMemo looks a guest's bench up once;
  - TicketGroups and FriendCache are pruned;
  - staff attributes are written only on change.
  Play: walking normal on TestPlace, sitting live in MOONLIGHT.
- **5b3f5410, brief 38, the booking trail:** TrailRules, HostTrail (the server computes the path and sends it to the
  party only) and TrailClient (brass chevrons, still under reduce motion, hidden in photo mode); values in
  Kit.Party.Trail; the user's answers 4-7. With it:
  - M1, the YOUR TABLE marker hidden in photo mode;
  - L5, DeskPanel closing on the DESK prompt's PromptHidden;
  - L7, SeatClient's names and nil checks;
  - DESK publishing EdgeBoxDesk for the hotbar (b3);
  - the LivingView double play (the viewport is parented before the pose loads; a duplicate track is stopped and
    warned).
  Play: book, stray, sit and RELEASE all pass. The photo-mode marker and the single Portrait track were not seen in
  that run.

**Nothing in flight.** Every branch above is fully on main. The worktrees are ../k-bbq-roblox-nx-b1-*. The uploads below are
done: the portrait ids and the hold ids are in Kit.

**Open (new this session):**
- **Live NPC walk slowdown:** parked; the details are under "Open from this session" below. The clock premise was also
  checked: os.clock is monotonic real time (the Luau source), and no walk speed depends on a clock. Leads not yet
  checked:
  - the leg rate not re-applied (Drive.Rate);
  - WalkSpeed set low live;
  - NpcHeft density or physics.
- **ClubLifeDancer looks its bench up twice per sitting** (trySeat and sit), the same pattern as B1. This is the club
  area's (b4's) follow-up.
- **The photo-mode YOUR TABLE marker and the single LivingView Portrait track** are verified by code only. Check them
  in the next Play run that holds a card or a table marker.
- **A1 (anchoring idle dancers)** is not done: it would stop players pushing them, and is a question for the user.
- **HostDesk.luau** is 1,153 lines and NpcWalk 927, and neither is strict. Split each before adding to it.


## This session (items 0-4, 2026-11-01)

**On main (pushed), each with its full suite and gate run:**
- **f8f8d864, item 2, the flying server tray.** Cause: when two servers carried one ticket, `TrayCarry.take` refilled a
  new set into a hand that already held one and `regrip` welded them all to one grip, a growing tray tower. Fixes:
  - one set per ticket per hand;
  - a failed grip sets the trays loose;
  - Staff ends an act whose job is gone (the ticket-id reuse path after a Building swap);
  - `Food.resetTrays` on newBuilding and teardown, releasing trays still on the car through b4's
    `ServiceLift.aboard/release`;
  - a server clocking in drops its trays.
  Play PASS on TestPlace (playtest ae1d26a2). The user's original trigger without a swap or clock-in is unproven; the
  TrayCarry rule makes the tower impossible either way.
- **Item 2, tipsy never wears off:** there was no fault in the code. Decay runs, and resets clear it, client effects
  included. The level was held by real counted sips, and SPINNING took 12-15 min to clear at 180 s. Fixed by brief 37's
  timing (below).
- **9d79d622, 23da0683, 218fdaa0: brief 37 tipsy.**
  - Kit.Food.Tipsy: DecayPeriod 30. The drop to sober clears the shots, so level n is sober n periods after the last
    drink. SettlePeriod 90 for shots below TIPSY (the user's choice (b)).
  - Client `TipsyClient` (studio/player/client): `level`, `decayProgress`, `changed`, `amount` (0..1, the ring meter
    of answers 127-129) and `activeChanged`.
  - Attributes: TipsyDropAt and TipsyShots.
  - Pure `TipsyMuffleRules` (`target`, `step`, `breathe`), `TipsyFxRules.swayPhase` and Kit.Food.Tipsy.Muffle,
    including EchoDelay and EchoFeedback.
  - b3 applies the muffle (listener side, voice included) and draws the indicator ring.
  - The C5 doc, docs/detail-notes/6b/6b3-c5-tipsy.md, is current.
- **7aeb1124: item 4's portrait animations,** 11 Portrait* in studio/anim/out/portraits (`anims/sets/portraits.py`,
  the star-to-pose map in `STAR_PORTRAITS`). Also dj.py now passes Kit through luau_bundle, so `build_anims.py` runs on
  macOS again. Awaiting the user's upload: the ids go in `Kit.Celeb.Living.Anim` (0 until then; cards stand at rest).
- **45ca699a: item 4's living photocards.**
  - Server: `CelebPortraits` publishes each star's rig to ReplicatedStorage.DalbitCeleb.Portraits.
  - New client folder studio/services/ReplicatedStorage/DalbitCeleb: CelebNames, CelebCardFaces (the card design with
    a Screen box), CelebCardPaint, LivingFrame, LivingSchedule, LivingView, LivingCard and HeldCards.client.
  - CelebCard is now strict glue. Values are in Kit.Celeb.Living.
  - Play PASS (playtest af83e5ef).
  - b2 mounts LivingCard in the MOON album (b2-livingalbum). No star has a blink: no closed-eye faces exist.
- **56da20a5: brief 37 answer 94 hold animations** HoldFoodChest and HoldFoodChestLeft in studio/anim/out/tools
  (`anims/sets/tools.py`, holding arm only). Awaiting the upload; b2 plays them (Kit.Food.Tools.Anims.Hold).
- **Item 1:** the party HUD and desk Play passed (playtest a1722c8c), and the captures are in docs/hud-captures/b1-13/.

**Also on main later this session:**
- **25414917, the panel 13 look fixes** (the user's look round):
  - the JOIN picker and invitee card sit left of an open MENU panel;
  - TABLE FOR N has its own attachment (Kit.Party.TablePoint), one pill above DESK;
  - the marker's brass frame and chevron are at least 2 screen px (PartyLayout.stroke, barPx);
  - the desk's unavailable BOOK is at Kit.Party.BookUnavailableTransparency 0.6 (the user's 40%);
  - the picker padding is the spec's 22.
  Measured Play passed (playtest a6520cb2). The chevron rounding fix after it wasn't re-Played.
- **bdd3c02e:** the `FoodBus.collectEmpty` slot, typed `(npc: Model, vessel: Configuration) -> boolean`. b2 fills
  it with Eat.collectEmpty.
- **e9b6dcae, the added bugs** (the user's later scope):
  - RELEASE clears the booker's holds and place at the room's tables (HostRules.clearRoom, strict; brief 29
    item 9);
  - the held card is placed clear of the hand and forearm (CelebGrip, CardHold client; brief 23 item 14);
  - NPC walks round 1 (PostSlots, StandSearch, ArriveSpots, guards' own lift exit points, regroup final spots);
  - Celeb.luau is strict.
  Play passed (playtests a91b2e45 and a969ac43). The held card faces forward since b2's 64e6fc4e
  (HandRules.holdsFood: the food hand IK no longer raises the arm for a card). Brief 22 item 47 (communal seats
  1-4) was already fixed by b2's 619fc3b4. It was checked by rule only: TestPlace's Building has no Communal_* keys.

**Branches waiting at the earlier b1's hand-off (all merged since, see Close-out):**
- **nx-b1-tidy cecffcdc (brief 37 answers 29/81), ORIGINAL SCOPE, FIRST.** Servers tidy empty vessels:
  - `TidyRules` (pure, with `entry`) and `LifeTidy`;
  - the `Service.KIND.CollectEmpties` job, StaffLines, TableJobs `onDone`, LifeJobs `resolve/postAt/dropJob`;
  - Kit.Npc ActTime/JobRoles/StaffAct/Priority.Tidy.
  Vessels are TableItems Configurations tagged Kit.Food.Tools.EmptyTag, with SpotKeyAttribute and their place in
  Kit.Food.Detail.Attr.Pivot. The npc suites pass offline; there has been no heavy run or Play yet. To merge:
  1. b2-37 (Kit.Food.Tools, Eat.collectEmpty filling the slot) lands on main;
  2. merge main into the branch;
  3. one gate and full run (new files need `--rebaseline`, which records them at 0);
  4. a TestPlace move and one Play (a server collects an empty glass at a grill table, a bar and the Sky Garden);
  5. merge.
- **nx-b1-npcwalk2 4a31319b (NPC walks round 2, pushed).** The gate rebaseline is committed ("RATCHET DOWN ONLY ... 4
  entries lowered"); its full suite was still running at the hand-back (log /private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/5a4afeb5-cd12-485b-b05a-ac8076b73778/scratchpad/b1npcwalk2/run.log, a scratch file); rerun it on the next candidate anyway. It holds:
  - Greet fill order, farthest from the door first (FillOrder), with the star walking to front-centre last
    (`Kit.Npc.StarHold` 12 s; guards walk to their back rows first: the director's yes);
  - a leaving party waits up to 30 s for free waiting spots by its lift hall (WaitHold, `Kit.Npc.Waiting.Hold`);
  - guards' lift exits on 2 lines with further rows (GuardExits; b4's option (a));
  - servers leaving UMBRA keep its doors held and the narrow agent (`r.mayBeIn`; suspected cause);
  - a WalkFail line on every Stuck or NoPath;
  - NpcWalk split from 1,526 to 861 lines into NpcCast, NpcSense, NpcApproach, NpcParty and WalkStats, with the API
    unchanged.
  Next: merge main in, rerun as rule 6 says, move TestPlace to the branch and run one Play, then merge. The Play
  checks: Greet with no Stuck, a visit's arrival, guard exits, the star last, the 151 hold, and the new WalkFail lines.
  NpcWalk is still not strict (strict gives 30 diagnostics: its own task).

**Uploads waiting on the user** (done since: the ids are in Kit, see Close-out):
- studio/anim/out/portraits: 11 Portrait* animations. Their ids go in `Kit.Celeb.Living.Anim`; until then every
  living card stands at rest.
- studio/anim/out/tools: HoldFoodChest and HoldFoodChestLeft. The ids go to b2's Kit.Food.Tools.Anims.Hold and
  b1's `Kit.Celeb.Card.hold.anim`. That is one id in two keys today: make one read the other.

**Open from this session:**
- **Live NPC walk slowdown (parked, the director, 2026-11-01).** The user: every NPC walks "VERY slow" in the published
  game, a "Smooth slow glide", with the animation at normal speed. Not reproduced in Studio (TestPlace or MOONLIGHT,
  one player): WalkSpeed 8, displacement per real second about equal to velocity (d/v 0.99), physics 59.9 FPS.
  Ruled out by measurement or reading:
  - the walk code since b59e86d7 (no pacing change);
  - server physics throttling (0 to 50 ms of added server cost per frame: d/v stayed 0.97-1.00);
  - network ownership (every walking root server-owned, none on automatic);
  - tipsy NPCs (the wobbly walk needs 7 shots, levels decay; its speed is about 7.7);
  - formation pacing (2.6% of walking samples at LeaderWait 4.0, 80% at 8).
  Party pace no longer compounds (4417661a).
  Oddity: a client read WalkSpeed 4.00 for two NPCs whose server values were 7.2 and 2.13. The reads were a minute apart,
  not the same instant.
  Not testable through the MCP: a multi-client local server (start_stop_play has no player count). The efficiency
  candidate (nx-b1-effic) cuts per-walker work that grows with players.
- **Slow bartender deliveries to the Sky Garden loungers** (about 12 and 7 minutes in b2's MOONLIGHT run): not
  investigated.
- **NpcWalk.luau is not strict** (34 diagnostics under strict): its own typing task, outside this session's scope.
- **Walk-failure follow-ups:**
  - Ara's Gather (from the DINING_SOBANS[2] cushions, plan 131,156) and Regroup (177.8,163.6 to 152,171.5, venue
    Eclipse);
  - ServerLowerB's walk from a north private room (45.9,211.3 to 63.1,167);
  - servers leaving UMBRA, if `r.mayBeIn` isn't the cause.
  Read the new WalkFail lines from the next Play.
- HostDesk.luau is 1,136 lines and not strict: split it before adding to it. Its hold kinds ("Party", "Join",
  "Book") and HostRules' refusal reasons are still literals.
- CelebRules.tableRect is short along the seat axis (the guard stand search covers it); CelebRules isn't strict.
- CelebRuntime isn't strict and has no declared return type, so Celeb's module type is inferred.
- The held card clears the hand by only 0.016 studs during the walk swing.
- Living cards: no star has a blink (no closed-eye faces exist).
- `LifeState.aboard` and the other lift tables are typed `any` (section-4 step 2 retyping).
- The heart-hands-overhead pose is an arch, with the hands about 0.8 studs apart (R15 arms are too short to meet).


## The area and its files

- `studio/npc`:
  - Life is `Life.server.luau` (wiring) plus the `Life*` modules.
  - The other modules: Machine, Service, Staff, Kitchen, Seating, SeatGroups, Claims, NpcWalk, NpcManners, NpcFormation,
    NpcBody, NpcLooks, Garments, HouseLooks, HouseRules, HostDesk/HostRules and StaffSpeech.
  - FoodBus and StaffBus are shared with b2.
  - The clients.
  - New this session, on wave2 and not yet on main: Crowd/CrowdRules, DinerPoses/LifePoses and `client/NpcNames`.
- `studio/anim`:
  - `build_anims.py` is a thin entry over the `studio/anim/anims/` package (rig, npc, emit, sources, `sets/*`).
  - The package is not Rojo-mapped; only `out/` is.
  - It reads Kit through `studio/gates/kit_source.py`.
- Tipsy lives in `studio/player`, a recorded location exception:
  - `client/Tipsy`, `TipsyFxRules`, `TipsyFx.client`, `TipsyLook` and `TipsyWalk.client`;
  - `TipsyTracker.server`.
- Celebrity visits: `DalbitCeleb`.
- Kit:
  - `Kit.Npc.*`, `Kit.Food.Tipsy` and `Kit.Celeb`;
  - `Kit.ClubLife.SpotInset` and `VoxelSize`, agreed with b4.

## On main

- **f2997757, the b1 landing.** Play-checked on TestPlace (playtest ae8a8f21f6a5c7875). It holds:
  - the tipsy NPC wobbly walk (E4) and the typed NpcBody;
  - LifeCelebParty without `:: any`;
  - the Celeb half of bugs 7 and 8:
    - the photocard hangs below and in front of the hand;
    - Overlap is 3, and a visit sent home or leaving frees its slot;
    - `visit` returns (ok, reason);
    - `Kit.Celeb.ReasonText`;
    - `State.WaitingTable`.
- **84834513, the nine brief-34 animations**, in `studio/anim/out/features34`. The owners accepted every interpretation.
  - For b3: SeatLeanBack, SeatCrossLegs, SeatChinRest and SeatArmOverBack.
  - For b4: OverarmThrow, with a "Release" marker at 0.45 s.
  - For b5: UmbrellaWalk, HandOverHeadWalk, GuitarStrum and GriddleFlip.
- **48599999, section-4 step 13:** the build_anims split. Its regenerated output is byte-identical.

## In flight

Nothing. Brief 36 panel 13 merged to main (3bc1131a, then the fitName cleanup; see its section below). Branch
36-b1-party in ../k-bbq-roblox-36-b1 is fully on main. No Play runs that session: the panel 13 Play checklist below is
for the next director session.

Earlier close-out of 2026-11-01 (unattended session), by b1 (ad5f0820e56e3fc9b):

**Landed on main this session:**
- **c24abed6, wave3.** Play-checked by playtest a34beb2d; full suite 137/0. It brought:
  - visit leave and restart;
  - seated poses, with the runaway-track sweep;
  - the celeb greet spread without guards, guard stands dropped off clear floor, and guards walking out of the lift car;
  - walla through Ambience.walla (step 7a, walla part);
  - StaffSpeech.say with an optional action;
  - Crowd and NpcNames;
  - bug 3;
  - Tipsy's typed requires;
  - the whole-group party-size fix.
- **8f2d827e, the kit fix (with b3's).** Every test loads its own Kit in memory through studio/npc/tests/kitload.luau, the one stub source (`KitLoad.load(kitSrc, stubsHostSrc, Plan)` and `KitLoad.stubs(hostSrc)`). kit.sh is a thin runner. b3's kit_arg.luau and b4's KitShim wrap kitload.
- **6fdefd0f, skyswitch.** Play-checked by playtest a87af723; full suite 137/0; npc, Celeb, Food, Bars, sky and lifts 80/0 after 6b3-b2 merged. It brought:
  - LifeLinks, LifeSetup and CelebPass reading b5's SkyClock and SkyEvent (CelebPass is now strict; CelebRules.nightFraction is retired);
  - LifeDeps' Lifts require typed as LiftsApi;
  - Celeb finding the club folder through ClubNames.

**Parked:**

| Branch | Sha | State |
|---|---|---|
| 31-b1-release | 83a91467 | Bug 6, HostDesk RELEASE. Unblocked now that 6b3-b2 is on main (c45234b6). Merge main, gate, Play, then main. |
| 31-b1-kitatomic | 248e3877 | Dropped, superseded by the kit fix. |

## Brief 36 panel 13 (party HUD and host desk)

On main (3bc1131a and the fitName cleanup). Branch 36-b1-party, worktree ../k-bbq-roblox-36-b1. PartyHud and DeskPanel draw with b3's shared modules:
- HudChips: the picker names (Footer, with the user glyph), CANCEL (Cancel), JOIN and NOT NOW (pair), and the desk's
  120 px BOOK and RELEASE (RowAction).
- HudIcons: the user, door and table glyphs.
- HudLines: the desk rule.
- HudText.Face.World: the marker words (Gotham).

PartyLook keeps only the brass chevron and the brass world label. Pure logic is in PartyLayout and DeskRows (tests
partylayout, deskrows).

- **Follow-ups:**
  - Long names: the Footer chips cut a long name inside their cell (b3's stage 5); names show in capitals (brief 36
    answer 26, no keep).
  - PartyLayout.halves is unused at runtime (HudChips.pair halves); retire it in a later pass.
  - HostDesk.luau writes the remote verbs as literals; read Kit.Party.Verbs at HostDesk's split.
- **Deferred Play checklist** (next director session, against `docs/ui-spec/moonlight-hud/screenshots/13-party-and-desk.png`):
  1. JOIN picker: three equal name columns at the content width of CANCEL, person glyphs, wrap and scroll past
     PickerRows, CANCEL in the grey cancel fill; alone, it reads NO ONE ELSE HERE.
  2. Invitee card: the invite at 18 px, JOIN lit and NOT NOW cancel fill as equal halves; JOIN seats and NOT NOW
     declines; it times out to NOT NOW.
  3. TABLE FOR N prompt in b3's house prompt look (key cap); a press still takes the table.
  4. YOUR TABLE and YOUR SEAT markers: black glass, brass frame, table glyph, brass chevron down. The label's
     centre sits about 0.06 studs higher (the chevron), clear of the tablet. The marker drops once the player sits.
  5. DESK panel at 420 px: title, an 18% rule, a door glyph per room, ROOM 1 to 4 and SOBAN ROOM. The states:
     - free: FREE and BOOK;
     - own room: BOOKED | YOU at full strength with RELEASE lit;
     - another player's room: BOOKED with BOOK unavailable (scripted second participant);
     - free while holding another room: BOOK unavailable.
  6. The glyphs' half arcs (ClipsDescendants clipping a UIStroke) and the table's pill ellipse read cleanly.
  7. The DESK panel still closes on walk-away and when another edge panel opens.

## Play findings

From playtests a34beb2d and a87af723, on TestPlace.

- Open:
  - The longest pose was 18.05 s against 16.6.
  - A pose overlapped an action by 1.74 s. Re-checking a stopped track after its fade would close this.
  - On a second visit, two Greet walks from the lift area (about 80,131) got Stuck.
  - Ryota got Stuck in a lift doorway.
  - Not yet verified that guards end up behind the stars.
- Harness: drive visits and events through the staff remote from the Client. A command-bar require of a game module builds a second runtime.

## Next steps, in order

First, next director session: the brief 36 panel 13 Play checklist (section above). Then the list below, all
unblocked now that 6b3-b2 is on main.

1. Bug 6: land 31-b1-release.
2. Section-4 step 2: typed requires through studio/npc, the Life deps retyping, and LifeDeps typed properly (b4 asked for it, so StaffSpeech.ACTION gets typed; tell b4 when it lands). Fold in DalbitShared PathFind and BuildNames for the doors.
3. Fill b2's `FoodBus.groupFor: ((key) -> Group?)?` from Life's scanned SeatGroups. Group is `{ key, seats, centre }`. FoodTray falls back to stripping "#k".
4. TrayCarry's "delivered without its trays set down" warning has two candidates from b2:
   - (a) Kitchen.update serves a ride-stage ticket before the tray leaves the service car's rack;
   - (b) TrayCarry.take drops and refills a set held but not yet laid.
5. Step 7a, the doors part, after b6's step 8. Then section-4 steps 4, 5, 6, 8, 9, 10 and 11.

## Open items

- Clubbers.nightLeft retires once Streets (b5) moves off it. Its header still says Life uses it.
- LifeState's nightCount and nightCountLooked are unused, and so is LifeNames.Module.NightCount.
- Celeb.luau and CelebRules.luau are not --!strict: they would gain 8 and 9 diagnostics.
- The pose and Greet items under Play findings.

- Life.server.luau's walla comment (about line 155) still describes the direct attribute write.
- HouseRules is not --!strict: 34 diagnostics.
- LifeSeek.regroupStep: guards have no final spot.
- Kit.Npc.WallaModel and WallaAttribute are unread now. Remove them at a b1 turn.

- **From the leave implementer:**
  - GuestSet isn't told when a straggler is despawned at the gather limit.
  - Toast pairs: a leaving or despawned member may leave its toast partner waiting.
  - Strict migration: HouseRules, HostDesk and SeatPrompts.server are not yet `--!strict`. Under strict they show 33, 3
    and 9 analyze diagnostics.
- **b5's ask:** make StaffSpeech.say's `action` optional when `text` is given. b5 passes a dummy action for now,
  StreetNames.Speech.Vendor.
- **Later, with b2:** NPC gestures from Toast and Eat should go through a LifeBodies entry point (for example
  `LifeBodies.gesture`, on FoodBus) instead of the bare Animator.
- The generated DanceBeats.luau and DjGearTimes.luau headers still name `build_anims.py`'s tables, which now live in
  `anims/sets/`. The text was left as it is to keep the output byte-identical.
- HostDesk RELEASE uses a new literal reason, "released", beside "done", "gone" and "timeout". Move them all to a names
  table at HostDesk's split.
- FoodBus keeps one `:: any`, on `FoodBus.kitchen`. It goes in section-4 step 6.
- `Kit.Seats.ClientAttribute` and `Kit.Seats.BodyFolders` are unread at runtime after NpcNames. Remove them at b6's turn.
- `Kit.Npc.WallaModel` and `WallaAttribute` become unread after step 7a.

## Working notes

- Every code change goes to a new `implementer`, and every Play run to a new Sonnet `playtest`. At most five subagents
  run at once.
- Merge origin/main into a branch before its gate or full run, so the run picks up b6's machine-wide lock (346580da).
- On a baseline merge conflict, take the lower count per entry plus the any_casts key, then run `--rebaseline`. Never
  hand-edit beyond that.
- Arm one self-wake that ends only on a DONE or FAIL line. Message the director only for a sha to move, a FAIL, or a
  question.
- New Luau tests run through `studio/gates/luau_bundle.py`, not `luau -a "$(...)"`.
- The brief-34 motion specs and the queued walla contract were kept in /private/tmp/claude-501/b1logs/specs34.md, a
  scratch file; the essentials are copied above.
