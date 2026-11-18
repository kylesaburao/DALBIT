--!strict
-- The house's venues by floor, the one source of every directory: the lobby signs' lines (Build/Circulation: the
-- directory plate and the stair plates) and the lift halls' directory boards (LiftBuild, Kit.Lifts.Directory). Floors is
-- by Kit.Lifts floor key; a floor with no entry has no venue of its own (the street G and the Sky Garden 181 are the
-- place), so a directory shows that floor's own Korean and English names (Kit.Lifts.Floors). A venue is { ko?, en }:
-- the Korean name is left out where the venue is named in English only (never a middle dot).
-- Kit sets Kit.Venues to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitVenues)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitVenues (studio/build/KitVenues.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitVenues. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitVenues.luau in the project folder.

-- a venue on a floor's line: its Korean name when it has one, and its English name
export type Venue = { ko: string?, en: string }
-- the directories' heading, the gap between venues on a line, and each floor's venues by its key
export type Venues = { Title: string, Gap: string, Floors: { [string]: { Venue } } }

return function()
	-- Kit.Venues's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.Venues = {
		Title = "달빛 MOONLIGHT", -- the directories' heading: the house's wordmark
		Gap = "  ", -- between venues on one line
		Floors = {
			["150"] = { { ko = "화", en = "HWA" }, { en = "ECLIPSE" } },
			["151"] = { { ko = "화", en = "HWA" } },
		},
	} :: Venues
	return Kit.Venues
end
