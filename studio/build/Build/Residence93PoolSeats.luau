--!strict
-- Edit exchange of the four dry settings and the daybeds' foot welts.
-- The tea courts own the planted and stocked tables. Keep those courts,
-- the wet furniture and the surrounding Craft groups in place.
local N = require("./ResidenceNative")
local Names = require("./Residence93Names")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")
local Detail = require("./Residence93DetailSwap")
local OnFrame = require("./OnFrame")
local Deck = require("./Residence93WellnessDeck")
local C = require("./Residence93CraftKit")
local CraftSpa = require("./Residence93CraftSpa")
local Craft = require("./Residence93Craft")
local K, P, one = N.Kit, N.P, Survey.one
local SPA, WELT, POOLSIDE = Names.Room.Spa, "FootWelt", "Poolside"
local TOL = K.Detail.JOINT_TOL

local function poolside(root: Instance): Instance
	return one(one(one(root, Craft.root), SPA), POOLSIDE)
end

local function partner(seat: Seat): Seat?
	local ref = seat:FindFirstChild(Names.Ref.Partner)
	if not ref then
		return nil
	end
	assert(ref:IsA("ObjectValue") and ref.Value and ref.Value:IsA("Seat"), "Pool seats: invalid partner")
	local other = ref.Value
	assert(other ~= seat and seat.Parent == other.Parent, "Pool seats: foreign partner")
	return other
end

-- Match by world seat centres, never Studio sibling order. Check each
-- endpoint again at install, since a link can change without moving a part.
local function verify(removed: { Instance }, added: { Swap.Addition })
	local old: { [Seat]: boolean } = {}
	local matching: { [Seat]: Seat } = {}
	local seats, links, lights = 0, 0, 0
	for _, original in removed do
		for _, p in original:GetDescendants() do
			if p:IsA("Seat") then
				assert(
					p.Material == P.OatmealLinen[1] and p:HasTag(Names.Tag.Seat),
					"Pool seats: unexpected upholstery"
				)
				old[p] = true
			elseif p:IsA("Light") then
				lights += 1
			end
		end
	end
	for _, addition in added do
		for _, p in addition.item:GetDescendants() do
			if p:IsA("Light") then
				lights -= 1
			elseif p:IsA("Seat") then
				assert(
					p.Material == P.CognacLeather[1] and p:HasTag(Names.Tag.Seat),
					"Pool seats: missing leather seat"
				)
				local matched = false
				for seat in old do
					if (p.Position - seat.Position).Magnitude <= TOL then
						assert(seat.Parent and seat.Parent.Parent == addition.home, "Pool seats: changed court")
						assert(
							(p.Size - seat.Size).Magnitude <= TOL
								and (p.CFrame.LookVector - seat.CFrame.LookVector).Magnitude <= TOL
								and (p.CFrame.UpVector - seat.CFrame.UpVector).Magnitude <= TOL,
							"Pool seats: changed pose"
						)
						for _, attr in { Names.Attr.Kind, Names.Attr.Side, Names.Attr.LongPad } do
							assert(p:GetAttribute(attr) == seat:GetAttribute(attr), "Pool seats: changed " .. attr)
						end
						matching[seat] = p
						matched = true
						old[seat] = nil
						seats += 1
						break
					end
				end
				assert(matched, "Pool seats: shifted or added seat")
			end
		end
	end
	for seat, replacement in matching do
		local other = partner(seat)
		if other then
			assert(
				matching[other] and partner(replacement) == matching[other] and partner(other) == seat,
				"Pool seats: unpaired"
			)
			links += 1
		else
			assert(partner(replacement) == nil, "Pool seats: added partner")
		end
	end
	assert(not next(old) and seats == 17 and links == 14 and lights == 0, "Pool seats: wrong inventory")
end

local function assemble(root: Instance): Detail.Plan
	local spa = one(one(one(root, Survey.names.group), "Wellness"), SPA)
	local holder = Instance.new("Folder")
	local fitout = K.folder(holder, Survey.names.group)
	local removed: { Instance } = {}
	local added: { Swap.Addition } = {}
	for name, build in Deck.seating do
		local home = if name == SPA then spa else one(spa, name)
		local fresh = K.folder(fitout, name)
		build(fresh)
		for _, child in fresh:GetChildren() do
			table.insert(added, { item = child, home = home })
		end
		for _, item in home:GetChildren() do
			if fresh:FindFirstChild(item.Name) then
				assert(item:IsA("Model"), "Pool seats: unexpected " .. item.Name)
				table.insert(removed, item)
			end
		end
	end
	assert(#removed == 8 and #added == 8, "Pool seats: expected eight frames")
	local trim = poolside(root)
	CraftSpa.daybeds(holder, C.hosts(holder), one(fitout, SPA))
	local incoming = C.parts(one(holder, POOLSIDE), WELT)
	local outgoing = C.parts(trim, WELT)
	assert(#incoming == 4 and #outgoing == 4, "Pool seats: expected four welts")
	for i, welt in incoming do
		table.insert(removed, outgoing[i])
		table.insert(added, { item = welt :: Instance, home = trim })
	end
	OnFrame.set(holder, K.Building, K.Y0)
	for _, addition in added do
		addition.item.Parent = nil
	end
	holder:Destroy()
	local function validate()
		verify(removed, added)
	end
	return { target = root, removed = removed, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, assemble)
end

local function restore(root: Instance, backup: Folder): string
	assert(Swap.replaces(backup, poolside(root)), "Pool seats: wrong journal")
	return Detail.restore(root, backup, root)
end

return table.freeze({ prepare = prepare, restore = restore })
