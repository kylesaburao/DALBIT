# 6b2 interfaces with 6b1 (agreed with builder2, 2026-10-31)

builder2 owns these names (b2-food until 6b1 stage A lands; then the README). 6b2 stubs
against them in its offline tests.

1. Tablets. Every tablet (FoodModels.tablet) carries the attribute Place, a key of
   Kit.Food.Menu.Places: Grill, Trench, GlassBar, Umbra, Eclipse, Cart, Jeongja. Grill
   tablets also carry GrillKey. builder2's runtime adds the prompt and opens the MENU panel
   filtered by the tablet's Place. 6b2 places the GlassBar, Umbra, Eclipse, Cart and Jeongja
   tablets.
2. Place filter (30). MenuData items carry a `places` set; the keys and their rules live in
   Kit.Food.Menu.Places; builder2's B2 menu module writes them. UMBRA OLD FASHIONED is Umbra
   only, PINE CLOUD TEA SET Jeongja only.
3. Seat delivery (19, 24). A Kitchen ticket's target is a table (GrillKey) or a seat (the
   Seat's full name as its key). Each item routes to a maker lane: "Kitchen", or
   "Bar:<Place>" for that bar's drinks; a bar lane posts a Bartender job (a new role in the
   job-role table) at that bar, and its Carry goes to the seat. Kitchen (builder2) adds it;
   6b2 builds the bartenders' posts, the cart's post and their roster entries, and gives
   builder2 each bar's post and pickup point.
4. 181 delivery (27). A server rides up with the jeongja's tray (builder2's b2-food d79e15f2,
   merged on 23-builder4-ride; the contract is docs/detail-notes/6b/interfaces.md's Jobs:
   "Riding along", "The ride itself", "Routes"). Kit sets Kit.Food.Kitchen.LiftRide[GARDEN] =
   { Seconds, RideAlong = true } itself while Kit.Lifts.Service.Floors holds GARDEN (ours does),
   and asserts some roster entry able to take a Lift covers Kit.Food.Kitchen.RideZone
   (DiningSouth: ServerSouth, ServerFloater, ServerDining). That server takes the Lift, rides the
   service car with the tray (Life's Food.ride: Lifts.depart(MAIN, 1, LiftWait, GARDEN,
   Kit.Lifts.Service.Bank), builder3's rider tickets), carries the Carry it already holds to the
   table and rides home; set onto the landing only when depart gives nothing. Jeongja_1 orders
   as a one-seat table whose area is its place, "Jeongja", covered by the ride-along servers: no
   garden roster entry and no "Jeongja" zone.
   The walk on 181: ServerScriptService.DalbitBars.Bars registers
   FoodBus.setRoute(Kit.Lifts.GARDEN, fn) (b2-food 7325d925's contract, docs/detail-notes/6b/
   interfaces.md, "Routes"; merged on 23-builder4-b2). fn(npc, from, to) -> points, hops is
   JeongjaRoute.path (pure, studio/context/JeongjaRoute.luau): for a walk from off the
   pavilion's plinth to on it, the route from its navmesh point nearest from (the pad, the deck,
   the garden walk, the pool landing), the eleven stones, the plinth, the maru's entry, the
   stand, then to (from itself left out: Life's go puts the walker's feet first); the walk back
   the reverse; nil when both ends are on the same side, so pathfinding walks it (an error in fn
   warns and falls back the same way, FoodBus.route). The points are bare feet-height Vector3s,
   the last the walk's own goal exactly. hops { [i] = true } are the points whose leg there is
   scripted (JeongjaRoute.leg's walk false, the legs back as the legs in): in, the stones, the
   plinth, the maru's entry, the stand and to on the maru; back, the stand, the maru's entry, the
   plinth, the stones and the pool landing (stepped onto from the first stone). Life's
   Food.followRoute steps onto each hop after a stroll's time and walks the runs between them as
   NpcWalk paths; the route's face (the maru's sidestep) is not acted.
