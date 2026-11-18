--!strict
-- The arrival's load on each client (brief 26 item 12; a part of LiftClient, over LiftWorld). While the player's car
-- (PlayerAttribute's, else the car of the ride last seen) carries a Ride number (the server's arrival wait: from the
-- ride's start until the destination is ready), the client watches its destination (RideTo while riding, Floor once
-- landed Loading, as first seen for that ride): once one of the car's landing leaves at that floor (LeafTag,
-- LiftFloor) has been present for LoadQuiet seconds, and at most LoadQuietMost instances have arrived under Workspace
-- in the last LoadQuiet, it fires LiftRequest (car, "Loaded", ride) once for that ride. The leaf says the
-- destination's stream has reached this client; the quiet says it has ended. The server keeps the doors shut till
-- then (Kit.Lifts.ArrivalLoadMax at most), the HUD reading LOADING.
--
--   LiftLoad.new(world) -> Load   load.step(t): each frame at server time t, the arrivals counted and the ride's
--       destination reported Loaded once it holds; load.watching(): whether a ride is watched (the frames go on being
--       stepped); load.rest(): the arrivals counted so far dropped (the frames were not stepped meanwhile)
-- State: the instances arrived since the last frame, each recent frame's arrivals and the ride watched, held in the
--   Load it was made for and written only here. Workspace.DescendantAdded's connection is the session's (world.own).
-- Types: Load.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftLoad. Mirror of studio/lifts/client/LiftLoad.luau in the project
-- folder.
local N = require("./LiftNames")
local LiftWorld = require("./LiftWorld")

local ATTR, CONFIG, ACTION = N.Attr, N.Config, N.Action

local LiftLoad = {}

export type Load = { step: (t: number) -> (), watching: () -> boolean, rest: () -> () }
type World = LiftWorld.World

-- a frame's arrivals: its time and the instances that arrived by it
type Arrivals = { t: number, n: number }
-- the ride watched: its car, its number, its destination, since (when its destination's landing was first present) and
-- whether its Loaded was sent
type Watched = { car: string, id: number, to: string, since: number?, sent: boolean }
-- the load's state: arrivals since the last frame (added), each frame's within the last LoadQuiet (recent), the ride
-- watched (ride)
type Watch = { added: number, recent: { Arrivals }, ride: Watched? }

-- whether one of car's landing leaves at floor is present (streamed in)
local function landed(w: World, car: string, floor: string): boolean
	for leaf in w.leaves do
		if leaf.Parent ~= nil and w.attr(leaf, ATTR.LiftCar) == car and w.attr(leaf, ATTR.LiftFloor) == floor then
			return true
		end
	end
	return false
end

-- the ride to watch this frame: the one watched while it is the same car and ride, else a new one once its
-- destination is known (RideTo while riding, Floor once landed loading); nil when there is none
local function watched(w: World, st: Watch): Watched?
	local name = w.aboardName()
	if name == nil and st.ride ~= nil then
		name = (st.ride :: Watched).car
	end
	local s = if name ~= nil then w.cars:FindFirstChild(name) else nil
	local id = if s ~= nil then w.attr(s, ATTR.Ride) else nil
	if s == nil or name == nil or id == nil then
		st.ride = nil
		return nil
	end
	local ride = st.ride
	if ride ~= nil and ride.car == name and ride.id == id then
		return ride
	end
	local to = if w.attr(s, ATTR.Riding)
		then w.attr(s, ATTR.RideTo)
		elseif w.attr(s, ATTR.Loading) then w.attr(s, ATTR.Floor)
		else nil
	if to == nil then
		return nil -- neither yet: not this frame
	end
	local fresh: Watched = { car = name, id = id, to = to, since = nil, sent = false }
	st.ride = fresh
	return fresh
end

-- the instances arrived within the last LoadQuiet
local function arrivals(st: Watch): number
	local n = 0
	for _, entry in st.recent do
		n += entry.n
	end
	return n
end

local function step(w: World, st: Watch, t: number, quiet: number, most: number)
	table.insert(st.recent, { t = t, n = st.added })
	st.added = 0
	while st.recent[1].t <= t - quiet do
		table.remove(st.recent, 1)
	end
	local ride = watched(w, st)
	if ride == nil or ride.sent then
		return
	end
	if not landed(w, ride.car, ride.to) then
		ride.since = nil
		return
	end
	local since = if ride.since ~= nil then ride.since else t
	ride.since = since
	if t - since < quiet then
		return -- the window wholly after the landing streamed in: it may come in the stream's first batch
	end
	if arrivals(st) <= most then
		ride.sent = true
		w.request:FireServer(ride.car, ACTION.Loaded, ride.id)
	end
end

function LiftLoad.new(w: World): Load
	local quiet, most = w.cfg(CONFIG.LoadQuiet), w.cfg(CONFIG.LoadQuietMost)
	local st: Watch = { added = 0, recent = {}, ride = nil }
	w.own(workspace.DescendantAdded:Connect(function()
		st.added += 1
	end))
	return {
		step = function(t: number)
			step(w, st, t, quiet, most)
		end,
		watching = function(): boolean
			return st.ride ~= nil
		end,
		rest = function()
			st.added = 0
			table.clear(st.recent)
		end,
	}
end

return table.freeze(LiftLoad)
