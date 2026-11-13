--!strict
-- The service lift's trays (brief 22 B1; docs/detail-notes/6b-design.md decisions 26, 28, 60): the car is one more bank
-- of the passenger lifts' machinery (Lifts.banks; Kit.Lifts.Service), and this module is the kitchen's interface to it
-- (builder2's Kitchen and the house's NPCs: a runner loads a tray at one floor, the car rides, a server unloads it at
-- another). Runners and servers stand outside the car (stand) and hand the tray across; nobody needs to ride.
--
-- The contract (agreed with builder2, brief 22 item 7):
--   floors are Kit.Lifts.Floors keys the service lift stops at (Kit.Lifts.Service.Floors: "150", "151" and
--   "181"); ticketId is the kitchen's ticket key, one tray a ticket.
--   ServiceLift.stand(floor): CFrame                where a runner or server stands to load or unload at floor: on the
--                                                   floor, Kit.Npc.AisleGap out of the service door's middle (on 150
--                                                   the lower servers' ServiceLift pickup), facing the door
--   ServiceLift.load(from, to, tray, ticketId): boolean
--                                                   true when the tray (a Model with a PrimaryPart) is on the rack: the
--                                                   car stands at from with its doors open and a rack slot is free; the
--                                                   tray is set on the slot, welded to its shelf and parented to the
--                                                   car, and the car is called to to (a car call, as its panel's
--                                                   button). false otherwise, the tray untouched; when the car is not
--                                                   open at from, this also calls it there (a hall call), so a caller
--                                                   trying again each step gets it
--   ServiceLift.Arrived: RBXScriptSignal            fires (ticketId, floor) each time the car's doors finish opening at
--                                                   floor with that ticket's tray aboard for floor
--   ServiceLift.unload(ticketId): Model?            the ticket's tray, unwelded and unparented (the caller parents it),
--                                                   when the car stands at the tray's floor with its doors open; nil
--                                                   otherwise (nothing aboard for the ticket, or the car elsewhere or
--                                                   shut: then it is called to the tray's floor, as load calls it)
--   ServiceLift.rackFree(floor): number             free rack slots while the car stands at floor with its doors open,
--                                                   else 0 (it does not call the car: load does, or call)
--   ServiceLift.call(floor)                         calls the car to floor (a hall call, as its call panel there)
--   ServiceLift.aboard(tray): boolean               true while that tray Model is on the rack
--   ServiceLift.release(tray): boolean              if that tray Model is on the rack, wherever the car is and whether
--                                                   open or shut: frees its slot, unwelds and unparents it (the caller
--                                                   parents it) and returns true; false, nothing touched, when it is
--                                                   not aboard. It does not call the car
-- A tray rides wherever the car goes (a player may ride it on to another floor first); it is unloaded only at its own
-- floor. The car's hall calls have a way (Dispatch's): load calls it the way from from to to; unload and call the way
-- toward the car (either way the floor offers when it stands there; Lifts.service's call). Every call returns at once (nothing yields); before the lifts have started, load and unload return false and
-- nil and rackFree 0.
--
-- The rack's pure model (offline: studio/lifts/tests/service.luau): RackSlots places (Kit.Lifts.Service), each empty or
-- holding one ticket's tray and the floor it rides to; ticketOf finds a tray's ticket among the loaded records.
-- ModuleScript at ServerScriptService.DalbitLifts.ServiceLift. Mirror of studio/lifts/ServiceLift.luau in the project
-- folder.
local ServiceLift = {}

-- ---------------------------------------------------------------- pure

-- a rack slot's tray: its ticket and the floor it rides to
export type Tray = { ticket: string, to: string }
-- the rack: size slots, slots[i] the tray in slot i (none while empty)
export type Rack = { size: number, slots: { [number]: Tray } }

-- an empty rack of n slots
function ServiceLift.rack(n: number): Rack
	return { size = n, slots = {} }
end

-- the slot holding ticket's tray, or nil
function ServiceLift.slot(rack: Rack, ticket: string): number?
	for i = 1, rack.size do
		local tray = rack.slots[i] :: Tray?
		if tray ~= nil and tray.ticket == ticket then
			return i
		end
	end
	return nil
end

-- the number of empty slots
function ServiceLift.free(rack: Rack): number
	local n = 0
	for i = 1, rack.size do
		if (rack.slots[i] :: Tray?) == nil then
			n += 1
		end
	end
	return n
end

-- ticket's tray, riding to floor to, into the first empty slot: that slot, or nil when the rack is full or the ticket
-- already has a tray aboard
function ServiceLift.put(rack: Rack, ticket: string, to: string): number?
	if ServiceLift.slot(rack, ticket) ~= nil then
		return nil
	end
	for i = 1, rack.size do
		if (rack.slots[i] :: Tray?) == nil then
			rack.slots[i] = { ticket = ticket, to = to }
			return i
		end
	end
	return nil
end

-- ticket's tray off the rack: its slot and the floor it rode to, or nil when it has none aboard
function ServiceLift.take(rack: Rack, ticket: string): (number?, string?)
	local i = ServiceLift.slot(rack, ticket)
	if i == nil then
		return nil, nil
	end
	local to = rack.slots[i].to
	rack.slots[i] = nil
	return i, to
end

-- the tickets whose trays ride to floor, in slot order
function ServiceLift.bound(rack: Rack, floor: string): { string }
	local out = {}
	for i = 1, rack.size do
		local tray = rack.slots[i] :: Tray?
		if tray ~= nil and tray.to == floor then
			table.insert(out, tray.ticket)
		end
	end
	return out
end

-- a loaded tray's record: the tray and the weld holding it on its shelf
export type Loaded<M, W> = { tray: M, weld: W }

-- the ticket whose record in records holds tray, or nil (records is the small table of trays aboard)
function ServiceLift.ticketOf<M, W>(records: { [string]: Loaded<M, W> }, tray: M): string?
	for ticket, rec in records do
		if rec.tray == tray then
			return ticket
		end
	end
	return nil
end

-- ---------------------------------------------------------------- the runtime
if not script then
	return ServiceLift -- the offline tests: the pure part only
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local Dispatch = require("./Dispatch")
local Lifts = require("./Lifts")
local LiftBodies = require("./LiftBodies")
-- the building frame (Kit's sibling), waited for by name
type BuildingFrameApi = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
local BuildingFrame =
	require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.BuildingFrame)) :: BuildingFrameApi

