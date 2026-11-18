# Brief 72 table meshes: plan (partial survey, stopped)

Stopped on request (brief 72 moved to another builder). Survey notes only; no plan sections written.

- Pipeline: tools/meshes (build.py, lib/, items/, dump_specs.py + dump_specs.luau, gen_catalogue_meshes.py,
  export_all.sh, ids.json) is cosmetics-only. dump_specs.py and gen_catalogue_meshes.py are host-side Python, which
  rules.md "Tooling is Rust" freezes: the food spec dump driver and the food mesh-table generator must be new Rust
  crates in tools/rs (luaubundle crate exists to reuse); Blender-side item modules and lib/ stay Blender Python.
- Runtime pattern: DalbitProfile ProfileMeshes (AssetService build), ProfileMeshCache (generic Seam/Cache, reusable as
  is), ProfileMeshRules (placement; liquid mesh takes the Liquid piece's size and cframe), CatalogueMeshes (generated,
  complete(id) gate).
- Current stage drivers: FoodDishes.setLevel(model, stage, step) with Kit.Food.Models Levels full/half/little/empty and
  Keep bands; Kit.Food.Eat.Portions.Dish (Banchan, Plate, Side 6; Stew = Kit.Food.Stew.Spoonfuls) with DishLeft;
  Kit.Food.Eat.Bites { Default 2, Wrap 3, Rice 5 }; Kit.Food.Eat.Sips { SojuGlass 1, BeerGlass 3, WaterCup 2,
  ChampagneTower 3, Default 3 }; FoodDrinks.setFill drives a part named Liquid via RelCF/FullH attributes plus riders
  (Foam); FoodMeat.recolour tints per side by FoodRole (tone, fat, sear, glaze) through FoodTone.part.
- Constructors (FoodModels facade): meat, slab, meatPlate, plate, banchan, stewPot, sojuGlass, beerGlass, sojuBottle,
  brownBottle, waterBottle, spill, tray, tablet (.screen), tabletStand, giftCard, garlicDish, scrapDish, mushroom,
  mushroomPlate, lettuceLeaf (wrap), plated, morsel, side. SettingModels/SettingRecipes, FoodRecipes, TableDetail not
  yet surveyed.
- Menu: about 55 items in MenuData.luau (makeItem rows, lines 166-420): grill cuts, sets, stews, plates, drinks,
  desserts, AFTER DARK cocktails.
- Not yet checked: Blender install, machine pool, README section 31, the builder-quality file overlap.
