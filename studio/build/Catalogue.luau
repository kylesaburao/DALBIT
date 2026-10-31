-- The MOON shop's catalogue (phase 6c1; docs/detail-notes/6c-design.md decisions 24, 25 and 30): every cosmetic,
-- move, emote and title, as plain data that requires nothing. The prices are the user's (decision 24: "earn one item
-- every evening or two", an evening earning about 150-200 MOON; decision 25's list taken as written, without
-- seasonal sets). Read by ServerScriptService's profile server (passed to ReplicatedStorage.DalbitProfile.ProfileRules,
-- which never requires it) and by the offline tests (studio/services/ReplicatedStorage/DalbitProfile/tests).
--
-- An item is keyed by a stable lower_snake id that outlives a renamed item (a stored profile keeps ids, never names):
-- the slot's word, then the item's own. Fields: id; name, its display name in UPPER CASE as on screen (MAITRE D' has
-- an apostrophe; no middle dot anywhere); slot, one of Slots; price in MOON, nil for an earned title; earn, an earned
-- title's rule (below); look, what it is, for whoever builds its parts.
--
-- An earned title's rule (ProfileRules.unlocked reads it), one of:
--   { stat = name, at = n }      a counter stat (Kit.Profile.Stats) at n or more
--   { shifts = role, at = n }    shifts finished in that role (Kit.Npc.Staff's role names) at n or more
--   { best = name, at = n }      a best-ever stat (Kit.Profile.Best) at n or more
--   { flag = "umbra" }           UMBRA found
--   { cards = group }            the album holds every star of that Kit.Celeb.Groups group
--   { met = "all" }              every star in Kit.Celeb.Stars met
-- ModuleScript at ServerStorage.DalbitBuild.Catalogue. Mirror of studio/build/Catalogue.luau in the project folder.
local Catalogue = {}

-- the slots in the order the SHOP and OWNED tabs show them (decision 26: by slot)
Catalogue.Slots = { "CHOPSTICKS", "CUP", "TONGS", "PLATE", "PIN", "NECK", "HEAD", "FACE", "POCKET", "HAND", "MOVE",
	"EMOTE", "TITLE" }

-- the slot whose equipped item shows under the player's name to everyone (decision 23); its earned items have rules
Catalogue.Title = "TITLE"

-- slots whose items are played from the DANCE panel and the emote wheel once owned, never equipped (decision 25:
-- unbought ones show dimmed there); every other slot holds one equipped item
Catalogue.Played = { MOVE = true, EMOTE = true }

-- the part specs of the wearables and the table flair, by item id (6a-14: part-built and welded on; flair at the
-- owner's seat): built in 6c1's wearables step, empty until then
Catalogue.Parts = {}

-- the animation each MOVE and EMOTE item plays, by item id: a name in Kit.ClubLife.Anim (the dances, with their beats
-- in DanceBeats) or in Kit.Profile.Emotes (the emotes), where its uploaded id lives (studio/anim/out/Shop)
Catalogue.Anims = {
	move_tutting = "Tutting", move_waacking = "Waacking", move_shuffle_kick = "ShuffleKick",
	move_heel_turn = "HeelTurn", move_steel_stomp = "SteelStomp", move_hardstyle_kick = "HardstyleKick",
	emote_finger_heart = "FingerHeart", emote_cap_flick = "CapFlick", emote_deep_bow = "DeepBow",
	emote_cheers_to_all = "CheersToAll",
}

-- the DANCE panel tab each MOVE item sits on among the free dances, by item id (brief 25 answer 4, "Mixed in by
-- style"): a Kit.Emotes.DanceTabs key, written out because this module requires nothing; ServerScriptService.DalbitPlayer.Emotes
-- (EmoteList.shop) checks each against the tabs when it publishes
Catalogue.Style = {
	move_tutting = "Club", move_waacking = "Club", move_heel_turn = "Club", move_steel_stomp = "Club",
	move_shuffle_kick = "Hard", move_hardstyle_kick = "Hard",
}

-- every item in the panel's order: by slot (Slots), then as decision 25 lists them
Catalogue.List = {
	-- CHOPSTICKS (table flair)
	{ id = "chopsticks_lacquer", name = "LACQUER CHOPSTICKS", slot = "CHOPSTICKS", price = 150,
		look = "black lacquer, mother-of-pearl inlay" },
	{ id = "chopsticks_red_lacquer", name = "RED LACQUER", slot = "CHOPSTICKS", price = 150,
		look = "red lacquer chopsticks" },
	{ id = "chopsticks_bangjja_brass", name = "BANGJJA BRASS SET", slot = "CHOPSTICKS", price = 200,
		look = "hand-forged brass chopsticks and spoon" },
	{ id = "chopsticks_titanium_2100", name = "TITANIUM 2100", slot = "CHOPSTICKS", price = 300,
		look = "matte black titanium, lit tips" },
	-- CUP (table flair)
	{ id = "cup_brass_soju", name = "BRASS SOJU CUP", slot = "CUP", price = 150, look = "brass soju cup" },
	{ id = "cup_onggi_shot", name = "ONGGI SHOT CUP", slot = "CUP", price = 150, look = "onggi earthenware shot cup" },
	{ id = "cup_smoke_glass_soju", name = "SMOKE GLASS SOJU CUP", slot = "CUP", price = 200,
		look = "smoked glass soju cup" },
	{ id = "cup_celadon_makgeolli", name = "CELADON MAKGEOLLI BOWL", slot = "CUP", price = 200,
		look = "celadon makgeolli bowl" },
	{ id = "cup_crystal_tumbler", name = "CRYSTAL TUMBLER", slot = "CUP", price = 250, look = "cut crystal tumbler" },
	{ id = "cup_gold_rim_coupe", name = "GOLD-RIM COUPE", slot = "CUP", price = 250, look = "coupe with a gold rim" },
	-- TONGS (table flair)
	{ id = "tongs_copper", name = "COPPER TONGS", slot = "TONGS", price = 100, look = "copper grill tongs" },
	{ id = "tongs_moonstone", name = "MOONSTONE TONGS", slot = "TONGS", price = 150,
		look = "tongs with white stone handles" },
	{ id = "tongs_titanium", name = "TITANIUM TONGS", slot = "TONGS", price = 200, look = "titanium tongs" },
	{ id = "tongs_gilt", name = "GILT TONGS", slot = "TONGS", price = 300, look = "gilt tongs" },
	-- PLATE (table flair)
	{ id = "plate_black_stoneware", name = "BLACK STONEWARE", slot = "PLATE", price = 150,
		look = "black stoneware plate" },
	{ id = "plate_celadon", name = "CELADON", slot = "PLATE", price = 250, look = "celadon plate" },
	{ id = "plate_bangjja_brass", name = "BANGJJA BRASS", slot = "PLATE", price = 300,
		look = "hand-forged brass plate" },
	-- PIN (wearable)
	{ id = "pin_brass_moon", name = "BRASS MOON PIN", slot = "PIN", price = 200, look = "brass moon pin" },
	{ id = "pin_crescent_enamel", name = "CRESCENT ENAMEL", slot = "PIN", price = 200, look = "enamel crescent pin" },
	{ id = "pin_unbroken", name = "UNBROKEN PIN", slot = "PIN", price = 250, look = "graphite and red UNBROKEN pin" },
	{ id = "pin_hexa", name = "HEXA PIN", slot = "PIN", price = 250, look = "HEXA's pin" },
	-- NECK (wearable)
	{ id = "neck_scarf_oxblood", name = "OXBLOOD SILK SCARF", slot = "NECK", price = 300, look = "oxblood silk scarf" },
	{ id = "neck_scarf_teal", name = "TEAL SILK SCARF", slot = "NECK", price = 300, look = "teal silk scarf" },
	{ id = "neck_scarf_ivory", name = "IVORY SILK SCARF", slot = "NECK", price = 300, look = "ivory silk scarf" },
	{ id = "neck_scarf_royal_blue", name = "ROYAL BLUE SILK SCARF", slot = "NECK", price = 300,
		look = "royal blue silk scarf" },
	{ id = "neck_scarf_signal_red", name = "SIGNAL RED SILK SCARF", slot = "NECK", price = 300,
		look = "signal red silk scarf" },
	{ id = "neck_black_chain", name = "BLACK CHAIN", slot = "NECK", price = 350, look = "black chain" },
	{ id = "neck_pearl_strand", name = "PEARL STRAND", slot = "NECK", price = 400, look = "pearl strand" },
	-- HEAD (wearable)
	{ id = "head_black_cap", name = "BLACK CAP", slot = "HEAD", price = 250, look = "black cap" },
	{ id = "head_chefs_toque", name = "CHEF'S TOQUE", slot = "HEAD", price = 300, look = "chef's toque, worn off shift" },
	{ id = "head_charcoal_beret", name = "CHARCOAL BERET", slot = "HEAD", price = 300, look = "charcoal beret" },
	{ id = "head_club_visor", name = "CLUB VISOR", slot = "HEAD", price = 400, look = "black visor, violet edge" },
	{ id = "head_dj_headset", name = "DJ HEADSET", slot = "HEAD", price = 400, look = "DJ headset" },
	-- FACE (wearable)
	{ id = "face_round_tinted", name = "ROUND TINTED GLASSES", slot = "FACE", price = 300,
		look = "round tinted glasses" },
	{ id = "face_shield_shades_2100", name = "2100 SHIELD SHADES", slot = "FACE", price = 400,
		look = "one-piece shield shades" },
	{ id = "face_hexa_mask", name = "HEXA MASK", slot = "FACE", price = 600, look = "HEXA's mask" },
	-- POCKET (wearable)
	{ id = "pocket_umbra_square", name = "UMBRA POCKET SQUARE", slot = "POCKET", price = 250,
		look = "UMBRA pocket square" },
	-- HAND (wearable)
	{ id = "hand_brass_fan", name = "BRASS FAN", slot = "HAND", price = 300, look = "brass fan" },
	{ id = "hand_terrace_umbrella", name = "TERRACE UMBRELLA", slot = "HAND", price = 300,
		look = "black umbrella, brass tip" },
	{ id = "hand_unbroken_lightstick", name = "UNBROKEN LIGHTSTICK", slot = "HAND", price = 500,
		look = "signal red lightstick, glows on the beat in ECLIPSE" },
	-- MOVE (dances, the user's upload flow)
	{ id = "move_tutting", name = "TUTTING", slot = "MOVE", price = 300, look = "tutting" },
	{ id = "move_waacking", name = "WAACKING", slot = "MOVE", price = 300, look = "waacking" },
	{ id = "move_shuffle_kick", name = "SHUFFLE KICK", slot = "MOVE", price = 300, look = "shuffle kick" },
	{ id = "move_heel_turn", name = "HEEL TURN", slot = "MOVE", price = 300, look = "heel turn" },
	{ id = "move_steel_stomp", name = "STEEL STOMP", slot = "MOVE", price = 300,
		look = "UNBROKEN-style point choreography" },
	{ id = "move_hardstyle_kick", name = "HARDSTYLE KICK", slot = "MOVE", price = 300, look = "hardstyle kick" },
	-- EMOTE (the user's upload flow)
	{ id = "emote_finger_heart", name = "FINGER HEART", slot = "EMOTE", price = 300, look = "finger heart" },
	{ id = "emote_cap_flick", name = "CAP FLICK", slot = "EMOTE", price = 300, look = "a soju bottle-cap flick" },
	{ id = "emote_deep_bow", name = "DEEP BOW", slot = "EMOTE", price = 300, look = "deep bow" },
	{ id = "emote_cheers_to_all", name = "CHEERS TO ALL", slot = "EMOTE", price = 300, look = "cheers to all" },
	-- TITLE, bought
	{ id = "title_regular", name = "REGULAR", slot = "TITLE", price = 150 },
	{ id = "title_night_owl", name = "NIGHT OWL", slot = "TITLE", price = 300 },
	{ id = "title_gourmet", name = "GOURMET", slot = "TITLE", price = 300 },
	{ id = "title_high_roller", name = "HIGH ROLLER", slot = "TITLE", price = 600 },
	{ id = "title_vip", name = "VIP", slot = "TITLE", price = 1000 },
	-- TITLE, earned, not sold
	{ id = "title_grill_master", name = "GRILL MASTER", slot = "TITLE", earn = { stat = "perfectPieces", at = 100 } },
	{ id = "title_head_chef", name = "HEAD CHEF", slot = "TITLE", earn = { shifts = "Cook", at = 25 } },
	{ id = "title_barkeep", name = "BARKEEP", slot = "TITLE", earn = { stat = "drinksMixed", at = 50 } },
	{ id = "title_maitre_d", name = "MAITRE D'", slot = "TITLE", earn = { stat = "guestsSeated", at = 100 } },
	{ id = "title_selecta", name = "SELECTA", slot = "TITLE", earn = { shifts = "Dj", at = 10 } },
	{ id = "title_umbra_initiate", name = "UMBRA INITIATE", slot = "TITLE", earn = { flag = "umbra" } },
	{ id = "title_steel", name = "STEEL", slot = "TITLE", earn = { cards = "UNBROKEN" } },
	{ id = "title_starstruck", name = "STARSTRUCK", slot = "TITLE", earn = { met = "all" } },
	{ id = "title_cloud_watcher", name = "CLOUD WATCHER", slot = "TITLE", earn = { stat = "skyGardenNights", at = 10 } },
	{ id = "title_full_table", name = "FULL TABLE", slot = "TITLE", earn = { best = "toastTable", at = 6 } },
}

-- every item by its id, each with `order`, its place in List
Catalogue.Items = {}
do
	local slots = {}
	for _, slot in Catalogue.Slots do
		slots[slot] = true
	end
	for slot in Catalogue.Played do
		assert(slots[slot], "Catalogue.Played: no slot " .. slot)
	end
	assert(slots[Catalogue.Title], "Catalogue.Title: no slot " .. Catalogue.Title)
	for order, item in Catalogue.List do
		assert(string.match(item.id, "^[a-z][a-z0-9_]*$"), "Catalogue: id not lower_snake: " .. item.id)
		assert(Catalogue.Items[item.id] == nil, "Catalogue: id twice: " .. item.id)
		assert(slots[item.slot], "Catalogue." .. item.id .. ": no slot " .. tostring(item.slot))
		assert(item.name == string.upper(item.name), "Catalogue." .. item.id .. ": name not in capitals")
		assert((item.price == nil) == (item.earn ~= nil), "Catalogue." .. item.id .. ": a price or an earn rule, not both")
		assert(item.earn == nil or item.slot == Catalogue.Title, "Catalogue." .. item.id .. ": only titles are earned")
		item.order = order
		Catalogue.Items[item.id] = item
	end
	-- every MOVE item has a style, and only MOVE items have one
	for _, item in Catalogue.List do
		assert((item.slot == "MOVE") == (Catalogue.Style[item.id] ~= nil),
			"Catalogue.Style: " .. item.id .. (if item.slot == "MOVE" then " has no style" else " is not a MOVE"))
	end
	for id in Catalogue.Style do
		assert(Catalogue.Items[id], "Catalogue.Style: no item " .. id)
	end
end

return Catalogue
