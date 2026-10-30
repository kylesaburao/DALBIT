-- The passenger lifts (phase 6a's stub). Every lift interaction of the house's NPCs (ServerScriptService.DalbitNpcs.Life)
-- goes through this module and only through the contract below; phase 5o (b1) replaces the insides with real cars and
-- dispatch behind the same calls. Values come from Kit.Lifts (the floors with their Plan levels and lobbies, the slide
-- time, the open hold, the spots' spacing), the doors from Plan.
--
-- The contract:
--   - floors are strings: "151" is the main floor (the spawn floor), "150" is the lower floor;
--   - Lifts.arrive(floor, n, timeout) -> ticket (or nil on timeout). ticket.spots = up to n CFrames to spawn on, facing
--     out of the lift; in the stub they are just inside the lobby in front of the chosen LiftDoor. ticket.open() yields
--     until the doors are open; the stub sets the open attribute that LiftStub slides the doors on, then waits the
--     slide time. ticket.done() is called when the party is out, and the doors close.
--   - Lifts.depart(floor, n, timeout) -> ticket (or nil on timeout). It yields until a door on that floor is open (the
--     stub picks a door and opens it). ticket.spots = CFrames to walk to, at the door line, facing in. ticket.close()
--     yields until the doors are shut; then Life despawns the party.
--   - Every wait honours timeout, so nothing strands.
--
-- The stub: a lift is its doors, the six LiftDoor pairs of each floor's lift lobby (Building.Core.Core<floor>.LiftLobby,
-- Build/Core.luau). Each lobby (Plan.LOBBY) has two banks of LIFTS_PER_BANK lifts, LIFT_PITCH apart from its south end,
-- in its west (x LOBBY[1]) and east (x LOBBY[3]) walls, LOBBY_WALL thick; each door LIFT_DOOR wide, centred in its
-- LIFT_SIZE lift. Door 1 to LIFTS_PER_BANK is the west bank from the south, the rest the east bank from the south, the
-- order Build/Core.luau builds them in. A door is open while any ticket holds it, at most OpenHold seconds from its
-- opening. The state is ReplicatedStorage.DalbitLiftState (a Configuration): per floor LiftLobby_<floor> (the lobby's
-- path under the Building), per door LiftDoor_<floor>_<index> (its middle on the floor, in its wall) and
-- Lift_<floor>_<index> (the server time it is open until; 0 shut), and LiftAxis (the world direction along the lobby
-- walls), DoorName and SlideTime; LiftStub slides each door's leaves on every client by them (the server's leaves stay
-- shut). The spots: rows of SpotRow, SpotGap apart, the first Step into the lobby from the door, the rest further in.
--
-- Pure (plain numbers, so the offline tests drive them):
--   Lifts.doors(plan)               -- { door }: door = { index, x (its wall's middle), face (the wall's lobby face),
--                                   -- inward (+1 or -1 along plan x, into the lobby), a0, a1 (its span along y), mid }
--   Lifts.pick(openUntil, now, rng) -- a door index: a random shut one (openUntil[i] <= now), else the one shutting
--                                   -- soonest
--   Lifts.front(door, n, cfg)       -- n plan points in front of door inside the lobby (cfg: Step, SpotGap, SpotRow)
-- Mirror of studio/lifts/Lifts.luau in the project folder.
local Lifts = {}

-- ---------------------------------------------------------------- pure
function Lifts.doors(plan): { any }
	local lx0, ly0, lx1 = plan.LOBBY[1], plan.LOBBY[2], plan.LOBBY[3]
	local lw = plan.LOBBY_WALL
	local jamb = (plan.LIFT_SIZE - plan.LIFT_DOOR) / 2
	local out = {}
	for _, wall in { { x = lx0 - lw / 2, face = lx0, inward = 1 }, { x = lx1 + lw / 2, face = lx1, inward = -1 } } do
		for i = 0, plan.LIFTS_PER_BANK - 1 do
			local a0 = ly0 + i * plan.LIFT_PITCH + jamb
			table.insert(out, {
				index = #out + 1,
				x = wall.x,
				face = wall.face,
				inward = wall.inward,
				a0 = a0,
				a1 = a0 + plan.LIFT_DOOR,
				mid = a0 + plan.LIFT_DOOR / 2,
			})
		end
	end
	return out
end

