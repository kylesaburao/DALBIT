# Brief 68: the sky car's changes in other areas (proposals)

sky-car's proposals for the sky car's runtime (brief 68; `runtime.md` beside this file) in files sky-car does not own.
gust-sky owns (a) to (c) and OK'd them on 2026-11-13 with the terms in each section's "Owner's terms" (relayed by
dir1). sky-car's implementers write them to those terms; gust-sky reviews each diff before it lands (relayed through
dir1 and dir-1). Order: (a), with HostDesks.luau split out first; then (b), the LifeSkyCar seam; then (c), on main after
F6e (brief 66 21.37). Nothing lands while the hall's turn builds. skygate-sky reviews (d). Until each change lands,
sky-car's modules are built offline against the interfaces below, with stand-ins.

Names shared across areas are values in Kit, so no area requires another's module. sky-car's own names live in its
constant table, `ReplicatedStorage.DalbitSkyCar.SkyCarNames`. The cross-area ones are restated in `Kit.SkyCar.Names`.
That table is an additive Kit table that no constructor reads, and it lands after the hold clears:

```luau
Kit.SkyCar.Names = table.freeze({
	PadTag = "DalbitSkyCarPad",       -- a pad's Attachment (runtime.md "Pads")
	SeatTag = "DalbitSkyCarSeat",     -- every Seat in a sky car (the cars are built at server start, outside the Building)
	CarFolder = "DalbitSkyCars",      -- Workspace.DalbitSkyCars: the cars, outside every Kit.Seats root and the Building
	PostTag = "DalbitSkyCarPost",     -- a bay staff post's Attachment (b)
	BayAttribute = "Bay",             -- a pad's or post's bay key ("Moonlight", "SkyGarden")
	RoleAttribute = "Role",           -- a post's role (b)
})
```

The car seats sit outside `Kit.Seats.Roots`, so SeatPrompts and NPC seating never see them. That needs no change; it
was checked in `studio/npc/SeatPrompts.server.luau`'s header.

## (a) Host desk: N desks (owner gust-sky; files `studio/npc/HostDesk.luau`, `HostRules.luau`, `LifeHost.luau`, `Kit.Party`)

Answer 4 asks for a full host desk at the bay: TABLE FOR N, the lead across the bridge, and private room booking.
Today HostDesk keeps one desk point (`deskPoint`, `HostDesk.luau:154`, `refreshDesk` 221-242) and one leader
(`setLeader`, 493).

- **Split first.** `HostDesk.luau` is 1,212 lines, over the code-quality limit of about 1,000. The desk-point code
  (`deskTablet`, `refreshDesk`, `deskPrompt`, `atDesk`) moves to a new `HostDesks.luau` before anything is added.
- **Desks from tags.** A desk is the main reservation tablet, as today (key `Kit.Party.Desks.Main`), plus every
  Attachment tagged `Kit.Party.Desks.Tag` (`"DalbitHostDeskSite"`) in the Workspace whose attribute
  `Kit.Party.Desks.KeyAttribute` (`"Desk"`) is a string key. The bay's key is `Kit.Party.Desks.SkyCar`
  (`"SkyCar"`). The sky car's bay build places that Attachment on the bay stand's tablet. HostDesks makes one
  `DeskPoint` with a prompt per desk, as today.
- **Interface:**
  - `HostDesks.list() -> { { key: string, point: Attachment } }`
  - `HostDesks.at(player) -> string?`: the desk the player stands at, within DeskReach, flat, on its floor.
  - `HostDesk.request(players, desk: string?)`: the desk defaults to Main. `Request` gains `desk`.
  - `HostDesk.setLeader(fn: (Seat) -> boolean, desk: string?)`: one leader per desk.
  - `HostRules.leads(deskY, seatY, P)` is unchanged and is judged per desk. The bay's floor (2,032.6) is the main
    floor's level, so its host leads to main-floor tables across the south bridge, and parties walk to lower-floor
    ones.
- **Unchanged:** grouping (`HostRules.groups`) runs per desk. Rooms, holds, JOIN MY TABLE and the trail stay global,
  so a room booked at either desk is the same room.
- **Tests:** `studio/npc/tests/hostdesk.luau` gains a two-desk case: a group at each desk, each led by its own
  desk's leader, and one booking seen from both desks.

**Owner's terms (gust-sky):** OK as written. HostDesks.luau is split out first. Desks come from tags with one leader per
desk; rooms and holds stay global.

## (b) NPC Life: the bay's staff and parties by car (owner gust-sky; files `LifeStaff`, `LifeHost`, `LifeArrive`, `LifeLeave`, `Kit.Npc`)

Answers 4, 12, 19, 22 and 39.

