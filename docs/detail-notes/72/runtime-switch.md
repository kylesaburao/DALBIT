# Brief 72: the runtime switch (where the meshes replace the parts, and what each food file changes)

Brief 72 items 14, 15 and 17, and the settled rules of 2026-11-16 (in the meshes brief to the implementer). The contract
is `mesh-contract.md`. The pure part is `DalbitFood/FoodMeshRules.luau`, tested by `tests/foodmeshrules.luau`. Status:
agreed by builder food and builder quality (2026-11-16), with their conditions in section 5; phase 2 applies it (branch
`meshes-p2-rt`): `DalbitFood/FoodMeshModels.luau` and sections 2.1 to 2.8, tested offline by
`DalbitFood/tests/foodmodels.luau`'s mesh section (fake templates on the build mock), `tests/tool_grip.luau`,
`tests/eat_food.luau` and `tests/tray.luau`. The diff sketches in section 2 name the call sites by function; their line
numbers are from the 2026-11-16 files.

## 1. The shape: dress the parts model, then show stages by visibility

- **The templates are built at Edit time.** A script can't create a MeshPart or set a SurfaceAppearance's maps from an
  asset id at run time, so `ServerStorage.DalbitBuild.Build.FoodMeshTemplates` builds them into
  `ReplicatedStorage.DalbitFoodMeshes` (`DalbitFood/FoodMeshNames.Folder`), as `Build/CosmeticMeshes` does for the
  cosmetics.
  - A template is one upload spec (`DalbitFood/FoodMeshKeys.spec`): the upload name, its mesh id, its map ids and
    `alpha`. Size, frame, model and role are set when a model is dressed, so a placement re-export rebuilds nothing.
  - It is one Folder per template key holding one MeshPart named by the upload name. An upload with maps carries its
    SurfaceAppearance (with AlphaMode Transparency, set at Edit time with the maps, when `alpha`), and one with no maps
    carries none. The folder carries the spec's fingerprint (`FoodMeshNames.Attr.Fingerprint`).
  - The keys come from `FoodMeshKeys.templates(FoodMeshes)`, over the complete items (each upload once,
    `FoodMeshRules.uploads`) and the complete chopsticks finishes (`FoodMeshes.Finishes`, their meshes). An upload name
    with one spec across them is keyed by its name. So HousePlate is one template for every plated item, prop_plate
    among them. A name with several specs keys each spec by the name, `FoodMeshKeys.SEP` and its owner: the first item id
    (else finish key) that uses it. The meat uploads are the case: a raw cut and its plate share a mesh id,
    but each carries its item's atlas. `templates` also gives each complete item's and finish's upload names to their keys
    (`keys`, `finishes`). The chopsticks finishes' runtime finds its templates through `finishes`.
  - A rerun builds only new or changed specs (`CosmeticMeshPlan`, reused as it is) and removes a template no complete
    item or finish uses. A failed create leaves that template out, warns and lists it, and never stops the rest.
- **One owner builds every mesh model: `DalbitFood/FoodMeshModels.luau`** (new in phase 2, Roblox side). It plays the
  part ProfileMeshes plays for the cosmetics.
  - At load it takes `FoodMeshKeys.templates(FoodMeshes)` once, the same pure call the Build makes, so both agree on
    the keys.
  - Its session is `ProfileMeshCache.new(seam)`, keyed by item id and reused as it is:
    - `list(id)` is silent for an id FoodMeshes does not have, and gives the reason when `complete(id)` is nil.
      Otherwise it gives `FoodMeshRules.uploads(item)`, each upload once, so a pot's 9 stages clone its pot one time.
    - `create(id, uploads)` clones each upload's MeshPart from `DalbitFoodMeshes[keys[id][upload.name]]`, a local
      FindFirstChild and Clone with no yield. It errors naming the first missing folder or MeshPart.
  - A missing template means the item is not ready: the cache warns once, and the item keeps its parts version for
    the session. Templates are in the place before any script runs, so an item is meshed from its first use, or shows
    parts all session. Nothing watches for a template arriving later: there is no `onReady` (the director, 2026-11-20).
    With no template folder at all, one warning says so and every item stays parts.
  - The template folder is found beside the module's own folder (`script.Parent.Parent`, ReplicatedStorage in the
    place), so the offline mock gives a fresh session its own root.