5. Toast (e, 73). ServerScriptService.DalbitFood.Toast: Toast.start(origin, members, opts
   {anim, clink}) -> handle. origin a Player or an NPC model; members characters, or a set
   of Seats whose occupants holding a glass join. One cue time, everyone plays Toast on it,
   one clink at the members' centre. opts.key is the place's or table's key and opts.kind
   defaults to "Toast". At the cue every toast fires ServerStorage.DalbitFood.ToastDone
   (key, players, count, kind, meals: meals[i] players[i]'s served meal's id or false), which
   6c pays out on, only during a meal. The champagne tower's pour calls it
   with the VIP booth's Seats, kind "Tower" and the booth's key; celebrities toasting
   (57, 72) call it too, with opts.anim the Toast animation's id (Kit.Celeb.ToastId, from
   Kit.Npc.Anim) and the clink left to the toast's bound default. builder2's contract: docs/detail-notes/6b/interfaces.md on b2-food.
6. Held items. Attributes on the character model: HeldItem (the menu item key, or absent),
   HeldKind ("Glass", "Bottle", "Food", or "Card" for the photocards) and SipAt (the server
   time of the last sip or bite; its change interrupts the dance move). The held model is
   welded under the character as a Model named "Held".
7. Animations: 6b2's in studio/anim/out/Celeb, 6b1's in Food.

# 6b2 interfaces with 6c (agreed with builder5, 2026-10-31)

8. Star ids: Kit.Celeb.Stars is keyed by stable ids, never display names: han_seoah,
   oda_ryu, glitch_moon, lena_kwon, hexa, mara_jung, and UNBROKEN's members unbroken_gaeul,
   unbroken_ira, unbroken_haneul, unbroken_kaede, unbroken_suzu (11 cards, decision 62).
   Each entry carries its display name; the album keys on the id.
9. Card granted: ServerStorage.DalbitCeleb.CardGranted, a BindableEvent fired on the server
   with (player, starId) once per player and star per session, when the autograph card is
   given. 6b2 keeps the session's cards as the player attribute Card_<starId> (true) and
   holds the card model through the held-item attributes (HeldKind "Card").
   Celeb.grant(player, starId, { restore = true }) sets Card_<starId> without firing
   CardGranted. Rejoining restores cards to 6c's album only (6c-design 29), so 6c doesn't
   call it on join.
10. Holding a card: Celeb.hold(player, starId) puts that star's card in the player's hand
   (the "Held" model, HeldKind "Card", HeldItem the star id) and Celeb.hold(player, nil)
   puts it away. It holds any star id in Kit.Celeb.Stars; it fires nothing and changes no
   Card_ attribute, so 6c's album HOLD calls it for a saved card.
