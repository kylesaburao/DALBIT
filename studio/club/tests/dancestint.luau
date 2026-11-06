--!strict
-- Offline tests of the one stint rule (studio/club/DanceStint.luau) on fake floors: what each of ClubLifeStint's answers
-- does to the body, the event's hold, the walk back through walkOff. Run from the repo root:
--     luau studio/club/tests/dancestint.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the
-- tests' own (Kit.ClubLife's shape, not its numbers), so the expectations don't move when Kit is tuned.
-- Left for Play: a real Humanoid's MoveTo and a player's body pushing a dancer.
local DanceStint = require("../DanceStint")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local CFG = {
	SpotReach = 1,
	WalkBackReach = 10,
	DriftTimeout = 6,
	SettleTime = 2,
	MoveChange = { 50, 50 },
	DriftGap = { 20, 20 },
	DanceTime = { 100, 100 },
	StartMin = 5,
	DriftSpeed = 3,
	WalkSpeed = 8,
}
local SPOTS = { { X = 0, Z = 0 }, { X = 4, Z = 0 } }

-- a floor and a dancer on spot 1; f.log the calls, walkOff calling at once unless h.deferred collects them
local function setUp(): any
	local h: any = { now = 0, event = false, held = false, plays = 0, log = {}, free = 2, moved = {}, deferred = nil }
	h.npc = {
		name = "A",
		spot = 1,
		area = { spots = SPOTS, key = tostring },
		root = { Position = { X = 0, Z = 0 } },
		align = { Enabled = false, CFrame = { Rotation = "held" } },
		humanoid = {
			AutoRotate = true,
			WalkSpeed = 0,
			MoveTo = function(_: any, to: any)
				table.insert(h.moved, to)
			end,
		},
	}
	local function logged(name: string): (...any) -> ()
		return function()
			table.insert(h.log, name)
		end
	end
	h.floor = {
		C = CFG,
		rng = {
			NextNumber = function(_: any, lo: number): number
				return lo
			end,
		},
		clock = function(): number
			return h.now
		end,
		eventOn = function(): boolean
			return h.event
		end,
		play = function()
			h.plays += 1
		end,
		held = function(): boolean
			return h.held
		end,
		stint = logged("stint"),
		rest = logged("rest"),
		hold = function(_: any, anchored: boolean)
			h.anchored = anchored
		end,
		setAction = logged("setAction"),
		animate = logged("animate"),
		freeSpot = function(): number?
			return h.free
		end,
		release = function(key: string)
			h.released = key
		end,
		facing = function(): any
			return { Rotation = "faced" }
		end,
		walkBack = function(_: any, goal: any): (boolean, string?)
			h.walkedBack = goal
			return h.walkOk ~= false, "Stuck"
		end,
		walkOff = function(_: any, fn: () -> ())
			if h.deferred ~= nil then
				table.insert(h.deferred, fn)
			else
				fn()
			end
		end,
		warn = function(message: string)
			h.warned = message
		end,
	}
	h.stint = DanceStint.begin(h.floor, h.npc, 100)
	h.plays = 0
	return h
end

test("begin: unanchored, faced, drift speed, dancing, its sticks drawn", function()
	local h = setUp()
	eq(h.anchored, false, "unanchored: a player's body can move it")
	eq(h.npc.humanoid.AutoRotate, false, "no turning of its own")
	eq(h.npc.humanoid.WalkSpeed, CFG.DriftSpeed, "the speed")
	eq(h.npc.align.CFrame, "faced", "the facing")
	eq(h.npc.align.Enabled, true, "held")
	eq(h.log[1], "stint", "the sticks' draw")
	eq(h.stint.stop, 100, "its stop")
	eq(h.stint.nextMove, CFG.MoveChange[1], "its first move change")
	eq(h.stint.nextDrift, CFG.DriftGap[1], "its first drift")
end)

test("a drift due: the new spot taken, the old given up, faced and walked to", function()
	local h = setUp()
	h.npc.align.CFrame = "other"
	DanceStint.tick(h.floor, h.npc, h.stint, CFG.DriftGap[1])
	eq(h.npc.spot, 2, "the new spot")
	eq(h.released, "1", "the old one's key")
	eq(h.npc.align.CFrame, "faced", "faced anew")
	eq(h.moved[1], SPOTS[2], "walks there")
	eq(h.stint.movingSince, CFG.DriftGap[1], "under way")
end)

