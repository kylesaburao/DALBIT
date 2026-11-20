# Brief 72: the table's food, drinks and tableware as Blender meshes

## The user's request (2026-11-16)

"Convert the food items into meshes made in blender rather than blocks. The construction of the blender mesh and
texture assets should be done with Opus 5.5 high effort agents. A sonnet agent should automatically judge the assets
until no major or minor issues are found."

"Furthermore, food and drink items should have stages of consumption"

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Area: food and ordering (the food builder,
which also holds brief 71). Brief 71 item 5 draws each item's own model from `FoodModels` inside its progress rings, so
the meshes appear there with no change to brief 71.

## What exists (read before building)

- `tools/meshes/README.md` and `docs/builders/mb3.md`: the cosmetics' Blender pipeline (Blender 5.3, spec dump, item
  modules, turnaround renders, bake, FBX export, upload folder and fill-in list, `ids.json`, the generated runtime
  module) and the lessons it learned. This brief reuses and extends it rather than building a second pipeline.
- mb1's runtime switch for cosmetics (ProfileMeshes, ProfileMeshRules, ProfileMeshCache): meshes built at run time with
  `AssetService:CreateMeshPartAsync` and `CreateSurfaceAppearanceAsync`, the parts version kept until an item's ids all
  arrive.
- The parts models: `FoodModels` (the facade) over `FoodModelKit`, `FoodMeat`, `FoodDishes`, `FoodDrinks`, `FoodPot`,
  `FoodDevices`, `FoodSides`, and `SettingModels`; the cooking ramp `FoodTone`; `Workspace.README` section 31
  ("Eating", "Drinks"); `Kit.Food.Eat.Bites`.
- **A rule this brief changes:** `docs/ops/rules.md` "Materials and geometry" (built-in materials and parts only) and
  DECISIONS Q2 ("PC fidelity, no custom meshes"). The user's answers here add the table's food, drinks and tableware as
  an exception with uploaded meshes and textures; the director writes the exception into rules.md and DECISIONS.

## The user's answers

Round 1 (2026-11-16):

1. **Scope:** "Everything on the table, EXCEPT for the grill top. (Food, drinks and dishes, plus the trays, tablets,
   cutlery holders)". Every menu item as served (the meat cuts raw and on the grill, banchan, stews in their pots,
   plates, desserts, drinks), the glasses, bottles, plates, bowls and pots they come in, the trays, the tablets, the
   cutlery holders and the rest of the place setting. The grill top stays as it is. The tablet keeps a lit screen the
   tablet screen client and brief 71 can draw on.
2. **Cooking:** "Detailed texture, tinted live (Rec)". Each cut has a detailed texture (marbling, fat edges, grain)
   that the existing cooking colours (`FoodTone`'s ramp, each side on its own) tint live as it cooks, so the smooth
   change keeps working. Sear and grill marks are painted in as it browns.
3. **Sign-off:** "You see one sheet, then upload (Rec)". When every asset passes the judge, the user gets one review
   sheet: each item turning, beside its current block version, and each consumption stage. The user approves or sends
   items back before the upload folder is made, as with the cosmetics.
4. **Detail:** "Realistic, colour + surface maps (Rec)". Photo-real at 1024 px colour maps, plus surface relief
   (normal) maps where they matter (meat grain, rice, stew surface, glass). Roughness and metalness use the pipeline's
   shared swatches where one value covers a mesh.

Round 2 (2026-11-16):

5. **Uploads:** "You upload, send back ids (Rec)". One upload folder per batch under
   `$MOONLIGHT_ROOT/uploads/` with plain names (rules.md "Asset names": the object, never a drink,
   alcohol or similar word) and a fill-in list; the user uploads and sends the ids back through the director
   (`USER_REQUIRED_ACTIONS.md`). Until an item's ids all arrive it keeps its parts version, so nothing breaks in between.
6. **Eating:** "Whole-dish stages". Each dish is sculpted as a set of whole-dish stages swapped as it is eaten (item 9
   sets how many), not as pieces that vanish.
7. **Far tables:** "Full detail, engine thins it (Rec)". One detailed mesh per item and stage; Roblox's own level of
   detail lightens it at a distance. No second far mesh.
8. **The judge loop:** "No limit, but flag at 6 (Rec)". Each asset loops between its modeller and the judge until the
   judge finds no major or minor issue. An asset still failing after 6 rounds is flagged to the director (who tells the
   user) with the judge's open notes, and its loop carries on while the other assets continue.

Round 3, stages of consumption (2026-11-16):

9. **Food stages:** "One per bite, plus finished (Rec)". A sculpted stage for every bite step the item already has
   (`Kit.Food.Eat.Bites`: most foods 2, a wrap 3, rice 5, a shared dish 6 portions), plus a finished stage. A 2-bite
   dish has full, half eaten and finished. Every bite visibly changes the dish.
10. **Drink stages:** "Smooth level + stage details (Rec)". The liquid still rises smoothly while pouring and falls
    with each sip (a separate liquid mesh shaped to its glass, bottle or pot, as `FoodDrinks.setFill` drives now), and
    the vessel changes in stages as it goes down: beer foam thins and leaves lacing on the glass, a soju glass keeps a
    last film, condensation fades, a bottle shows its level through the glass. Stews' bubbles and steam stay as they
    are.
11. **Finished:** "Realistic leftovers (Rec)". A finished dish or drink shows what a real table looks like until a
    server clears it: sauce smears and a few grains of rice on plates, a scraped stew pot with a ring, chopstick marks
    in the banchan, foam rings in beer glasses.

## Build items

12. **Agents (the user's words):** every mesh and texture is built by Opus 5.5 agents at high effort (one per item or
    small family of items). A Sonnet agent judges each asset from its turnaround renders and fit report: shape, size
    and placement against the parts version and the table's spots, realism of the textures, each consumption stage,
    the tint's cooking range for meat, upload names. It sorts its notes as major or minor. The loop ends only when the
    judge reports none of either (item 8).
13. **Pipeline:** extend `tools/meshes/` for the table's items (a spec dump from `FoodModels`, `SettingModels` and
    `FoodDevices`, item modules, renders including every stage, the export and upload folder). The item modules are
    Blender Python because Blender runs Python; any new non-Blender tool, such as the generator of the runtime mesh
    table, is a Rust crate in `tools/rs/` (rules.md "Tooling is Rust").