- **At a MOONLIGHT turn** (the template folder is place content: Rojo syncs the Build module and FoodMeshes, never the
  folder), from execute_luau in Edit, once the place holds this code:

  ```lua
  local b = game.ServerStorage.DalbitBuild:Clone()
  local f = game.ReplicatedStorage.DalbitFood:Clone()
  local r = require(b.Build.FoodMeshTemplates).build(game.ReplicatedStorage, require(f.FoodMeshes))
  b:Destroy(); f:Destroy()
  return r.templates, r.meshes, r.appearances, #r.built, #r.kept, #r.removed, #r.failed, r.failed, r.incomplete, r.incompleteFinishes
  ```

  - The clones get past Edit's require cache. A relative require resolves inside an unparented clone, and FoodMeshes'
    requires stay inside DalbitFood (FoodMeshRules, FoodActRules, Stew, Hand). The Build module requires FoodMeshKeys
    and FoodMeshNames by service path, which Edit caches, so after a change to FoodMeshKeys or FoodMeshRules the run
    is made in a fresh Studio session.
  - The expected totals are the ones `luau studio/build/tests/food_mesh_templates.luau` prints from the FoodMeshes it
    reads: one folder and one MeshPart per template, and one SurfaceAppearance per template with maps. A rerun builds
    0 and keeps them all.
  - The place is saved after the run. The turn's expected diff names the new `ReplicatedStorage.DalbitFoodMeshes`.
