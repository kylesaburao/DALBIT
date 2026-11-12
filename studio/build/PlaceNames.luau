--!strict
-- The names of the Dalbit instance tree that servers and clients both reach by name: the kit and context folders in
-- ServerStorage, their shared modules, the clients' copy in ReplicatedStorage, the live Building in the Workspace, its
-- zone sound folders' prefix and the published house UI look. It owns the names only; each instance is made by its own
-- owner (Rojo's project, the place build, the display script), which must use the same name.
-- Read by runtime scripts in place of literal child names. Plain data that requires nothing.
-- ModuleScript at ServerStorage.DalbitBuild.PlaceNames (servers) and, for the clients,
-- ReplicatedStorage.DalbitShared.PlaceNames. Mirror of studio/build/PlaceNames.luau in the project folder.

export type PlaceNames = {
	-- ServerStorage's kit folder (Kit, Plan, Catalogue and the Build constructors)
	Build: string,
	-- the kit's named values
	Kit: string,
	-- the building frame's conversions, beside Kit in Build and in Shared
	BuildingFrame: string,
	-- Kit.Palette's module: in Shared beside the clients' Kit, and its forwarder beside the servers' Kit in Build
	KitPalette: string,
	-- the layout data
	Plan: string,
	-- the MOON shop's catalogue
	Catalogue: string,
	-- the Workspace's root model
	Root: string,
	-- the live Building under Root
	Building: string,
	-- ReplicatedStorage's folder holding the clients' copies of Kit, Plan, Catalogue and these names
	Shared: string,
	-- ServerStorage's context folder (the skyline, district and Sky Garden constructors)
	Context: string,
	-- the Sky Garden's plan module in Context
	SkyGardenPlan: string,
	-- the ground district's plan module in Context
	DistrictPlan: string,
	-- the prefix of a zone's sound folder in the Building's Sound folder (prefix then the zone's name)
	SoundPrefix: string,
	-- ReplicatedStorage's Configuration carrying Kit.Display
	Display: string,
	-- Display's child Configuration carrying Kit.Loading
	DisplayLoading: string,
}

local PlaceNames: PlaceNames = table.freeze({
	Build = "DalbitBuild",
	Kit = "Kit",
	BuildingFrame = "BuildingFrame",
	KitPalette = "KitPalette",
	Plan = "Plan",
	Catalogue = "Catalogue",
	Root = "Dalbit",
	Building = "Building",
	Shared = "DalbitShared",
	Context = "DalbitContext",
	SkyGardenPlan = "SkyGardenPlan",
	DistrictPlan = "DistrictPlan",
	SoundPrefix = "Sound_",
	Display = "DalbitDisplay",
	DisplayLoading = "Loading",
})

return PlaceNames
