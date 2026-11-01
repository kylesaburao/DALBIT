-- The celebrity visits' pass (phase 6b2, docs/detail-notes/6b-design.md decisions 50, 51, 57, 72; Script
-- ServerScriptService.DalbitCeleb.CelebPass, RunContext Legacy by its meta file; named apart from the Celeb module, as
-- one folder's FindFirstChild can't tell two instances named Celeb apart). Every Kit.Celeb.Tick seconds it hands the
-- Celeb runtime the night (Celeb.step): the night's number from ReplicatedStorage.SkySync's count attribute
-- (Kit.Atmosphere.EventNights.CountAttribute, the sky's NightCount rule, README section 15 "Event nights") and how far
-- into it the sky is (ReplicatedStorage.DalbitSky.NightCount's cycle and place over SkySync's CycleStart and HoldAt;
-- nil by day). With no sky running it passes no night, so no visit comes on its own; the STAFF row's still do. The
-- runtime then starts the night's visits when due, runs the meetings and offers the stars' prompts. The house
-- (ServerScriptService.DalbitNpcs' Life) brings the waiting visits in. Each pass it also publishes the acts in
-- (Celeb.visiting) and the visits waiting for a table (Celeb.waitingKeys) for the STAFF panel's VISIT chips:
-- ReplicatedStorage.<Kit.Celeb.State.folder>.<name> (a Configuration, made when missing) carries each comma-joined,
-- as its <visiting> and <waiting> attributes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local CelebRules = require(script.Parent:WaitForChild("CelebRules"))
local Celeb = require(script.Parent:WaitForChild("Celeb"))

local NIGHTS = Kit.Atmosphere.EventNights

-- the sky's night rule (ReplicatedStorage.DalbitSky.NightCount), found on first use; nil where it is absent
local nightCount, looked = nil, false
local function nightRule()
	if not looked then
		local sky = ReplicatedStorage:FindFirstChild("DalbitSky")
		local module = sky and sky:FindFirstChild("NightCount")
		if module then
			looked = true
			local ok, m = pcall(require, module)
			nightCount = if ok then m else nil
		end
	end
	return nightCount
end

-- the night now: { number, fraction }, or nil with no sky (the sky's sync folder, Sky.server.luau's name)
local function night()
	local sync = ReplicatedStorage:FindFirstChild("SkySync")
	local rule = nightRule()
	if not sync or not rule then
		return nil
	end
	local attrs = sync:GetAttributes()
	local number, start, hold = attrs[NIGHTS.CountAttribute], attrs.CycleStart, attrs.HoldAt
	if type(number) ~= "number" or type(start) ~= "number" then
		return nil
	end
	local period, dusk, dawn = rule.cycle(Kit.Atmosphere)
	local at = rule.at(if type(hold) == "number" then hold else nil, start, workspace:GetServerTimeNow(), period)
	return { number = number, fraction = CelebRules.nightFraction(at, period, dusk, dawn) }
end

-- the STAFF chips' state (Kit.Celeb.State)
local STATE = Kit.Celeb.State
local stateFolder = ReplicatedStorage:FindFirstChild(STATE.folder)
if not stateFolder then
	stateFolder = Instance.new("Folder")
	stateFolder.Name = STATE.folder
	stateFolder.Parent = ReplicatedStorage
end
local state = stateFolder:FindFirstChild(STATE.name)
if not state then
	state = Instance.new("Configuration")
	state.Name = STATE.name
	state.Parent = stateFolder
end
-- one attribute of the chips' state, keys comma-joined, set when it changed
local function publishKeys(attribute: string, keys: { string })
	local joined = table.concat(keys, ",")
	if state:GetAttribute(attribute) ~= joined then
		state:SetAttribute(attribute, joined)
	end
end
local function publish()
	publishKeys(STATE.visiting, Celeb.visiting())
	publishKeys(STATE.waiting, Celeb.waitingKeys())
end

local alive = true
script.Destroying:Connect(function()
	alive = false
end)

while alive do
	local ok, err = pcall(function()
		Celeb.step(night())
		publish()
	end)
	if not ok then
		warn("Celeb: " .. tostring(err))
	end
	task.wait(Kit.Celeb.Tick)
end
