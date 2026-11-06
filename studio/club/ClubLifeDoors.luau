--!strict
-- The swing doors behind a ClubLife venue's way in and out (Kit.Npc.Doors, the ones whose venue is the venue's sound zone:
-- ECLIPSE's FlushDoorLeaf on the way to the lift front; UMBRA's bookcases are UMBRA's, and no club walk needs them). A walk
-- through holds the door for its pass (its HoldOpen, BuildNames.Doors.Attr), counted per door (DoorHold, kept in
-- S.heldDoors), so overlapping walkers share one hold. Runtime glue. State in the venue's ClubLifeState, S first.
--
--   ClubLifeDoors.pass(S, walk)
--       -- holds the venue's doors, waits out any swing under way (the door's SwingTime and Kit.Npc.DoorSettle, counted from
--       -- when it started opening for a walker), runs walk(), and lets go once it has ended or raised. A door not found
--       -- under the Building is warned once and the walk goes unheld. A door is looked for again once the Building it was
--       -- found in has gone
--   ClubLifeDoors.stop(S)   -- the venue is going: every hold let go
--
-- Living with the house's own writes of HoldOpen (Life keeps no count either; its doors are LifeState.held):
--   the house clears a door a walker here holds (its last walk ended): the door's attribute signal sets it again at once.
--   the last walker here lets go of a door the house holds: the attribute stays, and the house clears it when its walks end.
-- ModuleScript at ServerScriptService.DalbitClub.ClubLifeDoors. Mirror of studio/club/ClubLifeDoors.luau in the project
-- folder. Tested by studio/club/tests/clublifeexit.luau.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")
local DoorHold = require("./DoorHold")

local Kit, LifeState = D.Kit, D.LifeState
local DOOR = D.BuildNames.Doors.Attr
local MODULE = "ClubLifeDoors"

type S = State.State

local ClubLifeDoors = {}

-- whether the running house holds door open
local function houseHolds(door: Instance): boolean
	return LifeState.alive and LifeState.held[door] == true
end

local function newHeld(S: S, door: Instance): State.HeldDoor
	local hold = DoorHold.new(function()
		door:SetAttribute(DOOR.HoldOpen, true)
	end, function()
		if not houseHolds(door) then
			door:SetAttribute(DOOR.HoldOpen, nil)
		end
	end)
	table.insert(
		S.connections,
		door:GetAttributeChangedSignal(DOOR.HoldOpen):Connect(function()
			if hold.count() > 0 and door:GetAttribute(DOOR.HoldOpen) ~= true then
				door:SetAttribute(DOOR.HoldOpen, true)
			end
		end)
	)
	return { door = door, hold = hold, readyAt = 0 }
end

-- the door of that name under the Building, its hold new; nil (warned once) when it is not there
local function find(S: S, name: string): State.HeldDoor?
	local building = S.dalbit:FindFirstChild(N.Inst.Building)
	local door = if building ~= nil then building:FindFirstChild(name, true) else nil
	if door ~= nil then
		return newHeld(S, door)
	end
	if Rules.firstTime(S.warned, MODULE .. name) then
		warn(MODULE .. ": " .. S.venue.id .. "'s door " .. name .. " is not in the Building: its walks go unheld")
	end
	return nil
end

-- the venue's doors now, each found again once its Building has gone
local function doorsOf(S: S): { State.HeldDoor }
	local out: { State.HeldDoor } = {}
	for name, venue in Kit.Npc.Doors do
		if venue == S.venue.zone then
			local kept = S.heldDoors[name]
			local held = if kept ~= nil and kept.door.Parent ~= nil then kept else find(S, name)
			if held ~= nil then
				S.heldDoors[name] = held
				table.insert(out, held)
			else
				S.heldDoors[name] = nil
			end
		end
	end
	return out
end

-- one walker holds the door: the seconds left until it stands open and settled
local function take(held: State.HeldDoor, now: number): number
	local door = held.door
	if door:GetAttribute(DOOR.Open) ~= true then
		local swing = door:GetAttribute(DOOR.SwingTime)
		held.readyAt = now + (if type(swing) == "number" then swing else 0) + Kit.Npc.DoorSettle
	end
	held.hold.take()
	return held.readyAt - now
end

function ClubLifeDoors.pass(S: S, walk: () -> ())
	local doors = doorsOf(S)
	local now = os.clock()
	local wait = 0
	for _, held in doors do
		wait = math.max(wait, take(held, now))
	end
	if wait > 0 then
		task.wait(wait)
	end
	local ok, err = pcall(function()
		walk()
	end)
	for _, held in doors do
		held.hold.give()
	end
	if not ok then
		error(err, 0)
	end
end

function ClubLifeDoors.stop(S: S)
	for _, held in S.heldDoors do
		held.hold.drop()
	end
end

return table.freeze(ClubLifeDoors)