test("a drift due with no free spot: a fresh gap, and it stays", function()
	local h = setUp()
	h.free = nil
	DanceStint.tick(h.floor, h.npc, h.stint, CFG.DriftGap[1])
	eq(h.npc.spot, 1, "the same spot")
	eq(#h.moved, 0, "no walk")
	eq(h.stint.nextDrift, CFG.DriftGap[1], "a fresh gap from the clock")
end)

test("pushed past SpotReach it shuffles back after SettleTime, and stops within reach", function()
	local h = setUp()
	h.npc.root.Position = { X = 3, Z = 0 }
	DanceStint.tick(h.floor, h.npc, h.stint, 1)
	eq(#h.moved, 0, "it settles first")
	DanceStint.tick(h.floor, h.npc, h.stint, 1 + CFG.SettleTime)
	eq(h.moved[1], SPOTS[1], "shuffles back")
	h.npc.root.Position = { X = 0.5, Z = 0 }
	DanceStint.tick(h.floor, h.npc, h.stint, 2 + CFG.SettleTime)
	eq(h.moved[2], h.npc.root.Position, "stops where it stands")
	eq(h.stint.movingSince, nil, "arrived")
end)

test("pushed past WalkBackReach it walks back through walkOff, then dances again and draws a new gap", function()
	local h = setUp()
	h.deferred = {}
	h.now = 3
	h.npc.root.Position = { X = CFG.WalkBackReach + 1, Z = 0 }
	DanceStint.tick(h.floor, h.npc, h.stint, 3)
	eq(h.walkedBack, nil, "not on the tick")
	eq(#h.deferred, 1, "handed to walkOff")
	h.deferred[1]()
	eq(h.walkedBack, SPOTS[1], "back to its spot")
	eq(h.plays, 1, "dancing again")
	eq(h.warned, nil, "no warning")
	eq(h.stint.nextDrift, 3 + CFG.DriftGap[1], "a fresh gap")
end)

test("a walk back that gives up is warned, naming the dancer", function()
	local h = setUp()
	h.walkOk = false
	h.npc.root.Position = { X = CFG.WalkBackReach + 1, Z = 0 }
	DanceStint.tick(h.floor, h.npc, h.stint, 3)
	if type(h.warned) ~= "string" or string.find(h.warned, "A", 1, true) == nil then
		error("the warning: " .. tostring(h.warned))
	end
end)

test("held by a moment it neither drifts nor shuffles", function()
	local h = setUp()
	h.held = true
	h.npc.root.Position = { X = 3, Z = 0 }
	DanceStint.tick(h.floor, h.npc, h.stint, CFG.DriftGap[1])
	DanceStint.tick(h.floor, h.npc, h.stint, CFG.DriftGap[1] + CFG.SettleTime)
	eq(h.npc.spot, 1, "no drift")
	eq(#h.moved, 0, "no shuffle")
end)

test("the move changes every MoveChange", function()
	local h = setUp()
	DanceStint.tick(h.floor, h.npc, h.stint, CFG.MoveChange[1] - 1)
	eq(h.plays, 0, "not yet")
	h.npc.spot = 1
	h.stint.nextDrift = 1000
	DanceStint.tick(h.floor, h.npc, h.stint, CFG.MoveChange[1])
	eq(h.plays, 1, "at its gap")
	eq(h.stint.nextMove, 2 * CFG.MoveChange[1], "the next")
end)

test("the event holds a stint past its stop; as it ends the stint runs on part-way through a new one", function()
	local h = setUp()
	h.event = true
	eq(DanceStint.running(h.floor, h.stint, 500), true, "held")
	h.stint.nextDrift, h.stint.nextMove = 1000, 1000
	DanceStint.tick(h.floor, h.npc, h.stint, 500)
	h.event = false
	DanceStint.tick(h.floor, h.npc, h.stint, 501)
	eq(h.stint.stop, 501 + CFG.StartMin, "runs on")
	eq(DanceStint.running(h.floor, h.stint, 502), true, "still going")
end)

test("finish: stopped where it stands, walking speed, its facing let go, no move, sticks gone", function()
	local h = setUp()
	table.clear(h.log)
	DanceStint.finish(h.floor, h.npc)
	eq(h.moved[1], h.npc.root.Position, "stopped")
	eq(h.npc.align.Enabled, false, "the facing let go")
	eq(h.npc.humanoid.AutoRotate, true, "turns as it walks")
	eq(h.npc.humanoid.WalkSpeed, CFG.WalkSpeed, "the speed")
	eq(h.log[1], "setAction", "no move")
	eq(h.log[2], "rest", "the sticks gone")
end)

test("length: a stint's seconds from DanceTime", function()
	local h = setUp()
	eq(DanceStint.length(h.floor), CFG.DanceTime[1], "drawn")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
