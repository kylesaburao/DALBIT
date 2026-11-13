--!strict
-- The booking trail's server side (brief 38; the user's answers 1-3; Kit.Party.Trail): for each member of a private
-- room's booking party, a path from their feet to the room, sent to that player alone, which their client draws as
-- brass chevrons (ReplicatedStorage.DalbitNpcs.TrailClient). Paths are computed here, not on the client: Workspace
-- streams (StreamingEnabled), so a client's navmesh may lack the stair or the room it must reach, and the server
-- already holds the booking, the seats and every body's position, so no client's word is taken for any of them.
--   HostTrail.start(deps) -> (now: number) -> ()   makes the remote (idempotent) and the watches, and returns the
--       step HostDesk runs in its pass (a phase of its own, after the rooms). It reads the booking state HostDesk owns
--       through deps and never writes it.
--   The party: the room's booker and every member of a hold at the room's grill tables (a TABLE FOR N group led to
--   a room one of them booked). Each member's trail is their own, from their own feet.
--   Each step, per member (TrailRules): it ends, for good while the booking lasts, when they left (Leave), the room is
--   no longer booked (Release: RELEASE, or the booker left), they are no longer in its party (Party), they sit at a seat
--   of the room (Seated), or their meal's check came (Check: ServerStorage.<Kit.Food.Eat.ServerFolder>.
--   <Kit.Food.Table.MealEvent> fired for them with checked, the food runtime's MealComplete); off the floors it runs
--   over (Floors, FloorSlack) it hides; on them it is computed again when TrailRules.redraw says so, in its own thread
--   (never in the pass), to the approach of the room's seat nearest the feet (NpcApproach's, the host's lead's way to a
--   seat), at most GoalTries computations each under pcall, the last goal that worked tried first. No path hides it,
--   with a warning at most once per WarnGap per player.
-- The remote: ReplicatedStorage.<Kit.Food.Menu.Folder>.<Kit.Food.Eat.RemotesName>.<Trail.Remote>, server to client
-- only: (Verbs.Path, { Vector3 }) the path's waypoints from the feet; (Verbs.Hide); (Verbs.End). A client's message on
-- it is dropped unread.
-- State: each start's record (State, below), written here alone: every member's view (their room, trail, goal, whether
-- it is shown, a computation running, their check), the members whose trail ended while their booking lasts, and the
-- warnings' times. Its connections are in its Scope, for the server's life.
-- Types: Deps (generic over HostDesk's hold record).
-- Values: Kit.Party.Trail, Kit.Npc (the path agent), Kit.Food (the folders' and MealComplete's names). Names:
-- PartyNames.Class, NpcNames.Inst.
-- ModuleScript at ServerScriptService.DalbitNpcs.HostTrail. Mirror of studio/npc/HostTrail.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage.DalbitBuild.Kit)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local TrailRules = require(ReplicatedStorage.DalbitNpcs.TrailRules)
local PartyNames = require(ReplicatedStorage.DalbitNpcs.PartyNames)
local NpcNames = require(ReplicatedStorage.DalbitNpcs.NpcNames)
local NpcBody = require("./NpcBody")
local NpcApproach = require("./NpcApproach")
local NpcWalk = require("./NpcWalk")

local T = Kit.Party.Trail
local V, CLASS = T.Verbs, PartyNames.Class
local CFG: TrailRules.Cfg = T

-- the house's NPC bodies stay out of the approaches' floor casts, as for the host's own lead (LifeSetup's cfg)
local npcCfg: NpcBody.Cfg = table.clone(Kit.Npc)
npcCfg.FloorExclude = {}

local HostTrail = {}

-- HostDesk's own records, read here and never written; a hold is HostDesk's, read through membersAt
export type Deps<Hold> = {
	remotes: Instance, -- the remotes' folder HostDesk made (ReplicatedStorage.DalbitFood.Remotes)
	bookings: { [string]: Player }, -- room id -> its booker
	bookedSeat: { [Instance]: string }, -- a booked room's seat -> its room id
	holds: { Hold },
	membersAt: (hold: Hold) -> (string, { Player }), -- a hold's grill key and its members
	roomTables: (id: string) -> { string }, -- the room's grill keys
}
-- what the steps read: HostDesk's records, and the booking party (each member's room id)
type Source = {
	bookings: { [string]: Player },
	bookedSeat: { [Instance]: string },
	party: () -> { [Player]: string },
}

type View = {
	room: string,
	trail: TrailRules.Trail,
	goal: Vector3?,
	shown: boolean,
	busy: boolean,
	checked: boolean,
}
type State = {
	src: Source,
	remote: RemoteEvent,
	views: { [Player]: View },
	finished: { [Player]: string }, -- room id: their trail ended while that booking lasts
	warned: { [Player]: number },
	scope: Scope.Scope,
}

