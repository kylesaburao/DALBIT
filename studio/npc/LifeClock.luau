--!strict
-- Players standing in for the staff (6c2's WORK shifts; the StaffBus seams, filled at start): clocking in retires a
-- staff NPC from its post (a queue worker's jobs go back open and its trays are destroyed; a posted worker, the host
-- and the hall DJ among them, leaves its work loop), it walks to its floor's service door and is parked in
-- ServerStorage.DalbitHouseParked till the player clocks out, when it is entered again at the door and walks back to
-- its post. Life owns the posts and pickups, so the places a player works are read here (postOf, liftLoad), and the
-- service car's trays (unload).
--
--   LifeClock.init()      -- at start: StaffBus.clockIn, clockOut, postOf, liftLoad, lowerPickup and unload filled (greet is
--                         -- LifeHost's: it owns the host's queue)
--   LifeClock.unpost(r)   -- a posted worker (no queue machine) leaves its post: its busy mark and hold dropped, the
--                         -- host's body unset, a walker loop of its own started once
--   LifeClock.repost(r, want) -- a posted worker's walk back: when the walk is over and it is still its own again, held
--                         -- at its post, its work loop's pause (r.returning) over and the host greeting again
-- A staff record's fields this adds: retired (a player stands in for it), returning (a posted worker walking back to its
-- post: its work loop waits for it), walker (its walker loop is running).
-- Kit values: Kit.Npc (SpotReach, Tick, BusyAttribute).
-- Mirror of studio/npc/LifeClock.luau in the project folder.
local D = require("./LifeDeps")
local S = require("./LifeState")
local N = require("./LifeNames")
local LifeBodies = require("./LifeBodies")
local LifeWalkers = require("./LifeWalkers")
local LifeHost = require("./LifeHost")
local LifePlaces = require("./LifePlaces")
local Food = require("./LifeFood")
local TrayCarry = require("./TrayCarry")
local StaffBus = require("./StaffBus")

local Kit, Service, NpcBody = D.Kit, D.Service, D.NpcBody
local C = Kit.Npc
local Want = N.Want
local hold, facing, setAction = NpcBody.hold, NpcBody.facing, NpcBody.setAction
local overlay = LifeBodies.overlay

local LifeClock = {}

function LifeClock.unpost(r: any)
	setAction(r.npc, nil)
	r.npc.model:SetAttribute(C.BusyAttribute, nil)
	hold(r.npc, false)
	if r == S.host.record then
		S.host.npc = nil
	end
	if r.walker ~= true then
		r.walker = true
		task.spawn(LifeWalkers.walkerLoop, r, LifeWalkers.animateOnly)
	end
end

function LifeClock.repost(r: any, want: any)
	r.returning = true
	task.spawn(function()
		while want.done ~= true and r.retired ~= true and S.alive do
			task.wait(C.Tick)
		end
		if r.retired == true then
			return
		end
		hold(r.npc, true)
		r.npc.model:SetAttribute(C.BusyAttribute, true)
		r.returning = nil
		if r == S.host.record then
			LifeHost.prune()
			S.host.npc = r.npc
		end
	end)
end

-- a staff record a player may stand in for: its body is in the house and no ride keeps it
local function free(r: any): boolean
	return r.npc ~= nil and r.retired ~= true and not (r.m ~= nil and r.m.away)
end

local function clockIn(taker: any, who: StaffBus.Who): string?
	-- a role asks for the servers; names for any staff
	local pool: { any } = if type(who) == "string" then S.servers else S.staff
	local open: { any } = {}
	for _, r in pool do
		if free(r) then
			table.insert(open, r)
		end
	end
	local r = StaffBus.take(S.staffBook, taker, open, who)
	if r == nil or r.retired == true then
		return if r ~= nil then r.name else nil
	end
	r.retired, r.returning = true, nil
	if r.m ~= nil then
		Service.giveBack(S.q, r)
		Food.freshMachine(r)
		-- its jobs went back open and a retired server is not stepped: its trays go now, as at its post, so the next
		-- taker of the ticket is the only hand that holds it
		if r.trayHand ~= nil then
			TrayCarry.handStep(r.trayHand, r, { tickets = {}, lift = false, atPost = true }, S.trays, S.trayOps)
		end
	end
	overlay(r.npc, nil)
	if r.m == nil then
		LifeClock.unpost(r)
	end
	local want: any = { kind = Want.Walk, points = { Food.doorOf(r) }, reach = C.SpotReach, reset = true }
	r.want = want
	task.spawn(function()
		while r.retired == true and want.done ~= true and S.alive do
			task.wait(C.Tick)
		end
		if r.retired == true and r.npc.model.Parent ~= nil then
			hold(r.npc, true)
			r.npc.model.Parent = S.parked
		end
	end)
	return r.name
end

local function clockOut(taker: any)
	local r = StaffBus.give(S.staffBook, taker)
	if r == nil or r.retired ~= true then
		return
	end
	r.retired = false
	if r.npc.model.Parent == S.parked then
		NpcBody.enter(r.npc, facing(Food.doorOf(r), r.post.at), S.house)
	end
	hold(r.npc, false)
	local want: any =
		{ kind = Want.Walk, points = { r.post.at }, reach = C.SpotReach, reset = true, face = r.post.face }
	r.want = want
	if r.m ~= nil then
		Food.freshMachine(r)
	else
		LifeClock.repost(r, want)
	end
end

-- where a roster entry works, for the player standing in for it: its post's stand on the floor and its pickup
local function postOf(name: string): (Vector3?, Vector3?)
	for _, r in S.staff do
		if r.name == name then
			return r.post.at, r.pickup
		end
	end
	return nil, nil
end

-- a player took a lower-floor tray's Carry at the service lift's pickup: the tray comes off the car's rack as for a
-- server there (Food.kitchenStep calls the car till it can)
local function unload(ticketId: number)
	if S.aboard[ticketId] ~= nil then
		S.toUnload[ticketId] = true
	end
end

function LifeClock.init()
	StaffBus.clockIn = clockIn
	StaffBus.clockOut = clockOut
	StaffBus.postOf = postOf
	StaffBus.liftLoad = LifePlaces.liftLoad
	StaffBus.lowerPickup = function(): Vector3?
		return LifePlaces.landing(Kit.Lifts.LOWER)
	end
	StaffBus.unload = unload
end

return LifeClock
