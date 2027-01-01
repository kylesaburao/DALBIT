--!strict
-- Edit only. Exchange the matched monitor pair and add the fixed fittings
-- with one journal. Compare all world rows and pages before install(backup).
-- The turntable, seating, speaker crowns, doors and their controls stay put.
local K = require("../Kit")
local Frame = require("../BuildingFrame")
local OnFrame = require("./OnFrame")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")
local Detail = require("./Residence93DetailSwap")
local C = require("./Residence93CraftKit")
local Listening = require("./Residence93SouthListening")
local N = require("./Residence93Names")
local KEY, TOL = Listening.names, K.Detail.JOINT_TOL

local function listening(root: Instance): Instance
	return C.one(C.one(C.one(root, Survey.names.group), "South"), N.Room.Listening)
end

local function speaker(model: Instance)
	assert(model:IsA("Model") and model.PrimaryPart == nil and #model:GetTags() == 0, model.Name)
	local count = 0
	for _, item in model:GetChildren() do
		assert(item:IsA("BasePart") and not item.Locked and #item:GetChildren() == 0, item.Name)
		local tagged = item:HasTag(N.Tag.Speaker)
		assert(#item:GetTags() == (if tagged then 1 else 0), item.Name)
		if tagged then
			count += 1
			assert(item.Name == KEY.dome, "Listening: displaced speaker tag")
			assert(item:GetAttribute(N.Attr.MainSpeaker) == true, "Listening: missing main speaker")
			assert(item:GetAttribute(N.Attr.Room) == N.Room.Listening, "Listening: altered circuit")
		end
	end
	assert(count == 1, "Listening: expected one emitter per tower")
end

local function controls(group: Instance)
	local dials = {
		[C.part(C.one(group, KEY.sofa), KEY.dial)] = true,
		[C.part(C.one(group, KEY.chaise), KEY.dial)] = true,
	}
	for _, item in group:GetDescendants() do
		if item:IsA("BasePart") then
			assert(not item.CanCollide and not item.CanTouch and not item.CastShadow and not item.Locked, item.Name)
			if dials[item] then
				assert(item:HasTag(N.Tag.Button) and #item:GetTags() == 1, item.Name)
				assert(item:GetAttribute(N.Attr.Kind) == N.Control.Volume, "Listening: wrong input")
				assert(item:GetAttribute(N.Attr.Room) == N.Room.Listening, "Listening: wrong room")
				continue
			end
			assert(not item.CanQuery, item.Name)
		else
			assert(item:IsA("Model"), "Listening: unexpected addition " .. item.Name)
		end
		assert(#item:GetTags() == 0, "Listening: unexpected tag " .. item.Name)
	end
end

local function plan(root: Instance): Detail.Plan
	local room = listening(root)
	local removed: { Instance } = {}
	for _, item in room:GetChildren() do
		if item.Name == KEY.tower then
			table.insert(removed, item)
		end
	end
	local bin = Instance.new("Folder")
	local pair = Listening.pair(bin)
	assert(#removed == #pair, "Listening: incomplete pair")
	-- Match independently of child order. A retained round cap must land
	-- directly on the same upper drum after the granite platform turns.
	local frame = Frame.cframe(K.Building, K.Y0)
	local originals: { [Model]: Instance } = {}
	for _, unit in pair do
		local foot = C.part(unit, KEY.foot)
		local base = frame * foot.CFrame
		local match: Instance? = nil
		for _, source in removed do
			local old = C.part(source, KEY.foot)
			if (base.Position - old.Position).Magnitude <= TOL then
				assert(match == nil and #unit:GetChildren() == #source:GetChildren(), source.Name)
				assert(
					(foot.Size - old.Size).Magnitude <= TOL
						and (base.LookVector - old.CFrame.LookVector).Magnitude <= TOL,
					old.Name
				)
				match = source
			end
		end
		originals[unit] = assert(match, "Listening: shifted platform")
	end
	Listening.detail(bin, pair)
	OnFrame.set(bin, K.Building, K.Y0)
	local group = C.one(bin, KEY.care)
	local added: { Swap.Addition } = {}
	for _, item in bin:GetChildren() do
		item.Parent = nil
		table.insert(added, { item = item, home = room })
	end
	bin:Destroy()
	local function validate()
		assert(listening(root) == room and not room:FindFirstChild(KEY.care), "Listening: changed target")
		for unit, source in originals do
			assert(source.Parent == room and source.Name == KEY.tower and unit.Name == KEY.tower, KEY.tower)
			speaker(source)
			speaker(unit)
			local old, fresh = C.part(source, KEY.cabinet), C.part(unit, KEY.cabinet)
			assert(
				(old.Position - fresh.Position).Magnitude <= TOL and (old.Size - fresh.Size).Magnitude <= TOL,
				KEY.cabinet
			)
		end
		controls(group)
	end
	return { target = room, removed = removed, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, plan)
end

local function restore(root: Instance, backup: Folder): string
	return Detail.restore(root, backup, listening(root))
end

return table.freeze({ prepare = prepare, restore = restore })
