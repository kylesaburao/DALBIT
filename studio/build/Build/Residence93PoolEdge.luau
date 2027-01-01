--!strict
-- Lap basin only. Exchange the top stone course, waterline tesserae and
-- two strips on each tread. The continuous bearing, risers, rail, light
-- fittings and water sheet stay put. Both entrance bays are one addition.
local N = require("./ResidenceNative")
local Names = require("./Residence93Names")
local Survey = require("./Residence93FitoutSurvey")
local Detail = require("./Residence93DetailSwap")
local Swap = require("./Residence93FitoutSwap")
local Basins = require("./Residence93StructureBasins")
local Deck = require("./Residence93WellnessDeck")
local Pools = require("./Residence93WellnessPools")
local C = require("./Residence93CraftKit")
local OnFrame = require("./OnFrame")
local K, P, one = N.Kit, N.P, Survey.one
local GRIP, NOSE, TREAD, STEPS = "Grip", "Nosing", "Tread", "Steps"
local function basin(fit: Instance): Instance
	return one(one(fit, "Structure"), "LapBasin")
end

-- Match surveyed pieces by position across the full fitted course. The
-- server's immersed-step test depends on retaining these same treads.
local function aligned(home: Instance, stock: Instance, key: string, count: number)
	local existing, expected = C.parts(home, key), C.parts(stock, key)
	assert(#existing == count and #expected == count, "Pool edge: wrong count " .. key)
	for _, old in existing do
		local found = false
		for _, p in expected do
			if (old.Position - p.Position).Magnitude <= K.Detail.JOINT_TOL then
				assert(old.Locked and old.CanCollide and old:GetAttribute(K.STRUCTURAL), "Pool edge: loose " .. key)
				assert(
					(p.Size - old.Size).Magnitude <= K.Detail.JOINT_TOL
						and (p.CFrame.RightVector - old.CFrame.RightVector).Magnitude <= K.Detail.JOINT_TOL,
					"Pool edge: changed " .. key
				)
				found = true
				break
			end
		end
		assert(found, "Pool edge: misaligned " .. key)
	end
end

local function assemble(root: Instance): Detail.Plan
	local fit = one(root, Survey.names.group)
	local tank = basin(fit)
	local spa = one(one(fit, "Wellness"), Names.Room.Spa)
	local steps = one(one(spa, "LapPool"), STEPS)
	local removed: { Instance } = {}
	local added: { Swap.Addition } = {}
	local target = Instance.new("Folder")
	local cap = Basins.overflow(target)
	local bays = Deck.changing(target)
	local courses = Basins.courses(target)
	local ladder = N.model(target, "Stair")
	Pools.lapSteps(ladder)
	local newSteps = one(ladder, STEPS)
	OnFrame.set(target, K.Building, K.Y0)
	aligned(tank, courses, Basins.finish, 4)
	aligned(tank, courses, Basins.waterline, 196)
	aligned(steps, newSteps, TREAD, 6)
	local function stage(item: Instance, home: Instance)
		item.Parent = nil
		table.insert(added, { home = home, item = item })
	end
	local function replace(home: Instance, stock: Instance, key: string, count: number)
		local incoming = C.parts(stock, key)
		local outgoing = C.parts(home, key)
		assert(#outgoing == count and #incoming == count, "Pool edge: wrong inventory " .. key)
		for _, item in outgoing do
			assert(item.Locked and #item:GetChildren() == 0 and #item:GetTags() == 0, "Pool edge: changed " .. key)
			table.insert(removed, item)
		end
		for _, item in incoming do
			stage(item, home)
		end
	end
	for _, p in C.parts(tank, Basins.finish) do
		assert(p.Color == P.Paving[2] and #p:GetChildren() == 0 and #p:GetTags() == 0, "Pool edge: changed cap")
		table.insert(removed, p)
	end
	replace(tank, courses, Basins.waterline, 196)
	replace(steps, newSteps, GRIP, 6)
	replace(steps, newSteps, NOSE, 6)
	stage(cap, tank)
	stage(bays, spa)
	target:Destroy()
	local function validate()
		assert(
			not tank:FindFirstChild(Basins.channel) and not spa:FindFirstChild(Deck.bays),
			"Pool edge: already fitted"
		)
		local parts, locked = Survey.inventory(cap)
		local _, _, seats = Survey.inventory(bays)
		assert(parts == locked and seats == 1, "Pool edge: changed lock or seat inventory")
	end
	return { target = fit, removed = removed, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, assemble)
end

local function restore(root: Instance, backup: Folder): string
	local fit = one(root, Survey.names.group)
	assert(Swap.replaces(backup, basin(fit)), "Pool edge: wrong journal")
	return Detail.restore(root, backup, fit)
end

return table.freeze({ prepare = prepare, restore = restore })
