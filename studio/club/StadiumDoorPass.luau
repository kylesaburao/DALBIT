--!strict
-- A show venue's crowd through the stadium's sliding doors (brief 65 answer 1): a crowd NPC's walk that starts or ends
-- within Kit.StadiumDoors.Radius of a doored entrance's centre (the door server's Centre on its Configuration,
-- ReplicatedStorage.<StadiumDoorNames.Folder>) holds that entrance's doors open while its body is within the radius
-- (StadiumDoorHolds, counted, so walkers passing together share the hold), so no NPC walks into a closed leaf on any
-- client. A walk that starts by a door (an arrival at the Arrival) first waits until the door stands open
-- (StadiumDoorRules.openWait on the door's motion, which the take has just turned); a walk towards a door (a leaver to
-- its exit) takes it as the body comes within the radius, and Radius is more than a walker covers in Duration
-- (studio/club/tests/stadiumdoors.luau). Every hold is let go when its walk ends or raises, and at stop. A walk nowhere
-- near a door (a drift over the floor) runs as it is. Every entrance with leaves is doored, whatever its kind (the
-- Arrival, an exit or a tower joint's gallery); an entrance with no leaves has no Configuration, so nothing is held
-- there. Runtime glue; the server never moves a leaf, so a hold changes only what the clients see.
--
--   StadiumDoorPass.new(o) -> Pass
--       -- o.tick: (callback(now)) -> disconnect, the venue's crowd clock (each tick the walkers' holds follow their
--       -- bodies); o.wait: (seconds) -> (), task.wait
--   pass.walk(root, feet, walk) -> boolean
--       -- runs walk() (the body's navmesh walk to feet; root its root part) holding the doors it passes; walk's result
--   pass.stop()   -- every hold this pass has let go and its clock cut; later walks run unheld
-- ModuleScript at ServerScriptService.DalbitClub.StadiumDoorPass. Mirror of studio/club/StadiumDoorPass.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ClubLifeNames = require("./ClubLifeNames")
local Holds = require("./StadiumDoorHolds")

local M = ClubLifeNames.Module

-- the other folders' modules: each one's type from its fixed location (never run), found by name and cast to it
type Kit = typeof(require(ServerStorage.DalbitBuild.Kit))
type DoorNames = typeof(require(ReplicatedStorage.DalbitClub.StadiumDoorNames))
type DoorRules = typeof(require(ReplicatedStorage.DalbitClub.StadiumDoorRules))

local Kit = require(ServerStorage:WaitForChild(M.DalbitBuild):WaitForChild(M.Kit)) :: Kit
local Shared = ReplicatedStorage:WaitForChild(M.DalbitClub)
local Names = require(Shared:WaitForChild(M.StadiumDoorNames)) :: DoorNames
local Rules = require(Shared:WaitForChild(M.StadiumDoorRules)) :: DoorRules

local STATE = Names.State
local VECTOR3 = "Vector3" -- a Centre attribute's typeof
local V = Kit.StadiumDoors

local StadiumDoorPass = {}

export type Opts = {
	tick: (callback: (now: number) -> ()) -> () -> (),
	wait: (seconds: number) -> (),
}
export type Pass = {
	walk: (root: BasePart, feet: Vector3, walk: () -> boolean) -> boolean,
	stop: () -> (),
}

-- a doored entrance a walk passes: its name, centre and Configuration
type Door = { name: string, centre: Vector3, config: Instance }
-- a walk under way by a door: the doors it passes and those its body holds now
type Walker = { root: BasePart, doors: { Door }, held: { [string]: boolean } }

-- the doored entrances within Radius of from or to (none while the door server has published nothing)
local function doorsBy(from: Vector3, to: Vector3): { Door }
	local out: { Door } = {}
	local folder = ReplicatedStorage:FindFirstChild(Names.Folder)
	if folder == nil then
		return out
	end
	for _, config in folder:GetChildren() do
		local value = config:GetAttribute(STATE.Centre)
		local centre: Vector3? = if typeof(value) == VECTOR3 then value :: Vector3 else nil
		if centre ~= nil and ((from - centre).Magnitude <= V.Radius or (to - centre).Magnitude <= V.Radius) then
			table.insert(out, { name = config.Name, centre = centre, config = config })
		end
	end
	return out
end

-- the seconds until the door stands open, by its published motion
local function openWait(door: Door): number
	local config = door.config
	local motion, from, start =
		config:GetAttribute(STATE.Motion), config:GetAttribute(STATE.From), config:GetAttribute(STATE.Start)
	return Rules.openWait(
		if type(motion) == "string" then motion else nil,
		if type(from) == "number" then from else nil,
		if type(start) == "number" then start else nil,
		workspace:GetServerTimeNow(),
		V.Duration
	)
end

function StadiumDoorPass.new(o: Opts): Pass
	local walkers: { [Walker]: boolean } = {}
	local stopped = false

	local function take(w: Walker, name: string)
		w.held[name] = true
		Holds.take(name)
	end

	local function give(w: Walker, name: string)
		w.held[name] = nil
		Holds.give(name)
	end

	-- the walker's holds after its body: each door held while the body is within Radius of it
	local function follow(w: Walker)
		local at = w.root.Position
		for _, door in w.doors do
			local near = (at - door.centre).Magnitude <= V.Radius
			if near and not w.held[door.name] then
				take(w, door.name)
			elseif not near and w.held[door.name] then
				give(w, door.name)
			end
		end
	end

	local function release(w: Walker)
		walkers[w] = nil
		for name in w.held do
			give(w, name)
		end
	end

	local stopTick = o.tick(function()
		for w in walkers do
			follow(w)
		end
	end)

	local function walk(root: BasePart, feet: Vector3, run: () -> boolean): boolean
		local doors: { Door } = if stopped then {} else doorsBy(root.Position, feet)
		if #doors == 0 then
			return run()
		end
		local w: Walker = { root = root, doors = doors, held = {} }
		walkers[w] = true
		follow(w)
		local wait = 0
		for _, door in doors do
			if w.held[door.name] then
				wait = math.max(wait, openWait(door))
			end
		end
		if wait > 0 then
			o.wait(wait)
		end
		local ok, result = pcall(run)
		release(w)
		if not ok then
			error(result, 0)
		end
		return result
	end

	return table.freeze({
		walk = walk,
		stop = function()
			stopped = true
			stopTick()
			for w in walkers do
				release(w)
			end
		end,
	})
end

return table.freeze(StadiumDoorPass)