function Lifts.pick(openUntil: { number }, now: number, rng): number
	local shut, soonest, soonestAt = {}, 1, math.huge
	for i, t in openUntil do
		if t <= now then
			table.insert(shut, i)
		elseif t < soonestAt then
			soonest, soonestAt = i, t
		end
	end
	if #shut > 0 then
		return shut[rng:NextInteger(1, #shut)]
	end
	return soonest
end

function Lifts.front(door, n: number, cfg): { { number } }
	-- rows across the door (along y), each next row SpotGap further into the lobby
	local out = {}
	for i = 1, n do
		local row = (i - 1) // cfg.SpotRow
		local inRow = math.min(cfg.SpotRow, n - row * cfg.SpotRow)
		local col = (i - 1) % cfg.SpotRow
		local x = door.face + door.inward * (cfg.Step + row * cfg.SpotGap)
		-- across, inward turned a quarter: the west bank's first spot is its southmost, the east bank's its northmost
		local y = door.mid + door.inward * (col - (inRow - 1) / 2) * cfg.SpotGap
		table.insert(out, { x, y })
	end
	return out
end

-- ---------------------------------------------------------------- the stub
if not script then
	return Lifts -- the offline tests: the pure part only
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local Plan = require(DalbitBuild:WaitForChild("Plan"))

local L = Kit.Lifts
local DOORS = Lifts.doors(Plan)
local rng = Random.new()

local old = ReplicatedStorage:FindFirstChild("DalbitLiftState")
if old then
	old:Destroy()
end
local state = Instance.new("Configuration")
state.Name = "DalbitLiftState"
state:SetAttribute("LiftAxis", (Kit.world(0, 1, 0) - Kit.world(0, 0, 0)).Unit)
state:SetAttribute("DoorName", L.DoorName)
state:SetAttribute("SlideTime", L.SlideTime)

-- holds[floor][index]: { [ticket] = the server time it holds the door open until }
local holds = {}
for floor, f in L.Floors do
	state:SetAttribute("LiftLobby_" .. floor, f.lobby)
	holds[floor] = {}
	for _, d in DOORS do
		holds[floor][d.index] = {}
		state:SetAttribute("LiftDoor_" .. floor .. "_" .. d.index, Kit.world(d.x, d.mid, f.z))
		state:SetAttribute("Lift_" .. floor .. "_" .. d.index, 0)
	end
end
state.Parent = ReplicatedStorage

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

-- a door's open-until: the latest any ticket holds it (a hold past its time is dropped)
local function openUntil(floor: string, index: number): number
	local t, now = 0, serverNow()
	local list = holds[floor][index]
	for ticket, untilTime in list do
		if untilTime <= now then
			list[ticket] = nil
		else
			t = math.max(t, untilTime)
		end
	end
	return t
end

local function publish(floor: string, index: number)
	state:SetAttribute("Lift_" .. floor .. "_" .. index, openUntil(floor, index))
end

local function chooseDoor(floor: string): number
	local times = {}
	for _, d in DOORS do
		times[d.index] = openUntil(floor, d.index)
	end
	return Lifts.pick(times, serverNow(), rng)
end

-- n CFrames in front of the door on floor, on its level, facing into the lobby (out of the lift) or toward the door
local function spots(floor: string, index: number, n: number, out: boolean): { CFrame }
	local door, z = DOORS[index], L.Floors[floor].z
	local list = {}
	for k, p in Lifts.front(door, n, L) do
		local at = Kit.world(p[1], p[2], z)
		local ahead = Kit.world(p[1] + (if out then door.inward else -door.inward), p[2], z)
		list[k] = CFrame.lookAt(at, ahead)
	end
	return list
end

-- waits seconds, at most until deadline (os.clock)
local function waitFor(seconds: number, deadline: number)
	local left = math.min(seconds, deadline - os.clock())
	if left > 0 then
		task.wait(left)
	end
end

local function newTicket(floor: string, index: number, list: { CFrame })
	local ticket = { floor = floor, door = index, spots = list }
	local function hold()
		holds[floor][index][ticket] = serverNow() + L.OpenHold
		publish(floor, index)
	end
	local function release()
		if holds[floor][index][ticket] then
			holds[floor][index][ticket] = nil
			publish(floor, index)
		end
	end
	return ticket, hold, release
end

function Lifts.arrive(floor: string, n: number, timeout: number)
	if not L.Floors[floor] then
		return nil
	end
	local index = chooseDoor(floor)
	local ticket, hold, release = newTicket(floor, index, spots(floor, index, n, true))
	function ticket.open()
		hold()
		waitFor(L.SlideTime, os.clock() + timeout)
	end
	function ticket.done()
		release()
	end
	return ticket
end

function Lifts.depart(floor: string, n: number, timeout: number)
	if not L.Floors[floor] then
		return nil
	end
	local deadline = os.clock() + timeout
	local index = chooseDoor(floor)
	local ticket, hold, release = newTicket(floor, index, spots(floor, index, n, false))
	hold()
	waitFor(L.SlideTime, deadline)
	function ticket.close()
		release()
		if openUntil(floor, index) <= serverNow() then
			waitFor(L.SlideTime, os.clock() + timeout)
		end
	end
	return ticket
end

return Lifts
