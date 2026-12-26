--!strict
-- Players standing in for the staff (6c2's WORK shifts; the StaffBus seams, filled at start): clocking in retires a
-- staff NPC from its post (a queue worker's jobs go back open and its trays are destroyed; a posted worker, the host
-- and the hall DJ among them, leaves its work loop), it walks to its floor's service door and is parked in
-- ServerStorage.DalbitHouseParked till the player clocks out, when it is entered again at the door and walks back to
-- its post. Life owns the posts and pickups, so the places a player works are read here (postOf, liftLoad), and the
-- service car's trays (unload). A main-floor post on the hall DJ booth's plinth strip is off the navmesh: the walk back
-- to it ends by the booth's way in (DjWay.inward, from its service door: the want's path and hops), and the walk out
-- starts by the way out (DjWay.outward) to the stand on the hall floor when the body stands at its post. A staff site's
-- worker (a post off the lift floors: the park's tea attendant) is never clocked in for: it has no service door to walk
-- to.
--
--   LifeClock.init()      -- at start: StaffBus.clockIn, clockOut, postOf, liftLoad, lowerPickup and unload filled (greet is
--                         -- LifeHost's: it owns the host's queue)
--   LifeClock.unpost(r)   -- a posted worker (no queue machine) leaves its post: its busy mark and hold dropped, the
--                         -- host's body unset, a walker loop of its own started once
--   LifeClock.repost(r, want) -- a posted worker's walk back: when the walk is over and it is still its own again, held
--                         -- at its post, its work loop's pause (r.returning) over and the host greeting again
-- A staff record's fields this adds: retired (a player stands in or it is re-entering), returning (a posted worker walking back to its
-- post: its work loop waits for it), walker (its walker loop is running), restoring (the pending return walk).
-- Kit values: Kit.Npc (SpotReach, Tick, BusyAttribute, AgentRadius and VoxelSize: the booth's stand off the slot's
-- mouth), Kit.Lifts (MAIN, Floors); Plan's booth (DjWay).
-- Mirror of studio/npc/LifeClock.luau in the project folder.
local D = require("./LifeDeps")
local S = require("./LifeState")
local N = require("./LifeNames")
local LifeBodies = require("./LifeBodies")
local LifeGeo = require("./LifeGeo")
local LifeWalk = require("./LifeWalk")
local LifeWalkers = require("./LifeWalkers")
local LifeWalkerTick = require("./LifeWalkerTick")
local LifeHost = require("./LifeHost")
local LifePlaces = require("./LifePlaces")
local Food = require("./LifeFood")
local TrayCarry = require("./TrayCarry")
local StaffBus = require("./StaffBus")
local DjWay = require("./DjWay")
local WorkerShift = require("./WorkerShift")

local Kit, Plan, Service, NpcBody = D.Kit, D.Plan, D.Service, D.NpcBody
local C = Kit.Npc
local Want = N.Want
local hold, facing, setAction = NpcBody.hold, NpcBody.facing, NpcBody.setAction
local overlay = LifeBodies.overlay

local LifeClock = {}

local function pause()
	task.wait(C.Tick)
end

function LifeClock.unpost(r: any)
	setAction(r.npc, nil)
	r.npc.model:SetAttribute(C.BusyAttribute, nil)
	hold(r.npc, false)
	if r == S.host.record then
		S.host.npc = nil
	end
	if r.walker ~= true then
		r.walker = true
		task.spawn(LifeWalkerTick.run, r, LifeWalkers.animateOnly, LifeWalkers.runWant)
	end
end

function LifeClock.repost(r: any, want: any)
	r.returning = true
	task.spawn(function()
		if not WorkerShift.arrived(S, r, want, pause) then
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

-- the way in to r's post when it stands on the hall DJ booth's plinth strip (DjWay.inward, from r's service door), else
-- nil; and a way's plan points on the Building, the last one given (the post's own place, where its walk ends)
local function boothWay(r: any): DjWay.Way?
	local spec = LifePlaces.POSTS[r.entry.post]
	if spec == nil or spec.floor ~= Kit.Lifts.MAIN then
		return nil
	end
	local x, y = LifeGeo.planOf(Food.doorOf(r))
	return DjWay.inward(Plan, r.post.plan, { x, y }, C.AgentRadius + C.VoxelSize)
end

local function onBuilding(points: { DjWay.Point }, last: Vector3?): { Vector3 }
	local out: { Vector3 } = {}
	for i, p in points do
		out[i] = LifeGeo.world(p[1], p[2], p[3])
	end
	if last ~= nil then
		out[#out] = last
	end
	return out
end

-- a staff record a player may stand in for: its body is in the house, no ride keeps it, and its post is on a lift
-- floor, since a stand-in walks to its floor's service door (Food.doorOf); a staff site's worker (the park's tea
-- attendant, LifePlaces' site posts) has none, so no player stands in for it
local function free(r: any): boolean
	local post = LifePlaces.POSTS[r.entry.post]
	return WorkerShift.ready(S, r)
		and not (r.m ~= nil and r.m.away == true)
		and post ~= nil
		and Kit.Lifts.Floors[post.floor] ~= nil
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
	local way = boothWay(r)
	if way ~= nil and LifeWalk.placed(r, r.post.at) then
		local out = DjWay.outward(way)
		want.path, want.hops = onBuilding(out.points, nil), out.hops
	end
	r.want = want
	task.spawn(function()
		if WorkerShift.arrived(S, r, want, pause) then
			hold(r.npc, true)
			r.npc.model.Parent = S.parked
		end
	end)
	return r.name
end

local RESTORE: WorkerShift.Ops = {
	enter = function(r)
		NpcBody.enter(r.npc, facing(Food.doorOf(r), r.post.at), S.house)
	end,
	prepare = function(r)
		hold(r.npc, false)
		if r.m ~= nil then
			Food.freshMachine(r)
		end
	end,
	failed = function(r, reason)
		warn("LifeClock: " .. tostring(r.name) .. " could not return: " .. reason)
		r.npc.model:Destroy()
	end,
	refresh = Food.refresh,
	repost = LifeClock.repost,
}

local function clockOut(taker: any)
	local r = StaffBus.give(S.staffBook, taker)
	if r == nil or r.retired ~= true then
		return
	end
	local want: any =
		{ kind = Want.Walk, points = { r.post.at }, reach = C.SpotReach, reset = true, face = r.post.face }
	local way = boothWay(r)
	if way ~= nil then
		want.path, want.hops = onBuilding(way.points, r.post.at), way.hops
	end
	WorkerShift.restore(S, r, want, RESTORE)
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
