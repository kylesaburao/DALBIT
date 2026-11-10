--!strict
-- The catalogue items the looks tests keep out of a pool, by catalogue id with its name (phases 5o and 5q), shared by
-- studio/npc/tests/looks.luau, studio/streets/tests/looks.luau and the club's look tests. Test data only: nothing at run
-- time reads it.
--
--   LOGO      -- items with a visible logo, patch or print; no look anywhere wears them
--   DAYTIME   -- daytime and streetwear pieces (the user, 2026-10-30, "Upscale Nightlife": no bucket hats, no cargo;
--             -- ECLIPSE never draws daytime looks): hoodies, parkas and puffers, denim jackets, flannels, cargo,
--             -- sweats, the raglan tee, light and printed skirts, green trousers, backpacks, casual hats, sneakers,
--             -- canvas shoes, high tops, work boots and the classic pants that paint sneakers. The club's, the
--             -- event's and the house customers' looks wear none.
--   EXPOSED   -- the pieces the dark techno looks keep out (brief 58 answer 2: "shown arms" means sleeveless tops, mesh
--             -- and cut-outs, and fishnets and harnesses stay out too): the sleeveless tops the look data modules
--             -- wear, by catalogue id; no module wears a mesh, cut-out or fishnet item
--   EXPOSED_GARMENTS -- the Part garments those looks keep out, by Garments' kind with its note: the strap harness
--   SAME_FACE -- faces whose catalogue ids carry the same picture (byte-identical catalogue thumbnails): a look with
--             -- either wears the same face, so the twin checks count them as one
--   CLUB_ONLY -- daytime colours kept out of ECLIPSE's pools only (the club's dancers and the event's looks), on top of
--             -- DAYTIME: the grey tee, the cream knit, the light trenches
--   NOT_DARK_HAIR -- brown, brunette, auburn, blonde and red hair, kept out of the experienced clubbers' looks (the
--             -- user: very long dark hair, dark underground looks; Straight Brunette Hair and Short and Sleek - Brown
--             -- read auburn and brown in Studio's 5q look-check)
local ClubLookData = require("../../club/ClubLookData")

local LookRules = {}

LookRules.LOGO = table.freeze({
	[7193165925] = "Shoes-Sneakers-Left-Gray (Roblox Sneakers - Gray, a Roblox square on the side)",
	[7193166879] = "Shoes-Sneakers-Right-Gray (Roblox Sneakers - Gray, a Roblox square on the side)",
	[8722159299] = "Shoes-Running-Left-Black (a Roblox square on the side)",
	[8722157748] = "Shoes-Running-Right-Black (a Roblox square on the side)",
	[9620971739] = "Roblox Button Down - White (a ROBLOX chest patch)",
	[6929524630] = "Shirt-LongSleeve-Gray (a ROBLOX chest patch)",
	[7272485361] = "Jacket-CroppedBomber-Black (a ROBLOX patch)",
	[7272484162] = "Jacket-CroppedBomber-Cream (a ROBLOX patch)",
	[6984737673] = "LC_Shirt_LongSleeve-Black_001_Accessory (a ROBLOX chest patch)",
	[7193181030] = "Outerwear-Pullover-Hoodie-Blue (ROBLOX across the chest)",
	[7192554838] = "Outerwear-Hoodie-White (ROBLOX across the chest)",
	[7192669177] = "Pants-Jeans-BlackFeminine (a ROBLOX label at the waist)",
	[18536299665] = "Jacket of Inspiration (a logo, text and emblem print across the back)",
	[14533533493] = "Dave - Jacket (a logo square on the chest)",
	[6984763785] = "Casual Sweats - Black (ROBLOX down the leg)",
	[7192664790] = "Casual Sweats - Gray (ROBLOX down the leg)",
	[9301128680] = "VIP Black T-Shirt (logo trim)",
	[9301180307] = "Black Boot - Left (VIP Black Boots, Roblox logos on the sole)",
	[9301178231] = "Black Boot - Right (VIP Black Boots, Roblox logos on the sole)",
	[12851649932] = "Karlie Kloss Boot - Left (Chunky Boots, a white bracketed K tag on the back cuff)",
	[12851653223] = "Karlie Kloss Boot - Right (Chunky Boots, a white bracketed K tag on the back cuff)",
	[9119670803] = "Striped T-Shirt - Black (a rainbow chest stripe with a Roblox square)",
	[7178736794] = "Roblox T-Shirt - Black (a Roblox square on the chest)",
})