14. **Runtime:** a generated module lists each item's meshes, maps, sizes and stages by upload name. The food runtime
    switches each model to its meshes once all its ids exist, through one owner on the pattern of mb1's ProfileMeshes,
    keeping the constructors' API (`FoodModels`), the parts a client animates or recolours, the spots, and `setFill`.
    Cosmetics that already have meshes (cups, plates, chopsticks, tongs in `CatalogueMeshes`) keep theirs.
15. **Stages at run time:** the stage shown follows the item's current bite count and fill (items 9 to 11), on every
    client, including NPC diners' food.
16. **Checks:** the meshes suite and offline tests for the stage choice and the switch, then a Play check on the
    builder's test place once ids exist: a full meal at a grill table (raw to charred meat, each bite stage, a poured and
    sipped drink to its finished look, a stew down to its pot ring, clearing), the brief 71 rings showing the meshes, and
    the parts version still shown for any item without ids.

## Round 4 (2026-11-16, meshes' questions through the director)

17. **NPC food:** "Yes, NPC food empties" (Rec). NPC diners' dishes and glasses go down through the same consumption
    stages: npc-clock's eating animation steps the same food levels, so NPC tables show dishes eaten down and their
    leftovers (item 15).
18. **Drinks' vessels:** "A vessel per drink now" (against the rec of meshing today's vessels only). Every drink is
    served in its own vessel in this brief, which changes serving and pouring (`Kit.Food.Table.DrinkLay`, the drink
    recipes, `PourRules`, the tools). The set, approved by the user ("Approve this set", Rec):
    - SOJU, GRAPEFRUIT SOJU, YUJA SOJU: the green soju bottle and shot glasses, as now;
    - BEER, SOMAEK: the beer bottle and beer glass, as now;
    - MAKGEOLLI: a brass kettle that pours into shallow brass bowls;
    - BARLEY TEA: a ceramic teapot and handle-less cups;
    - FULL MOON (highball): a tall highball glass with ice;
    - ECLIPSE: a coupe;
    - HALO (no alcohol): a stemmed glass;
    - MOONWATER (soda): a tall glass with a crescent of ice;
    - UMBRA OLD FASHIONED: a rocks glass with one big ice cube;
    - CHAMPAGNE TOWER: its coupes, as now;
    - the bars' and lounges' other drinks by type the same way.
    The kettle and the teapot pour into their bowls and cups as the soju bottle pours into shot glasses; the cocktails
    come poured, one glass each, sipped down with item 10's stage details. Upload names name the vessel, never the drink
    (rules.md "Asset names").
19. **Order of work:** "Sheet first as planned" (against the rec of a 3-item pilot). Every item is made and judged, the
    user reviews the one sheet (item 3), then the whole upload.