- **Bay staff posts.** The bay build places Attachments tagged `Kit.SkyCar.Names.PostTag`, with `Bay` and `Role`
  (`"Host"` at the stand, `"Bartender"` behind the counter). Life posts one host and one bartender at each post it
  finds, with the house's uniforms. With no post found, nobody is posted and nothing is warned (the bay is not built
  yet). The bay host greets and leads through (a) with desk `SkyCar`. The bartender works the bar's lane from (d).
- **Parties by car.** About one party in five arrives by car and about one in five leaves by car, while both bays
  exist: `Kit.Npc.SkyCar = { ArriveShare = 0.2, LeaveShare = 0.2 }` (answer 39, "now and then"). Life drives the
  trip through sky-car's server module `ServerScriptService.DalbitSkyCar.SkyCarTrips`. It is a ticket API shaped like
  the Lifts contract, so LifeArrive and LifeLeave get a second branch beside `Lifts.arrive` and `Lifts.depart`
  rather than new states:

```luau
export type Trip = {
	id: number,
	fromBay: string, toBay: string,
	seats: { Seat },            -- the seats held for the party, one per guest, in boarding order
	boardPoints: { CFrame },    -- where each guest stands to board (the car's sill side, facing the seat)
	exitPoints: { CFrame },     -- where each guest stands after landing, on the deck by the car, facing the lobby
	state: "Waiting" | "Boarding" | "Flying" | "Landed" | "Done",
	Changed: RBXScriptSignal,   -- fires on every state change
}
SkyCarTrips.ready(fromBay: string, toBay: string): boolean      -- both bays built, a car at fromBay free
SkyCarTrips.book(fromBay: string, toBay: string, size: number): Trip?  -- holds a car and size seats; nil when none
SkyCarTrips.seat(trip: Trip, humanoid: Humanoid, index: number): boolean -- sits a guest in its held seat
SkyCarTrips.go(trip: Trip)                                       -- leaves now (no countdown for NPC trips)
SkyCarTrips.unseat(trip: Trip, humanoid: Humanoid): CFrame?      -- after Landed: frees the guest, returns its exit point
SkyCarTrips.finish(trip: Trip)                                   -- the party is off; the car goes home empty
```

  - Arrival: the guests are made at a Sky Garden staff site, walk to `boardPoints` and are seated. The car flies, and
    once it is Landed at MOONLIGHT's bay the guests walk from their `exitPoints` to the bay desk's greeting spot.
    After that the house's arrival runs as usual: the greeting, then TABLE FOR N through desk `SkyCar`.
  - Leaving: the party walks to the bay instead of the lift hall, boards, flies, steps out at the Sky Garden and walks
    to a staff site, where it is removed.
  - In the park, guests walk only between the staff sites and the bay and never cross the tea attendant's route.
    The staff sites and the route's keep-out come from turn B's park data (`site-and-route.md` section 2); the names
    are to be fixed when turn B lands.
  - A party never boards a car that holds a player hold, and players always come first: `book` returns nil while
    the bay's free cars are waiting for players.
- **Tests:** an offline Life case drives one arrival and one departure against a stand-in SkyCarTrips (a fake trip
  that steps through its states), checking the guests' walk targets and that the party is removed only at a staff
  site.

**Owner's terms (gust-sky):** OK with three changes.
- The car branch lives in a new seam, `studio/npc/LifeSkyCar.luau`, which LifeArrive and LifeLeave call, so neither grows.
- A party whose trip doesn't reach Landed within an existing Kit timeout (the lift ride's or the arrival's) falls back to
  the lift path, so no party is stranded.
- The Sky Garden staff sites are SKY GATE's park sites, named from turn B's data (live at 3920cadbd).

## (c) Updraft: riders and the bay's deck (owner gust-sky; files `studio/player` Updraft, `UpdraftRules`, `Kit.Updraft`)

Written against F6e (brief 66 21.37): no catch inside GUST's junction storey, and GUST's outer edge still stops
everyone.

- **Riders are never caught.** If a player's `Humanoid.SeatPart` carries `Kit.SkyCar.Names.SeatTag`, that player is
  never caught, carried, netted or set down, neither by the client carry nor by the server's scan. The pure test is
  `UpdraftRules.exempt(seatTags: { string }?, exemptTags: { string }) -> boolean`, with
  `Kit.Updraft.ExemptSeatTags = { Kit.SkyCar.Names.SeatTag }`. Without it, a rider would be caught while the car
  flies out past GUST's outer edge. It applies at every edge, the park's guards included: the cars cross SKY GATE's
  park guards on their way in and out.
