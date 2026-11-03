--!strict
-- The Seoul 2100 show's marks (brief 42, d2's ruling): the one place a section constructor gives a show rig or a
-- fixture run its VenueNames tag and attributes, so no section writes it and no plan carries the names. The plan
-- carries only data (each run's id and the venue id); the names are VenueNames' (ReplicatedStorage.DalbitClub,
-- b1's), handed in through the SeoulKit record's VenueNames field (SeoulBuild.deps() resolves it; an offline test
-- injects the module itself).
--   SeoulShow.of(kit) -> Show: the marks over kit.VenueNames; errors naming SeoulShow when the kit has none.
--   Show.run(target, runId, venueId): a fixture run that stands outside its rig model (a part, or a model of parts):
--     tags target VenueNames.Tag.Fixture and sets VenueNames.Attr.Run = runId and VenueNames.Attr.Venue = venueId.
--   Show.rig(model, venueId): a show rig model: tags it VenueNames.Tag.Rig and sets VenueNames.Attr.Venue = venueId.
-- An empty run id or venue id errors naming SeoulShow and the target, marking nothing. Pure over the Instance API it
-- is given (AddTag, SetAttribute); no service, no require at run time besides SeoulParts' types.
-- Test: studio/context/tests/seoul_show.luau.
-- ModuleScript at ServerStorage.DalbitContext.SeoulShow. Mirror of studio/context/SeoulShow.luau in the project
-- folder.
local SeoulParts = require("./SeoulParts")

type SeoulKit = SeoulParts.SeoulKit
type VenueNamesApi = SeoulParts.VenueNamesApi

export type Show = {
	run: (target: Instance, runId: string, venueId: string) -> (),
	rig: (model: Model, venueId: string) -> (),
}

local SeoulShow = {}

local function needId(id: string, what: string, target: Instance)
	if id == "" then
		error(`SeoulShow: {target.Name} has an empty {what}, so it isn't marked`, 3)
	end
end

function SeoulShow.of(kit: SeoulKit): Show
	local found = kit.VenueNames
	if found == nil then
		error("SeoulShow: the kit has no VenueNames (SeoulBuild.deps() resolves it), so nothing can be marked", 2)
	end
	local names: VenueNamesApi = found

	local function run(target: Instance, runId: string, venueId: string)
		needId(runId, "run id", target)
		needId(venueId, "venue id", target)
		target:AddTag(names.Tag.Fixture)
		target:SetAttribute(names.Attr.Run, runId)
		target:SetAttribute(names.Attr.Venue, venueId)
	end

	local function rig(model: Model, venueId: string)
		needId(venueId, "venue id", model)
		model:AddTag(names.Tag.Rig)
		model:SetAttribute(names.Attr.Venue, venueId)
	end

	return table.freeze({ run = run, rig = rig })
end

return table.freeze(SeoulShow)