- **`dress(model, recipe, attrs) -> boolean`** runs after the constructor has built the parts version. It is a no-op,
  returning false, when `FoodMeshRules.itemFor` finds no item or the item has no template this session. A grill or held
  piece of a cut with `lengths` dresses as the length item nearest its `PieceLen` share (`FoodMeshRules.nearestLength`,
  ties to the longer), up to the family's longest. A longer piece (`FoodMeshRules.pastLengths`: a whole strip off a
  platter, a strip lifted uncut) dresses as its cut's slab meat (`Kit.Food.Mesh.SlabRecipe` on the same attributes),
  shortened to its share as `FoodRecipes.onSlab` does. Otherwise:
  - It destroys the parts version's BaseParts except the item's `keep` list, and keeps the model's pivot where it was. A `keep` entry matches every part with
    its name and path: the tablet's three ScreenRow parts, which setNote hides by name, and the gift card's two
    CardPanel parts, each carrying a SurfaceGui. A kept part with `show` false is set to Transparency 1. Nested Models stay, so `Piece<i>`, Chopsticks, Spoon and Tongs keep their handles. WorldPivot,
    PrimaryPart (the tray's Board is kept), and the Screen and Tablet slab are untouched.
  - It adds every `FoodMeshRules.parts(item)` part, which means every stage's parts, each placement once. Each is a clone
    of the session template's MeshPart for its upload, with:
    - Size = `size` and CFrame = pivot * `CFrame.new(components)` (each mesh's rot ends with the import turn,
      `FoodMeshes.Turn`: Roblox's import turns a file's geometry 180 degrees about y);
    - name = `placement.name` (Liquid and Foam keep their runtime names);
    - RelCF and FullH on the parts that ride the fill (`rides`, `fullH`), without the import turn, so `FoodDrinks.setFill` steps them in the item frame;
    - FoodSide and FoodRole on the tinted roles;
    - the finish's colour and material on liquid and glow, and the finish's Transparency on a textured mesh with a
      finish;
    - the attributes `MeshStages` (`FoodMeshRules.joinStages`) and `MeshT0` (its shown transparency).
  - It stamps `MeshItem` on the model and calls restage.
  - On an item with a Liquid, it then calls `FoodDrinks.setFill(model, attrs.Fill or 1)`. The constructor sized the
    parts Liquid from its `fill` option, but the mesh Liquid arrives at full height.
  - On an item with tinted parts, it paints the raw tint once: each tinted mesh takes the colour, material and
    transparency the parts version's part of its FoodSide and FoodRole had, which `FoodModels.meat` gave it.
- **`restage(model, attrs) -> changeAt?`** is a no-op on a parts model. On a meshed model it:
  - takes `FoodMeshRules.stageFor` and sets `MeshStage`;
  - sets each mesh part to its shown transparency when `showsAt` its stage, else to 1. A part's shown transparency is
    `MeshT0`, or the tint's last transparency (`MeshTint`, written by paint) on a tinted part, so a sear overlay that
    a stage shows stays as see-through as its tint;
  - hands the fill handles to the shown stage. Parts that ride the fill carry their RelCF as `MeshRelCF` (at table
    scale). Restage writes `RelCF` only on the shown stage's riders and liquid, removes it from the others, names the shown stage's
    liquid `Liquid`, and gives the others `MeshParkedName`. A vessel may then carry its own liquid mesh per stage: a
    flared coupe, a stemmed glass or a brass bowl, whose single liquid shape would poke through the wall as setFill
    shortens it. setFill's contract: one direct-child Liquid with RelCF and FullH, and riders with RelCF.
    It never reaches a hidden stage's rider or liquid. The RelCF it writes is `MeshRelCF`'s offset times the model's
    `Kit.Food.Tools.ScaleAttribute` (1 without one), since HeldSize scales only RelCF and FullH, so a Tool's copy at
    HeldScale stays in scale across a stage change;
  - returns `changeAt` (a simmering pot's next spoonful).

  No instance is made or destroyed by a stage change. So a held copy keeps its PrimaryPart (`largest`,
  `EatHeldModel.luau:91-101`, which may pick a hidden stage's part, still welded), its welds, its grip attributes, and
  the HeldScale that HeldSize applied to every part at build. Pours and sips toggle Transparency only.
- **`paint(part, colour, material?, transparency?)`** is the one painter for tinted parts (`material` an
  Enum.Material, resolved by the caller).
  - A part with a SurfaceAppearance gets `SurfaceAppearance.Color = colour` and keeps its material. Contract section 5
    still has this open for Studio: the sear overlay's AlphaMode with a tinted Color.
  - A plain part gets Color and Material as today.
  - It records the tint's transparency on the part as `MeshTint`, and applies it only while the part's stage shows
    (else the part stays at 1). A plain part takes the transparency as today. With no transparency (the slab's top),
    nothing but the colour and material is written.
  - A stage change never depends on paint running again. FoodClient's ColourMemo (q70-foodclient) skips a repaint when
    the cooking stage has not moved, so restage restores the shown transparency itself.
- **The stage context**, built once:
  - `names` = Kit.Food.Detail.Attr's Level, DishLeft and Fill, `Kit.Food.Table.PiecesAttribute`, and
    `Hand.ATTR.EntryBitesLeft`;
  - `levels` = `Kit.Food.Models.Levels`;
  - `stew` = `Kit.Food.Stew`;
  - `now` = `workspace:GetServerTimeNow()`, the server's clock, as `EatWorld.now`.
- **Also:** `isVessel(part, keepAttribute)` (2.1's flair), `meshedIn(held)` (2.6), `ready(recipe, attrs)` (2.4),
  `shorten(model, share)` (a slab's meat at its length share, food's brief 73 condition: each mesh part's size and place
  along X) and `finish(model, key)` (a CHOPSTICKS cosmetic's flair model shown as `FoodMeshes.Finishes[key]`'s meshes:
  its parts replaced, each mesh at the house piece's lean (`Kit.Profile.FlairBase[finish.part]`, as ProfileParts.flair
  leans its pieces) times its place and size in studs; `HeldTools.chopsticks` calls it, so the held pair shows it).
- **New Kit keys (phase 2):**
  - `Kit.Food.Mesh = { ItemAttribute, StageAttribute, StagesAttribute, T0Attribute, TintAttribute, RelCFAttribute, ParkedName, VesselAttribute, SlabRecipe,
    TrayRecipe, TabletRecipe }`.
  - These are client and server gameplay values, in `studio/build/Kit.luau` (one copy: the clients' Kit is a symlink to
    it). Build reads only `ItemAttribute`, and only if section 2.9 is taken.
    The template build reads no Kit key; its names are `FoodMeshNames`.
- **NPC food** goes through the same entry attributes: the NPC eat API writes Level, DishLeft, Fill and Pieces as players'
  bites do. It needs nothing of its own.

## 2. Each food file's change (diff sketches)

### 2.1 `FoodRecipes.luau`

Dress right after the constructor, before any flair, and restage in the three update helpers.

```lua
-- :43 requires
+local FoodMeshModels = require("./FoodMeshModels")
-- :178-185 showLevel, after FoodModels.setLevel(...)
+	FoodMeshModels.restage(model, attrs)
-- :256-262 fills, before FoodModels.setFill(...)
+		FoodMeshModels.restage(model, attrs)   -- before setFill: it hands Liquid, RelCF and FullH to the shown stage
-- :164-171 trimTo gains attrs; trim and :417/:426 pass them
+	FoodMeshModels.restage(model, attrs)
-- every full (:196, :211, :241, :267, :291, :302, :317, :348, :359, :371, :379, :390, :403, :416, :436, :445, :453,
-- :460, :467, :474, :487):
-		local model = FoodModels.x(parent, ...).model
+		local model = FoodModels.x(parent, ...).model
+		FoodMeshModels.dress(model, <recipe name>, attrs)
```

- **Plate flair** (`:201-205`): with meshes, drop only the vessel.

  ```lua
  -			if p:IsA("BasePart") and p:GetAttribute(FoodModels.ATTR.Keep) == nil then
  +			if p:IsA("BasePart") and FoodMeshModels.isVessel(p, FoodModels.ATTR.Keep) then
  ```

  On a meshed model, `isVessel` is true for parts that carry `VesselAttribute`. On a parts model it is true for parts
  without Keep, as today. This needs meshes to keep the plate a separate mesh in every plated stage (asked of meshes).
- **Cup flair** (`:271-275`): unchanged. Dressing first leaves the mesh Liquid, which is the only direct child kept, and
  setFill still moves it.
- **`R.Piece.full`** (`:487-488`): dress, then colour.

  ```lua
  +		FoodMeshModels.dress(built.model, recipe, attrs)
  		cooked(built, piece)
  ```

  On a meshed model, `cooked` (`:112-124`) colours through `FoodMeshModels.paint` over the FoodSide and FoodRole parts
  instead of `FoodModels.recolour`.
- **`onSlab`** (`:157-158`): `FoodMeshModels.dress(built.model, Kit.Food.Mesh.SlabRecipe, slab:GetAttributes())`.
- **Names:** the recipe names that are literals here (Plate, Banchan, SojuGlass, BeerGlass, SojuBottle, MeatPlate,
  StewPot, BrownBottle, WaterBottle, GiftCard, KitchenCard, Piece) move to `FoodSides.NAME`. The selectors in the
  generated table and the recipes then read one table.

### 2.2 `SettingRecipes.luau`

Dress in each full before `flairOver` (`:36-45`). The Chopsticks and Tongs flair replaces the nested model, which holds
the meshes. It is unchanged.

### 2.3 `FoodModels`, `FoodDrinks`, `FoodDishes`

- `setFill` (`FoodDrinks.luau`) finds the mesh Liquid, which is a direct child with RelCF and FullH. Its Size.X
  stretch is the liquid mesh's height axis (contract section 4); it steps each part along its RelCF pose's X and keeps
  the part's own rotation relative to that pose (a mesh's import turn). Dress calls it once after building (section 1).
- `setLevel` (`FoodDishes.luau:342-373`) finds no Keep parts on a meshed dish and only sets Level. Restage shows the
  stage.
- `framed` and the facade stay parts-only. Rings and menu cards (MenuCardModel's `{recipe, attrs}` into a recipe's full)
  are dressed through 2.1.

### 2.4 `TableDetailClient.client.luau`

A meshed item is full at every distance.

```lua
-- :121 build
-	local fn = if rec.full then def.full else def.simple
+	rec.meshed = FoodMeshModels.ready(attrs[A.Recipe], attrs)
+	local fn = if rec.full or rec.meshed then def.full else def.simple
-- after the build succeeds: a simmering pot's next spoonful
+	local changeAt = FoodMeshModels.restage(model, attrs)
+	nextStage(rec, changeAt)   -- at changeAt: restage the model again and set the next one
-- :100-106 drop: cancel rec.timer
-- :164 changed
-	if model and rec.full and name ~= A.Held and name ~= A.Recipe then
+	if model and (rec.full or rec.meshed) and name ~= A.Held and name ~= A.Recipe then
-- :361 the scan's near/far flip
-		if rec.full ~= nearOf(rec) then
+		if rec.full ~= nearOf(rec) and not rec.meshed then
-- :224 slabBuild, and the slab flip at :373-374, by FoodMeshModels.ready(SlabRecipe, slab attrs) the same way
```

- The pot's timer restages the model at `changeAt` (no rebuild) and sets the next one; `drop` cancels it.
- No template becomes ready mid-session (section 1), so nothing rebuilds on a template's arrival: no `onReady`.

### 2.5 `FoodClient.client.luau`

`paint` (`:228-235`) becomes `FoodMeshModels.paint` at ColourMemo's call sites (`colourSlab` with no transparency,
`colour` with the tint's), FoodClient's material cache resolving the name. Its call in `colour` (`:263-266`) passes the
transparency.

```lua
-			paint(c.part, colour3, materialName)
-			if transparency ~= nil then c.part.Transparency = transparency end
+			FoodMeshModels.paint(c.part, colour3, materialName, transparency)
```

`scanColoured` (`:172-181`) already finds the mesh parts by FoodSide and FoodRole. The far loop (`:385-400`) colours a
slab's model whenever `live.pieces[slab]` exists, so a meshed far piece is tinted at the far cadence with no change.

### 2.6 `EatHeldModel.luau` and `EatFood.luau` (server held copies)

A meshed held food whose item has bite stages (`FoodMeshModels.bitten`) shows its bite stage instead of being scaled.
Parts items, and a meshed item with no bite stages (the slab meat a piece past its length family dresses as), keep the
scaling.

```lua
-- EatHeldModel :655 trimHeld gains the bites left
-	function world.trimHeld(char: Diner, scale: number): boolean
+	function world.trimHeld(char: Diner, scale: number, left: number): boolean
 		...
+		local meshed = FoodMeshModels.meshedIn(held)   -- held, or its Morsel child, carrying MeshItem
+		if meshed ~= nil and FoodMeshModels.bitten(meshed) then
+			FoodMeshModels.restage(meshed, { [m.Hand.ATTR.EntryBitesLeft] = left })
+			return true
+		end
-- :138-162 setFill, before FoodModels.setFill(copy, f):   FoodMeshModels.restage(copy, { [A.Fill] = f })
-- :692-697 heldLevel, after FoodModels.setLevel(copy, level):   FoodMeshModels.restage(copy, { [A.Level] = level })
-- EatFood :412 and :747 pass step.left and left
```

- `left` is typed, every caller of `trimHeld` passes it (found by grep, not only these two), and both modules' header
  contracts name the change (quality's condition).
- EatHeldModel's `CLASS.Part` is `"BasePart"` (`:63`), so `largest`, `parts()`, the welds and HeldSize reach
  MeshParts.
- Held setFill (`:149-161`) unwelds only `Liquid` and the first `Foam`. It is to run after restage and to unweld and
  reweld every direct child that carries RelCF, since a stage may have several riders. No setFill caller caches the
  Liquid instance: all of them look it up by name on each call. The loop also covers parts copies: their Liquid,
  Foam and FoamCrown already carry RelCF (`FoodModelKit.liquid`, `:315-329`), and setFill moves only parts that carry
  RelCF. Quality's condition: offline tests for a parts copy at setFill, and for a meshed copy's scale staying the same
  across its b stages.
- The fit to `Kit.Food.Eat.Morsel` and HeldScale scale a meshed copy once at build, from its full stage's box, not the
  box of every stage together. Nothing refits at a stage change, since bitten stages are sculpted smaller on purpose.
  Held morsels are one item per source food (`morsel_<food>`).
- Copies are built from the recipe's full, so they arrive dressed at the entry's stage. A food picked up with kept bites
  arrives at `b<kept>`.
- A grill piece or wrap still goes at its last bite through `consume`. `b0` is never shown, and an item missing a stage
  shows the next fuller one, so meshes need not sculpt `b0`.

### 2.7 `FoodTray.luau`, `FoodTablets.luau` (server, not entries)

```lua
-- FoodTray :183-192, after FoodModels.tray(...), before model.PrimaryPart = boardPart (Board is kept)
+		FoodMeshModels.dress(model, Kit.Food.Mesh.TrayRecipe, {})
-- FoodTablets :157, after FoodModels.tablet(...) (the Screen and the Tablet slab are kept)
+		FoodMeshModels.dress(built.model, Kit.Food.Mesh.TabletRecipe, {})
```

`WorkGear.luau:261` and `WorkPropsParts.luau:308` (DalbitWork) also build trays. Their owner adds the same line, or keeps
parts. FoodTray takes FoodMeshModels as an optional dep (loaded from `m.shared` by name), so its offline test runs with or
without it.

### 2.8 `TableDetail.luau`

No change. The near and far decision stays pure, and the meshed choice is the client's (2.4).

### 2.9 The Build/Props empty setting (client swap; a `studio/build` change, so it merges at a MOONLIGHT turn)

- `Props.plate`, `banchan`, `chopsticks`, `tumbler` and `bottle` (`Build/Props.luau:213`, `:232-250`) wrap each prop in
  a Model with WorldPivot at its foot, and stamp `Kit.Food.Mesh.ItemAttribute` with the item id (`prop_plate`,
  `prop_banchan_<kind>` and so on, as the dump names them).
- A small client script, `FoodMeshProps.client.luau`:
  - dresses a local clone of each prop into a client folder;
  - sets the prop's parts' LocalTransparencyModifier to 1;
  - mirrors the parts' Transparency to the clone, because `Setting.hide` and `show` (`FS/Setting.luau:179-201`) set
    Transparency 1 on the server while a place is laid.
- The client never destroys a replicated prop part, so the server's hide and show keep reaching it.

## 3. Asked of meshes (the generated FoodMeshes.luau)

1. Per-item `select = { {recipe, attrs, absent} }` in entry-attribute terms.
   - The most specific match wins. Absent defaults (Food 1, the cut's MeatClass, a beer with no FoodItem) are each a
     selector of their own.
   - Slabs, trays and tablets use the Kit.Food.Mesh pseudo-recipes. Props carry their id instead.
2. The table is typed by FoodMeshRules' types: Item, Stage, Mesh, Frame, Keep, Selector. Fields beyond these fail Luau's
   nested-table check.
3. Every flair slot's vessel is a separate mesh, flagged `vessel` (Plate, Cup).
4. A vessel's liquid may differ per stage (its own mesh, cf and full_h), for flared vessels. One liquid across the
   stages stays the common case. Riders may differ per stage.
5. `keep` covers every part that hosts an emitter, light, SurfaceGui or animated attribute. Meshes reports: the stew
   keeps only `Stew` (show false, the steam emitter's handle), its bubbles sculpted into each stage, and prop_plate
   shares the plate's HousePlate mesh.
6. An upload name shared by items is one geometry and UVs (contract section 2), and its maps may follow each item's atlas.
   Each distinct spec (name, mesh id, map ids, `alpha`) is one template (section 1), so the names need not change.

## 4. Open

- Section 2.9 (the Build/Props empty setting) is not applied: it re-parents built props into Models, which moves the
  Snapshot sums, and adds a client script, so it waits for its own MOONLIGHT turn.
- The house CHOPSTICKS and SCISSORS: no generated item selects `Kit.Food.SeatTools.Mesh`'s HeldChopsticks or
  HeldScissors, so `HeldTools` dresses them through the switch and they stay part stand-ins until meshes adds those
  selectors (with the re-pivot `HeldTools.ready` already makes from the box).
- A meshed held copy's fit to `Kit.Food.Eat.Morsel` and HeldScale is from the box of every stage's parts together,
  which is the full stage's where the bitten stages are sculpted inside it.
- The table's own CHOPSTICKS flair (Utensils) still shows the cosmetic's parts; the finish meshes show on the held pair.
- Studio check (contract section 5): SurfaceAppearance Color on the alpha sear overlay, and MeshPart Transparency over a
  SurfaceAppearance (MeshT0 and the stage toggle rely on it).
- Studio check: a SurfaceGui still draws on a Transparency 1 part (the gift card's CardPanel).
- The template build has not yet run in a place. What it checks there: each create, `AlphaMode` Transparency set at Edit
  time on the `alpha` uploads, the totals against the test's, and a rerun that builds 0.
- A stew pot carries its Stew attributes only from its first spoonful or splash (`EatFood.luau:236-253`,
  `FoodWire.luau:116-134`). Until then the server counts it full, and it shows `s8` with no `changeAt`, as the server
  does.
- A held copy holds every stage's parts. A 9-stage pot is about 9 times one stage's meshes, against the parts version's
  hundreds of ring parts.

## 5. Conditions of the agreement (2026-11-16)

- Builder food:
  - Recipe-name literals move to `FoodSides.NAME`.
  - The NPC eat API writes the same attributes as a player's bite.
  - Rebase onto brief 73 (food-73: `onSlab` and `FoodMeat.slab` draw a cut bite at its length share). The slab
    pseudo-recipe scales a bite mesh to that share, or carries a bite stage sized for it.
  - Apply 2.7 on top of brief 71 (food-71: FoodTablets' order-row publisher, FoodTray's pickup book). Both change
    again in brief 74.
  - Kit.Food.Mesh is its own block.
  - 2.9 waits for a MOONLIGHT turn, so the director is told.
- Builder quality (FoodClient, EatHeldModel, EatFood):
  - Rebase onto q70-foodclient (fc06e48c1), which rewrites `colour` and `colourSlab` and adds ColourMemo.
    FoodMeshModels.paint goes in place of `paint` at its new call sites, so the 2.5 line numbers will move.
  - Stage changes never rely on per-frame paint (section 1).
  - `trimHeld`'s `left` is typed, every caller is updated, and the header contracts name the change.
  - Quality reads the diff while the checks run.
