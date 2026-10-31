# 6c phase notes (builder5)

Brief: `docs/prompts/25-6c-progression-and-roles.md`. Design: `docs/detail-notes/6c-design.md` (decisions 1-33) and
brief 25's Answers. Interfaces with 6b: `datastore-sketch.md` (this folder), builder2's
`docs/detail-notes/6b/interfaces.md` (on `b2-food`) and builder4's `docs/detail-notes/6b2/interfaces.md` (on
`23-builder4`). These notes go into DECISIONS at the record step.

## Where the code lives

- `studio/build/Catalogue.luau`: the catalogue, one pure data module beside Plan and Kit (ServerStorage.DalbitBuild);
  the server publishes it to clients as JSON, and the clients' flair builders read it as
  `ReplicatedStorage.DalbitShared.Catalogue` (a link to the same file, as Kit's).
- `Kit.Profile` (one marked section in Kit.luau): the store, the earnings, the rules' values and `Kit.Profile.Client`,
  the server and panel contract.
- `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau`: the pure rules (session ledger and merge,
  grants, shop), tested offline by `tests/profile.luau` there. Beside it `ProfileParts.luau` (the wearables' and the
  flair's parts, `tests/parts.luau`), `ProfileFlair.luau` (registers the flair builders on a TableDetail) and the
  client Script `ProfileFlairClient`.
- `studio/services/ServerScriptService/DalbitProfile/`: the profile server (a new feature folder, so it touches no
  other builder's scripts).
- The MOON panel lives with the other edge discs in `studio/player/client/` (its EVENTS tab is the EVENTS dialog), where
  `screen_text_test.py` checks it.

## Contract between the server and the panel (Kit.Profile.Client)

- `ReplicatedStorage.DalbitProfile.Config`: the published values, the catalogue as JSON.
- `Request` (client to server): `("Buy", id)`, `("Gift", id, userId)`, `("Equip", slot, id or nil)`,
  `("Hold", starId or nil)`; each checked on the server, at most one each `RequestGap`.
- `State` (server to its own player only): the player's view as JSON (balance, owned with gift ribbons, equipped,
  album, stats rows, saving on or off, a welcome flag). Points and stats are private (decision 23), so never player
  attributes.
- `Toast` (server to its own player): one toast's words ("+20 MOON MEAL", "GIFT FROM <DisplayName>", the giver's
  display name in its own case).
- Public player attributes: `Profile_Title` (the equipped title's id) and `Profile_UmbraFound` (builder2's MENU
  unlocks AFTER DARK on it).

## Decisions taken in 6c1 (for DECISIONS)

From the rules slice (151e17a, 31f1105), each where the design left it open:
1. A toast earns MOON on the first toast of each sitting only; every toast still counts in the stats and for FULL TABLE.
2. MOVE and EMOTE items are owned and played, never equipped.
3. The scarves are named by colour: "OXBLOOD SILK SCARF" and so on.
4. A celebrity met and a Sky Garden night are keyed on the server's JobId and its night count: rejoining the same
   server on the same night earns nothing more.
5. CLOUD WATCHER counts a hidden `skyGardenNights` stat.
6. NIGHTS OUT counts with DAILY (one a UTC day).
7. HEAD CHEF counts Cook shifts; SELECTA counts DJ shifts.
8. FULL TABLE is a best-ever stat: the most players in one toast at one table, 6 or more.
9. The star roster comes in from `Kit.Celeb.Stars` (builder4's ids); until it is on main, celebrity and card grants
   refuse every star.
10. A stored version newer than this one reads tolerantly and saves back with its unknown fields kept.
11. A stored value that isn't a table reads as an empty profile.
12. The welcome 100 is granted inside the save's transform whenever the store holds nothing for the player, whether
    or not the session's load succeeded (the transform sees the truth); builder5's call, amending the slice's rule.
13. Grill pieces count once a sitting per stat, so a long session stays inside the grant memory.
14. Timings: SaveDelay 8 s from the first unsaved change, AutosaveEvery 120 s, RetryEvery 60 s, GrantMemory 1000
    (reasons in Kit.Profile).
15. A session's spends that the stored balance can't cover after a failed load keep their items and floor the balance
    at 0 (keep it fun).

From the server slice (builder5's server agent):
16. A session whose load failed views its ledger on an empty profile: no welcome until the store answers (a load,
    or a save that merged onto nothing); saves run on schedule meanwhile, and a successful one counts as the load.
17. A toast's sitting is the table's key, running until that table's MealComplete for the player (ProfileRules.meal
    ends it), so each meal's first toast earns 5; a standing toast (no table) earns none; a Tower counts as a toast.
18. VISIT areas (ProfileAreas, first box wins): Eclipse, Umbra, Terrace (the wind portal, INT_X to PORTAL_X1 on the
    main floor), HwaMain, HwaLower (pit floor to the main floor), SkyGarden (the guard line, slab to ceiling), Street
    (everything under Moonlight's deck down to the fall height).
19. A Sky Garden night counts only while SkySync's NightDark is true.
20. The UMBRA FOUND badge is awarded on each session's first UMBRA entry while UmbraBadgeId is set (idempotent).
21. STAFF (brief 25 answer 3): ProfileRules.usable is the one owner (owned, or a sold item for STAFF); a STAFF view
    shows unowned equips, the save never stores them, and revoking drops them from the session (each slot shows its
    stored equip again).
22. GiftDelivered is not hooked: no saved stat counts gift orders.
23. 6b's hook paths live in Kit.Profile.Hooks until 6b's own Kit blocks land on main; FoodBus is builder2's
    ServerScriptService.DalbitNpcs.FoodBus (its interfaces.md), not ServerStorage.DalbitFood.

From the played slice (decision 25, builder5's played agent, branch 6c-played):
24. The shop's dances are mixed in by style (brief 25 answer 4, the user: "Mixed in by style"): Catalogue.Style puts
    TUTTING, WAACKING, HEEL TURN and STEEL STOMP on CLUB and SHUFFLE KICK and HARDSTYLE KICK on HARD, after each tab's
    own dances; Catalogue checks every MOVE item has a style, and EmoteList.shop that each style is a
    Kit.Emotes.DanceTabs key. The shop's emotes are on an emote wheel page of their own, MOON (Kit.MoonPanel.EmotePage),
    after Gestures: that page holds 6 of MaxSlices 8, so the four need a page. The Emotes server adds them all from the
    catalogue (EmoteList.shop), so every client gets them in the one List.
25. ReplicatedStorage.DalbitPlayer.ProfileState is State's one listener on the client (decoded once by
    MoonRules.state); MoonHud, DanceHud and EmoteWheel read the view through it, and MoonHud keeps Config, Toast and
    Request. MoonRules.usable is the client's mirror of ProfileRules.usable (owned, or sold to STAFF).
26. Without a State every shop dance and emote shows dimmed and the free ones play as ever; a tap on a dimmed one opens
    the MOON panel, on EVENTS until a State comes (the profile tabs stay Disabled), with SHOP chosen for then.
27. The Emotes server accepts a reported shop dance without checking the profile: the animation plays on the client
    whatever the server says, and the report only drives the pair and the glowsticks.
28. The panel's Kit table is Kit.MoonPanel: as Kit.Moon it replaced the moon jar's table and broke Build/Moon.

From the parts slice (decision 25 and 6a-14, builder5's parts agent, branch 6c-parts):
29. The wearables and the table flair are data: `Catalogue.PartSlots` (each slot's rig part, anchor and unit, or its
    house piece) and `Catalogue.Parts` (each item's pieces: box, wedge, cyl, ball, rod, bar, ring, lathe, tri, arc,
    spokes, beads, links, liquid, with `mirror`), every length in the item's unit; finishes by name in
    `Kit.Profile.Finish`. One builder, `ReplicatedStorage.DalbitProfile.ProfileParts`, turns a spec into a Model:
    welded to the character (`wear`) or anchored with the house piece's pivot (`flair`). The 40 items are decision 25's
    23 wearables (4 PIN, 7 NECK, 5 HEAD, 3 FACE, 1 POCKET, 3 HAND) and 17 flair items.
30. Sizes follow the body and the table, as Garments' do: a wearable's unit is its rig part's size along an axis (the
    torso's width for PIN, NECK and POCKET, the head's height for HEAD and FACE, the hand's height for HAND, the upper
    leg's for the umbrella), so it fits any body and scale; a flair piece's is its house piece's (`Kit.Profile.FlairBase`,
    builder1's `Kit.Food.Setting` sizes on a5-b1, to be read from there once 6b1 is on main).
31. Garments is not edited: 23-builder4 rewrites it, and it exports no piece helper. ProfileParts' welded piece takes
    Garments' properties (massless, no collision, query or touch, a Weld with C0). Once builder4's Garments is on main,
    exporting its piece and sharing it is the follow-up.
32. HAND items are held in the left hand: 6b's bites and sips hold food in the right (`Kit.Food.Eat.GripPart`).
33. HEAD items stay under the title's bottom on a standard R15 (`Title.Offset - Title.Height / 2` over the head's
    centre, tested), so the CHEF'S TOQUE is a short one (a band, a pleated wall and a puffed top, in starched white).
    On a larger head the server raises the title over the highest item worn on the head.
34. Each worn slot is one Model, `Profile_<SLOT>`, under the character, rebuilt when its item changes, removed when
    cleared, and built again on CharacterAdded and CharacterAppearanceLoaded (the body parts and their scale are final
    then). A rig part the character lacks wears nothing there until the next publish.
35. A flair cup carries a `Liquid` cylinder with FoodModels' fill attributes (FullH, RelCF to the pivot), laid empty
    as the place's glass is, in the house soju's colour, so the house's sip and pour drive it. A flair piece's footprint
    stays within its house piece's grown by the setting's Gap (`Kit.Profile.Parts.FlairReach`), so it never reaches a
    neighbour.
36. The BANGJJA BRASS SET is chopsticks only for now: the live setting replaces only the house chopsticks, and a brass
    spoon would lie on the house spoon. It needs Setting to hide the house spoon for the Chopsticks slot (an interface
    item for builder1).
37. The UNBROKEN LIGHTSTICK's head is lit signal red all the time; its glow on the beat in ECLIPSE needs a client beat
    pulse (ClubRig's beat) and is a follow-up.
38. Colours: Palette entries where one fits; compositions for brass in shadow, mother-of-pearl, moonstone and the soju;
    the item's own colour, with its reason, for red lacquer, copper and titanium. Silks are their Palette colour in
    SmoothPlastic with a faint sheen. UNBROKEN's signal red is unlit (SmoothPlastic) except on the lightstick's head
    (brief 23 answer 9); the lightstick's graphite handle wears a brushed-steel grip sleeve and butt cap. Cut crystal
    is SmoothPlastic, not Glass: Roblox draws no Glass part behind Glass, and the tumbler's lapping facets show black
    patches in Glass. The HEXA items reuse HEXA's mask colours and the mask's proportions (builder4's HexMaskFit).
39. Held items: the brass fan open from its rivet in the fist, down and forward in the plane beside the leg; the
    umbrella furled and carried as a cane, its tip just off the floor; the lightstick held up and forward.

From the flair fix (the Studio run on TestPlace5 found no flair at the table):
40. The flair follows 6b1's contract (Setting.luau's header, interfaces.md item 22): the profile server sends
    `Setting.equip(player, set)`, the set `ProfileParts.flairSet` (`{ Chopsticks, Cup, Plate, Tongs }`, Kit.Profile.Flair's
    values, a slot with nothing equipped absent), resent when the view's flair changes and when Setting appears;
    Setting writes each as the FlairId of the owner's place entries (the Tongs on the table's ToolRest) and the
    recipes build it through `TableDetail.wear`. Setting has no builder registry: the profile server asks it only for
    `equip`.
41. The builders are registered on TableDetail, everywhere it builds: `ProfileFlair.register(TableDetail)` calls
    `TableDetail.flair(slot, fn)` for each slot with `ProfileParts.flairs` (an item of the slot's own Catalogue slot,
    nil for any other id, so the house piece stays). The client Script `ProfileFlairClient` registers each client's;
    the profile server registers the server's (Kit.Profile.Hooks.TableDetail), which builds a held copy (Eat).
42. ProfileParts moved whole to `ReplicatedStorage.DalbitProfile` so clients reach it (it was already pure at load);
    its API is unchanged (`wear`, `flair`, `display`, `spec`, `pieces`, `finish`), with `flairSet` and `flairs` added.
    Profile and Displays require it from the feature folder.
43. The clients read the catalogue as `ReplicatedStorage.DalbitShared.Catalogue`, a link to `studio/build/Catalogue.luau`
    as Kit's is. Every client can now read the whole catalogue, the earned titles' rules among it; the Config attribute
    already published every item, its slot and price.
44. A hooked 6b module that errors or lacks a function the profile server asks of it is warned once per module
    instance, naming what it lacks, and left out (`module()`), so a changed interface never fails silently.
    `tests/parts.luau` reads Profile.server.luau's hooks and checks Setting and TableDetail, which load offline, against
    them, and checks that the set and the slot names match Setting's and the recipes'.
45. Open, builder1's and builder2's side: TableDetailClient builds every entry it finds when it starts, and
    ProfileFlairClient may register after it; an entry built before then shows the house piece until it is rebuilt
    (an attribute change, or its table going far and near). That happens when a player joins with a flaired diner
    already seated. The fix is in TableDetailClient: register the flair before the first scan, as it does
    SettingRecipes (`require(ReplicatedStorage.DalbitProfile.ProfileFlair).register(TableDetail)` when the module is
    there).
46. Open, builder1's side: Setting clears a flair with `TableItems.set(entry, { FlairId = nil })` (dress, dressTongs),
    which sets nothing, since TableItems.set clears only `TableItems.NONE`. So taking a flair item off, or the table's
    tongs owner standing with no other diner holding Tongs, leaves the old FlairId and its flair on the table. The fix
    is `FlairId = want or TableItems.NONE` (and the same for the tongs) in Setting.

Others:
- The MOON disc on the smallest phone: with EVENTS folded in (Answers 1) the column is SETTINGS, STAFF, DANCE, EMOTE,
  MOON, PHOTO, one column everywhere.
- UMBRA's room test: `Kit.umbraBox()` beside `Kit.clubBox()`, the one owner of UMBRA's footprint; MusicRooms reads it
  (the director's yes).

## Placements (brief 25 item 6, decision 27): plan stage

The boutique and the vitrine are placed in the plans only; nothing of them is built yet. The user approved both on
the plan crops (brief 25 answer 5), with one change: the boutique's island became one long table. It then turned to
run north-south (answer 6).

Boutique (`studio/context/district_plan.py`, exported in `DistrictPlan.BOUTIQUE` and as a seventh `SHOPS` kind):
- The pick: `ENTERABLE` gets `("boutique", G_HALL_DOOR, None)`. `G_HALL_DOOR` is the hall door's centre
  (`LOBBY_AXIS`, `LOBBY_HALL[1]`), and level None means any level. The picker chooses the nearest free glazed shopfront
  that fits a shop. That is the sunken market unit (80, -72, 104, -42), its front east into the market and its door at
  (104, -57). It is 46.6 from the door to the lot (67.4 to its shop door), against 76.0 for the next free unit south of
  it. The nearest street-level shopfront that fits is the W block's (-99.9, -146, -69, -110), 211 to its door. I also
  measured walking distance offline over the district's walk graph: about 122 to the boutique (down S-grand), 142 to
  the next unit and 259 to that street shopfront. Both measures pick the same unit. It is the tea shop's neighbour two
  units north, and its fascia is one of the market's lit light boxes.
- The signs: the unit's lit blade (달빛, stacked) stays, and a lit fascia box (`kinds.boutique.fascia`, Shops.fascia
  called from Shophouse's marketFront) reads `DETAIL_BUILDINGS.shops.boutique`, 달빛 over MOONLIGHT BOUTIQUE, across
  the shopfront on the unit ceiling's face. Inside, a brass wordmark hangs over the middle back vitrine, facing the
  shopfront, under the back wall's cove (`kinds.boutique.sign`).
- The interior (`boutique_fit`, in the shop frame: a along the shopfront from the left as seen from the street, d
  inward; the room is 27.6 x 20.35 inside its linings):
  - The clerk's counter is on the left wall at the back (`shop_counter`), one till long. Its end lines up with the
    back wall vitrines' fronts, so its front keeps a full aisle. The clerk stands in the strip behind it, at (87.7,
    -68.3).
  - The wall vitrines are the wearables, 1.2 m long and 0.45 m deep, as tall as their slot's sold items need (below).
    PIN, NECK and HEAD stand on the right wall, front to back; FACE, POCKET and HAND stand on the back wall, right to
    left.
  - The table flair lies on one long, low display table (answer 5: "Island as one long table"; answer 6: "Turn it
    north-south"). It is 0.9 m wide at a soban's height, with a black-glass top on a brass frame. It runs north-south
    (along a) just west of the door's way in, at plan (93.55, -58.09)-(96.55, -50.7). It goes from an aisle off the
    HEAD, NECK and PIN vitrines at its north end to an aisle off the counter's front corner at its south end. It
    measures 7.39 long by 3 wide. Answer 6 expected about 15-16 long; that figure came from reading the crop, which
    was rendered at 1.5x (42 px a stud), at 28 px a stud. The room between those vitrines' faces and the counter's
    front is 19.1, less two aisles; the counter's front corner sets the south end (an aisle measured diagonally). The
    groups sit in a row, each a quarter of the length: PLATE, CUP, TONGS, CHOPSTICKS from the south end. That end is
    nearest the door's axis and on the left as one walks in.
  - Two full-length try-on mirrors stand on the left wall, a margin short of the counter.
  - The slots come from `Catalogue.luau`: every slot but the Played ones and the Title, in Slots order.
    The table flair is the `Catalogue.PartSlots` entries set at a house piece (`house`).
  - Finishes: PolishedBlack floor, Lacquer (black glass) walls, counter and case bodies, Black ceiling, Brass trim,
    a Walnut table top on a Lacquer frame, Walnut case backs, OatmealLinen riser tops, pads and steps, a Brass cove
    field, Glow lights; two the Palette composes in `Kit.Profile.Display.Finish`: CaseGlass (the cases) and Mirror (a
    smoked mirror).
- The loop: the aisles round the table measure north 6.00 (the HEAD, NECK and PIN vitrines), south 6.00 (the
  counter's corner), east 6.00 (the shopfront glass, the way in's depth) and west 9.85 (the back wall vitrines). The
  door's opening and parked leaves stay clear an aisle deep.
- The check, H in district_plan.py: the pick, the lit sign, one place per slot (six vitrines and the table's four
  groups), fittings inside the linings, the door's way in, a 0.05-stud flood from the door at the aisle reaching all 13
  fittings (a flair group from either side of the table), and the ring round the table (its corners rounded, an
  aisle's half off it). The keepers check (E) covers the clerk. I proved that H fails when the table grows a stud
  into its end aisles, and when it grows a stud into the way in.
- The drawing: `python3 district_plan.py OUT.svg OUT.boutique.svg DistrictPlan.luau` writes the interior plan.

Vitrine (`plans/render_plan.py`, `Plan.LOBBY_VITRINE_D`, mirrored in `Circulation.lobbyPieces("main")`):
- It goes in the 151 lift hall's north-east corner: x 76-78, y 147-150. It is 2 deep off the east wall and runs from
  half a stud past the north door's jamb (146.5) to the back wall. It takes the main lobby's one planter's place
  (the user approved this, brief 25 answer 5); 150 and G keep both of theirs. On the main lobby's walls:
  - Both first piers carry the call panels.
  - Both second piers carry the benches.
  - The back wall carries the console, the fire door and that planter.
  - The south wall's two 4-stud stretches would put a shopper in front of the first lift doors and inside a call
    prompt's reach.
  The corner is the one wall place off the doors, the call panels and the core door's span.
- Its numbers: the prompt point (the case's west face middle, 76, 148.5) is 20.35 from the nearest call panel, so
  outside `Kit.Lifts.CallDistance` (10) and the lift call keeps its key. The case is 2.0 east of the core door's span,
  so off the middle walking line. The shopper's spot (73, 147) is a walk target at width 6.
- The waiting spots (brief 24 item 6): the whole west wall's run is unchanged. On the east wall only y 147-150 is
  taken, and the 24-spots subagent reports that door 6 keeps two spots.
- `Circulation.lobby` gives the vitrine its own empty branch and builds planters only by name, so nothing is built
  until the case's model.

The user kept the table at 7.39 x 3 (brief 25 answer 7).

## Boutique and vitrine build (brief 25 item 6, offline; the look-check fixes after 6c1's Studio captures)

- The boutique (`Shops.BUILD.boutique`, from `DistrictPlan.BOUTIQUE`), black glass and brass (the director's review of
  captures 30 to 34: it read as a black floor in grey plastic walls, the cases barely lit):
  - Walls: the linings in Lacquer (Water's Glass material mirrored the sky's cubemap indoors and read light grey),
    panelled by brass reveals (`kinds.boutique.panel`: strips BRASS_LINE_D square proud of the lining about every 4
    studs, skirting to ceiling, each broken where a vitrine, a mirror, the wordmark or the cove covers it).
  - Each wall vitrine is a black-glass plinth on a kick under a glass case (CaseGlass) in a fine brass frame
    (FRAME_W): the glass front and ends and a walnut back panel (`case.back`) butting the posts, a black-glass lid and
    a glow strip in its head. Its slot's sold items (`items`, counted from Catalogue.List by district_plan.py and
    checked against DisplayRules.slotItems by the boutique test) stand two to a level (`case.per_shelf`) on levels
    `case.level` apart: the plinth's top and black-glass shelves, each shelf with a glow strip under its front edge. A
    slot in `case.slot_layout` has its own: HAND's three items stand side by side on one level two levels tall, the
    case as tall as a two-level one, so the furled umbrella (about 1.9 studs) shows near life size where a 1.5-stud
    level scaled it to half (Shops' caseLayout). The tallest case (NECK, 7 items on 4 levels) stands on the 0.6 m
    plinth; every other case is as much shorter and centred on the same middle, so its items stand at eye level
    (POCKET's single item is a small case on a tall plinth). Each item stands on a riser: a black-glass block under a
    plate in oatmeal linen (`riser.top`).
  - The grounds (the second look-check: the black cap, the charcoal beret, the black chain, the furled umbrella and the
    lightstick's handle vanished on black risers in black cases): the back panels walnut (the house's warm wood, the
    table's top), a mid-dark ground against which a black item reads darker and a white or brass one lighter; the
    riser tops, the table's pads and its steps the Palette's OatmealLinen (the main floor's upholstery), a light warm
    ground on which black stands out and brass, darker and more saturated, and the silks still read. The case bodies,
    lids, shelves and walls stay black lacquer.
  - The long table: a walnut top in a brass edge (Kit.trimRect) on a black-lacquer frame, its glow strip under the rim
    carrying ShopCase. Each flair group lies on a linen pad in a brass rim, its items in the grid that gives each the
    most room (Shops' flairGrid: CUP 2 x 3, TONGS and CHOPSTICKS 1 x 4, PLATE 1 x 3), the rows behind the front one on
    steps a riser high each, covered in the pad's linen.
  - Two try-on mirrors in brass frames, smoked: the Palette's Water (opaque dark glass) with Reflectance 0.6
    (`Kit.Profile.Display.Finish.Mirror`), as the house's other mirrors (ClubMirror, HwaMirror, UmbraMirror). A Roblox
    mirror reflects only the sky's cubemap, never the room, so in the house glass's pale tint it read as a pale
    grey-green frosted sheet; over a near-black tint the reflection reads as a smoked mirror's sheen.
  - The clerk's counter (Lacquer) with a brass line and the till; the brass wordmark over the middle back vitrine,
    lettered in dark stone, under the cove (moved to the back wall, `cove_walls.boutique`). The ceiling inside the
    cove, wall to lip, is lined in brass (`cove_field`, a CoveField plate BRASS_LINE_D thick): the cove's light washes
    up onto it, where on the black ceiling its wash showed nothing, so the cove reads as a lit brass band along the
    back wall.
  - Lights: 16, 3 shadowed: a BoutiqueCase on each vitrine's head glow (BackBar's Brightness, a lamp's Range,
    unshadowed, so it reaches every level through the shelves), a BoutiqueCaseDown over each vitrine's front
    (BoutiqueDown unshadowed, so it lights through the lid), two BoutiqueDown over the table (HwaDown's Brightness and
    pool, shadowed), the table's ShopCase and the back wall's Cove (shadowed).
  - The build has 334 parts with the fascia.
- The signs' lettering (the director's rule from builder3's sign audit): `Shops.signText` lays each line in its own
  row with the world-display spacing in Kit.Display's Unit (`Kit.Profile.Display.Sign`: margin 3, pad 2, gap 2 units),
  as LiftBuild.directoryLayout does on display-audit, through `Shops.signLayout`; the fascia at WORDMARK_PPS, the
  wordmark at twice it, so each line's text stays under Roblox's 100 px text cap. Shops' older `lettering` still
  letters the other shops' boards. A layout shared with LiftBuild would mean a common home for both (for the
  director).
- Display anchors (`Kit.Profile.Display`):
  - Each is an empty Attachment on the part it stands on (a riser's linen plate, a pad or a step), upright, looking out
    to the viewer.
  - One per sold item of its slot. Each carries Slot and an Index (1..n per slot, top level first, then left to right
    as seen) and a Room (the clear space its item has).
  - Each vitrine and each flair pad has a SHOP prompt with its Slot.
- The 151 lift-hall vitrine (`Circulation.lobby`'s hallVitrine; Kit.LiftHall's VITRINE values):
  - A dark stone plinth with a pale stone top at the console's height carries a glass case in a brass frame, up to
    the lift door heads.
  - Inside are two pale stone shelves (opaque), a walnut cap and a glow strip carrying `LiftVitrineGlow`.
  - That light stands in for the planter's LiftPlanterSpot (brief 25 answer 5): its Brightness (3, the door spots'),
    unshadowed, its Range putting the hall's floor (the diffuser's height under it) at the hall spots' REACH of it, so
    the case throws a pool on the floor round its plinth (at a Range of the door's height the floor sat at the
    falloff's end and showed none). The Building is at 448 lights.
  - Its linings on the two wall sides are walnut (LiftHallWalnut, the cap's and the slats'), a ground a black item
    reads against.
  - Its glass is CaseGlass (SmoothPlastic), so the items' smoked glass and crystal show through it: Roblox draws no
    Glass-material part behind Glass.
  - It has six anchors, Featured1..6, with Index and Room, and a SHOP prompt on its west glass, its ObjectText
    `Kit.Profile.Display.FeaturedText` (FEATURED), as a boutique prompt's is its slot.
- The clerk (`StreetLookData.SHOPKEEPERS.boutique`, "Narae") wears a black knit sweater and black straight-leg
  trousers with black dress shoes. Garments have no turtleneck kind, so the knit stands in for one.
- The runtime fill (`DalbitProfile/Displays.server.luau`, `DisplayRules`, `ProfileParts.display`, which moves to
  ReplicatedStorage.DalbitProfile on 6c-server):
  - The server builds each item at its anchor and scales it to fill `Fill` (0.85) of the anchor's Room: up to
    `MaxScale` (3) times life size when small (a 0.22-stud cup or a pin reads from the aisle), down when larger
    (`DisplayRules.fit(lo, hi, room, most)`).
  - A boutique slot shows its sold items in catalogue order, every one. The vitrine shows the day's six featured
    items: three wearables and three flair, one per slot, stepping each day.
  - "Each night" is the UTC day, the DAILY rule's day, so every server shows the same six. SkySync's NightCount
    counts from each server's start and can't give that.
- The prompts: MoonHud listens on ProximityPromptService for the prompt tag (published as
  `Kit.MoonPanel.ShopPromptTag`) and calls `ProfileState.openShop(the prompt's Item)`.
- `streets/tests/looks.luau` counts seven shopkeepers: four women and three men.
- The joints gate has no boutique entry: the panes butt the cases' own posts, and the boutique's gate passes with 0
  accepted (b25-49).
- The worn items (the second look-check, captures 25 to 34):
  - The scarf: each tail is one flat bar from inside the knot (the split-off end pieces were the red sliver under the
    tails: TailLongEnd leaned the other way from TailLong and stood clear of it), longer and wider in the scarf's unit
    and tilted out off the chest, the short tail in front of the long by more than a tail's thickness. On show a NECK
    item stands on its slot's brass bust bar (Catalogue.PartSlots.NECK.stand: a neck form inside the band, a shoulder
    bar as wide as the fold, a post and a foot), built by ProfileParts.display only.
  - The lightstick: a brushed-steel grip sleeve over the graphite handle from inside the fist to the collar, and a
    steel butt cap, so the handle reads and the lit head never floats; the head's signal red and its rules stand
    (b25-37, b25-38).
  - The crystal tumbler: Crystal in SmoothPlastic (Roblox draws no Glass part behind Glass; the lapping facets showed
    black patches in Glass).
  - The crescent pin: its lune and outline in 28 segments, so the inner edge reads as a curve, not a stair.
  - The black cap: its bill's radius 0.5 of the head's height and its front dipping 0.13, so from the front it shows
    under the crown against the face.
  - The chef's toque: starched white SmoothPlastic (Fabric's weave read as knit), a plain band, a pleated wall flaring
    a little over it and a puffed top overhanging the pleats, its top 0.43 of the head's height over the head (under
    the title, b25-33).
