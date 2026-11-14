--!strict
-- The sky car's world scan (brief 68 items 45 and 46; docs/detail-notes/68/runtime.md "Pads"): the pads read once at
-- server start into SkyCarPads' bays, and the car's template found and checked, as the park lift reads its pieces
-- (README section 22 "Park lift": off silently with no parts, warned when malformed).
--   SkyCarWorld.read() -> World?
--       every Attachment tagged Kit.SkyCar.Names.PadTag, read into a SkyCarPads.Record: its WorldPosition, its
--       WorldCFrame's LookVector (SkyCarPads makes it flat), and its attributes Bay (Kit.SkyCar.Names.BayAttribute),
--       BayName (SkyCarNames.Attr.BayName), Role (Kit.SkyCar.Names.RoleAttribute) and Climb (SkyCarNames.Attr.Climb,
--       optional). A pad's id is its full name, numbered when two share one. Nil, the sky car off:
--         - silently when no pad is tagged (the bays are not built yet);
--         - warned when pads are found but no bay is whole, ServerStorage holds no car template
--           (SkyCarBuild.template: Build/SkyCar has not been run) or the template is not whole (SkyCarBuild.missing).
--       Warned once per problem, and that bay left out: a tagged instance that is not an Attachment or has no Bay
--       (that pad left out), a pad whose BayName or Role is not a string or whose Climb is not a number, and every
--       SkyCarPads.read Problem.
-- World: bays (SkyCarPads.Bays), homes (SkyCarPads.homes: one car each, in order) and template (the car's template,
-- which every car is cloned from).
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarWorld. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarWorld.luau.
local CollectionService = game:GetService("CollectionService")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPads = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPads")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarBuild = require("./SkyCarBuild")

type Pad = SkyCarTypes.Pad
type Record = SkyCarPads.Record

export type World = { bays: SkyCarPads.Bays, homes: { Pad }, template: Model }

local C = Kit.SkyCar
local NAMES = C.Names
local ATTR = SkyCarNames.Attr
local MODULE = "DalbitSkyCar.SkyCarWorld: "
-- the Roblox class and attribute value types the scan tests for
local CLASS = table.freeze({ Attachment = "Attachment" })
local TYPE = table.freeze({ String = "string", Number = "number" })
-- a pad's id when its full name is taken: the full name and its count
local ID_FORMAT = "%s %d"

local say = SayOnce.new(warn)

local SkyCarWorld = {}

local function vec(v: Vector3): SkyCarTypes.Vec
	return SkyCarVec.new(v.X, v.Y, v.Z)
end

-- one pad's record, or the reason its bay is left out
local function recordOf(pad: Attachment, bay: string, id: string): (Record?, string?)
	local bayName, role, climb =
		pad:GetAttribute(ATTR.BayName), pad:GetAttribute(NAMES.RoleAttribute), pad:GetAttribute(ATTR.Climb)
	if typeof(bayName) ~= TYPE.String then
		return nil, "a pad's " .. ATTR.BayName .. " is not a string"
	elseif typeof(role) ~= TYPE.String then
		return nil, "a pad's " .. NAMES.RoleAttribute .. " is not a string"
	elseif climb ~= nil and typeof(climb) ~= TYPE.Number then
		return nil, "a pad's " .. ATTR.Climb .. " is not a number"
	end
	return {
		id = id,
		bay = bay,
		bayName = bayName :: string,
		role = role :: string,
		pos = vec(pad.WorldPosition),
		out = vec(pad.WorldCFrame.LookVector),
		climb = climb :: number?,
	},
		nil
end

-- the tagged pads as records, the bays left out by a bad pad dropped (each reason warned once)
local function records(tagged: { Instance }): { Record }
	local out: { Record } = {}
	local bad: { [string]: boolean } = {}
	local ids: { [string]: number } = {}
	for _, inst in tagged do
		local bay = inst:GetAttribute(NAMES.BayAttribute)
		if not inst:IsA(CLASS.Attachment) or typeof(bay) ~= TYPE.String then
			say(
				inst:GetFullName(),
				MODULE .. inst:GetFullName() .. " is tagged a pad but is no Attachment with a string Bay; left out"
			)
			continue
		end
		local key = bay :: string
		local full = inst:GetFullName()
		local seen = (ids[full] or 0) + 1
		ids[full] = seen
		local id = if seen == 1 then full else string.format(ID_FORMAT, full, seen)
		local record, why = recordOf(inst :: Attachment, key, id)
		if record == nil then
			bad[key] = true
			say(key .. tostring(why), MODULE .. "bay " .. key .. " left out: " .. tostring(why))
		else
			table.insert(out, record)
		end
	end
	local kept: { Record } = {}
	for _, r in out do
		if bad[r.bay] ~= true then
			table.insert(kept, r)
		end
	end
	return kept
end

function SkyCarWorld.read(): World?
	local tagged = CollectionService:GetTagged(NAMES.PadTag)
	if #tagged == 0 then
		return nil
	end
	local bays, problems = SkyCarPads.read(records(tagged), C)
	for _, p in problems do
		say(p.bay .. p.reason, MODULE .. "bay " .. p.bay .. " left out: " .. p.reason)
	end
	if next(bays) == nil then
		warn(MODULE .. "pads are tagged but no bay is whole; the sky car stays off")
		return nil
	end
	local template = SkyCarBuild.template()
	if template == nil then
		warn(MODULE .. "pads are tagged but ServerStorage has no " .. NAMES.Template .. "; the sky car stays off")
		return nil
	end
	local missing = SkyCarBuild.missing(template)
	if #missing > 0 then
		warn(MODULE .. "the car's template is not whole (" .. table.concat(missing, "; ") .. "); the sky car stays off")
		return nil
	end
	return { bays = bays, homes = SkyCarPads.homes(bays), template = template }
end

return table.freeze(SkyCarWorld)