local function point(v: Vector3): TrailRules.Point
	return { x = v.X, y = v.Y, z = v.Z }
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	local h = if character ~= nil then character:FindFirstChildOfClass(CLASS.Humanoid) else nil
	return if h ~= nil and h:IsA(CLASS.Humanoid) then h :: Humanoid else nil
end

-- the root and the feet under it, or nil without a body
local function feetOf(player: Player): (BasePart?, Vector3?)
	local character = player.Character
	local root = if character ~= nil then character.PrimaryPart else nil
	local h = humanoidOf(player)
	if root == nil or h == nil then
		return nil, nil
	end
	return root, root.Position - Vector3.new(0, h.HipHeight + root.Size.Y / 2, 0)
end

local function send(state: State, player: Player, verb: string, points: { Vector3 }?)
	if player.Parent == Players then
		state.remote:FireClient(player, verb, points)
	end
end

local function remoteIn(folder: Instance): RemoteEvent
	local r = folder:FindFirstChild(T.Remote)
	if r ~= nil and r:IsA(CLASS.RemoteEvent) then
		return r :: RemoteEvent
	end
	local made = Instance.new(CLASS.RemoteEvent) :: RemoteEvent
	made.Name = T.Remote
	made.Parent = folder
	return made
end

-- the room's seats, nearest the feet first (flat)
local function seatsNear(src: Source, room: string, feet: Vector3): { BasePart }
	local list: { BasePart } = {}
	for seat, id in src.bookedSeat do
		if id == room and seat:IsA(CLASS.BasePart) and seat:IsDescendantOf(workspace) then
			table.insert(list, seat :: BasePart)
		end
	end
	local function flatTo(p: BasePart): number
		local d = p.Position - feet
		return d.X * d.X + d.Z * d.Z
	end
	table.sort(list, function(a: BasePart, b: BasePart): boolean
		return flatTo(a) < flatTo(b)
	end)
	return list
end

-- the path's waypoints from `from` to goal, or nil (a failed computation counts as none)
local function pathTo(from: Vector3, goal: Vector3): { Vector3 }?
	local path = NpcWalk.newPath(npcCfg)
	local ok = pcall(path.ComputeAsync, path, from, goal)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	local out: { Vector3 } = {}
	for _, w in path:GetWaypoints() do
		table.insert(out, w.Position)
	end
	return out
end

-- the first path to the room within GoalTries computations: the last goal that worked, then the seats' approaches
local function findPath(state: State, view: View, from: Vector3): ({ Vector3 }?, Vector3?)
	local tries = 0
	local function try(goal: Vector3): { Vector3 }?
		tries += 1
		return pathTo(from, goal)
	end
	local last = view.goal
	if last ~= nil then
		local points = try(last)
		if points ~= nil then
			return points, last
		end
	end
	local house = workspace:FindFirstChild(NpcNames.Inst.DalbitHouse)
	npcCfg.FloorExclude = if house ~= nil then { house } else {}
	for _, seat in seatsNear(state.src, view.room, from) do
		for _, goal in NpcApproach.approaches(seat, npcCfg) do
			if tries >= T.GoalTries then
				return nil, nil
			end
			if goal ~= nil then
				local points = try(goal)
				if points ~= nil then
					return points, goal
				end
			end
		end
	end
	return nil, nil
end

local function hide(state: State, player: Player, view: View)
	view.trail.start = nil
	if view.shown then
		view.shown = false
		send(state, player, V.Hide)
	end
end

-- a member's trail computed again from their feet, in its own thread; dropped if their view ended meanwhile
local function redraw(state: State, player: Player, view: View, from: Vector3, feet: Vector3, now: number)
	view.busy = true
	view.trail.at = now
	task.spawn(function()
		local ok, points, goal = pcall(findPath, state, view, from)
		view.busy = false
		if state.views[player] ~= view then
			return
		end
		if not ok or points == nil then
			local last = state.warned[player]
			if last == nil or now - last >= T.WarnGap then
				state.warned[player] = now
				local why = if ok then "no path reached it" else tostring(points)
				warn("HostTrail: " .. player.Name .. "'s trail to " .. view.room .. " hides: " .. why)
			end
			hide(state, player, view)
			return
		end
		local list: { TrailRules.Point } = {}
		for _, p in points do
			table.insert(list, point(p))
		end
		view.trail.start, view.trail.points, view.goal, view.shown = point(feet), list, goal, true
		send(state, player, V.Path, points)
	end)
