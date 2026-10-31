# 6c2 plan: shifts and roles (builder5)

Brief 25 item 7, from `docs/detail-notes/6c-design.md` decisions 1-15. Party seating and private-room booking
(decisions 32-33) are builder1's brief 29; 6c2 gives the host role the HostDesk seam builder1 agreed (below). Offline
only until the director releases MOONLIGHT for 6c. This note is the contract between the slices; DECISIONS gets its
decisions at the record step.

## Modules and owners

All new files are builder5's, in a new feature folder `DalbitWork` (Rojo maps it with no project change), plus clients
beside the other HUDs.

| Module | Where | What |
|---|---|---|
| `Kit.Work` | one marked block in `studio/build/Kit.luau` | every value: the chips and their roster names, uniforms, the clocks, the timers, cook steps, the back bar and recipes, the pass, DECKS, the client contract |
| `WorkRules` | `ReplicatedStorage.DalbitWork.WorkRules` (pure) | chips from Kit.Work and Kit.Npc.Staff (OPEN/FULL), the shift book, the idle rule, the hold and cover timers, a job's stat |
| `JobRules` | `ReplicatedStorage.DalbitWork.JobRules` (pure) | a ticket's cook steps, the pass's match and call, a drink's mix and how it looks, the host's greet and pick |
| `DeckRules` | `ReplicatedStorage.DalbitWork.DeckRules` (pure) | NOW PLAYING's time, NEXT, the crossfade's range, the pads' and HYPE's gaps |
| `Work` | `ServerScriptService.DalbitWork.Work` (Script) | the time clocks, the WORK requests, clock in and out (StaffBus), uniforms, the idle clock-out, the profile's shift events, the HostDesk hook |
| `Jobs` | `ServerScriptService.DalbitWork.Jobs` (ModuleScript) | a player's jobs on 6b's queue: take, step, finish, release, cover |
| `Uniform` | `ServerScriptService.DalbitWork.Uniform` (ModuleScript) | the role's piece over the player's own outfit |
| `Decks` | `ServerScriptService.DalbitWork.Decks` (ModuleScript) | the DJ's DECKS on the zone's playlist |
| `WorkHud` | `studio/player/client/WorkHud.client.luau` | the WORK panel, the ON SHIFT pill with CLOCK OUT, the job card, the station prompts |
| `BarHud`, `HostHud`, `DecksHud` | `studio/player/client/` | the bar's mixer, the HOST tablet panel, the DECKS panel |

Tests: `studio/services/ReplicatedStorage/DalbitWork/tests/` (work.luau, jobs.luau, decks.luau), run as the profile tests
are (`-a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"`); `studio/npc/tests/kit.luau` cross-checks
the chips against the roster; `studio/npc/tests/staffbus.luau` the book's name filter.

## The hooks into 6b, and the exact Life, Staff and Service edits

