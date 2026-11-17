# Brief 72: the runtime switch (where the meshes replace the parts, and what each food file changes)

Brief 72 items 14, 15 and 17, and the settled rules of 2026-11-16 (in the meshes brief to the implementer). The contract
is `mesh-contract.md`. The pure part is `DalbitFood/FoodMeshRules.luau`, tested by `tests/foodmeshrules.luau`, on branch
`meshes-72-rt`. Line numbers below are from that branch, at main's food files. Status: proposed to builder food for
agreement. Phase 2 applies it once food agrees.

## 1. The shape: dress the parts model, then show stages by visibility

- **One owner builds every mesh model: `DalbitFood/FoodMeshModels.luau`** (new in phase 2, Roblox side). It plays the
  part ProfileMeshes plays for the cosmetics.
  - Its session is `ProfileMeshes.cache(list, read)`, the seam added on this branch. `list(id)` is silent for an id
    FoodMeshes does not have. When FoodMeshes has the id but `complete(id)` is nil, it gives the reason. Otherwise it
    gives `FoodMeshRules.uploads(item)`, each upload once, so a pot's 9 stages create its pot one time.
  - `read` is the identity. ProfileMeshCache is reused as it is.
- **`dress(model, recipe, attrs) -> boolean`** runs after the constructor has built the parts version. It is a no-op,
  returning false, when `FoodMeshRules.itemFor` finds no item or the template is not ready yet. Otherwise:
  - It destroys the parts version's BaseParts except the item's `keep` list. A kept part with `show` false is set to
    Transparency 1. Nested Models stay, so `Piece<i>`, Chopsticks, Spoon and Tongs keep their handles. WorldPivot,
    PrimaryPart (the tray's Board is kept), and the Screen and Tablet slab are untouched.
  - It adds every `FoodMeshRules.parts(item)` part, which means every stage's parts, each placement once. Each is a clone
    of the template MeshPart for its upload, with:
    - Size = `size` and CFrame = pivot * `CFrame.new(components)`;
    - name = `placement.name` (Liquid and Foam keep their runtime names);
    - RelCF and FullH on the parts that ride the fill (`rides`, `fullH`), so `FoodDrinks.setFill` works unchanged;
    - FoodSide and FoodRole on the tinted roles;
    - the finish's colour and material on liquid and glow, and the finish's Transparency on a textured mesh with a
      finish;
    - the attributes `MeshStages` (`FoodMeshRules.joinStages`) and `MeshT0` (its shown transparency).
  - It stamps `MeshItem` on the model, then calls restage.
- **`restage(model, attrs) -> changeAt?`** is a no-op on a parts model. On a meshed model it:
  - takes `FoodMeshRules.stageFor` and sets `MeshStage`;
  - sets each mesh part to MeshT0 when `showsAt` its stage, else to 1;
  - returns `changeAt` (a simmering pot's next spoonful).

  No instance is made or destroyed by a stage change. So a held copy keeps its PrimaryPart (`largest`,
  `EatHeldModel.luau:91-101`, which may pick a hidden stage's part, still welded), its welds, its grip attributes, and
  the HeldScale that HeldSize applied to every part at build. Pours and sips toggle Transparency only.
- **`paint(part, colour, material, transparency)`** is the one painter for tinted parts.
  - A part with a SurfaceAppearance gets `SurfaceAppearance.Color = colour` and keeps its material. Contract section 5
    still has this open for Studio: the sear overlay's AlphaMode with a tinted Color.
  - A plain part gets Color and Material as today.
  - Transparency stays 1 while the part's stage is hidden.
- **The stage context**, built once:
  - `names` = Kit.Food.Detail.Attr's Level, DishLeft and Fill, `Kit.Food.Table.PiecesAttribute`, and
    `Hand.ATTR.EntryBitesLeft`;
  - `levels` = `Kit.Food.Models.Levels`;
  - `stew` = `Kit.Food.Stew`;
  - `now` = `workspace:GetServerTimeNow()`, the server's clock, as `EatWorld.now`.
- **New Kit keys (phase 2):**
  - `Kit.Food.Mesh = { ItemAttribute, StageAttribute, StagesAttribute, T0Attribute, VesselAttribute, SlabRecipe,
    TrayRecipe, TabletRecipe }`.
  - These are client and server gameplay values. Build reads only `ItemAttribute`, and only if section 2.9 is taken.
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
-- :256-262 fills, after FoodModels.setFill(...)
+		FoodMeshModels.restage(model, attrs)   -- after setFill, so a hidden stage's Foam stays hidden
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

No change.
- `setFill` (`FoodDrinks.luau:37-55`) finds the mesh Liquid, which is a direct child with RelCF and FullH. Its Size.X
  stretch is the liquid mesh's height axis (contract section 4).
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
+	if changeAt ~= nil then rec.timer = task.delay(changeAt - workspace:GetServerTimeNow(), later, rec) end
-- :100-106 drop: cancel rec.timer
-- :164 changed
-	if model and rec.full and name ~= A.Held and name ~= A.Recipe then
+	if model and (rec.full or rec.meshed) and name ~= A.Held and name ~= A.Recipe then
-- :361 the scan's near/far flip
-		if rec.full ~= nearOf(rec) then
+		if rec.full ~= nearOf(rec) and not rec.meshed then
-- :224 slabBuild, and the slab flip at :373-374, by FoodMeshModels.ready(SlabRecipe, slab attrs) the same way
-- beside :150 onFlair: a template that becomes ready rebuilds what showed parts (the cache has no hot swap)
+scope:add(FoodMeshModels.onReady(function(id) for _, rec in records do if rec.itemId == id then later(rec) end end end))
```

- `rec.itemId` is the id `FoodMeshModels.itemFor` gave at build. Slabs get the same treatment.
- Copies the server built before their template was ready stay parts until they are rebuilt.

### 2.5 `FoodClient.client.luau`

`paint` (`:228-235`) becomes `FoodMeshModels.paint`. Its call in `colour` (`:263-266`) passes the transparency.

```lua
-			paint(c.part, colour3, materialName)
-			if transparency ~= nil then c.part.Transparency = transparency end
+			FoodMeshModels.paint(c.part, colour3, materialName, transparency)
```

`scanColoured` (`:172-181`) already finds the mesh parts by FoodSide and FoodRole. The far loop (`:385-400`) colours a
slab's model whenever `live.pieces[slab]` exists, so a meshed far piece is tinted at the far cadence with no change.

### 2.6 `EatHeldModel.luau` and `EatFood.luau` (server held copies)

A meshed held food shows its bite stage instead of being scaled. Parts items keep the scaling.

```lua
-- EatHeldModel :655 trimHeld gains the bites left
-	function world.trimHeld(char: Diner, scale: number): boolean
+	function world.trimHeld(char: Diner, scale: number, left: number): boolean
 		...
+		local meshed = FoodMeshModels.meshedIn(held)   -- held, or its Morsel child, carrying MeshItem
+		if meshed ~= nil then
+			FoodMeshModels.restage(meshed, { [m.Hand.ATTR.EntryBitesLeft] = left })
+			return true
+		end
-- :138-162 setFill, after FoodModels.setFill(copy, f):   FoodMeshModels.restage(copy, { [A.Fill] = f })
-- :692-697 heldLevel, after FoodModels.setLevel(copy, level):   FoodMeshModels.restage(copy, { [A.Level] = level })
-- EatFood :412 and :747 pass step.left and left
```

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
parts.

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
4. One Liquid mesh at one cf across all of a vessel's stages; riders may differ per stage.
5. `keep` covers every part that hosts an emitter, light or animated attribute (the stew's Bubble, its steam host).

## 4. Open

- Studio check (contract section 5): SurfaceAppearance Color on the alpha sear overlay, and MeshPart Transparency over a
  SurfaceAppearance (MeshT0 and the stage toggle rely on it).
- A held copy holds every stage's parts. A 9-stage pot is about 9 times one stage's meshes, against the parts version's
  hundreds of ring parts.
