--!strict
-- Run the bundled residence93.luau command. Use the installed room, its
-- isolated trim and both fitted table stations in the building frame.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Names = require("../Build/Residence93Names")
local OLED = require("../Build/Residence93Reel").name
type Native = typeof(require("../Build/ResidenceNative"))
local ROOM = Names.Room.Primary

local function check(root: Folder, n: Native, modules: { [string]: unknown }, craft: Instance)
	local api = modules.Residence93HearthMove :: typeof(require("../Build/Residence93HearthMove"))
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local bedroom = modules.Residence93BedroomSwap :: typeof(require("../Build/Residence93BedroomSwap"))
	local primary = modules.Residence93SuitesPrimary :: typeof(require("../Build/Residence93SuitesPrimary"))
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local c = modules.Residence93CraftKit :: typeof(require("../Build/Residence93CraftKit"))
	local room = bedroom.chamber(root)
	local trim = c.one(c.one(craft, "Suites"), ROOM)
	local stations = c.one(c.one(root, "SeatKeys"), ROOM)
	local fire, tv = c.one(room, "LinearHearth"), c.one(room, OLED.unit)
	local sample = Mock.new("Folder")
	local world = root.Parent
	root.Parent = nil
	sample.Name, sample.Parent = root.Name, world
	local folder = n.Kit.folder
	local fit = folder(folder(folder(sample, survey.names.group), "Suites"), "Suites")
	local originalRoom, originalCraft, originalKeys = room.Parent, trim.Parent, stations.Parent
	room.Parent = folder(fit, ROOM)
	trim.Parent = folder(folder(sample, craft.Name), "Suites")
	stations.Parent = folder(sample, "SeatKeys")
	local protected = Snapshot.take(tv) .. Snapshot.take(stations) .. Snapshot.take(c.one(room, "King"))
	local expected: { [BasePart]: CFrame } = {}
	local old = folder(Mock.ServerStorage, "PriorBedroom")
	local replacements = folder(old, "Replacement")
	local function member(item: Instance)
		local home, ref = Mock.new("ObjectValue"), Mock.new("ObjectValue")
		home.Parent, home.Value = replacements, item.Parent
		ref.Name, ref.Value, ref.Parent = "Member", item, home
		return ref
	end
	local journal = member(fire)
	member(tv)
	for _, p in fire:GetChildren() do
		assert(p:IsA("BasePart"), p.Name)
		expected[p] = p.CFrame
	end
	for _, p in bedroom.panels(c.part(fire, "Back"), trim) do
		expected[p] = p.CFrame
		member(p)
	end
	-- Installed BedroomSwap survey, before the lounge positioning request.
	local worldFrame = frame.cframe(n.Kit.Building, n.Kit.Y0)
	local sofa, at = primary.sofa, primary.hearthAt
	local current = worldFrame * n.cf(at.u, at.v, 0)
	local u, v = 47.135, 33.82
	local source = worldFrame * n.cf(u, v, 0, math.deg(math.atan2(u - sofa.u, sofa.v - v)))
	for p, cf in expected do
		p.CFrame = source * current:ToObjectSpace(cf)
	end
	local baseline = Snapshot.rows(sample, false)
	local before = survey.total(baseline)
	local stage = api.prepare(sample, before)
	assert(survey.inventory(stage.stage) == 34 and #stage.pages > 0 and stage.stage.Parent == nil, "focused diff")
	local backup = folder(Mock.ServerStorage, "Lounge")
	local ember = c.part(fire, "Coals")
	local ref = c.one(c.part(stations:GetChildren()[1], "Ignition"), Names.Ref.Target)
	assert(ref:IsA("ObjectValue") and ref.Value == ember, "seat key link")
	journal.Value = nil
	assert(not pcall(stage.install, backup), "prior journal identity")
	journal.Value = fire
	ref.Value = nil
	assert(not pcall(stage.install, backup) and #backup:GetChildren() == 0, "broken table control")
	ref.Value = ember
	local rows = stage.install(backup)
	assert(survey.total(rows) == stage.after and Snapshot.rows(sample, false) == rows, "world forecast")
	assert(not pcall(api.prepare, sample, stage.after), "already at lounge")
	local tolerance = n.Kit.Detail.JOINT_TOL
	for p, cf in expected do
		assert((p.Position - cf.Position).Magnitude <= tolerance, "fresh position " .. p.Name)
		assert((p.CFrame.UpVector - cf.UpVector).Magnitude <= tolerance, "fresh up " .. p.Name)
		assert((p.CFrame.LookVector - cf.LookVector).Magnitude <= tolerance, "fresh look " .. p.Name)
	end
	assert(Snapshot.take(tv) .. Snapshot.take(stations) .. Snapshot.take(c.one(room, "King")) == protected, "retained")
	assert(api.restore(sample, backup) == baseline and not pcall(api.restore, sample, backup), "single restore")
	local retry = api.prepare(sample, before)
	local recovery = folder(Mock.ServerStorage, "Retry")
	assert(retry.install(recovery) == rows, "retry")
	recovery:SetAttribute("State", "Moving")
	local stone = c.part(fire, "Stone")
	stone.CFrame = source * current:ToObjectSpace(expected[stone])
	assert(api.restore(sample, recovery) == baseline, "interrupted move recovery")
	assert(journal.Value == fire and ref.Value == ember, "unchanged saved identities")
	for p, cf in expected do
		p.CFrame = cf
	end
	room.Parent, trim.Parent, stations.Parent = originalRoom, originalCraft, originalKeys
	recovery:Destroy()
	backup:Destroy()
	old:Destroy()
	sample:Destroy()
	root.Parent = world
	print("PASS hearth forecast, retained room and journals, fresh poses and interrupted recovery")
end

return table.freeze({ check = check })