`FoodBus.kitchen.q` is 6b's one Service queue and `Kitchen.update` moves a ticket on after any taker's
`Service.finish`, so a player's jobs need no Life code: `Jobs` takes, finishes and releases on that queue, with the
Player as the taker key. Table places come from `ServerScriptService.DalbitFood.Tables` (`partOf`, `anchorOf`,
`seatsOf` by the ticket's key). Life fills three seams on `StaffBus` (its ModuleScript is 6c's, builder5's):

1. `StaffBus.clockIn(taker, names) -> npcName?` replaces `clockIn(taker, role)`. `names` is the chip's set of roster
   names (Kit.Work). Life looks through every staff record (`staff`, not only `servers`) for one not retired whose
   name is in the set, and retires it by its kind:
   - a queue worker (`r.m`: servers, cooks, the pass, lane bartenders) as today: its jobs given back, a fresh machine,
     a walk to its floor's service door, parked;
   - a posted worker (the host, the hall DJ, coat check, security, the VIP host, the bartenders without a lane): its
     work loop pauses (`workLoop` waits while `r.retired`), it is unheld, walks the same way (a walker loop started once
     for it) and is parked. The host's `host.npc` is nil while it is parked.
   nil when none is free: the chip is FULL then and the WORK panel never offers it, so a nil means the roster has no
   such NPC spawned (a missing post) and the player still clocks in.
2. `StaffBus.clockOut(taker)` as today, and for a posted worker the walk back ends held at its post with its loop
   running again, the host's `host.npc` restored.
3. `StaffBus.greet(taker) -> size?`: while the host is retired, `hostStep` does not run the timed greeting; the player's
   GREET takes the head of the host's queue that is still waiting (a party in Greet, or a player still in reach), sends
   the party Greeted, plays nothing (the Work server plays the bow and fires the house's HostLine over the player) and
   returns the party's size (0 for a player). An ignored arrival keeps Machine's GreetWait: the party seeks its own
   table after it (the colleague picking it up, decision 4).
4. `StaffBus.unload(ticketId)`: a player took a lower-floor tray's Carry at the service lift's pickup on 150: the tray
   comes off the car's rack as for a server there (`Food.toUnload`).
5. `StaffBus.postOf(name) -> at, pickup` and `StaffBus.liftLoad() -> at`: where the house built the entry's NPC to
   work (its post's stand, its pickup) and where a Lift job loads the car on 151, as world points, so the player's
   prompts stand where the NPC worked and Life stays the one owner of those places.

Staff.luau and Service.luau: no edits. The Life edits are listed exactly in the report and the commit.

## The roles (decision 3) as WORK chips (decision 5)

A chip covers a set of roster entries (Kit.Npc.Staff names), never a role string, since one role spans posts. A chip
is FULL when every entry in it is held by a player (StaffBus's book) or not spawned; picking it clocks in for the first
free one. The player then works as that entry: its role, zones, pickup and runner flag (decision 3's "replaced by one
player", so FULL, zone coverage and the pickup follow from what exists).

- KITCHEN: COOK (CookA, CookB), PASS (PassCook)
- FLOOR: SERVER (ServerSouth, ServerNorth, ServerTerrace, ServerEastWing), LOWER SERVER (ServerLowerA-D), RUNNER
  (ServerFloater, ServerDining: the roster's runners)
- BARS: GLASS BAR (GlassBartender, GlassBartenderB), UMBRA BAR (UmbraBartender), CART (CartBartender, once 6b2's roster
  is on main; a chip whose names have no roster entry is left out)
- CLUB: ECLIPSE BAR (ClubBartender, ClubBartenderB), HALL DJ (HallDj), ECLIPSE DJ (Hina's deck; not a house NPC, one
  seat, FULL while an event is on, decision 13)
- FRONT: HOST (Host), VIP HOST (VipHost), SECURITY (Security), COAT CHECK (CoatCheck)

The role string the profile counts (`Shifts.clockIn(player, role)`, HEAD CHEF's `shifts = "Cook"`, SELECTA's "Dj") is
the entry's roster role; ECLIPSE DJ counts as "Dj".

## Each role's jobs

Every job: a ProximityPrompt made on the job holder's client only (WorkHud, from the State the server sends), the press
sent as a Request, checked on the server (the right step, in reach of the station), 5 MOON a job (Shifts.job) and its
stat. Steps are taps; SIMMER is a hold (decision 8).

- COOK (decision 8): COOK at the ticket rail takes the oldest Cook job in the kitchen zone (`Service.takeAs`, role
  Cook). The job card lists its dish and steps; each step's prompt stands at its station, found by name in the built
  kitchen: SLICE at the butcher block, ADD, SIMMER (hold), LADLE, WHISK, STEAM, SCOOP and BREW at the ranges, FRY,
  FLIP and PLATE at the griddles, ASSEMBLE at the cold station (the line's fridge bays). Steps are by menu item when
  the ticket carries a player's basket (`payload.basket`), else by kitchen class (an NPC party's ticket): MeatSet SLICE,
  PLATE; Stew ADD, SIMMER, LADLE; Plate FRY, FLIP, PLATE. A ticket with several items cooks its slowest class's item
  (the ticket's Cook job is one job for all, as the NPC cook's). The last step finishes the job.
- PASS (decision 9): plates land under the heat lamps as today (the pass's Plate job). The PASS card shows the lamps
  (the Ready tickets as plates) and the rail (their tickets with table numbers). Tap a plate, then its ticket: a match
  takes and finishes that Plate job; CALL rings the bell at the pass and lights the tray (the Plated tray's Carry is
  posted by Kitchen.update; the call marks it for the servers' cards). A wrong match flashes and nothing is taken.
  RUN (load the service lift) is also the pass's (Lift jobs, as the NPC pass).
- SERVER, LOWER SERVER (decision 10): TAKE TRAY at the pass (main) or at the lower service lift's pickup (lower) takes
  the oldest ready Carry in the entry's zones (skipping a waiting one); DELIVER at the ticket's table finishes it.
  Order, Bill, Visit, refills and grill help stay NPC jobs (the other servers keep them).
- RUNNER: RUN at the service lift on 151 (Lift jobs) and TAKE TRAY / DELIVER as a server, in the main zones.
- GLASS BAR, UMBRA BAR, ECLIPSE BAR, CART (decision 11): their bar's lane jobs (Plate: MIX, then Carry: DELIVER to the
  seat). MIX opens the mixer: the ticket's drink, the back-bar set as taps, then SHAKE, STIR or POUR. The right taps and
  method make the drink; any other makes a drink that looks off (JobRules.mix: wrong colour or cloudy), served all the
  same (no failing). On main today no bartender has a lane (6b2 gives them), so the bars' drinks go the kitchen's way
  and a bar chip's queue is empty until then; the mixer still opens for free mixing at the bar with no job.
- HOST (decision 14): GREET at the desk (StaffBus.greet: the bow and the line) for the next arrival. Player parties'
  tables are picked on the HOST tablet (builder1's HostDesk, below). guestsSeated counts one a greeting or a pick.
- HALL DJ, ECLIPSE DJ (decisions 12-13): the DECKS panel, below. tracksPlayed counts a NEXT that plays.
- SECURITY, VIP HOST, COAT CHECK (decision 15): their jobs come from 6b2's celebrity visits and the club's coats, which
  are not on main. Their chips work (clock in, uniform, the NPC swap); their prompts hook 6b2's events through nil-safe
  watches once those land (HOLD BACK and WAVE IN on a celebrity's fans; the VIP host's seating of a celebrity party;
  GIVE COAT and the coat rail). None of them can block, eject or touch a player.

### How a player's job slots into the queue

- Take: `Service.takeAs(q, player, entry.role, zones, now, cfg, skip)` with the entry's zones (as Life builds an NPC's:
  its roster zones, plus the kitchen zone for the kitchen roles and runners) and a skip for the kinds the prompt asks
  for (COOK takes Cook, TAKE TRAY takes Carry, RUN takes Lift, MIX takes Plate in the bar lane). The player's tickets
  keep their priority (Kit.Npc.Priority.Player first), so the queue's order is unchanged.
- Hold (decision 4): a job the player took and hasn't stepped for `Kit.Work.HoldSeconds` goes back open
  (`Service.release`) for the NPC colleagues; the card clears with a line, no penalty.
- Cover: an open job older than `Kit.Work.CoverSeconds` that no NPC can take (every entry that may take its kind in
  its zone is held by a player) is finished by the house after its act time, so a full role never stalls the food.
- Finish: `Service.finish(q, job)`; Kitchen.update moves the ticket on next pass (a Carry's tray is laid at the table
  by Food as for an NPC's).

## The time clocks, the WORK panel, uniforms, the swap and the idle clock-out (decisions 1-7)

- Two brass time clocks, built at run time by Work under `Workspace.DalbitWork` from Plan points (the core's west face
  south of the main service door, `Plan.SVC_DOOR_MAIN`; the core's north face west of the lower service door,
  `Plan.SVC_DOOR_LOWER`), wall-mounted and shallower than any aisle tolerance, so no layout change and no Building
  snapshot change. Each carries the CLOCK IN prompt (Kit.Work.Clock).
- CLOCK IN opens the WORK panel (State `open`): five groups of chips, each OPEN or FULL; a tap on an OPEN chip clocks in
  (Request "ClockIn", chip); the uniform piece goes on and the ON SHIFT pill shows at top centre with the chip's name
  and CLOCK OUT. While on shift CLOCK IN at a clock shows the panel with the current chip lit.
- Anyone may clock in (decision 1); no group or level gate; the admin STAFF panel is untouched.
- Swap (decision 2): StaffBus.clockIn walks the NPC into the service lift's door and parks it; clock-out brings it back.
- Uniform (decision 6): the piece over the player's own outfit, put on and taken off by Uniform: Garments' Apron
  (servers, runner), ChefFront (cooks, pass), Waistcoat (glass bar, UMBRA; and as the black vest for the ECLIPSE bar and
  coat check), the HwaHost look's jacket (host, VIP host: the black blazer) and the security look's suit jacket, both
  through the player's HumanoidDescription (restored at clock-out), the DJ HEADSET's parts from Catalogue (DJs), and
  part pieces of Uniform's own for security's earpiece and the cart's towel and headband. Worn again on respawn.
- Idle (decision 7): `Kit.Work.IdleSeconds` with no job done and no movement past `Kit.Work.IdleMove`, or leaving the
  server, clocks out softly: the pill fades, the NPC walks back, and points so far stay (the profile's clockOut grants
  SHIFT when its rule holds).

## The HostDesk hook (agreed with builder1, brief 29; branch 29b-builder1, not on main)

`ServerScriptService.DalbitNpcs.HostDesk` is builder1's: `request(players) -> id` (fires `HostDesk.Changed`),
`pending() -> { { id, players, party, size, at } }` in arrival order (`players` the asker first, `party` the group's
first DisplayName), `freeTables(size) -> grill keys`, `assign(id, key) -> ok, reason` (holds the table through Claims
and seats the party, which walks there itself). Work watches for the module nil-safe (Profile's watch pattern) and,
while a player host is on shift:
- `HostDesk.setPicker(fn)` at clock-in (never by assigning the field); `HostDesk.setPicker(nil)` at clock-out, which
  hands every pending request to the NPC host.
- `HostDesk.isHost` replaced with one that is true for a player host on shift, and `HostDesk.openHost` with one that
  opens the HOST panel on that player's client; both restored to what they were at clock-out.
- The HOST panel lists `pending()` with each request's `freeTables(size)`, refreshed on `Changed`, and sends the pick
  (Request "Assign", id, key); the server calls `assign` and reports its reason on failure.

## DECKS (decisions 12-13)

- The HALL DJ's zone is the hall's music zone (Kit.Sound.Playlists `Dj`), the ECLIPSE DJ's `Eclipse`. The panel:
  NOW PLAYING with its time (the player's Track and TrackStart attributes), NEXT (a picker from the zone's list,
  Playlists.list; the pick plays when the current track ends: Decks calls Playlists.pick then), SKIP
  (Playlists.skip), CROSSFADE 4-16 s, FILTER, ECHO, RISER pads and HYPE.
- The admin STAFF music tools override it: a staff skip, pick or pause clears the DJ's NEXT.
- ECLIPSE DJ any time outside events (decision 13); B2B events never open the decks (the chip is FULL while
  Kit.Npc.Event's attribute is true, and an event starting clocks the ECLIPSE DJ out softly).

## Life changes in short

Life gains the StaffBus seams above, `workLoop`'s pause while retired, and hostStep's hold on the timed greeting
while the host is retired. Nothing else: parties, seating, the queue and the kitchen run as before.

## Open questions, with the recommendation carried on

1. NPC parties and the host's pick (decision 14): the pick serves player parties through builder1's HostDesk; NPC
   parties are greeted (GREET) and then seat themselves, as the NPC host's greeting does today. Rec: keep it so in
   6c2; routing NPC parties through the tablet needs a seat-choice seam in Life's seek and can follow.
2. The cover rule: a job no NPC can take is finished by the house after CoverSeconds, unseen (a tray appears on the
   table). Rec: keep it, so a full role never strands a table; the alternative, bringing a parked NPC back for one job,
   is heavier and reads oddly.
3. guestsSeated counts one per greeting or pick (ProfileRules.job adds 1 a job), so MAITRE D' is 100 parties seated,
   not 100 guests. Rec: keep it (6c1's rule is unchanged); counting guests needs a job with a count.
4. CROSSFADE: Playlists starts tracks back to back and has no fade. Rec: Decks publishes the slider as the zone's
   `Crossfade_<zone>` attribute on ReplicatedStorage.SoundSync and MusicSync (5d, b3's) fades the outgoing track over it
   on each client; until MusicSync reads it, the slider is shown and stored with no effect. A small Sound edit by its
   owner.
5. RISER and HYPE's cheer need sounds the house doesn't have (no riser or crowd cheer in Kit.Sound.Assets). Rec: the
   user uploads two short sounds (USER_REQUIRED_ACTIONS through the director); FILTER and ECHO are built-in effects on
   the zone's music on each client, no upload; until the uploads, RISER and HYPE play no sound and HYPE still cheers
   (the NPC crowd's Cheer) and shakes the camera in ECLIPSE.
6. ECLIPSE DJ and Hina (decision 13): Hina is ClubLife's (not in Life's roster). Rec: Work sets the club state's
   `PlayerDj` attribute (the DJ's UserId) and ClubLife moves Hina to the B2B waiting spot to hype while it is set: a
   small ClubLife edit by its owner, listed for the director; until then the player plays the decks beside Hina.
7. The time clocks' places: derived from the service doors in Plan, not new plan points. Rec: keep (a wall piece, no
   walkability change); add them to render_plan.py only if the director wants every fixture there.
8. Security, VIP host and coat check jobs wait for 6b2 (celebrities, coats). Rec: ship the chips, uniforms and swap
   now; hook 6b2's events nil-safe when its interfaces are on main.

## Slice 2 contract (the servers and the HUDs)

Everything below is in Kit.Work.Client (published by Work on `ReplicatedStorage.DalbitWork.Config`, one attribute
each, plus the JSON attributes) and the modules' headers; this is the summary the slices build to.

### Server modules (ServerScriptService.DalbitWork)

- `Work` (Script): makes `ReplicatedStorage.DalbitWork.{Config, Request, State}` and
  `ServerStorage.DalbitWork.Shift` (BindableEvent, the profile's seam: `(player, "ClockIn", role)`,
  `(player, "Job", stat or nil)`, `(player, "ClockOut")`); builds the two clocks; keeps the WorkRules book; on
  ClockIn: `StaffBus.clockIn(player, WorkRules.free(book, chip))` (a names chip refused when that returns nil while
  the house runs; with no house, the first free name), `WorkRules.clockIn`, `Uniform.wear`, the Shift event,
  `Jobs.start`, `Decks.start` for a deck chip, the HostDesk hooks for the host; on ClockOut, the idle clock-out, an
  event starting (ECLIPSE DJ) and PlayerRemoving: the reverse. Every `Kit.Work.Tick` it counts moves, runs the idle
  rule, `Jobs.step(now)` and `Decks.step(now)`, and sends a player's State when its JSON changed.
- `Jobs` (ModuleScript): `Jobs.new(ctx)` with the queue's getter (`FoodBus.kitchen`), `StaffBus`, the Tables module
  (nil-safe), the stations found by name in the Building, and `ctx.done(player, verb)` (the Shift event and MOON);
  `jobs:start(player, shift, chip, entry)`, `jobs:stop(player)` (its held jobs given back), `jobs:step(now)` (holds,
  cover, offers), `jobs:view(player)` (State.job below), `jobs:request(player, verb, ...)`.
- `Uniform` (ModuleScript): `Uniform.wear(player, key)` and `Uniform.remove(player)`, worn again on CharacterAdded
  while on shift.
- `Decks` (ModuleScript): `Decks.new(ctx)`, `decks:start(player, chip)`, `decks:stop(player)`, `decks:step(now)`,
  `decks:view(player)` (State.deck), `decks:request(player, verb, value)`; Playlists through a nil-safe watch of
  `ServerScriptService.DalbitSound.Playlists`.

### Request (client to server; each at most one a RequestGap per verb)

`("ClockIn", chipId)`, `("ClockOut")`, `("Close")` (the WORK panel shut), `("Do", verb, offerId)` (a station prompt:
COOK, a cook step, TAKE TRAY, DELIVER, RUN, MIX, GREET), `("Match", plateId, ticketId)` and `("Call", ticketId)` (the
PASS card), `("Mix", taps, method)` (the mixer), `("Assign", requestId, grillKey)` (the HOST panel), `("Deck", verb,
value)` (DECKS: `"Next", key`, `"Skip"`, `"Crossfade", seconds`, `"Pad", name`, `"Hype"`).

### State (server to its own player, JSON)

```
{ open = bool,                                  -- the WORK panel is up (a clock's prompt)
  chips = { { id, state = "Open" | "Full" } },  -- Kit.Work.Chips' order (Config's Chips attribute: id, group, word)
  shift = { chip, since } | nil,                -- the ON SHIFT pill
  job = {                                       -- Jobs.view, nil off shift
    offers = { { id, verb, step?, at = { x, y, z }, hold? } }, -- the station prompts to show (client-made)
    card = { verb, dish?, steps?, step?, table?, look? } | nil,  -- the job in hand
    pass = { plates = { { id, dish } }, tickets = { { id, table } }, picked? } | nil, -- the PASS card
    mix = { drink? } | nil,                     -- the mixer open (drink nil: free mixing, no job)
    line = string | nil },                      -- a passing line (Kit.Work.Client.Released)
  host = { open = bool, pending = { { id, party, size, tables = { key } } } } | nil, -- the HOST panel
  deck = { zone, track, start, length, list = { key }, next, crossfade, pads = { [name] = untilTime } } | nil }
```

## As built (offline, 2026-10-31)

Differences from the contract above, and what the build settled:
- Request adds `("Ready")` (WorkState sends it once it hears State and has Request; the server sends the State whole,
  as it does on a respawn) and `("Close", "Work" | "Host" | "Mix" | nil)`. The gap between a player's requests is
  keyed on the verb, plus the second argument for Do and Deck, plus the value for a Deck Pad or Crossfade.
- State adds a top-level `line` (the idle CLOCKED OUT, FULL, NO ONE WAITING, an Assign's refusal); PASS tickets carry
  `dish`; `host.pending[].tables` are `{ key, number? }`; `deck` adds `title`, `titles`, `paused` and `hypeAt`.
- Offer `at` points are world points. Stations are BaseParts found by name, the nearest to the kitchen's centre;
  the TicketRail anchors COOK and the PASS card.
- One prompt per clock reads CLOCK IN for everyone; the HUD relabels it WORK locally while the player is on shift.
- A names chip with no NPC to give is refused (FULL); with no house running, the first free name is taken.
- Cover takes only a job some roster entry could take but only held entries can (`WorkRules.stalled`), finished by
  the house after its act time.
- RUN takes and finishes a Lift job in one press; MIX with no lane job opens free mixing, which counts nothing.
- The DJ headset is worn only while the player's own HEAD slot is empty (no clipping); the player's item wins.
- Decks counts tracksPlayed itself (a NEXT that plays); SKIP with a NEXT queued plays it. FILTER and ECHO are local
  AudioFilter and AudioEcho effects spliced after the zone's player on each client (no studio/sound edit); RISER makes
  no sound yet. HYPE sets SoundSync's `Hype_<zone>`, which shakes the camera of players in ECLIPSE (not with reduce
  motion).

Seams for other owners, found in the build (each for the director):
1. Profile (6c1, builder5): Profile's PlayerRemoving drops the player's state before the deferred Shift ClockOut
   arrives, so a leaving player's SHIFT can be lost. Rec: Profile applies `ProfileRules.clockOut` for the player
   before dropping its state.
2. Food (builder2): read `payload[Kit.Work.Bar.LookKey]` (Off, Cloudy) to tint a player-mixed drink at the table.
3. Sound (b3): `Playlists.queue(zone, key)` so NEXT plays exactly at the natural end (a pick now cuts about
   `Kit.Work.Decks.NextLead` off the outgoing track); MusicSync reading `Crossfade_<zone>` (question 4).
4. ClubLife: move Hina aside while `PlayerDj` is set (question 6); the crowd's cheer on `Hype_<zone>`; the club
   shake's `ClubShakeScale` is a literal in two club scripts, not a Kit value, so HYPE's shake can't follow DanceHud's
   slider.
5. Table numbers come from `Setting.numberOf` (main's 6e06bcae, not on this branch): nil until main is merged.