type Handle = Lifts.ServiceHandle

local L = Kit.Lifts
local DOORS = Lifts.serviceDoors(Kit.Plan, L)

local rack = ServiceLift.rack(L.Service.RackSlots)
local trays: { [string]: Loaded<Model, WeldConstraint> } = {} -- ticket -> its tray and weld
local unbased: { [string]: boolean } = {} -- tickets whose tray load warned of no PrimaryPart
local arrived = Instance.new("BindableEvent")
ServiceLift.Arrived = arrived.Event

-- Lifts.service()'s handle, once the lifts have built the service car; the car's openings fire Arrived from then (the
-- connection is the car's, for the server's life)
local handle: Handle? = nil
local function lift(): Handle?
	if handle ~= nil then
		return handle
	end
	local h = Lifts.service()
	handle = h
	if h ~= nil then
		h.opened:Connect(function(floor: string)
			for _, ticket in ServiceLift.bound(rack, floor) do
				arrived:Fire(ticket, floor)
			end
		end)
	end
	return h
end

-- whether the car stands at floor with its doors open
local function openAt(h: Handle, floor: string): boolean
	local s = h.state()
	return not s.riding and s.floor == floor and s.doors == Dispatch.Door.Open
end

function ServiceLift.stand(floor: string): CFrame
	local door = assert(DOORS[floor], "ServiceLift.stand: the service lift does not stop at " .. tostring(floor))
	local landing = LiftBodies.landing(floor, L.Floors[floor].z)
	local p = Lifts.at(door, door.face + door.inward * Kit.Npc.AisleGap, door.mid)
	local q = Lifts.at(door, door.face, door.mid)
	return CFrame.lookAt(
		BuildingFrame.toWorld(landing.frame, p[1], p[2], landing.z),
		BuildingFrame.toWorld(landing.frame, q[1], q[2], landing.z)
	)
end

function ServiceLift.load(from: string, to: string, tray: Model, ticketId: string): boolean
	local h = lift()
	if h == nil or from == to or table.find(h.floors, from) == nil or table.find(h.floors, to) == nil then
		return false
	end
	if not openAt(h, from) then
		h.call(from, Lifts.way(h.floors, from, to)) -- the way the tray rides
		return false
	end
	local base = tray.PrimaryPart
	if base == nil then
		-- the caller tries again each step: once a ticket
		if not unbased[ticketId] then
			unbased[ticketId] = true
			warn("ServiceLift.load: the tray for " .. ticketId .. " has no PrimaryPart; it stays off the rack")
		end
		return false
	end
	local i = ServiceLift.put(rack, ticketId, to)
	if i == nil then
		return false
	end
	-- the tray's base on the slot's place on its shelf, square to the shelf
	local slot = h.slots[i]
	local seat = slot.at.WorldCFrame * CFrame.new(0, base.Size.Y / 2, 0)
	tray:PivotTo(seat * base.CFrame:ToObjectSpace(tray:GetPivot()))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = slot.part
	weld.Part1 = base
	weld.Parent = base
	tray.Parent = h.model
	trays[ticketId] = { tray = tray, weld = weld }
	h.send(to)
	return true
end

function ServiceLift.unload(ticketId: string): Model?
	local rec = trays[ticketId]
	local i = ServiceLift.slot(rack, ticketId)
	local h = lift()
	if rec == nil or i == nil or h == nil then
		return nil
	end
	local to = rack.slots[i].to
	if not openAt(h, to) then
		h.call(to)
		return nil
	end
	ServiceLift.take(rack, ticketId)
	trays[ticketId] = nil
	rec.weld:Destroy()
	rec.tray.Parent = nil
	return rec.tray
end

function ServiceLift.aboard(tray: Model): boolean
	return ServiceLift.ticketOf(trays, tray) ~= nil
end

function ServiceLift.release(tray: Model): boolean
	local ticketId = ServiceLift.ticketOf(trays, tray)
	if ticketId == nil then
		return false
	end
	local rec = trays[ticketId]
	ServiceLift.take(rack, ticketId)
	trays[ticketId] = nil
	rec.weld:Destroy()
	rec.tray.Parent = nil
	return true
end

function ServiceLift.call(floor: string)
	local h = lift()
	if h ~= nil then
		h.call(floor)
	end
end

function ServiceLift.rackFree(floor: string): number
	local h = lift()
	if h == nil or not openAt(h, floor) then
		return 0
	end
	return ServiceLift.free(rack)
end

return ServiceLift
