-- The dusk-to-night cycle's clock (phase 5d; docs/detail-notes/5d/time-of-day.md section 7), on the server: it
-- publishes Kit.Atmosphere on ReplicatedStorage.SkySync (a Configuration) and keeps the one clock every client's
-- SkyCycle runs from. It never touches Lighting, so the saved place keeps today's look, Kit.Atmosphere.Keys.Golden.
--
-- Published: SkySync carries Kit.Atmosphere.Client as attributes (same names and values), and Keys, Segments and
-- Skip as child Configurations of the same names: a nested table is a nested Configuration (a list's entries named
-- by their index) and each value an attribute of its own name. It also carries the floor heights from Plan in world
-- space, LowerTop (Plan.Z_LOWER_CEIL) and MainEye (Plan.Z_MAIN + Plan.AVATAR_H, a standing avatar's top, as Plan
-- has no eye height), between which SkyCycle blends the lower floor's exposure into the main floor's. Every value is
-- set before SkySync is parented, and every key is checked to carry Golden's groups and properties.
--
-- The clock: CycleStart is workspace:GetServerTimeNow() at start, so a client's place in the cycle is the server
-- time since CycleStart, modulo the period (the Segments' seconds, then the Skip's inS + holdS + outS): the same for
-- every player and a late joiner, with nothing sent per frame.
--
-- Cues: the Cue attribute is the staff override. The server turns each new value into the clock attributes
-- (CycleStart, HoldAt), which are all SkyCycle reads:
--   Cycle (the default): run on the shared clock from CycleStart; from a hold, back to where the cycle is now.
--   Hold: freeze where it is (HoldAt). In the skip it holds on the nearer clear side instead: the skip's start
--     (NightEnd) before the switch, Golden after it.
--   Golden, Sunset, Blue, Night (each segment's `from` key): go to that key and hold.
--   Resume: rewrite CycleStart so the cycle carries on from where it is held; while it runs, nothing changes.
-- Each applied cue sets CueFrom (where the cycle stood just before it) and CueAt (the server time), and each client
-- eases from the look it showed to the new one over Kit.Atmosphere.Client.Ease seconds. An unknown value is put back.
-- Staff: who may cue is undecided (time-of-day.md Q7). The staff command, when it is written, checks the sender and
-- calls setCue (below); setting the attribute in Studio's server view does the same for tests.
-- Destroying this script removes SkySync.
-- Script at ServerScriptService.DalbitSky.Sky. Mirror of studio/sky/DalbitSky.server.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local Plan = require(DalbitBuild:WaitForChild("Plan"))

local A = Kit.Atmosphere
local skip = A.Skip

-- ---------------------------------------------------------------- the keys and the period
-- every key carries Golden's groups and properties and no others, so a client can interpolate any two
local golden = A.Keys[A.Segments[1].from]
local function sameShape(a, b, name)
	for group, props in a do
		if type(props) == "table" then
			for prop in props do
				assert(type(b[group]) == "table" and b[group][prop] ~= nil,
					"Kit.Atmosphere.Keys." .. name .. ": " .. group .. "." .. prop .. " differs from Golden's")
			end
		end
	end
end
for name, key in A.Keys do
	sameShape(golden, key, name)
	sameShape(key, golden, name)
end

-- each segment's start, seconds into the cycle, by its `from` key; cycleS: the segments' whole length
local keyAt, cycleS = {}, 0
for _, seg in A.Segments do
	assert(A.Keys[seg.from] and A.Keys[seg.to], "Kit.Atmosphere.Segments: a key is missing")
	keyAt[seg.from] = cycleS
	cycleS += seg.seconds
end
local switchS = cycleS + skip.inS + skip.holdS / 2 -- the switch, at the middle of the cloud's hold
local period = cycleS + skip.inS + skip.holdS + skip.outS

-- ---------------------------------------------------------------- SkySync
local old = ReplicatedStorage:FindFirstChild("SkySync")
if old then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = "SkySync"

-- a table's values as attributes on `c`, and its tables as child Configurations of their names
local function fill(c, tbl)
	for name, value in tbl do
		if type(value) == "table" then
			local child = Instance.new("Configuration")
			child.Name = tostring(name)
			fill(child, value)
			child.Parent = c
		else
			c:SetAttribute(name, value)
		end
	end
end
fill(config, A.Client)
fill(config, { Keys = A.Keys, Segments = A.Segments, Skip = skip })

-- the server's own attributes, each named in Kit.Atmosphere.Attributes
local function put(name, value)
	assert(A.Attributes[name], "SkySync: " .. name .. " isn't in Kit.Atmosphere.Attributes")
	config:SetAttribute(name, value)
end
-- world heights: only the plan z matters, so the plan x and y are the origin's
put("LowerTop", Kit.world(0, 0, Plan.Z_LOWER_CEIL).Y)
put("MainEye", Kit.world(0, 0, Plan.Z_MAIN + Plan.AVATAR_H).Y)

-- ---------------------------------------------------------------- the clock and the cues
local start = workspace:GetServerTimeNow()
local holdAt = nil -- seconds into the cycle while held
local applied = A.Cues.cycle -- the cue in force
put("CycleStart", start)
put("Cue", applied)

-- seconds into the cycle at server time `now`
local function position(now)
	return holdAt or (now - start) % period
end

local function known(cue)
	if keyAt[cue] then
		return true
	end
	for _, c in A.Cues do
		if c == cue then
			return true
		end
	end
	return false
end

-- The staff override's one entry point: the staff command calls it once it has checked the sender is staff (who
-- counts is undecided). The Cue handler below applies the cue.
local function setCue(cue)
	put("Cue", cue)
end

local function apply(cue)
	local now = workspace:GetServerTimeNow()
	local from = position(now)
	if cue == A.Cues.cycle then
		holdAt = nil
	elseif cue == A.Cues.hold then
		if from < cycleS then
			holdAt = from
		elseif from < switchS then
			holdAt = cycleS -- the skip's start: NightEnd, clear
		else
			holdAt = keyAt[A.Segments[1].from] -- the cycle's start: Golden
		end
	elseif cue == A.Cues.resume then
		if holdAt then
			start = now - holdAt
			holdAt = nil
		end
	else
		holdAt = keyAt[cue]
	end
	applied = cue
	put("CycleStart", start)
	put("HoldAt", holdAt)
	put("CueFrom", from)
	put("CueAt", now)
end

config:GetAttributeChangedSignal("Cue"):Connect(function()
	local cue = config:GetAttribute("Cue")
	if cue == applied then
		return
	end
	if not known(cue) then
		warn("DalbitSky: no cue " .. tostring(cue) .. "; keeping " .. applied)
		setCue(applied)
		return
	end
	apply(cue)
end)

config.Parent = ReplicatedStorage

script.Destroying:Connect(function()
	config:Destroy()
end)
