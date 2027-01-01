--!strict
-- Run with the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Recreate the Edit inventory on just the affected world-space branches.
-- The fresh construction is the independent geometry and appearance oracle.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Door = require("../ResidenceDoor")
local Names = require("../Build/Residence93Names")
type Native = typeof(require("../Build/ResidenceNative"))
type Survey = typeof(require("../Build/Residence93FitoutSurvey"))
type Privacy = typeof(require("../Build/Residence93Privacy"))
local WALLS, DECK, DIVIDERS = "Architecture", "LibraryGallery", "LibraryScreens"
local POOL: { [string]: number } =
	table.freeze({ PoolEntrance = 8, PoolView = 9, PoolReturn = 1, PoolCorner = 3, PoolEnd = 2 })
local WELLNESS = "Wellness"
local READING, SPA, ENTRY = "ReadingRoom", "Spa", "UpperReading"
local SHARED, FLOOR, LIGHTS = "SharedStudy", "StudyFloor", "Lights"
local Upper = require("../Build/Residence93StructurePlan")
local function library(fitout: Instance, one: (Instance, string) -> Instance)
	return one(one(one(fitout, "East"), "NorthRooms"), Names.Room.Library)
end

local function sample(root: Folder, n: Native, survey: Survey, origin: CFrame): Folder
	local k, one = n.Kit, survey.one
	local sampleRoot = Mock.new("Folder")
	sampleRoot.Name = root.Name
	local fit = one(root, survey.names.group)
	local out = k.folder(sampleRoot, fit.Name)
	local function branch(group: string, name: string)
		local item = one(one(fit, group), name)
		item:Clone().Parent = k.folder(out, group)
	end
	branch("Structure", DECK)
	local trims = k.folder(k.folder(sampleRoot, "Craft"), "Suites")
	one(one(one(root, "Craft"), "Suites"), Names.Room.Library):Clone().Parent = trims
	local books = k.folder(k.folder(k.folder(out, "East"), "NorthRooms"), Names.Room.Library)
	for _, name in { SHARED, "UpperReadingRoom" } do
		one(library(fit, one), name):Clone().Parent = books
	end
	local lights = k.folder(k.folder(out, "Finishes"), LIGHTS)
	for _, p in one(one(fit, "Finishes"), LIGHTS):GetChildren() do
		if p:IsA("BasePart") then
			local q = origin:PointToObjectSpace(p.Position) * n.MetresPerStud
			if math.abs(q.X) <= 3 and math.abs(math.abs(-q.Z - Upper.desk.v) - Upper.desk.row) <= 0.2 then
				p:Clone().Parent = lights
			end
		end
	end
	assert(#lights:GetChildren() == 36, "two study coves")
	for name in POOL do
		branch(WALLS, name)
	end
	for _, name in { READING, DIVIDERS, "Training" } do
		branch(WALLS, name)
	end
	for _, name in { SPA, ENTRY, "Gym" } do
		branch(survey.names.doors, name)
	end
	local bath = one(one(one(fit, WELLNESS), Names.Room.Spa), "BathScreen")
	bath:Clone().Parent = k.folder(k.folder(out, WELLNESS), Names.Room.Spa)
	return sampleRoot
end

-- Reconstruct the surveyed direct inventory from examples of each member.
-- The retained deck, support hardware, furnishings and stair are untouched.
local function originalDeck(fitout: Instance, survey: Survey)
	local one = survey.one
	local deck = one(one(fitout, "Structure"), DECK)
	local projection = one(deck, FLOOR)
	local inventory: { [string]: number } = {
		Heel = 9,
		Channel = 9,
		ShoeCap = 9,
		GlassSeat = 9,
		Balustrade = 4,
		Diffuser = 4,
		LightCove = 4,
		CapMoulding = 4,
		Handrail = 4,
		Newel = 2,
		NewelBand = 2,
		NewelSocket = 2,
		NewelCap = 2,
		GlassHead = 5,
		HeadBead = 5,
		ReadingCorner = 4,
		ReadingPane = 14,
		PaneGasket = 18,
		Stile = 9,
	}
	for name, count in inventory do
		local p = assert(projection:FindFirstChild(name), name)
		for _ = 1, count do
			p:Clone().Parent = deck
		end
	end
	projection:Destroy()
	assert(#deck:GetChildren() == 209, "surveyed deck and stair inventory")
	one(library(fitout, one), SHARED):Destroy()
end

local function baseline(fitout: Instance, n: Native, survey: Survey)
	local one = survey.one
	local walls, doors = one(fitout, WALLS), one(fitout, survey.names.doors)
	local clear, glass = n.Kit.SeoulTowers.Finish.TowerClearGlass, n.P.Glass
	local function pane(p: BasePart, stock: typeof(require("../Build/ResidenceNative").P.Oak), warm: boolean)
		if warm then
			assert(p.Material == n.P.Oak[1] and p.Color == n.P.Oak[2] and p.Transparency == 0, "reading privacy")
		else
			assert(p.Material == clear[1] and p.Transparency > 0 and p.Transparency < clear.Transparency, "tint")
			assert(p.Color.R < clear[2].R and p.Color.G < clear[2].G and p.Color.B < clear[2].B, "lighter tint")
		end
		n.Kit.finish(p, stock)
	end
	local function fixed(group: Instance, expected: number, warm: boolean, deck: boolean)
		local count = 0
		for _, p in group:GetChildren() do
			if p:IsA("BasePart") then
				assert(p.Locked and p.CanCollide and p.Anchored, p.Name)
				if warm then
					assert(p.Transparency == 0, "transparent reading enclosure " .. p.Name)
				end
				if
					p.Name == "ReadingPane"
					or p.Name == "Balustrade"
					or p.Name == "LowIron"
					or p.Name == "Cheek"
					or p.Name == "Header"
				then
					pane(p, if deck then glass else clear, warm)
					count += 1
				end
			end
		end
		assert(count == expected, "Edit infill count " .. group.Name)
	end
	fixed(one(one(fitout, "Structure"), DECK), 18, true, true)
	fixed(one(walls, READING), 5, true, false)
	for name, count in POOL do
		fixed(one(walls, name), count, false, false)
	end
	local fixedPane = assert(one(walls, "Training"):FindFirstChild("LowIron"))
	assert(
		fixedPane:IsA("BasePart") and fixedPane.Color == clear[2] and fixedPane.Transparency == clear.Transparency,
		"gym glazing"
	)
	for _, portal in doors:GetChildren() do
		assert(portal:IsA("Model") and portal.PrimaryPart ~= nil and portal:HasTag(Door.Tag), portal.Name)
		for _, leaf in portal:GetChildren() do
			if leaf:IsA("Model") then
				local p = assert(leaf.PrimaryPart, leaf.Name)
				if portal.Name == ENTRY or portal.Name == SPA then
					pane(p, clear, portal.Name == ENTRY)
				else
					assert(p.Color == clear[2] and p.Transparency == clear.Transparency, "other door " .. portal.Name)
				end
			end
		end
	end
	one(walls, DIVIDERS):Destroy()
end

local function check(root: Folder, n: Native, modules: { [string]: unknown })
	local survey = modules.Residence93FitoutSurvey :: Survey
	local api = modules.Residence93Privacy :: Privacy
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local origin = frame.cframe(n.Kit.Building, n.Kit.Y0) * n.cf(0, 0, 0)
	local old = sample(root, n, survey, origin)
	local home = assert(root.Parent, "missing world")
	root.Parent = nil
	old.Parent = home
	local fresh = Snapshot.rows(old, true)
	local fit = survey.one(old, survey.names.group)
	local trim = survey.one(survey.one(survey.one(old, "Craft"), "Suites"), Names.Room.Library)
	local count = 0
	for _, p in trim:GetChildren() do
		assert(p:IsA("BasePart"), p.Name)
		local q = origin:PointToObjectSpace(p.Position) * n.MetresPerStud
		if q.Y > Upper.level and -q.Z < Upper.study[4] then
			p:Destroy()
			count += 1
		end
	end
	assert(count == 10, "study rails, pegs and index slips")
	originalDeck(fit, survey)
	baseline(fit, n, survey)
	local bath = survey.one(survey.one(survey.one(fit, WELLNESS), Names.Room.Spa), "BathScreen")
	local planters = survey.one(bath, "Trough")
	local screen = (modules.Residence93WellnessPools :: typeof(require("../Build/Residence93WellnessPools"))).screen
	local lift = screen.height / (4 * n.MetresPerStud)
	local axes = Mock.load("return {up=Vector3.yAxis, new=CFrame.new}", "axes", {})
	local lights = survey.one(survey.one(fit, "Finishes"), LIGHTS)
	for _, p in lights:GetChildren() do
		assert(p:IsA("BasePart"))
		local q = origin:PointToObjectSpace(p.Position) * n.MetresPerStud
		local south = -q.Z < Upper.desk.v
		local row = Upper.desk.v + (if south then -1 else 1) * Upper.desk.row
		local delta = origin.RightVector * (if south then -5 else 3.4) + origin.LookVector * (35 - row)
		p.CFrame = axes.new(delta / n.MetresPerStud) * p.CFrame
	end
	for _, p in bath:GetChildren() do
		if p:IsA("BasePart") then
			if p.Name == screen.strip then
				p.CFrame = axes.new(0, -lift, 0) * p.CFrame
			elseif p.Name == screen.backing or p.Name == screen.flute then
				p.CFrame = axes.new(0, -lift / 2, 0) * p.CFrame
				p.Size -= p.CFrame:VectorToObjectSpace(axes.up) * lift
			end
		end
	end
	local originals: { [Instance]: Instance } = {}
	for _, item in old:GetDescendants() do
		originals[item] = assert(item.Parent, item.Name)
	end
	local before = Snapshot.rows(old, false)
	local starting, fixed, seats, lightsBefore = survey.inventory(old)
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local refs = Mock.new("ObjectValue")
	refs.Parent = Mock.ServerStorage
	refs.Value = survey.one(survey.one(fit, "Structure"), DECK):FindFirstChild("Stile")
	assert(not pcall(api.prepare, old, survey.total(before)), "accepted reference in prior journal")
	local retained = survey.one(library(fit, survey.one), "UpperReadingRoom")
	refs.Value = retained
	local plan = api.prepare(old, survey.total(before))
	local incoming, _, _, lightsIn = survey.inventory(plan.stage)
	assert(plan.stage.Parent == nil and plan.rows == Snapshot.rows(plan.stage, true) and #plan.pages > 0, "preview")
	assert(Snapshot.rows(old, false) == before, "changed during preview")
	local doors = survey.one(fit, survey.names.doors)
	local portal = survey.one(doors, ENTRY)
	local leaf = survey.one(portal, "Leaf1")
	local travel = leaf:GetAttribute(Door.Travel)
	leaf:SetAttribute(Door.Travel, nil)
	assert(not pcall(plan.install, backup), "stale travel")
	leaf:SetAttribute(Door.Travel, travel)
	assert(#backup:GetChildren() == 0 and Snapshot.rows(old, false) == before, "failed check changed apartment")
	local installed = plan.install(backup)
	assert(survey.total(installed) == plan.after and Snapshot.rows(old, true) == fresh, "fresh/staged mismatch")
	local ending, locked, occupied, lamps = survey.inventory(old)
	local outgoing, _, _, lightsOut = survey.inventory(backup)
	assert(
		ending == starting - outgoing + incoming and lamps == lightsBefore - lightsOut + lightsIn,
		"stage accounting"
	)
	print("Privacy outgoing / incoming parts and lights", outgoing, lightsOut, incoming, lightsIn)
	assert(occupied == seats + 5 and lamps == lightsBefore + 5, "reader and lamp inventory")
	print(
		"Privacy net parts / locks / seats / lights",
		ending - starting,
		locked - fixed,
		occupied - seats,
		lamps - lightsBefore
	)
	assert(survey.one(doors, ENTRY) == portal and leaf:IsDescendantOf(backup), "wrong swap scope")
	assert(survey.one(bath, "Trough") == planters, "moved planter")
	assert(refs.Value == retained and retained:IsDescendantOf(fit), "lost retained reading furniture")
	refs:Destroy()
	assert(not pcall(api.prepare, old, plan.after), "duplicate screens")
	assert(api.restore(old, backup) == before and not pcall(api.restore, old, backup), "recovery")
	for item, parent in originals do
		assert(item.Parent == parent, "lost original " .. item.Name)
	end
	backup:Destroy()
	old:Destroy()
	root.Parent = home
	print("PASS residence93 privacy, selective tint, door travel, preview equivalence and recovery")
end

return table.freeze({ check = check })
