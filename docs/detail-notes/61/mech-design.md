# Work in the world: tools for every job but the DJ (brief 61 item 88)

mech-designer, 2026-11-11, final after 3 rounds (ops/ui-loop.md stage 2; judge mech-judge: C+, B+, A-). This is a design only: no code, no Studio,
and nothing gets built before the user answers through the director. Research: `scratchpad/mech-research.md`
(mech-research). Grounding I read for this: README section 35; the DalbitWork headers; WorkHud, WorkPrompts,
WorkHoldPress, WorkCard, LineHud, LineHudView, BarHud and HostHud; `phase2-design.md`, `phase3-design.md` and
`6c-design.md` items 8 to 16; brief 61 items 34, 44, 52, 57, 58 and 74 to 88; the food tools (Hotbar, HotbarRules,
HotbarItem, HotbarRing, HandTools, HandOutline, ToolIntent, InputGate, ToolWorld, ToolActs, ToolDrop, Eat.give);
ClubStickTool; FoodTray, TrayRules, TrayCarry and FoodBus; FrontRules, FrontCoats and FrontSeams; GrillPiece; Kit.Npc.Anim;
and Plan.luau.

The user (item 88): "game play mechanisms other than DJ should leverage traditional roblox game play UI design elements
and tool usage rather than being purely press a button on the screen". The examples the director relayed: "a knife tool
is used on a piece of meat, drinks on carried on a tray tool". Item 76 applies throughout: adult pacing, real depth, no
hand-holding and no childish words.

## 1. Each job today, and the gap

