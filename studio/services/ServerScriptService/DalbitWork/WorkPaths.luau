--!strict
-- WorkPaths: the names of the instances DalbitWork's server reaches by name in other systems' trees, each defined once
-- and frozen (the kit's own names are PlaceNames'; the music's are DalbitSound's SoundNames). Pure data, requires
-- nothing. ModuleScript at ServerScriptService.DalbitWork.WorkPaths.
--
--   WorkPaths.Npcs     ServerScriptService's DalbitNpcs folder, and WorkPaths.Npc the modules WORK uses in it
--   WorkPaths.Food     ReplicatedStorage's DalbitFood folder, its MenuData and its Spots (a table's spot ids)
--   WorkPaths.Profile  ReplicatedStorage's DalbitProfile folder and its ProfileParts; WorkPaths.ProfileServer
--                      ServerScriptService's DalbitProfile folder and its ProfileApi
--   WorkPaths.Rig      the character's rig part names the uniform hangs from and the station search reads
--   WorkPaths.Garment  the prefix of the Folder Garments.dress makes under a character for each kind
--   WorkPaths.Station  the pass's ticket rail, the part Build.Service.pass names
--   WorkPaths.Class    the Roblox class names a character's animation is found by
export type Paths = {
	Npcs: string,
	Npc: {
		StaffBus: string,
		FoodBus: string,
		Service: string,
		Kitchen: string,
		TableJobs: string,
		Garments: string,
		HouseLookData: string,
	},
	Food: string,
	MenuData: string,
	Spots: string,
	Profile: string,
	ProfileParts: string,
	ProfileServer: string,
	ProfileApi: string,
	Garment: string,
	Station: { Rail: string },
	Class: { Humanoid: string, Animator: string },
}

local WorkPaths: Paths = table.freeze({
	Npcs = "DalbitNpcs",
	Npc = table.freeze({
		StaffBus = "StaffBus",
		FoodBus = "FoodBus",
		Service = "Service",
		Kitchen = "Kitchen",
		TableJobs = "TableJobs",
		Garments = "Garments",
		HouseLookData = "HouseLookData",
	}),
	Food = "DalbitFood",
	MenuData = "MenuData",
	Spots = "Spots",
	Profile = "DalbitProfile",
	ProfileParts = "ProfileParts",
	ProfileServer = "DalbitProfile",
	ProfileApi = "ProfileApi",
	Garment = "Garment_",
	Station = table.freeze({ Rail = "TicketRail" }),
	Class = table.freeze({ Humanoid = "Humanoid", Animator = "Animator" }),
})

return WorkPaths