- **The deck counts as standing ground.** MOONLIGHT's deck reaches out past GUST's roof posts (answer 9), so it lies
  beyond F6e's outer edge. The outer-edge catch must treat the deck as standing ground and stop people at the deck's
  own glass guard instead (answer 41). The interface is generic: any Part tagged `Kit.Updraft.StandTag`
  (`"DalbitUpdraftStand"`) is a box of extra standing ground. The outer catch leaves bodies inside it alone, and its
  edge runs round the box's outer faces, with the box's top as the floor. The bay build places one such box per deck
  (the deck's walkable top, inside its guard). The Sky Garden deck uses the same tag if its guard line moves outward
  from the park's guards. Which case applies is in `site-and-route.md` section 2.
- **Tests:** `studio/player/tests/updraft.sh` gains three cases: a seated sky-car rider is past the edge and not
  caught; a body on a stand box is not caught; a body beyond the stand box's guard is caught and set down on the
  deck.

**Owner's terms (gust-sky):** OK with four changes, built against main once F6e is in.
- The tests go in a new sibling, `studio/player/tests/updraft_skycar.luau`.
- Stand boxes are read once at server start, oriented by their own CFrame, with their faces as unit-direction edges.
- Each stand box joins the Spared list of every ring entry it overlaps.
- The rider exemption lives in UpdraftRules (pure) and is checked on both the client and the server.

## (d) Food: the bay bar's tablet place (reviewer skygate-sky; drinks only, item 47; files `Kit.Food.Menu`, perhaps `studio/npc/Kitchen.luau`)

Checked against `FoodRules.tabletPlace` (`DalbitFood/FoodRules.luau:231`). A second tablet place with `Place = "Cart"`
and its own key is accepted. But a bar's lane is `Kit.Food.Menu.Bar.Prefix .. place` (`"Bar:Cart"`), and its jobs
run in that lane's one zone with the role covering it (Kit.luau:14229-14236). The bay's orders would go to the terrace
cart's bartender. So a change is needed:

- a new place `SkyBar` in `Kit.Food.Menu.Places` and `BarPlaces`, `PlaceNames.SkyBar = "SKY CAR BAR"`, with the
  cart's drinks on its menu: soju, makgeolli and tea (answer 43). Whether it also lists the cart's plates
  (`BarAllPlaces`) is a question for the user;
- the lane `Bar:SkyBar` worked by the bay's bartender post from (b);
- the bay build places the tablet place's Attachment: tagged `DalbitTabletPlace`, `Place = "SkyBar"`,
  `Key = "SkyBar_1"`, `Name = "SKY CAR BAR"`, with its seats being the three stools' Seats.
- Tests: the menu's place test lists SkyBar, and a lane test routes a SkyBar ticket to the SkyBar bartender's zone.

**Owner's terms (skygate-sky, the food owner):** OK with five changes.
1. **One Kit home.** `Kit.SkyCar.Bar = { Place = "SkyBar", Key = "SkyBar_1", Bay = "Moonlight" }`.
   - Kit.Food.Menu.Places, BarPlaces and PlaceNames are built from `Kit.SkyCar.Bar.Place`, and
     `PlaceNames[Kit.SkyCar.Bar.Place] = "SKY CAR BAR"`; there is no literal.
   - SkyBar stays out of BarAllPlaces. Soju, makgeolli and barley tea are class Drink (MenuData:298-304), so
     BarClasses covers them, and each lists SkyBar in its places.
2. **The bartender's zone.** Its zones are `{ Bar.Prefix .. SkyBar, SkyBar }`, set in the same loop after Kit.Food as the
   jeongja's (Kit.luau around 15480).
   - The stools are seats in no group, so CHECK and tidy post in area "SkyBar".
   - Without the zone, FoodBus.bill returns false.
   - JobRoles' Bill already allows Bartender.
3. **One lane, one bay.** The lane's zones go only to the post whose Bay equals `Kit.SkyCar.Bar.Bay`. No other bay's
   bartender gets a SkyBar zone.
4. **The posts' ground.** LifeGeo.floorAt over the bay lobby (about 2,032, on GUST's facade) must return MOONLIGHT's main
   floor key; if it doesn't, the bay gets its own staff site (StaffSites: its own key and box). Any Sky Garden bay post
   must likewise sit inside the park site's box (x ±162, y ±108.65, park-local).
5. **Tests.** As proposed, plus a SkyBar lane check in npc/tests/kit.luau: the lane is in BarPlaces, a roster entry covers
   it, and its place is a zone.

Where each part is built:
- the Kit and menu parts (1, and 5's kit check) are a branch stacked on sky-car's runtime branch, which holds
  Kit.SkyCar;
- the zone and posts (2 to 4) go with (b)'s bay posts.