| Job | Today | On screen today | After |
|---|---|---|---|
| COOK and THE LINE | COOK prompt at the TicketRail, one prompt per step at the station, LineHud's ring or bar over the station, and the job card's step chips | the job card; every step is the same E press | five kitchen tools, each step done with its tool on the food at the station; the ticket hangs over the station |
| PASS | the PASS card: PLATES and TICKETS chips, MATCH by two taps, a CALL chip; RUN prompt at the service lift | the whole PASS card | plates stand under the heat lamps and tickets clip to the rail; a CLOTH matches them; a real bell |
| SERVER, LOWER SERVER, RUNNER | TAKE TRAY and DELIVER prompts, carrying nothing (the visible tray is NPC-only, TrayCarry) | none, but nothing is carried | a TRAY carrying the ticket's real boards (TrayCarry's set, as an NPC carries it), set down at the table |
| GLASS, UMBRA, CART, ECLIPSE BAR | MIX prompt opens BarHud: 26 back-bar chips, then SHAKE, STIR or POUR | the whole mixer | a speed rail and wells at each bar; a JIGGER pours, and a SHAKER, BAR SPOON or the JIGGER finishes; drinks leave on the TRAY |
| Tableside grilling | GRILL, TURN and TAKE prompts; a DONE chip on the card | the DONE chip and the card | TONGS used on the very piece; DONE is the tongs set down on the table's rest |
| HOST | GREET prompt; the HOST tablet panel (6c item 14, the user's choice) | the panel, which the user chose | MENUS in hand for GREET; the tablet stays unless the user reopens item 14 (question 7) |
| VIP HOST | WELCOME, SEAT VIP and POUR TOWER prompts | none | GUEST LIST on guests; BOTTLE held on the tower |
| SECURITY | WAVE IN and HOLD BACK prompts | none | SCANNER on the waiting guest; TORCH on the fans |
| COAT CHECK | TAKE COAT and RETURN COAT prompts at the counter | none | HANGER on the guest, and on the right coat on the rail |

So the real screen work is the job card, the PASS card, the mixer and the DONE chip. The prompt-only jobs still change,
because the user's examples are about a tool in the hand used on a thing in the world.

## 2. One frame for every job

**The role kit.** Clocking in (the time clock's prompt and the WORK panel, both unchanged) gives the player the chip's
tools as Tools in their Backpack. Clocking out, leaving, the idle clock-out and a lost shift take them back. A new
character gets them again. One server module owns them: WorkGear (new, ServerScriptService.DalbitWork), made the way
ClubStickTool and ToolWorld make theirs:
- RequiresHandle false, so Roblox's straight-arm pose never plays.
- ManualActivationOnly true and CanBeDropped false.
- The gear attribute (Kit.Food.Tools.GearAttribute, read) set to a new gear value, ToolNames.GEAR.Work. DalbitFood owns
  the hotbar's tones, so its ToolNames holds the value; Kit.luau is show-data-hashed and stays untouched. That value puts
  the tool on the house hotbar in a WORK tone (brass, Kit.Food.Hand.GlowColor, read). It also stops the tool counting
  toward Kit.Food.Tools.Max and tells the food hand to stand down (below).
- The tool's model is welded at the hand's grip attachment (the left for a LEFT-HANDED player), with the house hold pose
  (Kit.Food.Tools.Anims' Hold, read).
- A tool's key (a WorkNames.Tool value) rides on it as an attribute, so the server reads which tool is out.

The tools go into the first free hotbar slots in the kit's order (HotbarRules, unchanged). Every player already has
glowsticks in one slot, so the slot numbers are whatever is free. Kits run from one tool (HANGER) to five (COOK).

**The house hotbar is the hotbar.** Roblox's backpack is off. The house Hotbar (DalbitFood) takes keys 1 to 0, a tap,
the D-pad and B, and work tools appear there as gear. There is no second bar. Roblox equips one Tool at a time, so a work
tool out puts a carried drink away, and the reverse.

**The use press.** A press is the house press the food tools already use: a left click, a tap on the world, or R2
(Kit.Food.Tools.Hotbar.Gamepad's Use). A hold of the same input is a held use. The work client (WorkTools, new,
studio/player/client) reads it while a work tool is out, through InputGate (photo mode, or a click taken by UI, sends
nothing). It finds the target and sends the request the job already takes, through WorkRemotes to JobPress.request and
FrontJobs.press, so every server rule stays where it is:
- Do: the offer's verb and id.
- Hold: a held use's begin.
- Match and Call.

The server checks what it checks today (the offer is current, reach, the step is the next) and one thing more: the
offer's tool is the work Tool the character has out. It reads the Tool's key attribute and never trusts a client claim.

**The food hand stands down.** HandClient keeps every click with no food tool out, and gear counts as no tool out today.
So a knife's click would reach the diner's hand. One rule in the food client fixes it: while a Tool whose gear value is
ToolNames.GEAR.Work is out, HandClient and HandTools take no press and draw no glow. Seated diners never hold work tools,
so their hand is unchanged.

**Targets.** Every offer already has a point (JobRules.offers' `at`). The shared props (below) give each one a part to
aim at. Each prop that is a target has an invisible pick box at least 1 stud across, so a small bottle or a coat is
still easy to hit.
- **Mouse:** the target under the cursor, within reach.
- **Touch:** the target under the tap, within reach. A tap that hits no target does nothing: there is no
  nearest-target assist, so a stray tap never fires a graded step.
- **Gamepad:** you aim with the camera, as with shift-lock. The target is the one the screen-centre ray hits, or else
  the valid target whose centre lies nearest that ray, within reach and within 1 stud of the ray. The right stick picks
  among the bottles in a row; the D-pad stays the hotbar's.
- **Reach:** WorkConfig.StationReach (8) to aim; the server allows StationReach + ReachSlack (12). Both exist today.
- **Outline:** WorkTools makes its own HandOutline (the food hand's module, reused) in Kit.Food.Hand.GlowColor at
  HandGlow's levels. Only the target the use press would take is outlined, one Highlight in all; a wrong match blinks
  two for Client.Flash. The food hand draws nothing while a work tool is out, so a worker's client has at most two
  Highlights live, well under Roblox's 31 (research 1.5).
- **Words:** a small word over the aimed target, the house HudText on a client-only BillboardGui (the bottle's back-bar
  word, the coat's ticket number, the step's word). Touch has no hover, so on touch the word shows on the target just
  tapped.

**A wrong tool, no failing.** The use press with the wrong tool on a target does nothing on the server. It plays the soft
tick the hotbar already uses (Kit.Food.Hand.Sounds.Spot) for that player only, and nothing is lost or locked. The
requirement is never hidden (a Kitchen Masters tester stalled on a knife step no one named, research 1.2): every slip
names each step with its tool (SLICE KNIFE). Nothing equips the tool for the player (item 76; question 3 offers that as
the alternative). Knowing the tool and switching fast is the skill.

**Holds are held uses, not prompts.** THE LINE's held steps (SIMMER, STEAM, BREW) and the tower's pour are a held use
on the target: hold the mouse button, the touch or R2. WorkHoldPress's latch (unchanged) sends Hold at the begin and one
Do at the release or at the cap. LineSteps grades it exactly as it grades a prompt hold today. The server ends every
hold and tells THE LINE either way: graded through the closing Do in reach (LineHooks.step), ungraded through
LineHooks.holdEnded when that Do comes out of reach or the job drops mid-hold (item 150.1). A cook's whole station
runs on one input, and no on-screen button appears on a phone. The work ProximityPrompts retire. WorkPrompts keeps only
the time clock's words.

**Who sees what.** WorkView sends the State to its own player only (WorkView.luau, FireClient). So everything another
player should see is built on the server by one module, WorkProps (new, ServerScriptService.DalbitWork, the FrontCoats
pattern: anchored, CanCollide, CanTouch and CanQuery off except the pick boxes, under one Workspace folder):
- the slips on the rail and over the stations;
- the food on the stations at each step;
- the plates on the pass;
- the bell;
- each bar's rail, wells, mat vessel and finished glass;
- the tong rests at the grill tables.

The carried tray and the hanger's coat ride on server-made welds, as TrayCarry's and ToolWorld's do. Only the outline,
the hover word, THE LINE's guide rims and the bottle word on touch are client-only. WorkProps reads the jobs' server
state (Jobs, the kitchen's rail, the bars' taps), not the State.

**Screen UI that stays:**
- the WORK panel (roles, locks, UNLOCK and PASS);
- the ON SHIFT pill with the role's goal line (items 84, 85, 87; TopStack);
- the house hotbar and the toasts;
- the line the server already sends for a released job or a refusal;
- HostHud (6c item 14; question 7).

Retired: WorkCard (the job card and the PASS card), BarHud (the mixer) and the tableside DONE chip. The DJ's DecksHud,
the Mixer and DalbitMix are not touched.

**Words.** Tool words are upper case and plain: KNIFE, SPATULA, LADLE, CHOPSTICKS, TONGS, CLOTH, TRAY, JIGGER, SHAKER,
BAR SPOON, MENUS, GUEST LIST, BOTTLE, SCANNER, TORCH and HANGER. No middle dot anywhere.

## 3. The jobs

### COOK and THE LINE (Plan.KITCHEN; stations by part name: ButcherBlock, Burner, GreaseLip, FridgeDisplay; the TicketRail)

**Tools (5):** KNIFE, SPATULA, LADLE, CHOPSTICKS (long cooking chopsticks, the Korean line cook's hand tool) and TONGS
(COOK's Grill verb, WorkConfig.luau's Cook chip: `jobs = { Verb.Cook, Verb.Grill }`). WorkConfig.Gear maps each step to
its tool:

| Method (station) | Steps, tools and kind |
|---|---|
| Meat (ButcherBlock) | SLICE: KNIFE on the slab. PLATE: CHOPSTICKS on the plate (ring) |
| Stew (Burner) | ADD: CHOPSTICKS on the pot. SIMMER: LADLE, held on the pot. LADLE: LADLE on the pot |
| Fry (GreaseLip) | FRY: SPATULA on the griddle. FLIP: SPATULA on the piece (gap). PLATE: SPATULA on the plate (ring) |
| Cold (FridgeDisplay) | ASSEMBLE: CHOPSTICKS on the bowl (ring) |
| Rice (Burner) | SCOOP: LADLE on the rice pot (ring) |
| Egg (Burner) | WHISK: CHOPSTICKS on the bowl. STEAM: LADLE, held on the steamer |
| Tea (Burner) | BREW: LADLE, held on the kettle |

**Taking a ticket.** Tickets hang on the TicketRail as paper slips (WorkProps: a thin part with a SurfaceGui showing
the dish's MENU word and the table's number in the house label type), oldest at the left. With any kitchen tool out, a
press on a slip is COOK. The server still takes the oldest Cook job in the cook's zones, as today, so the slip pressed
is only where you reach. The taken slip moves to a clip over the dish's station. It lists the steps with their tools, the
current step lit and the done steps struck through. Anyone in the kitchen, or watching the open kitchen, sees each
cook's slip and food.

**Food on the station.** WorkProps puts a small model of the dish at the station (the dish's MENU model, built
server-side as MenuCardModel builds the cards' models). Each step changes it:
- SLICE turns the slab into strips, with the Cook gesture and a board knock.
- FRY lays it on the griddle with the sizzle.
- LADLE fills a ttukbaegi.
- PLATE moves the plate to the pass.

**THE LINE's timing in the world.** LineRules, LineSteps and LineConfig are unchanged; LineHooks adds holdEnded ("Holds are held uses", above). SIMMER's 3.0 to
3.8 s is the user's, and items 74 and 75 stand.
- **Hold (SIMMER, STEAM, BREW).** The pot reads its own state (WorkProps):
  - from greenFrom, bubbling builds (a ParticleEmitter's rate) and a looping simmer sound rises in pitch;
  - at greenFrom the lid rattles once (a short sound and a 2 degree tilt);
  - past greenTo the steam thickens;
  - past amberTo it hisses.

  These cues come from the server's hold begin. Everyone near sees the same pot, and a cook who learns the rattle can
  play by ear. LineHudView's ring stays for precision, as a thin guide rim on the pot itself, on the cook's client only.
- **Gap (FLIP).** There is no bar. The piece on the griddle browns through the grill's own looks: GrillPiece.look on
  LineRules.flipConfig's class, fed to FoodTone as a diner's piece is (raw, browning, done, charring, burnt). These are
  the same stages LineRules grades. Its sizzle sharpens as it browns, and reading the meat is the skill.
- **Ring (PLATE, ASSEMBLE, SCOOP).** A closing guide rim on the plate's top face: a client SurfaceGui that shrinks to the
  rim once per LineConfig.Rings period, with the green share lit. The press is judged by LineSteps at the server's time
  minus half the ping (item 75).
- **Marks.** A PERFECT dish leaves with a short metallic chime heard near the pass, and LineGlint's sheen shows at the
  table, as built. GOOD and PLAIN make no sound: the absence is the feedback.

ORDER RUSH (LineRush) stays as built, and the crowded rail is the second read.

### PASS (Plan.KITCHEN_PASS; the TicketRail)

**Tools (2):** CLOTH and TRAY.
- **Plates.** WorkProps stands each Ready ticket's plate under the heat lamps at slots WorkConfig.Pass.SlotPitch apart
  along KITCHEN_PASS. Proposed: 2.5 studs, so the pass's 30 studs hold 12 plates, twice RUSH's On of 6. The ticket for
  each hangs on the rail above. The order is JobRules.plates' shuffle with one seed per pass (Jobs today seeds it per
  player), so two PASS workers see one pass. Past 12 Ready tickets, the rest wait as slips on the rail and take the
  next free slot.
- **MATCH.** CLOTH on a plate wipes its rim (the Cook gesture, a cloth sound) and picks it, so its outline stays lit.
  CLOTH on a ticket then sends Match(plate, ticket).
  - Right: the ticket is spiked and the plate slides to the lamps' hot end as the ticket's carry-ready tray.
  - Wrong: both outlines blink and nothing is taken, as today.
- **CALL.** A press with any tool on the brass bell (WorkProps, at the rail's end), by any worker in reach, rings
  LiftDing for everyone near. It marks a tray called for CallGlow (8 s, existing) only when the tray is the player's own
  last MATCH and still on the pass (item 150.2, JOB-R1-6); the called tray's heat lamp brightens.
- **RUN** becomes two presses (a JobPress change): TRAY on a matched lower-floor tray takes the Lift job and the boards
  (Trays, below), then TRAY on the service car's rack at Plan.SVC_LIFT loads it and finishes the job (Kit.Npc.Anim's
  LiftLoad).

### Trays: SERVER, LOWER SERVER, RUNNER and every Carry

**Tools:** TRAY, plus TONGS where the chip has the Grill verb (SERVER, LOWER SERVER, RUNNER).

Life owns the carry: TrayCarry's book of sets, the stacking at the grip hand, the carried flag and Delivered. A player's
tray goes through that same book, so nothing is laid twice. A small StaffBus seam (StaffBus belongs to Life and holds
the house's seams for DalbitWork) exposes it:
- **StaffBus.carry(player, ticketId)** fills the ticket's set (TrayCarry.fill) and holds it in the player's hand:
  TrayCarry's grip and stack, the one-handed Kit.Npc.Anim.CarryTray. Two boards stack on the grip hand as an NPC's do.
- **StaffBus.setDown(player, ticketId)** is TrayCarry's set-down for that hand. FoodBus.setDown runs per board and the
  set is marked carried.
- At the delivery, Life's existing path ends it: TrayCarry.setDown marks the set carried, TrayCarry.delivery(set) says
  Carried, and TrayCarry.finish (header line 53) takes it out of the book, so Delivered fires with carried true.
- **Who steps a player's hand.** StaffBus.carry registers a TrayCarry hand (TrayCarry.newHand) for the player in Life's
  state, keyed by the player. LifeJobs steps it on each Life tick beside the NPC hands: TrayCarry.handStep, with the
  tickets the player's Carry or Lift holds now (from DalbitWork through StaffBus) and the player's grip hand in place of
  gripOf(npc). When the player's job ends by any path (finished, released after HoldSeconds, clock-out, leaving), the
  next step lets the set go by TrayCarry's own rule.

The presses:
- **Pickup props, whoever matched.** WorkProps stands a carry-ready tray prop at the pass's hot end for every open
  main-floor Carry, and a glass prop at the bar's pickup point (GLASS_BAR_PICKUP, UMBRA_BAR_PICKUP, CART_BAR_PICKUP,
  SERVICE_BAR_PICKUP) for every open bar-lane Carry, whether a player or an NPC matched or mixed it. A prop goes
  as soon as anyone, player or NPC, takes that Carry: the NPC's own TrayCarry fill takes over from the prop.
- **TAKE TRAY on the main floor:** TRAY on a carry-ready tray prop at the pass. The server takes the oldest ready Carry
  in the player's zones (JobPress, as today) and calls StaffBus.carry.
- **TAKE TRAY on the lower floor:** TRAY on the tray on the service car's rack at the pickup. StaffBus.unload takes it
  off the rack as today, and StaffBus.carry holds that existing set. trayFor is never called a second time.
- **DELIVER:** TRAY on the ticket's table. Its top is the target, and the word over it is its number. The server
  finishes the Carry and calls StaffBus.setDown, with the TraySetDown gesture.

While empty, the TRAY tool shows its own walnut board (Kit.Food.Models.Tray), and that board hides while a set is
held. Carrying restricts nothing: the player walks, sprints, jumps and rides lifts. **Putting the TRAY away keeps the
job.** The set stays the player's until DELIVER or HoldSeconds: stowed, its trays ride hidden inside the Backpack's TRAY
Tool (parented there, welds kept), and equipping the TRAY again brings them back to the hand. A hotbar slip never loses
a trip. While a set is in hand, Kit.Npc.Anim's CarryTray plays in place of the tool hold pose, never both on one arm;
the shared hold pose (section 7) yields to it. A stowed set is
skipped by TrayCarry.handStep (the player's hand is stepped only while the TRAY is out), so the step never welds it back
to the hand; equipping the TRAY again lets the next step grip and stack it. A tray never spills. HoldSeconds (45) and the release line are unchanged, as for a
held tray.

### Tableside grilling (GRILL FOR GUESTS; brief 61 item 57)

**Tool:** TONGS (steel, Kit.Food.Hand.Tools.Tongs' size, read).
- **Start:** TONGS on a table's grill where TablesideHooks.offerable says so (an unrequested visit) or at a requested
  table (REQUEST GRILL, unchanged).
- **TURN and TAKE are on the piece the player aims at.** JobRules.offers makes one TURN or TAKE offer per piece that may
  turn or be taken, its id carrying the piece's id. So Do stays (verb, id) and WorkArgs' check is unchanged.
  TablesideHooks.Can becomes `{ turn: { string }, take: { string } }`, the piece ids. TablesideHooks.turn and take, and
  the binder in DalbitTableside, gain the piece's id, which FoodGrill.turn(key, id, actor) already takes
  (phase3-design). A press on a piece that may not turn just ticks. These per-piece offers exist only for the held
  visit's table (TablesideHooks.can(key) for the visit's key, as JobRules.offers' held branch builds today), so a busy
  floor never sends every grill's pieces; with no visit held there is one GRILL offer per startable table, as today.
- **TAKE** sends the piece to a diner's plate as FoodTableside chooses (the requester first), with Kit.Npc.Anim's
  TongsPlace. TURN plays TongsFlip.
- **DONE:** TONGS on the table's tong rest. The steel rest is a WorkProps model, shown while the player holds a visit
  there. This replaces the card's DONE chip, and pressedDone is told as today. The visit still ends by itself after 3
  pieces (GrillFor.Pieces) or IdleSeconds, as answered.
- **Timing** reads from the pieces' own colours, as a diner reads it. A PERFECT piece (LineRules.pieceMark) chimes as
  it leaves the grill.
- The diner keeps the grill. Their hand still places, turns, cuts and takes, and a staff press on a piece the diner
  lifted misses.

### Bars: GLASS BAR, UMBRA BAR, CART, ECLIPSE BAR

**Tools (4):** JIGGER, SHAKER, BAR SPOON and TRAY.

**The rail and the wells.** WorkProps builds them at each bar, along its back counter:
- GLASS: Plan.BACK_BAR.
- UMBRA: UMBRA_BAR's back edge.
- CART: CART_STRIP.
- ECLIPSE: SERVICE_BACK, the club's service bar, where ClubBartender posts (Kit.Npc.Staff post ServiceBar).

They hold WorkConfig.Bar.BackBar's 26 items, in its order, as what each really is:
- 19 bottles on a speed rail: soju, beer, makgeolli, bourbon, gin, dark rum, campari, walnut liqueur, champagne, soda,
  citrus, grapefruit, yuja, omija, pear, butterfly pea, honey, black sugar and jujube.
- 4 jars: black sesame, cream, charcoal and the barley-tea urn.
- 3 wells: an ice well, the garnish tray and STACK (the coupe stack for the tower).

The bottles stand in two tiers of 10 and 9, each at min(1.2, run / 10) studs. Proposed: 1.2 gives a label readable from
the bar's front; the CART's 10-stud strip falls to 1.0. Behind them sit the jars and wells. Each bottle is coloured as
its liquid. Its word is the hover word (above), because a label that small can't be read. Each bar also gets a mat at
its lane's counter point, with one mixing vessel on it, and a drip tray.

**Mixing.** 6c item 11 holds: taps first, then SHAKE, STIR or POUR, and a wrong build still makes a drink that looks off.
1. **The first pour takes the order.** The JIGGER's first press on a bottle, jar or well does what the MIX prompt's Do
   does today: it takes the lane's Plate job, or claims the oldest ECLIPSE order (FrontJobs.claimOrder). With neither
   open, it starts free mixing.
2. **Taps live on the server.** The wire form: a JIGGER press on a bottle, jar or well sends a new request, Tap (a: the
   item's WorkConfig.Bar.BackBar key). WorkArgs checks that it is one of BackBar's keys, and the server checks reach to
   the bar's counter point (p.counter, as Mix does today). The bar needs no per-bottle offers. The taps live in the
   player's record as PlayerJob.mix.taps (JobTypes.Mix gains `taps: { string }`). They clear on the finish, on Dump, at
   clock-out (jobs.stop), when HoldSeconds releases the job and when the player leaves. A free mix holds no job, so its
   taps also clear when the player walks past the server reach of the counter (StationReach + ReachSlack). Tap and Dump
   take WorkArgs.acts' Limiter gaps: Tap 0.3 s (proposed: under the Pour gesture's length, so a fast bartender's 4 to 6
   pours are never refused, while a flood is cut) and Dump 1 s (proposed: one dump at a time). The vessel on the mat fills with that colour for
   everyone, with a pour gesture (Kit.Npc.Anim's Pour) and a glug. A word over the vessel lists the taps so far.
   MaxTaps is 6 (existing); a seventh press ticks. A press on the drip tray sends Dump (no arguments): the vessel empties
   and the order stays taken.
3. **The finishing tool is the method.**
   - SHAKER on the vessel: Shake, a shake gesture of 1.2 s (WorkConfig.Bar.ShakeSeconds, proposed: two hard throws, long
     enough for the room to see).
   - BAR SPOON on the vessel: Stir, StirSeconds 1.6 s (proposed).
   - JIGGER on the vessel: Pour, built in the glass, no wait.
   The finishing press sends Mix (b: the method; a: none now), and the server mixes the held taps. WorkArgs' Mix check
   changes from (a: a list of taps, b: a method) to (b: a method) and gains Tap and Dump; its test (tests/args.luau)
   changes with it. Close's Panel.Mix retires with BarHud.
4. The server judges as today (JobRules.mix: Right, Off or Cloudy; no failing). The glass on the mat shows the result:
   Off is the wrong colour and Cloudy is clouded.

**Orders and specs.** A lane's order prints as a slip on the bar's rail with the drink's name only. Recipes are not on
the slip (no hand-holding). A SPEC card stands on the bar, a small framed card whose SurfaceGui lists the house recipes,
read in the world. Learning the specs is the bartender's skill (question 2).

**Drinks leave the bar on the TRAY, always.** A lane's finished drink finishes its Plate job as today, and its Carry is
posted at the bar's pickup (GLASS_BAR_PICKUP, UMBRA_BAR_PICKUP, CART_BAR_PICKUP, SERVICE_BAR_PICKUP). TRAY on the glass
takes the Carry through StaffBus.carry, as for food. At ECLIPSE, TRAY on the glass and then on the waiting guest serves
the order (FrontJobs.served).

**The user's example, end to end.** A GRAPEFRUIT SOJU is ordered from a tablet place:
1. The slip prints at the GLASS BAR.
2. JIGGER on soju, then on grapefruit: the vessel fills pale pink.
3. JIGGER on the vessel: Pour. The glass stands on the mat looking Right, or wrong-coloured if a wrong bottle went in.
4. TRAY on the glass: the drink rides the tray across the room.
5. TRAY on the place: it lands at the seat.

The look rides the ticket's payload (Bar.LookKey "workLook", JobPress). Nothing reads that key today (grep: only JobPress
and WorkConfig), so FoodTray and FoodLay must read it, and the Off or Cloudy glass shows on the tray and at the table. This
is a food-side change, listed below.

**Free mixing** (no order): the drink goes to the bartender as a drink Tool (Eat.give, the path that hands a full drink to
a player as a glass tool). It is theirs to drink, set down on a table or drop, under their own carry limit.

### HOST (Plan.HOST_DESK)

6c item 14 is the user's: "Pick on the tablet", against the rec of lighting the tables and the party following the host.
The pick stays on the desk's tablet (HostHud, unchanged).

**Tool:** MENUS (a stack of leather menus).
- **GREET:** MENUS on the arriving party at the desk (StaffBus.greet), with the Bow and the line, as today.
- **The tablet:** MENUS on the desk's tablet opens HostHud. This replaces the tablet prompt for the host only; the DESK
  prompt for everyone else stays. When a table is picked there, the host plays Kit.Npc.Anim's Tablet.
- Question 7 asks whether item 88 reopens item 14.

### VIP HOST (Plan.VIP_LEDGE; the ECLIPSE VIP booths)

**Tools (2):** GUEST LIST (a black leather clipboard) and BOTTLE (champagne).
- **WELCOME:** GUEST LIST on a guest stepping onto the ledge, once per guest as today, with the Bow.
- **SEAT VIP:** GUEST LIST on the VIP-pass request's guest at the counter. FrontSeams.seatVip picks the free booth, as
  today (item 21).
- **POUR TOWER:** BOTTLE, held on the booth's coupe tower (Tower's stack and pour, with Kit.Npc.Anim's PourTwoHanded and
  the existing cascade). The hold's length is the pour's own, not a skill bar. The house still stacks it after
  AutoSeconds (20) when no VIP host is on.

### SECURITY (Plan.SECURITY_PODIUM)

**Tools (2):** SCANNER and TORCH.
- **WAVE IN:** SCANNER on the guest waiting at the podium: a beep and a green light on the scanner, then the guest walks
  in (the existing wave in). The guest still walks on by itself after AutoSeconds (20).
- **HOLD BACK:** TORCH on a celebrity visit's fans. The beam sweeps them and they step back (Celeb.holdBack, once per
  visit, as today). Nothing touches, moves or blocks a player.

### COAT CHECK (Plan.COAT_CHECK; FrontCoats' rail)

**Tool:** HANGER. The server keeps its rules: FrontRules.hang puts a coat on the first free hook under the counter's
next ticket, and FrontRules.lift returns a coat by its ticket.
- **TAKE COAT:** HANGER on the guest at the counter. The coat comes off the guest and hangs on the first free hook, with
  its ticket tag (FrontCoats, built). It takes one press, so there is no held coat to lose at clock-out.
- **RETURN COAT:** the returning guest holds up their stub (a small server BillboardGui with the ticket's number at the
  guest's hand). HANGER on the coat with that tag returns it. The RETURN offer's point moves from the counter to that
  coat's hook (a FrontJobs change). HANGER on any other coat ticks and nothing moves. Finding the number on a full rail
  is the job's skill; the hover word shows each coat's number.
- Players who are guests keep their GIVE COAT and RETURN COAT prompts.

## 4. Gestures, models and sounds

- **Tool models:** built from parts at run time by WorkGear from WorkConfig.Gear, a few parts each. Sizes and finishes
  are read from Kit.Palette and existing Kit.Food sizes. There is no mesh upload and no Build change.
- **Gestures:** mostly the staff animations already uploaded in Kit.Npc.Anim (read only):
  - Cook (chop, stir, wipe, the station work);
  - Pour (bottles, the jigger);
  - PourTwoHanded (the tower);
  - CarryTray, TraySetDown, LiftLoad and LiftUnload (trays);
  - TongsFlip and TongsPlace (the griddle and tableside);
  - Tablet (host);
  - Bow (greet and welcome).

  Two are new: WorkShake (the shaker's throws) and WorkPoint (the scanner and the torch). They are generated by
  `studio/anim/build_anims.py` into `studio/anim/out/work` and held for the brief's one upload request. Their ids go in
  WorkConfig.Gear, not Kit. Until they are uploaded, the gesture is skipped (warned once), so nothing waits on them.
- **Sounds:** the house's own where it has them (the sizzle, LiftDing, the hand's tick, the glass clinks). The new ones
  (board knock, lid rattle, glug, shaker, scanner beep, PERFECT chime) come from Roblox's licensed library with no
  upload. The builder picks them and the Play run judges them, as HYPE's cheer was judged (item 56).

## 5. Inputs

| | Keyboard and mouse | Touch | Gamepad |
|---|---|---|---|
| Pick a tool | the hotbar's keys | tap its slot | D-pad left and right |
| Put it away | the same key again | tap the slot again | B |
| Use on a target | left click | tap the target | R2, aimed with the camera |
| A held step (SIMMER, the tower) | hold the left button | hold the touch on the target | hold R2 |
| Pick among a row (bottles, coats) | the cursor | the tap | the right stick moves the aim |

These are Roblox's own inputs and the hotbar's. Photo mode stands work input down, as InputGate does for the hand.

## 6. The rest of the floor

- **Other players see real work.** A cook chops at the block and the stew bubbles. A server crosses the room with the
  actual dishes on a tray. A bartender's vessel fills colour by colour. A coat goes up on a numbered hook. The props and
  the welded tools are server-made, so every client draws them. A diner can follow their order from the slip on the
  rail to the plate on the pass to the tray in a server's hand.
- **No player is restricted.** Nothing a worker does blocks, moves or touches another player, as with every front job
  today. Stations, counters and tables have no locks. Props take no collision, diners keep their grill, and guests who
  are players keep their prompts.
- **NPCs share every queue, as today.** An NPC takes what no player holds (Service.take). HoldSeconds and CoverSeconds
  are unchanged. NPC staff keep their own trays (the same TrayCarry book), and NPC guests react only where they already
  do. A tray an NPC takes leaves the pass's props just as a player's does.

## 7. Modules and seams

**Behavior and invariants kept:** every grading and job rule. JobRules (match, mix, plates, cookMethod), LineRules,
LineSteps, LineConfig, LineHooks, TablesidePress' flow, TablesideRules, FrontRules, FrontSeams, WorkHost, HostHud and
the remotes keep their meaning. The press a tool sends is the press a prompt or chip sends today, apart from the changes
listed below.

**New (DalbitWork):**
- `WorkGear` (server): makes, gives, reissues and takes back the role's Tools and welds their models. The hold pose is
  not written twice: ToolWorld's world.holdPose(char, on), with its stow-and-equip-in-one-frame rules, moves into one
  small shared DalbitFood module (ToolPose), which ToolWorld and WorkGear both call. CarryTray takes precedence while a
  set is held. JobPress reads the tool out through it.
- `WorkProps` (server): the shared props of sections 2 and 3, from the jobs' server state.
- `WorkGearRules` (pure, ReplicatedStorage.DalbitWork): a step or verb to its tool, and a target pick from candidates (a
  ray hit, then the nearest centre to the ray). Offline tests.
- WorkConfig.Gear: each chip's tools, each tool's parts, word, gesture and grip, Pass.SlotPitch, Bar.ShakeSeconds and
  StirSeconds, the rail's tiers, and the two new gesture ids.
- WorkNames.Tool: the tool keys.

**New (client):** `WorkTools` (studio/player/client): the use press, the aim, the outline through HandOutline, the hover
word, the guide rims, and the held use through WorkHoldPress. It uses WorkGearRules, so no second rules module.

**Changed:**
- DalbitWork:
  - JobRules.offers: each offer names its tool; tableside makes one offer per piece.
  - WorkNames.Request (Tap, Dump) and WorkArgs (Tap, Dump, Mix's new shape; tests/args.luau); JobTypes.Mix (taps).
  - JobPress: the tool check; Carry and RUN through StaffBus.carry and setDown; RUN as two presses; Mix as one tap
    at a time with the finishing method; the first tap taking the order.
  - Jobs: the pass's seed per pass; no card or pass fields in the view.
  - FrontJobs: RETURN COAT's point at the coat.
  - TablesideHooks and TablesidePress: piece ids.
  - WorkPrompts: the clock's words only.
  - WorkHud: no WorkCard and no BarHud.
- LineHudView: the guide rims on the pot and the plate, client-only; FLIP's bar removed.
- DalbitTableside's binder: piece ids into FoodGrill.turn and take.
- studio/npc:
  - StaffBus: carry and setDown, over TrayCarry, whose rules are unchanged.
  - LifeJobs: a player's TrayCarry hand stepped each tick beside the NPCs', with the player's grip hand.

  These files are not in numerics_manifest.json; the manifest's npc files are ClubSpots, Clubbers, Garments,
  HouseLookData, NpcBody, NpcDrive, SeatPrompt, StaffLines and the client NpcNames.
- DalbitFood:
  - ToolNames: GEAR.Work.
  - ToolPose (new, small): the hold pose ToolWorld plays today, now shared with WorkGear; ToolWorld calls it.
  - HandClient and HandTools: stand down for it.
  - HotbarItem and HotbarRing: the WORK tone, its value passed in as GearDance is.
  - FoodTray and FoodLay: a drink's Off or Cloudy look from Bar.LookKey.

**Retired:** WorkCard, BarHud and the tableside DONE chip.

**Not touched:**
- DalbitMix, Decks, DeckHooks, DecksHud and the DJ chips;
- Kit.luau, Plan.luau and every file in numerics_manifest.json (all new values are WorkConfig's, LineConfig's or
  TablesideConfig's);
- `studio/build` (every new model is made at run time).

**Slices, each one delivery with one Play run:**
1. The frame (WorkGear, WorkTools, the stand-down, the hotbar tone, WorkGearRules), with the kitchen (COOK, THE LINE,
   PASS) and the trays (servers, runners, StaffBus.carry).
2. The bars (the rail and wells, the mixing flow, drinks on the TRAY, the look at the table).
3. Tableside, the front roles and HOST's MENUS.

If the user wants to cut scope, slice 3 goes first. The two large pieces, WorkProps and the StaffBus and LifeJobs
player-hand seam, are each briefed as their own implementer sub-task.

**Verification:**
- Offline tests for WorkGearRules (tool per step, the aim pick, a wrong tool), the tool check and the tap-at-a-time Mix
  in JobPress's test, TrayCarry's player hand in its test, the per-piece offers in JobRules' test, and the drink look in
  FoodTray's test.
- The code-quality gate, with new files at 0 diagnostics.
- One Play run per slice (playtest), with a scripted second participant checking that the other player sees the
  slip, the stew and the tray's pieces.

## 8. Numbers

| Value | Number | Source or reason |
|---|---|---|
| Aim reach | 8 studs | WorkConfig.StationReach, existing |
| Server reach | 12 studs | StationReach + ReachSlack (4), existing |
| Pick box, smallest | 1 stud | proposed: a coat or bottle is easy to hit; a bottle at 1.0 to 1.2 pitch keeps its own box |
| Gamepad aim tolerance | 1 stud from the screen-centre ray | proposed: one bottle's width, so a neighbour never steals the pick |
| SIMMER, STEAM, BREW bands | SIMMER 3.0 to 3.8 / amber to 5 / cap 6.2 | the user's (item 52), items 74 and 75; LineConfig |
| Ring periods | 1.6 s (PLATE, ASSEMBLE), 1.4 s (SCOOP) | LineConfig, unchanged |
| Pass slot pitch | 2.5 studs, 12 plates | proposed: KITCHEN_PASS's 30 studs, twice RUSH's On (6) |
| Bottle pitch | min(1.2, run / 10) studs, tiers of 10 and 9 | proposed: 19 bottles, readable from the front, 1.0 on the CART |
| MaxTaps | 6 | WorkConfig.Bar, existing |
| Tap and Dump rate gaps | 0.3 s, 1 s | proposed: a fast pour never refused, a flood cut |
| ShakeSeconds, StirSeconds | 1.2 s, 1.6 s | proposed: the gesture's length, seen by the room; Pour has none |
| Lid rattle tilt | 2 degrees | proposed: visible at the station, not a cartoon jump |
| CallGlow, Flash | 8 s, Client.Flash | existing |
| HoldSeconds, CoverSeconds, AutoSeconds, GuestFloorSeconds | 45, 90, 20, 120 | existing |
| Tools per kit | 1 to 5 | the jobs: COOK has five (Cook and Grill) |

## 9. Questions for the user (recommended first)

1. **THE LINE's guides.** Recommended: world cues first (the pot bubbles and rattles, the meat browns), with a thin guide
   rim on the pot and on the plate for precision, and FLIP's bar dropped so the cook reads the meat. Or: world cues only,
   no rims. Or: keep today's floating rings and bar beside the cues.
2. **Bar recipes.** Recommended: the slip names the drink only, and a SPEC card on each bar lists the house recipes. Or:
   the recipe on the slip, as the mixer's hint does today. Or: no recipes anywhere.
3. **A wrong tool.** Recommended: nothing happens but a soft tick. Or: the right tool comes out on its own (faster, less
   skill).
4. **Free-mixed drinks.** Recommended: the bartender gets the drink in hand, to drink, set down or pass along by putting
   it on a table. Or: free mixing makes nothing anyone can drink.
5. **Owned tongs.** Recommended: staff steel tongs for everyone on shift (a uniform tool). Or: the TONGS tool shows the
   player's owned TONGS cosmetic (JADE TONGS).
6. **Gestures.** Recommended: reuse the uploaded staff animations and add two (WorkShake, WorkPoint) to the brief's one
   upload request. Or: reuse only, so the shaker and scanner have no gesture.
7. **HOST: the tablet or the room?** Recommended: keep the tablet pick you chose in 6c item 14, opened with MENUS. Or:
   item 88 replaces it with reservation cards on the desk and tagged free tables, close to the lit tables you turned
   down then.
8. **Two tickets on one tray.** Recommended: one ticket per TAKE TRAY for now. Or: a server may take a second ticket for
   the same zone onto the stack (TrayCarry already stacks two for NPCs), the full-load reward other restaurant games use
   (research 1.3).
