# 6c phase notes (builder5)

Brief: `docs/prompts/25-6c-progression-and-roles.md`. Design: `docs/detail-notes/6c-design.md` (decisions 1-33) and
brief 25's Answers. Interfaces with 6b: `datastore-sketch.md` (this folder), builder2's
`docs/detail-notes/6b/interfaces.md` (on `b2-food`) and builder4's `docs/detail-notes/6b2/interfaces.md` (on
`23-builder4`). These notes go into DECISIONS at the record step.

## Where the code lives

- `studio/build/Catalogue.luau`: the catalogue, one pure data module beside Plan and Kit (ServerStorage.DalbitBuild);
  the server publishes it to clients as JSON.
- `Kit.Profile` (one marked section in Kit.luau): the store, the earnings, the rules' values and `Kit.Profile.Client`,
  the server and panel contract.
- `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau`: the pure rules (session ledger and merge,
  grants, shop), tested offline by `tests/profile.luau` there.
- `studio/services/ServerScriptService/DalbitProfile/`: the profile server (a new feature folder, so it touches no
  other builder's scripts).
- The MOON panel lives with the other edge discs in `studio/player/client/` (it absorbs EventsHud), where
  `screen_text_test.py` checks it.

## Contract between the server and the panel (Kit.Profile.Client)

- `ReplicatedStorage.DalbitProfile.Config`: the published values, the catalogue as JSON.
- `Request` (client to server): `("Buy", id)`, `("Gift", id, userId)`, `("Equip", slot, id or nil)`,
  `("Hold", starId or nil)`; each checked on the server, at most one each `RequestGap`.
- `State` (server to its own player only): the player's view as JSON (balance, owned with gift ribbons, equipped,
  album, stats rows, saving on or off, a welcome flag). Points and stats are private (decision 23), so never player
  attributes.
- `Toast` (server to its own player): one toast's words ("+20 MOON MEAL", "GIFT FROM <NAME>").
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
    `Kit.Profile.Finish`. One builder, `ServerScriptService.DalbitProfile.ProfileParts`, turns a spec into a Model:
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
    centre, tested), so the CHEF'S TOQUE is a short, puffed one. On a larger head the server raises the title over the
    highest item worn on the head.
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
    (brief 23 answer 9). The HEXA items reuse HEXA's mask colours and the mask's proportions (builder4's HexMaskFit).
39. Held items: the brass fan open from its rivet in the fist, down and forward in the plane beside the leg; the
    umbrella furled and carried as a cane, its tip just off the floor; the lightstick held up and forward.

Others:
- The MOON disc on the smallest phone: with EVENTS folded in (Answers 1) the column is SETTINGS, STAFF, DANCE, EMOTE,
  MOON, PHOTO, one column everywhere.
- UMBRA's room test: `Kit.umbraBox()` beside `Kit.clubBox()`, the one owner of UMBRA's footprint; MusicRooms reads it
  (the director's yes).
