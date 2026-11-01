--!strict
-- The street system's names (phase 5o, the ground pedestrians): every string the DalbitStreets scripts use as a name
-- (the modules and folders they require or find, the instances they look for, NpcWalk's names they read), so no
-- streets script writes one as a literal. Pure Luau, no Roblox API: the server (ServerScriptService.DalbitStreets) and
-- the offline tests (studio/streets/tests/streetnames.luau) read one table.
--   StreetNames.Module.<m> -- this system's modules, and the folders and modules of other systems it requires or finds
--                          -- (DalbitBuild.Kit, DalbitContext.DistrictPlan, DalbitNpcs', DalbitClub's, DalbitSky's)
--   StreetNames.Inst.<i>   -- instances found by name: ReplicatedStorage.SkySync (the sky's shared clock)
--   StreetNames.Class.<c>  -- Roblox class names the scripts check found instances against (IsA)
--   StreetNames.Group.<g>  -- the NpcWalk.stats group street bodies count in
--   StreetNames.Why.<r>    -- NpcWalk.walkTo's reasons the Streets script tells apart (NoPath, Halted)
--   StreetNames.Prefix.<p> -- the prefix of a walker's name (Pedestrian .. its index)
--   StreetNames.Tag.<t>    -- CollectionService tags this system sets: Busker (the busker's root part, which b3's guitar
--                          -- sound finds)
--   StreetNames.Attr.<a>   -- attributes this system sets: Playing (a boolean on the busker's root part, true while it
--                          -- strums)
--   StreetNames.Body.<b>   -- the R15 body parts and the grip attachment the street's props are welded to
--   StreetNames.Prop.<p>   -- the names of the props' models and parts (the umbrella, the guitar, the spatula, the food)
--   StreetNames.Face.<f>   -- DistrictPlan's facing letters for a market stall (PLACES.market.faces)
--   StreetNames.Speech.<s> -- the action a street line is said as through StaffSpeech.say (the text is the street's own)
-- ModuleScript at ServerScriptService.DalbitStreets.StreetNames. Mirror of studio/streets/StreetNames.luau in the
-- project folder.
local StreetNames = {}

StreetNames.Module = table.freeze({
	Folder = "DalbitStreets",
	Names = "StreetNames",
	Signal = "StreetSignal",
	Route = "StreetRoute",
	Stream = "StreetStream",
	Looks = "StreetLooks",
	LookData = "StreetLookData",
	Guests = "StreetGuests",
	Build = "DalbitBuild",
	Kit = "Kit",
	Context = "DalbitContext",
	DistrictPlan = "DistrictPlan",
	Npcs = "DalbitNpcs",
	NpcBody = "NpcBody",
	NpcWalk = "NpcWalk",
	NpcLooks = "NpcLooks",
	Garments = "Garments",
	Clubbers = "Clubbers",
	Club = "DalbitClub",
	ClubberLookData = "ClubberLookData",
	ClubLooks = "ClubLooks",
	Sky = "DalbitSky",
	NightCount = "NightCount",
	RainLevel = "RainLevel",
	StaffSpeech = "StaffSpeech",
})

StreetNames.Inst = table.freeze({
	SkySync = "SkySync",
})

StreetNames.Class = table.freeze({
	ModuleScript = "ModuleScript",
})

StreetNames.Group = table.freeze({
	Street = "street",
})

StreetNames.Why = table.freeze({
	NoPath = "NoPath",
	Halted = "Halted",
})

StreetNames.Prefix = table.freeze({
	Pedestrian = "Pedestrian",
})

StreetNames.Tag = table.freeze({
	Busker = "DalbitBusker",
})

StreetNames.Attr = table.freeze({
	Playing = "Playing",
})

StreetNames.Body = table.freeze({
	RightHand = "RightHand",
	UpperTorso = "UpperTorso",
	RightGrip = "RightGripAttachment",
})

StreetNames.Prop = table.freeze({
	Umbrella = "Umbrella",
	Guitar = "Guitar",
	Spatula = "Spatula",
	Food = "GriddleFood",
	Sizzle = "Sizzle",
	Busker = "Busker",
	Vendor = "Vendor",
})

StreetNames.Face = table.freeze({
	North = "N",
	South = "S",
})

StreetNames.Speech = table.freeze({
	Vendor = "MarketVendor",
})

return table.freeze(StreetNames)