LookRules.DAYTIME = table.freeze({
	-- hoodies and hooded jackets
	[7192553841] = "Zip Hoodie - Black",
	[6984765766] = "Zip Hoodie - Orange",
	[8648389231] = "Zip Hoodie - Teal",
	[7272475646] = "Outerwear-Jacket-Hoodie-Black",
	[7272474751] = "Outerwear-Jacket-Hoodie-White",
	[7272487528] = "Outerwear-Jacket-Hoodie-Teal",
	[7192554838] = "Outerwear-Hoodie-White",
	[7193181030] = "Outerwear-Pullover-Hoodie-Blue",
	[8516620262] = "Hooded Jacket - Gray",
	-- parkas and puffers
	[7192536563] = "Parka - Blue",
	[8648397446] = "Parka - Brown",
	[7192537374] = "Parka - Green",
	[7192543873] = "Shiny Puffer - Blue",
	[7192544729] = "Shiny Puffer - Gold",
	[7192539415] = "Shiny Puffer - Purple",
	-- denim jackets
	[8516609675] = "Denim Jacket - Light Wash",
	[8516612751] = "Denim Jacket - White",
	-- flannels
	[9284547327] = "Flannel - Gray",
	[9284557034] = "Flannel - Tan",
	[7178743190] = "Flannel - Green",
	[7178744611] = "Flannel - Red",
	[7272479528] = "Shirt-LongSleeveFlannel-Grey",
	[7272478690] = "Shirt-LongSleeveFlannel-Tan",
	-- cargo and sweats
	[6984740059] = "Cargo Pants - Brown",
	[7193193754] = "Pants-Cargo-BlueCamo",
	[7192666711] = "Pants-Cargo-LightCamo",
	[7192681239] = "Textured Leather Pants - White (cargo pockets)",
	[6984763785] = "Casual Sweats - Black",
	[7192664790] = "Casual Sweats - Gray",
	[7272469572] = "Pants-Sweatpants-Blue",
	[7272466394] = "Pants-Sweatpants-Green",
	[7272468644] = "Pants-Sweatpants-Pink",
	-- casual tops
	[7178738792] = "T-Shirt-LongSleeve_Raglan-GrayBlue",
	-- light and printed skirts and green trousers (the 5q look-check: they read as daywear)
	[9274520393] = "Chiffon Skirt - Light Yellow (a pale floral print)",
	[9240776381] = "Long Ruffle Skirt - White",
	[10012149231] = "Floral Skirt - Blue",
	[10012165008] = "Floral Skirt - Forest",
	[10012135826] = "Floral Skirt - Watermelon",
	[9913439164] = "Floral Skirt - Yellow",
	[9913441788] = "Long Flowy Skirt - Red (a printed border)",
	[7272483155] = "Pants-StraightLeg-Green",
	-- backpacks and casual hats
	[6485156628] = "Backpack",
	[6472409311] = "Nick the Philosopher - Backpack",
	[6444979472] = "Ray the Hiker - Backpack",
	[18755913627] = "Safari Backpack",
	[100425085] = "Olive Trilby (a bucket hat)",
	[10648578070] = "Beret",
	-- sneakers, canvas shoes, high tops and work boots (each bundle's left and right)
	[9482987287] = "Sneakers - White - Left",
	[9482991343] = "Sneakers - White - Right",
	[9481782649] = "Canvas Shoes - White - Left",
	[9481786623] = "Canvas Shoes - White - Right",
	[9483690316] = "Canvas Shoes - Gray - Left",
	[9483697460] = "Canvas Shoes - Gray - Right",
	[7192843096] = "Shoes-Skate-Left-Blue",
	[7192846003] = "Shoes-Skate-Right-Blue",
	[9542380884] = "High Tops - White - Left",
	[9542391112] = "High Tops - White - Right",
	[9614791602] = "High Tops - Black - Left",
	[9614793581] = "High Tops - Black",
	[9542395442] = "Work Boots - Black - Left",
	[9542450828] = "Work Boots - Black - Right",
	[7193168012] = "Shoes-Workboots-Left-Brown",
	[7193169059] = "Shoes-Workboots-Right-Brown",
	[7193170137] = "Shoes-Workboots-Left-Tan",
	[7193171232] = "Shoes-Workboots-Right-Tan",
	[7193165925] = "Shoes-Sneakers-Left-Gray",
	[7193166879] = "Shoes-Sneakers-Right-Gray",
	-- classic pants that paint sneakers on the feet
	[398633812] = "Black Jeans with White Shoes",
	[382538503] = "Black Jeans with Sneakers",
})

LookRules.CLUB_ONLY = table.freeze({
	[9112474888] = "Basic T-Shirt - Gray",
	[6984769289] = "Knit Sweater - Beige",
	[7192532009] = "Trench Coat - Beige",
	[8648380153] = "Trench Coat - White",
})

LookRules.NOT_DARK_HAIR = table.freeze({
	[3814496544] = "Straight Brunette Hair (reads auburn in Studio)",
	[3814481268] = "Straight Auburn Hair",
	[12272146163] = "Long Brunette Hair",
	[12819292] = "Long Brown Hair",
	[2042026822] = "Brunette Action Ponytail",
	[398673196] = "Blonde Action Ponytail",
	[74970636] = "Brunette Bun",
	[12272148196] = "Short Brunette Hair",
	[7272461228] = "Hair-Male-001-Brunette",
	[6993758617] = "Short and Sleek - Brown (reads brown in Studio)",
	[9243987340] = "Short and Sleek - Blonde",
	[9243995099] = "Short and Sleek - Red",
	[7193448258] = "Wavy Middle Part - Brown",
	[7193445686] = "Wavy Middle Part - Blonde",
	[9244114211] = "Wavy Middle Part - Red",
	[9244097555] = "Pony Tail - Brown",
	[9244095135] = "Pony Tail - Blonde",
	[7193449810] = "Straight Bangs - Brown",
	[7193448988] = "Straight Bangs - Blonde",
	[9244122897] = "Straight Bangs - Red",
	[9244150641] = "Braided Hair - Cool Brown",
	[9244148336] = "Braided Hair - Blonde",
	[7193455510] = "Braided Hair - Red",
	[9244060144] = "Top Knot - Brown",
	[7193437847] = "Medium Middle Part - Brown",
	[7193424874] = "Medium Middle Part - Blonde",
	[9244137452] = "Short Curls - Cool Brown",
	[7193451306] = "Curly Afro - Cool Brown",
	[7193419595] = "Side Part - Brown",
	[7193386173] = "Side Part - Blonde",
	[9243976603] = "Short Fringe - Brown",
	[7193397693] = "Short Fringe - Blonde",
	[9244033194] = "Surfer - Brown",
	[9244070571] = "Sideswept Dreads - Brown",
	[9244010432] = "Curly Fade - Brown",
})

LookRules.EXPOSED = table.freeze({
	[11625093004] = "Tank Top - Gray (sleeveless)",
	[11625089378] = "Tank Top - Red (sleeveless)",
	[11599979943] = "Tank Top - White (sleeveless)",
	[11572102984] = "Tank Top - Blue (sleeveless)",
	[14532205898] = "Pink Mehndi Sleeveless Top",
})

LookRules.EXPOSED_GARMENTS = table.freeze({
	[ClubLookData.GARMENT.Harness] = "a strap harness",
})

LookRules.SAME_FACE = table.freeze({
	[76385104] = 86487766, -- Honey Face, Woman Face
	[76383635] = 86487722, -- Kate Face, Kate Face
	[76382978] = 86487660, -- Dr. Smyth Face, Dr. Smyth Face
})

return table.freeze(LookRules)