## Round 2 (2026-11-17, dir5, food's item 18 questions)

20. **Somaek's vessels:** the user chose "Beer + soju bottles, beer glass" (the item 18 text said "the beer bottle and
    beer glass, as now", but the build laid the soju bottle and shots). Somaek lays a beer bottle, a soju bottle and a
    beer glass.
21. **Liquid and ice finishes** (director, keeps today's build): the 15 new entries in Kit.Food.Models.Finish mix
    existing Palette swatches and add no Palette or Kit.Finish entry, so they are within the freeze.
22. **Menu card glyphs per vessel** (director): not in this pass; the cards keep the BeerGlass glyph. Next pass.
23. **Render pace** (the user, 2026-11-17, through dir5: "Expedite the renders. 4x"): the meshes run lane runs four
    tablemeshes calls in parallel, one family each with its own output folder, and the judge after each family as
    before. During any Play the lane drops back to one call.
24. **Flags at 6 rounds** (the user, 2026-11-17, through director d2): the plated japchae, "Accept it as is" (a MAJOR
    note open: the heap reads as a smooth brown mound under strands); the plated seafood pancake and plated hotteok,
    "Accept both (Recommended)" (one minor note, the overhead view's cut faces, traced to the review render's
    lighting). Director d2's reading, removed as a step that cost more than it protected: a 6th-round fail on minor
    notes only is accepted at once and listed in meshes' report; only a MAJOR note at 6 rounds comes to the user.

## Drink liquid colours (the user, 2026-11-19, "Change all")
Asked by director dir6 for meshes: the liquids take their colour from Kit.Food.Models.Finish only. Answer "Change all":
Beer about (236,140,12) golden lager; Somaek about (238,214,130) pale straw (both SmoothPlastic, opaque); WalnutSmoke
Mix 0.25 to 0 (pure Walnut); OxbloodNegroni Mix 0.3 to 0.1; UmbraOldFashioned a deeper amber.
Palette (the user, 2026-11-19, "Add a lager colour", asked because the frozen Palette capped beer at (202,115,57)): add
one Palette colour, golden lager (236,140,12), used for Beer and Somaek.
Uploads (the user, 2026-11-19: "Please have the food meshes and textures ready in 1 folder. I can batch upload and it's a
lot easier if they're all in the same folder."): every food mesh and texture goes in one upload folder, with one list.

## Held food icons (the user, 2026-11-20)

In the brief 72 Play the hotbar showed three held foods (two Japchae morsels and a DoenjangJjigae spoonful) with the
same generic chopsticks glyph as the chopsticks, because a food Tool has no icon. Asked whether meshes gives held food
its icons in this pass, the user: "yes". Each held food and drink in the hotbar shows its own food, from its mesh
template (a viewport of the template if the hotbar draws its own slots, so no upload), and its name.
Order, the user the same day: "Get what is available in moonlight, then the hotbar icons are pass 2": the runtime
switch lands into MOONLIGHT once its Play passes, without waiting for the icons; the icons follow as pass 2.
Meshes then found the glyph is a regression from the switch (the hotbar draws each Tool's model; a meshed held copy had
nothing drawable). The user: "Wait for the fix (Recommended)": the switch lands together with the hotbar fix, so
MOONLIGHT never shows the glyph. Names: "Hover pill is enough (Recommended)": the name stays a pill on hover and on
switching slots.

## The scissors (the user, 2026-11-20)

The user, on the new scissors: "Scissors weren't constructed correctly". Both the house scissors (tools-74) and the tray
scissors (reupload-uv, setting_tools) are built as one flat steel strip split into a V with both grips on one side, not
as two blades that cross at the pivot, each running from its own grip through the pivot to the opposite side. Both are
rebuilt as real scissors before upload; their files are held out of the uploads until then. The judge passed them, so
the judge's checks gain the object's working construction (for scissors: two separate blades crossing at a pivot).

## The held chopsticks in the published game (the user, 2026-11-20)

Playing the published game after the switch: "This doesn't look right" (a plate-like white slab held upright with the
chopsticks through it, the meat strips edge-on above the tips), and "There are 2 sets of chopsticks in hand". Asked to
roll back or fix forward, the user: "Fix forward". Meshes fixes both at the cause; one short Play, then landing, then
the user saves and publishes.
The held grip, the user: "Pinched at one end (Recommended)": a held item that keeps its size (a strip, piece, leaf or
wrap) is gripped near one end between the tips, its length running on past the tips the way the sticks point. This
replaces the crosswise layout the parts version had.
