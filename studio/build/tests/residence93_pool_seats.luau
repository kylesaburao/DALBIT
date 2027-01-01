--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Use the world-space spa on its own so a rehearsal never copies the
-- residence. Reuse its live Seat references and test a broken link.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Names = require("../Build/Residence93Names")
type Native = typeof(require("../Build/ResidenceNative"))
type Survey = typeof(require("../Build/Residence93FitoutSurvey"))
type PoolSeats = typeof(require("../Build/Residence93PoolSeats"))
local SPA, WELLNESS, CRAFT, TRIM = Names.Room.Spa, "Wellness", "Craft", "Poolside"
local WELT, BED = "FootWelt", "Daybed"

local function check(root: Folder, n: Native, modules: { [string]: unknown })
	local survey = modules.Residence93FitoutSurvey :: Survey
	local api = modules.Residence93PoolSeats :: PoolSeats
	local k, one = n.Kit, survey.one
	local sample = Mock.new("Folder")
	sample.Name = root.Name
	local wing = one(one(root, survey.names.group), WELLNESS)
	local craft = one(one(root, CRAFT), SPA)
	local spa, trim = one(wing, SPA), one(craft, TRIM)
	local home = assert(root.Parent, root.Name)
	root.Parent = nil
	spa.Parent = k.folder(k.folder(sample, survey.names.group), WELLNESS)
	local craftSpa = k.folder(k.folder(sample, CRAFT), SPA)
	trim.Parent = craftSpa
	sample.Parent = home
	local fresh = Snapshot.rows(sample, true)
	local upholstery: { BasePart } = {}
	local court = one(spa, "TeaCourt")
	local tableTop = one(court, "LacquerTable")
	local arrival = one(spa, "SpaArrival")
	local bench = one(arrival, "Bench")
	local benchSeat: Seat? = nil
	local evening = one(spa, "EveningTea")
	local function dress(p: BasePart)
		table.insert(upholstery, p)
		p.Material, p.Color = n.P.OatmealLinen[1], n.P.OatmealLinen[2]
	end
	for _, p in spa:GetDescendants() do
		if p:IsA("Seat") then
			local model = assert(p.Parent, p.Name)
			if model == bench then
				benchSeat = p
			end
			if model.Name == BED or model.Parent == court or model.Parent == arrival or model.Parent == evening then
				dress(p)
			end
		end
	end
	for _, p in trim:GetChildren() do
		if p.Name == WELT and p:IsA("BasePart") then
			dress(p)
		end
	end
	assert(#upholstery == 21, "seventeen seats and four foot welts")
	local initial = Snapshot.rows(sample, false)
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local plan = api.prepare(sample, survey.total(initial))
	assert(plan.stage.Parent == nil and #plan.pages > 0 and Snapshot.rows(sample, false) == initial, "dry preview")
	local parts, _, count, lights = survey.inventory(plan.stage)
	assert(count == 17, "seat count")
	local seat = assert(benchSeat, "bench seat")
	local join = one(seat, Names.Ref.Partner)
	assert(join:IsA("ObjectValue"), "bench link")
	local partner = join.Value
	join.Value = nil
	assert(not pcall(plan.install, backup), "missing link accepted")
	join.Value = partner
	local pose = seat:GetAttribute(Names.Attr.Kind)
	seat:SetAttribute(Names.Attr.Kind, Names.Pose.Recline)
	assert(not pcall(plan.install, backup), "changed pose accepted")
	seat:SetAttribute(Names.Attr.Kind, pose)
	assert(#backup:GetChildren() == 0 and Snapshot.rows(sample, false) == initial, "mutated on rejection")
	local installed = plan.install(backup)
	assert(survey.total(installed) == plan.after and Snapshot.rows(sample, true) == fresh, "fresh/staged mismatch")
	assert(bench:IsDescendantOf(backup) and one(court, "LacquerTable") == tableTop, "wrong scope")
	assert(one(craftSpa, TRIM) == trim and not pcall(api.prepare, sample, plan.after), "duplicate install")
	assert(api.restore(sample, backup) == initial and one(arrival, "Bench") == bench, "lost original")
	local swap = modules.Residence93FitoutSwap :: typeof(require("../Build/Residence93FitoutSwap"))
	local failed = Mock.new("Folder")
	failed.Parent = Mock.ServerStorage
	local replacement = Mock.new("Model")
	local function reject(): string
		error("simulated rejection")
	end
	local ok, problem = pcall(
		swap.apply,
		sample,
		failed,
		survey.total(initial),
		{ bench },
		{ { item = replacement, home = arrival } },
		reject
	)
	assert(not ok and tostring(problem):find("simulated rejection") and bench.Parent == arrival, "automatic rollback")
	local again = api.prepare(sample, survey.total(initial))
	local second = Mock.new("Folder")
	second.Parent = Mock.ServerStorage
	failed:SetAttribute("State", "Restoring")
	assert(not pcall(again.install, second), "consumed interrupted rollback")
	assert(swap.restore(sample, failed) == survey.total(initial), "resume rollback")
	local stale = Mock.new("ObjectValue")
	stale.Name, stale.Value, stale.Parent = "Member", bench, failed
	assert(not pcall(again.install, second) and #second:GetChildren() == 0, "accepted extra historical reference")
	stale:Destroy()
	assert(survey.total(again.install(second)) == plan.after and bench:IsDescendantOf(second), "pool reinstall")
	assert(api.restore(sample, second) == initial and bench.Parent == arrival, "pool second recovery")
	assert(replacement:IsDescendantOf(failed) and backup:GetAttribute("State") == "Restored", "history lost")
	second:Destroy()
	failed:Destroy()
	for _, p in upholstery do
		p.Material, p.Color = n.P.CognacLeather[1], n.P.CognacLeather[2]
	end
	assert(Snapshot.rows(sample, true) == fresh, "fixture recovery")
	spa.Parent, trim.Parent = wing, craft
	backup:Destroy()
	sample:Destroy()
	root.Parent = home
	print(
		`PASS residence93 pool seating, retained tea courts, recovered links, {parts} parts, {count} seats, {lights} lights`
	)
end

return table.freeze({ check = check })
