--!strict
-- A show venue's plan data module by name (docs/detail-notes/show-control/venues.md section 4), on each client: the
-- module a Kit.ShowVenues entry's Plan names, in ReplicatedStorage's shared folder (PlaceNames.Shared).
--   VenuePlans.find(name) -> (unknown?, string?)
--     the shared folder's ModuleScript of that name, found with no yield and required under pcall (a failed require
--     fails again, so there is no retry), or nil and why: no such ModuleScript there, or its require's error. The
--     module comes back unknown; each caller casts it to the plan type it reads (RaveRig to RaveRigVenue.VenuePlan,
--     RigStadiumSetup to StadiumHaze.PlanInput). The reason names the module, ready for the caller's warning.
-- State: none. Nothing it sets replicates. ModuleScript at ReplicatedStorage.DalbitClub.VenuePlans. Mirror of
-- studio/club/client/VenuePlans.luau.
-- Test: studio/club/tests/stadium_render_session.luau drives it through RigStadium (its header has the sources).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaceNames = require("../DalbitShared/PlaceNames")

local VenuePlans = {}

function VenuePlans.find(name: string): (unknown?, string?)
	local folder = ReplicatedStorage:FindFirstChild(PlaceNames.Shared)
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	if found == nil or not found:IsA("ModuleScript") then
		return nil, "no ModuleScript " .. name .. " in ReplicatedStorage's shared folder"
	end
	local ok, loaded = pcall(require, found :: ModuleScript)
	if not ok then
		return nil, "the plan module " .. name .. " failed to load (" .. tostring(loaded) .. ")"
	end
	return loaded, nil
end

return table.freeze(VenuePlans)