11. Toasted with a star (for 6c's "celebrity met", 6c-design 17): ServerStorage.DalbitCeleb
   .ToastedWith, a BindableEvent fired on the server with (player, starId) for each player
   who joins a toast that a star takes part in (decision 52: seated at the star's table or
   the next). A group toast with several UNBROKEN members fires once per member's id. 6c
   applies its own once-per-star-per-night rule.
12. Toast key (builder2, confirmed): a celebrity toast passes the table's GrillKey where it
   has one, else the seat group's key; ToastDone carries it as given.
13. CHEF ODA RYU at the pass (74; builder2, b2-food a471bf3):
   Kitchen.claimPlate(k, key, taker, now) -> ticket? takes the Plate job of the oldest Ready
   ticket for that table key through Service.take, assigns it to taker and sets
   ticket.chefPlate = true (nil when nothing is Ready). Finish with
   Service.finish(k.q, ticket.job); Kitchen.update moves it on to the carry. If he leaves
   mid-plate, Kitchen.unclaim(k, ticket) gives the job back to the pass and clears the mark.
   The MENU panel's open orders show CHEF'S PLATE from the claim until served. FoodBus.kitchen
   is the live Kitchen; Kit.Food.Kitchen's classes' plate seconds are the pass's timings.
14. The service car's 181 stop (builder3, branch 22-builder3, to main in 6b1 turn 3): add
   "181" to Kit.Lifts.Service.Floors with door face west and build its landing with
   LiftBuild's service landing; the car's west gate (151's) serves it. The doors rise into
   the head: the landing needs 1.9 of wall on one side and 0.9 on the other and headroom over
   the opening. 181's core is Core.floor with the same SVC_DOOR_MAIN span, so it matches 151.
   Casing (builder3, 22-builder3 cfb4e25, brief 22 item 18): Core.floor builds a stainless
   casing (jambs and head CASING_W wide, mitred by Kit.run, with the sill through the wall)
   on every service floor. For 181 add "181" to Kit.Lifts.Service.Floors and a
   Landings["181"] entry: face west, side, clad, trim = CASING_W, and casing = CASING_PROUD
   on a bare wall or SKIRTING_D + CASING_PROUD where panelling and skirting cover the wall's
   foot (as 151). Any wall covering on 181's west face needs a cut of the door span plus
   CASING_W either side, as Architecture does for 151's panelling.
   Call panel (builder3): Landings["181"] also takes `side` (-1 or +1, the side of the door
   the call panel stands on, away from the core's corner; 151 uses -1, south) and `clad`
   (the wall covering's depth under the panel: 0 if bare, PANELLING_D on slats).
   Built (23-builder4 9f2a7c14): Floors { LOWER, MAIN, GARDEN }; Landings[GARDEN] = face west,
   side -1 (south of the door, away from the core's north-west corner 4 studs off), clad 0 and
   casing CASING_PROUD (the bare core wall over the moss bed beside the service pad, as 150's
   bare wall, not 151's panelling), trim CASING_W. Core181's door, the car's stops and the call
   panel come from that data; no ServiceLift or LiftBuild change.
15. HEXA's guest set (23-builder4-club f9b566d; one body per star on 23-builder4):
   GuestSet.start(body, starKey, opts) (body: the house's NPC for the star, lent at the
   hand-over point Kit.ClubLife.GuestSet.Front, the B2B route's last navmesh point at the DJ
   front), GuestSet.stop(starKey), GuestSet.showing(starKey) (the club has that body: from
   start till it walks it back out to the hand-over point and gives it back);
   ServerStorage.DalbitClub.GuestSetEnded (starKey, played). Kit.ClubLife.GuestSet.Rail:
   UNBROKEN's standing spots behind the VIP rail stools, claimed as "Rail:<i>"
   (GuestSet.RailKey). Life walks HEXA from its party's ECLIPSE leg to the hand-over point
   and the members to the rail spots (CelebRuntime drives both through the handle's away,
   lend and back); ClubLife spawns no body for a visiting star.
   Every HEXA visit reaches ECLIPSE (decision 56): CelebRules.route draws a party with a guest
   set's star (CelebRules.setStar) only from Kit.Celeb.StarItineraries' entries that take in
   Kit.Celeb.GuestSet.venue, at their own weights; the other stars keep their odds.
   The ECLIPSE leg always lands while the club has room anywhere (Life's Visit.clubSeek,
   HouseRules.clubRoom): the dancers on the VIP inlay's free tiles (stars first), the
   bodyguards and the dancers left on the VIP ledge's standing places (Kit.Celeb.ClubStands,
   claimed as "VipStand:<i>", a SpotSpacing clear of every tile and rail spot), whoever is
   left in the pit; with too few even there the party moves on, warned through Visit.loss.
   Car number (builder3, brief 26): the service lift's displays and call panels show "S"
   (Kit.Lifts.Service.Number) at every floor in Service.Floors, 181 included; with 181 live,
   151 becomes a middle floor and its service call panel gets up and down prompts by itself.
16. Tablet places (agreed with builder2): an Attachment named "TabletPlace", tagged
   "DalbitTabletPlace", with the attribute Place (a Kit.Food.Menu.Places key) and the
   attribute Key (unique in the house, e.g. "Jeongja_1": the key its orders and open-orders
   list use, as a GrillKey), and an ObjectValue "Seats" pointing at a Folder of ObjectValues
   to its Seats (the trench grills' shape, Kit.Grills.Seats and SeatList). Its WorldCFrame is
   the tablet's foot centre turned as its diners face (its LookVector the way the sitter looks
   at it), as a grill's Kit.Grills.TabletAt: FoodModels.tablet's screen faces its frame's
   -LookVector, so the screen tips back toward the sitter. The trench, the bars and the cart
   were built so; the jeongja's looked out toward its east cushion (its screen to the table's
   middle) and now turns as that cushion's sitter faces (west). build_mock_test builds the
   real FoodModels.tablet and checks every place's and trench section's screen against its
   nearest seat, the jeongja's through SkyGarden.pavilion (23-builder4). The names live
   in builder2's Kit.Food.Table (TabletPlaceTag, TabletPlaceName, TabletPlaceAttribute,
   TabletPlaceKeyAttribute "Key", TabletPlaceSeats "Seats"), the Folder's name is
   Kit.Grills.SeatList; 6b2's cart and jeongja build with these names (23-builder4 49ce453a). builder2's Tables.seatsNamed reads the Seats ObjectValue's Folder of
   ObjectValues (or Seats directly in a Folder or Model) and never the Folder's name. builder2's runtime builds FoodModels.tablet at each, copying Place
   and Key; its tickets go to the Kitchen with that key, at the maker lane Bar:<Place> where
   6b2's lanes exist, else Kitchen; delivering to a bar seat is 6b2's. The jeongja's is on TeaTable
   (23-builder4-garden 6659576); the cart's on the cart; the three bars' on their counters.
   One menu everywhere (brief 23 answer 11, agreed with builder2): a place's seat groups are
   each a tablet place of their own, so the MENU counts each as its own TABLE. Two attributes
   (Kit.Food.Table, builder4's names until builder2's commit carries them):
   TabletPlaceTitleAttribute "Name", the title row's words (at most builder2's
   Kit.Food.Menu.WhereNameMax; Kit asserts it), and TabletPlaceTabletAttribute "Tablet", false where no tablet
   is built (the group's seat MENU prompts are the way in; its Attachment marks the group at
   its seats' centre on the floor, turned as its sitters face on the mean, and nothing reads
   where it stands). The keys, places and titles (Kit.Bars.Places' groups, Kit.Cart):
   Cart_1 "DRINKS CART" (the cart's 2 stools, tablet), Cart_Garden "WIND PORTAL" (Portal.Garden's
   Lounger_ seats, 10, no tablet), Cart_Lounge "HALL LOUNGE" (Main.Lounge, 8, no
   tablet); GlassBar_1 "GLASS BAR" (Lower.Bar, 7, tablet), GlassBar_Lounge "BAR LOUNGE"
   (Lower.BarLounge, 35, no tablet); Umbra_1 "UMBRA" (82), Eclipse_1 "ECLIPSE" (72); Jeongja_1
   "SKY GARDEN" (the 181 floor's directory name, Kit.Lifts.Floors). Build.placeSeats (after
   every Build.zone) names every group's seats and builds the groups without a tablet; none of
   those seats is a grill's, a seat group's (Kit.Npc.Zones leaves Portal.Garden and Main.Lounge
   out) or another place's, and build_mock_test checks each group's seats, title and tablet,
   and that no Seat is named twice. Every seat of a place carries builder2's seat MENU prompt
   (Kit.Food.Table.SeatPromptTag "DalbitSeatMenu"). The names are builder2's Kit.Food.Table
   block (b2-food 7325d925); 6b2 keeps no copy.
17. Bar lanes (builder2, building on b2-food after its item 22 slice): MenuData marks what a
   place's bar makes (the Cart: all its drinks); a ticket from a tablet whose Place has a bar
   goes to lane "Bar:<Place>": a Plate job (the make; no cook or lift stage), then a Carry,
   both in zone "Bar:<Place>", players first. Kit.Npc.JobRoles gains Bartender (Plate,
   Carry). 6b2 owns the Kit.Npc.Staff entry: role "Bartender", zones { "Bar:Cart" }, post
   "Cart", pickup "Cart". The points live in Plan through render_plan.py: CART_BAR_POST
   (x, y, face) and CART_BAR_PICKUP (x, y), read by Life's POSTS.Cart and PICKUPS.Cart; the
   same for the three lower bars. A bar ticket's Carry walks to its TabletPlace's Seats, and
   6b2's runtime lays the drink at the seat on FoodBus.Delivered (the tray's key is the
   TabletPlace Key). When builder2 says the lane is in, Kit.Npc.Errands.CartDrinks.on goes off.
   Merged (23-builder4 49ce453a): the CartBartender has pickup "Cart" and zones
   { Kit.Food.Kitchen.Bar.Prefix .. Kit.Cart.Place }, set by a loop after Kit.Food (the roster
   comes first in Kit); Kit.Npc.Errands.CartDrinks.on is false. Life's POSTS.Cart and
   PICKUPS.Cart come from builder2's guarded block over Plan.CART_BAR_POST and CART_BAR_PICKUP.
   The lane carries to every seat of the cart's places (item 16: Cart_1's stools, Cart_Garden's
   loungers, Cart_Lounge's sofas), which is decision 68's walk; CartDrinks stays off (its
   targets are Kit.Cart.Serves). A cart seat is in no seat group, so it is its own table whose
   area is its place, "Cart" (Life's Food.orderAt, for an order and a CHECK alike); the cart's
   bar makes all its menu (Kit.Food.Menu.BarAllPlaces), so its bartender carries every order.
   The check (FoodBus.bill) is brought by a Server covering the seat's area: ServerFloater
   covers Kit.Cart.Place (Cart_1, Cart_Garden, Cart_Lounge) and ServerLowerD covers
   Lower.Eclipse (Eclipse_1; its seats are ECLIPSE's seat groups). Lower.Eclipse also gives
   ServerLowerD a seated player's Visit there and a player's kitchen-made items; ECLIPSE's
   drinks stay its bartenders' lane, and its NPCs order nothing (Kit.Npc.Venues.Eclipse.order
   false). kit.luau checks every tablet place group's CHECK area has a Server.
   Laying (DalbitBars.Bars, on FoodBus.Delivered for a TabletPlace key with a seat): what a tray
   lays is builder2's FoodRules.layPieces(tray, MenuServer.items, Kit, false, pick), the grill
   tables' one rule, with the champagne tower taken out of the basket first (BarRules.trayOf;
   Tower lays it as before). Each piece is a TableItems entry (its attrs and a Seed) under
   Tables/<key>, made by TableItems.table(Tables, key, nil) (no Centre, so each entry is near or
   far by its own Pivot), naming its seat, spaced by FoodModels.footprint(kind, cutKind, count);
   an item with no rule is warned about. Where: on the top in front of the seat (BarRules.spots,
   Kit.Bars.Lay; turned to the seat's own furniture's table where none is squarely ahead: a
   booth's corner seat, a banquette's seat between two tables); the pieces with no place there go
   to builder2's
   ServerScriptService.DalbitFood.SeatServe.lay(key, seat, pieces) -> laid, handed, left, the
   one owner of laying away from the top in front (the nearest top within reach measured from
   the floor, the first glass handed to the diner, the rest at the place's tablet,
   Tables.tabletKeyOf); what it leaves is warned about. lay returns the seat and its entries,
   those in front first, then SeatServe's.
