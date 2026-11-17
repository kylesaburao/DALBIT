--!strict
-- The walk out of a sky car seat (brief 75: "Walk out freely"), thin server glue over SkyCarLeave. One rule for every
-- seat of every sky car, fleet or player's, pilot's or passenger's (each Seat tagged Kit.SkyCar.Names.SeatTag): when a
-- seat's Occupant leaves, however it left (a jump, the pilot's EXIT, a pad's or a set-down's placing), its character
-- goes into Kit.SkyCar.Bodies.Groups.Leaving (SkyCarBodies.leaving), which passes through the car's interior, so a
-- jump stands the player up where they are and they walk out of the door. After LeaveWindow seconds it goes back to
-- Characters once its box is clear of every interior part of the car it left (SkyCarLeave.inside), checked again every
-- LeaveRecheck seconds until then. A placed character is already clear and simply goes back at the window's end. Up
-- high the seats stay locked (brief 69 item 18), so nobody leaves there and nothing happens.
-- State: the watched seats' connections and the characters leaving, each with its start and its car's interior parts; this
-- module's start alone writes them. A character that leaves again restarts its window; one that sits again is back
-- in Characters at once. The interior checked is the car the seat is in (a child Model of the cars' folder).
--   SkyCarLeavers.start() -> Scope    starts watching; the scope's clean stops it and puts every leaving character
--                                     back in Characters
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarLeavers. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarLeavers.luau.
local CollectionService = game:GetService("CollectionService")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarBodies = require("./SkyCarBodies")
local SkyCarLeave = require("./SkyCarLeave")

local B = Kit.SkyCar.Bodies
local CLASS = SkyCarNames.Class
local TAG = Kit.SkyCar.Names.SeatTag
local OCCUPANT = "Occupant" -- the Seat property followed
local FOLDER = Kit.SkyCar.Names.CarFolder

type Leaver = { since: number, interior: { BasePart } }

local SkyCarLeavers = {}

-- the car a seat is in: its ancestor that is a child of the cars' folder (Workspace[Kit.SkyCar.Names.CarFolder]);
-- nil outside it
local function carOf(seat: Instance): Model?
	local at: Instance? = seat
	while at ~= nil do
		local parent = at.Parent
		if parent ~= nil and parent.Name == FOLDER and parent.Parent == workspace then
			return if at:IsA(CLASS.Model) then at :: Model else nil
		end
		at = parent
	end
	return nil
end

-- the car's parts in the interior group
local function interiorOf(seat: Instance): { BasePart }
	local list: { BasePart } = {}
	local car = carOf(seat)
	if car == nil then
		return list
	end
	for _, inst in car:GetDescendants() do
		if inst:IsA(CLASS.BasePart) and (inst :: BasePart).CollisionGroup == B.Groups.Interior then
			table.insert(list, inst :: BasePart)
		end
	end
	return list
end

-- whether the character's box overlaps none of the interior parts
local function clear(character: Model, interior: { BasePart }): boolean
	local cf, size = character:GetBoundingBox()
	local h = size / 2
	for _, part in interior do
		local rel = part.CFrame:ToObjectSpace(cf)
		local function extent(axis: Vector3): number
			return math.abs(rel.XVector:Dot(axis)) * h.X
				+ math.abs(rel.YVector:Dot(axis)) * h.Y
				+ math.abs(rel.ZVector:Dot(axis)) * h.Z
		end
		local half = part.Size / 2
		local at = SkyCarVec.new(rel.X, rel.Y, rel.Z)
		local reach = SkyCarVec.new(extent(Vector3.xAxis), extent(Vector3.yAxis), extent(Vector3.zAxis))
		if SkyCarLeave.inside(at, SkyCarVec.new(half.X, half.Y, half.Z), reach) then
			return false
		end
	end
	return true
end

function SkyCarLeavers.start(): Scope.Scope
	local scope = Scope.new()
	local seats: { [Instance]: RBXScriptConnection } = {}
	local leavers: { [Model]: Leaver } = {}

	local function check(character: Model, leaver: Leaver)
		if leavers[character] ~= leaver then
			return -- it left again since, or the watch stopped
		end
		if character.Parent == nil then
			leavers[character] = nil
			return
		end
		local wait = SkyCarLeave.after(os.clock() - leaver.since, clear(character, leaver.interior), B)
		if wait == nil then
			leavers[character] = nil
			SkyCarBodies.leaving(character, false)
			return
		end
		task.delay(wait, check, character, leaver)
	end

	-- a leaving character that takes a seat again goes back to Characters at once
	local function settle(character: Model)
		if leavers[character] ~= nil then
			leavers[character] = nil
			SkyCarBodies.leaving(character, false)
		end
	end

	local function leave(character: Model, seat: Seat)
		local leaver: Leaver = { since = os.clock(), interior = interiorOf(seat) }
		leavers[character] = leaver
		SkyCarBodies.leaving(character, true)
		task.delay(B.LeaveWindow, check, character, leaver)
	end

	local function watch(inst: Instance)
		local watched: RBXScriptConnection? = seats[inst]
		if not inst:IsA(CLASS.Seat) or watched ~= nil then
			return
		end
		local seat = inst :: Seat
		local sitter: Humanoid? = seat.Occupant
		seats[seat] = seat:GetPropertyChangedSignal(OCCUPANT):Connect(function()
			local was = sitter
			sitter = seat.Occupant
			local now = sitter
			if now ~= nil then
				-- seated again: the walk out is over
				local back = now.Parent
				if back ~= nil and back:IsA(CLASS.Model) then
					settle(back :: Model)
				end
				return
			end
			local character = if was ~= nil then was.Parent else nil
			if character ~= nil and character:IsA(CLASS.Model) then
				leave(character :: Model, seat)
			end
		end)
	end

	local function unwatch(inst: Instance)
		local own: RBXScriptConnection? = seats[inst]
		if own ~= nil then
			seats[inst] = nil
			own:Disconnect()
		end
	end

	scope:add(CollectionService:GetInstanceAddedSignal(TAG):Connect(watch))
	scope:add(CollectionService:GetInstanceRemovedSignal(TAG):Connect(unwatch))
	for _, inst in CollectionService:GetTagged(TAG) do
		watch(inst)
	end
	scope:add(function()
		for _, own in seats do
			own:Disconnect()
		end
		table.clear(seats)
		for character in leavers do
			if character.Parent ~= nil then
				SkyCarBodies.leaving(character, false)
			end
		end
		table.clear(leavers)
	end)
	return scope
end

return table.freeze(SkyCarLeavers)
