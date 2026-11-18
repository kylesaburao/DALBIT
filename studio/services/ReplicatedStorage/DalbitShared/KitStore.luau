--!strict
-- The Robux store (brief 61): what MOONLIGHT sells for Robux, read by the server's Store (ServerScriptService.
-- DalbitProfile.Store, the one owner of MarketplaceService) and by the clients (ReplicatedStorage.DalbitProfile.
-- StoreRules, through DalbitShared.Kit). Script-only values: no Build or context constructor reads them. Each entry is
-- { Name, Robux (its price, shown as the plan's number: the product's own price is set in the Creator Hub), Line (a pass,
-- pack or moment: the STORE row's few words), Description, Id }; Id is the Creator Hub's game pass or developer product id, nil until the user creates it, and an entry with no
-- Id shows unavailable and never errors (USER_REQUIRED_ACTIONS.md). Passes are game passes, the rest developer
-- products. Names and descriptions are the user's words (brief 61 answers); screen text goes through HudText's upper case.
-- Kit sets Kit.Store to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitStore)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitStore (studio/build/KitStore.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitStore. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitStore.luau in the project folder.

return function()
	-- Kit.Store's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.Store = {
		-- the kinds of thing sold, the BuyRobux action's `kind`
		Kinds = { Pass = "Pass", Pack = "Pack", Moment = "Moment", Item = "Item" },
		PassOrder = { "Vip", "DoubleMoon", "GiftItems", "PhotoExtras", "Bartender", "Chef", "Dj" }, -- the order listed
		PackOrder = { "Moon500", "Moon1650", "Moon6250" }, -- the packs, the moments and the moments bought only while in
		MomentOrder = { "DroneShow", "Confetti" }, -- ECLIPSE (the confetti), in the order the STORE tab lists them
		EclipseMoments = { "Confetti" },
		VipPass = "Vip", -- the pass the VIP set and title are held by (Catalogue.Sale.Vip)
		GiftPass = "GiftItems", -- the pass that lets its holder gift premium items
		DoublePass = "DoubleMoon", -- the pass that doubles the MOON earned by play
		VipTitle = "title_vip", -- the Catalogue title the VIP pass holds, shown in gold under the name
		-- the multiplier on MOON earned by play (ProfileMultiplier): VIP alone, DOUBLE MOON alone, both passes together;
		-- STAFF earn none. The welcome, goal rewards, rank-ups, set rewards, milestones, packs, gifts and refunds are never
		-- multiplied, nor is any debit
		Multiplier = { Vip = 1.5, DoubleMoon = 2, Both = 3 },
		PassAttributePrefix = "Pass_", -- each held pass is published on its Player as the attribute Pass_<PassKey> (true or false)
		MoonRate = "Moon500", -- the pack whose MOON per Robux a premium item is worth as MOON when it can't be granted
		-- the bounded retry of the store's own DataStore and MarketplaceService calls: a call that fails is tried again
		-- Gap seconds later, Tries times in all, then the receipt waits for Roblox's next delivery (NotProcessedYet)
		Retry = { Tries = 3, Gap = 2 },
		-- the bought moments (DalbitProfile's Moments): the server shows one at a time and the rest wait; a purchase is
		-- never refused at receipt, so the waiting list can pass the max, which only the pre-prompt check reads. A moment
		-- the show or the venue refuses for another reason than a live staff show is tried again Gap seconds later, Tries
		-- times in all. MomentWords' %s is the buyer's DisplayName in upper case, cut to NameMax letters; Anonymous stands
		-- in when the buyer is gone. The two modules are found by their dotted paths (ProfileWatch).
		MomentQueueMax = 5,
		MomentWords = { DroneShow = "%s STARTED A DRONE SHOW", Confetti = "%s FIRED THE CONFETTI" },
		MomentAnonymous = "SOMEONE",
		MomentNameMax = 20,
		MomentRetry = { Tries = 12, Gap = 5 },
		MomentModules = {
			Sky = "ServerScriptService.DalbitSky.SkyMoments",
			Club = "ServerScriptService.DalbitClub.ClubMoments",
		},
		-- the PolicyService keys read from a player's policy info (GetPolicyInfoForPlayerAsync)
		PolicyKeys = { Gift = "IsPaidItemTradingAllowed", Buy = "IsEligibleToPurchaseCommerceProduct" },
		-- Line: the few words a STORE row shows (one row wide, upper case); Description: the longer text of the product page
		Passes = {
			Vip = {
				Name = "VIP",
				Robux = 499,
				Line = "GOLD TITLE, VIP SET, 1.5X MOON",
				Description = "The gold VIP title, the VIP set, 1.5x MOON from play, a free confetti moment every day and first call on the ECLIPSE VIP booths.",
			},
			DoubleMoon = {
				Name = "DOUBLE MOON",
				Robux = 299,
				Line = "2X MOON FROM PLAY",
				Description = "Earn 2x MOON from everything you do in MOONLIGHT. 3x with VIP.",
			},
			GiftItems = {
				Name = "GIFT PASS",
				Robux = 99,
				Line = "GIFT PREMIUM ITEMS",
				Description = "Gift premium items to anyone in your server.",
			},
			PhotoExtras = {
				Name = "PHOTO EXTRAS",
				Robux = 149,
				Line = "FILTERS, FRAMES, STAMP",
				Description = "Six photo filters, four frames and the MOONLIGHT stamp for photo mode.",
			},
			Bartender = {
				Name = "BARTENDER PASS",
				Robux = 149,
				Line = "UNLOCK THE BAR SHIFTS",
				Description = "Unlock the bartender shift for good.",
			},
			Chef = {
				Name = "CHEF PASS",
				Robux = 199,
				Line = "UNLOCK COOK AND PASS",
				Description = "Unlock the cook and pass shifts for good.",
			},
			Dj = {
				Name = "DJ PASS",
				Robux = 299,
				Line = "UNLOCK THE DECKS",
				Description = "Unlock the DJ shift for good.",
			},
		},
		Packs = {
			Moon500 = {
				Name = "500 MOON",
				Robux = 99,
				Moon = 500,
				Line = "500 MOON",
				Description = "500 MOON for the MOONLIGHT shop.",
			},
			Moon1650 = {
				Name = "1,650 MOON",
				Robux = 249,
				Moon = 1650,
				Line = "1,500 MOON +150 BONUS",
				Description = "1,500 MOON plus 150 bonus.",
			},
			Moon6250 = {
				Name = "6,250 MOON",
				Robux = 699,
				Moon = 6250,
				Line = "5,000 MOON +1,250 BONUS",
				Description = "5,000 MOON plus 1,250 bonus.",
			},
		},
		Moments = {
			DroneShow = {
				Name = "DRONE SHOW",
				Robux = 99,
				Line = "OVER THE SKYLINE FOR ALL",
				Description = "Start a drone show over the skyline for the whole server.",
			},
			Confetti = {
				Name = "CONFETTI",
				Robux = 25,
				Line = "OVER THE ECLIPSE FLOOR",
				Description = "Fire a confetti burst over the ECLIPSE floor.",
			},
		},
		-- the premium items, by their Catalogue id (Catalogue.Sale.Robux)
		Items = {
			jade_tongs = { Robux = 49, Description = "Grill tongs with carved jade handles." },
			obsidian_chopsticks = { Robux = 49, Description = "Black chopsticks with a softly lit seam." },
			gold_leaf_plate = { Robux = 79, Description = "A grill plate finished in gold leaf." },
			starlight_shades = { Robux = 79, Description = "Shades with glinting lenses." },
			neon_fan = { Robux = 79, Description = "A hand fan edged in neon." },
			aurora_scarf = { Robux = 99, Description = "A scarf whose colour slowly drifts." },
			lantern_umbrella = { Robux = 99, Description = "An umbrella with a paper lantern glow." },
			holo_lightstick = {
				Robux = 149,
				Description = "A shimmering lightstick that pulses on the beat in ECLIPSE.",
			},
			moon_halo = { Robux = 199, Description = "A softly glowing ring above your head." },
		},
	}
	return Kit.Store
end
