--!strict
-- The street system's names (phase 5o, the ground pedestrians): every string the DalbitStreets scripts use as a name
-- (the modules and folders they require or find, the instances they look for, NpcWalk's names they read), so no
-- streets script writes one as a literal. Pure Luau beside one require: the server (ServerScriptService.DalbitStreets)
-- and the offline tests (studio/streets/tests/streetnames.luau) read one table. The names clients read too (Tag and
-- Attr) are ReplicatedStorage.DalbitSky.StreetSharedNames' (studio/sky/client/StreetSharedNames.luau), re-exported
-- here: found in the place by Module.Sky and Module.SharedNames, and by its path offline.
--   StreetNames.Module.<m> -- this system's modules, and the folders and modules of other systems it requires or finds
--                          -- (DalbitBuild.Kit, DalbitContext.DistrictPlan, DalbitNpcs', DalbitClub's, DalbitSky's)
--   StreetNames.Inst.<i>   -- instances found by name: ReplicatedStorage.SkySync (the sky's shared clock)
--   StreetNames.Class.<c>  -- Roblox class names the scripts check found instances against (IsA)
--   StreetNames.Group.<g>  -- the NpcWalk.stats group street bodies count in
--   StreetNames.Why.<r>    -- NpcWalk.walkTo's reasons the Streets script tells apart (NoPath, Halted)
--   StreetNames.Prefix.<p> -- the prefix of a walker's name (Pedestrian .. its index)
--   StreetNames.Tag.<t>    -- CollectionService tags this system sets: Busker (the busker's root part, which b3's guitar
--                          -- sound finds); StreetSharedNames.Tag
--   StreetNames.Attr.<a>   -- attributes this system sets: Playing (a boolean on the busker's root part, true while it
--                          -- strums); StreetSharedNames.Attr
--   StreetNames.Body.<b>   -- the R15 body parts and the grip attachment the street's props are welded to
--   StreetNames.Prop.<p>   -- the names of the props' models and parts (the umbrella, the guitar, the spatula, the food)
--   StreetNames.Face.<f>   -- DistrictPlan's facing letters for a market stall (PLACES.market.faces)
--   StreetNames.Speech.<s> -- the action a street line is said as through StaffSpeech.say (the text is the street's own)
--   StreetNames.Key.<k>    -- the separators in keys the street builds: LaneSep (a piece's kept-path key in a lane: its
--                          -- place in the leg's stops, LaneSep, then the lane's index; StreetWalk)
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
	SharedNames = "StreetSharedNames",
	Build = "DalbitBuild",
	Kit = "Kit",
	BuildingFrame = "BuildingFrame",
	Context = "DalbitContext",
	DistrictPlan = "DistrictPlan",
	Npcs = "DalbitNpcs",
	NpcBody = "NpcBody",
	NpcWalk = "NpcWalk",
	NpcAnimSlots = "NpcAnimSlots",
	NpcAnimNames = "NpcAnimNames",
	NpcLooks = "NpcLooks",
	Garments = "Garments",
	Clubbers = "Clubbers",
	Club = "DalbitClub",
	ClubberLookData = "ClubberLookData",
	ClubLooks = "ClubLooks",
	Sky = "DalbitSky",
	SkyNames = "SkyNames",
	RainLevel = "RainLevel",
	StaffSpeech = "StaffSpeech",
})

StreetNames.Inst = table.freeze({
	SkySync = "SkySync",
})

StreetNames.Class = table.freeze({
	ModuleScript = "ModuleScript",
	Model = "Model", -- a sky car in Workspace[Kit.SkyCar.Names.CarFolder] (StreetDodge's cars)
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

-- the client-readable names: in the place by instance (ReplicatedStorage.<Module.Sky>.<Module.SharedNames>), offline
-- by path
type SharedApi = typeof(require(game:GetService("ReplicatedStorage").DalbitSky.StreetSharedNames))
local Shared = require(
	if script ~= nil
		then game:GetService("ReplicatedStorage")
			:WaitForChild(StreetNames.Module.Sky)
			:WaitForChild(StreetNames.Module.SharedNames)
		else "../sky/client/StreetSharedNames"
) :: SharedApi

StreetNames.Tag = Shared.Tag

StreetNames.Attr = Shared.Attr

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

StreetNames.Key = table.freeze({
	LaneSep = "@",
})

return table.freeze(StreetNames)