end

local function endView(state: State, player: Player, view: View)
	if state.views[player] == view then
		state.views[player] = nil
	end
	send(state, player, V.End)
end

local function seatedIn(src: Source, player: Player, room: string): boolean
	local h = humanoidOf(player)
	local seat = if h ~= nil then h.SeatPart else nil
	return seat ~= nil and src.bookedSeat[seat] == room
end

-- one member's step: their trail ends, hides, or is computed again
local function stepMember(state: State, player: Player, room: string, now: number)
	local src = state.src
	local view = state.views[player]
	if view == nil then
		view = {
			room = room,
			trail = { start = nil, points = {}, at = -math.huge },
			shown = false,
			busy = false,
			checked = false,
		}
		state.views[player] = view
	end
	local booker: Player? = src.bookings[room]
	local facts: TrailRules.Facts = {
		present = player.Parent == Players,
		booked = booker ~= nil,
		member = true,
		seated = seatedIn(src, player, room),
		checked = view.checked,
	}
	if TrailRules.endReason(facts) ~= nil then
		state.finished[player] = room
		endView(state, player, view)
		return
	end
	local root, feet = feetOf(player)
	if root == nil or feet == nil then
		return
	end
	local low, high = Kit.Building.y0 + T.Floors[1], Kit.Building.y0 + T.Floors[2] -- world heights on the frame
	if not TrailRules.onFloors(feet.Y, low, high, T.FloorSlack) then
		hide(state, player, view)
	elseif not view.busy and TrailRules.redraw(view.trail, point(feet), now, CFG) then
		redraw(state, player, view, root.Position, feet, now)
	end
end

local function step(state: State, now: number)
	local party = state.src.party()
	-- a view whose member left the party, or whose room changed, ends; an ended trail is forgotten with its booking
	for player, view in state.views do
		if party[player] ~= view.room then
			endView(state, player, view)
		end
	end
	for player, room in state.finished do
		if party[player] ~= room then
			state.finished[player] = nil
		end
	end
	for player, room in party do
		if state.finished[player] ~= room then
			stepMember(state, player, room, now)
		end
	end
end

-- a meal's check (MealComplete with checked) for a member with a trail
local function watchMeals(state: State)
	local scope = state.scope
	local function hookEvent(event: Instance)
		if event.Name ~= Kit.Food.Table.MealEvent or not event:IsA(CLASS.BindableEvent) then
			return
		end
		scope:add((event :: BindableEvent).Event:Connect(function(player: unknown, _id: unknown, meal: unknown)
			if typeof(player) ~= "Instance" or not player:IsA(CLASS.Player) or type(meal) ~= "table" then
				return
			end
			local view = state.views[player :: Player]
			if view ~= nil and (meal :: { checked: unknown }).checked == true then
				view.checked = true
			end
		end))
	end
	local function hookFolder(folder: Instance)
		if folder.Name == Kit.Food.Eat.ServerFolder then
			scope:add(folder.ChildAdded:Connect(hookEvent))
			for _, child in folder:GetChildren() do
				hookEvent(child)
			end
		end
	end
	scope:add(ServerStorage.ChildAdded:Connect(hookFolder))
	for _, child in ServerStorage:GetChildren() do
		hookFolder(child)
	end
end

-- the booking party: each member's room id, the booker's own room first, then the holds' members at a room's tables
local function partyOf<Hold>(deps: Deps<Hold>): { [Player]: string }
	local out: { [Player]: string } = {}
	for id, booker in deps.bookings do
		out[booker] = id
	end
	for id in deps.bookings do
		local keys = deps.roomTables(id)
		for _, h in deps.holds do
			local key, list = deps.membersAt(h)
			if table.find(keys, key) ~= nil then
				for _, p in list do
					if out[p] == nil then
						out[p] = id
					end
				end
			end
		end
	end
	return out
end

function HostTrail.start<Hold>(deps: Deps<Hold>): (now: number) -> ()
	local state: State = {
		src = {
			bookings = deps.bookings,
			bookedSeat = deps.bookedSeat,
			party = function()
				return partyOf(deps)
			end,
		},
		remote = remoteIn(deps.remotes),
		views = {},
		finished = {},
		warned = {},
		scope = Scope.new(),
	}
	-- server to client only: a client's message is dropped unread
	state.scope:add(state.remote.OnServerEvent:Connect(function() end))
	state.scope:add(Players.PlayerRemoving:Connect(function(player: Player)
		state.views[player], state.finished[player], state.warned[player] = nil, nil, nil
	end))
	watchMeals(state)
	return function(now: number)
		step(state, now)
	end
end

return table.freeze(HostTrail)
