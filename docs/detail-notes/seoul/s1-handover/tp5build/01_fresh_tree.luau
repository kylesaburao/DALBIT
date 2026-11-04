-- 01 TestPlace5 build 5: the fresh tree, the marker, the job runner, the preflight. Edit mode, one call.
-- The fresh tree is the 5o runbook's §1.7 block (Build5o's header): clones of ServerStorage.DalbitBuild and
-- ServerStorage.DalbitContext in one unparented Folder, held in _G (require caches per instance for the Edit session).
-- It replaces _G.B5tree, _G.B5 and _G.TP5 (the build folders and the recorded backups), so it refuses while 05 has
-- recorded a backup that 07 hasn't deleted: don't re-run it mid-run (RUNBOOK).
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the one marker this run writes its progress to (helper tooling; every later file finds it through _G.TP5)
local MARKER = "TP5Build5"
-- a job's states on the marker (the later files read them from _G.TP5.State)
local State = table.freeze({ running = "running", done = "done", failed = "failed" })
-- the steps run through run(): Swap .. <kind>, Checks, Delete (the marker's attributes are <step>_<field>)
local Step = table.freeze({ Swap = "Swap_", Checks = "Checks", Delete = "Delete" })

assert(_G.TP5 == nil or next(_G.TP5.backups) == nil, "01 would drop the backups 05 recorded: finish with 07 and 08")

local tmp = Instance.new("Folder")
ServerStorage.DalbitBuild:Clone().Parent = tmp
ServerStorage.DalbitContext:Clone().Parent = tmp
_G.B5tree = tmp
_G.B5 = require(tmp.DalbitContext.Build5o)

local Kit = require(tmp.DalbitBuild.Kit)
local SeoulNames = require(tmp.DalbitContext.SeoulNames)
local SeoulPlan = require(tmp.DalbitContext.SeoulPlan)

-- the district's live root: the first segment of the street lobby's path (as Build5o's rootNames reads it)
local L = Kit.Lifts
local districtName = string.split(L.Floors[L.STREET].lobby, ".")[1]

local marker = ServerStorage:FindFirstChild(MARKER)
if marker == nil then
	marker = Instance.new("Folder")
	marker.Name = MARKER
	marker.Parent = ServerStorage
end

-- run(step, fn): fn(progress) in its own thread under xpcall; the marker gets <step>_State, _Progress, _Result,
-- _Error, _Seconds. Refuses a step that is still running.
local function run(step, fn)
	local function set(k, v)
		marker:SetAttribute(step .. "_" .. k, v)
	end
	assert(marker:GetAttribute(step .. "_State") ~= State.running, step .. " is still running")
	set("State", State.running)
	set("Progress", nil)
	set("Result", nil)
	set("Error", nil)
	set("Seconds", nil)
	local t0 = os.clock()
	task.spawn(function()
		local ok, res = xpcall(fn, debug.traceback, function(p)
			set("Progress", tostring(p))
		end)
		set("Seconds", math.floor(os.clock() - t0))
		if ok then
			set("Result", tostring(res))
			set("State", State.done)
		else
			set("Error", tostring(res))
			set("State", State.failed)
		end
	end)
	return step .. ": started"
end

_G.TP5 = {
	marker = marker,
	State = State,
	Step = Step,
	run = run,
	districtName = districtName,
	folders = {}, -- the unparented build folders by Build5o kind (02, 03)
	backups = {}, -- the live roots each swap moves to ServerStorage, by kind (05)
	chunk = SeoulPlan.Root.chunk, -- descendants walked or destroyed per frame
}

-- ---------------------------------------------------------------- preflight (read only)
local out = {}
local function line(s)
	table.insert(out, s)
end
line("kit: " .. _G.B5.kit() .. "   (must read 'fresh clone ...')")
line("SeoulPlan.Root.version " .. tostring(SeoulPlan.Root.version) .. "   chunk " .. tostring(SeoulPlan.Root.chunk))
for key, name in SeoulNames.Modules do
	local m = tmp.DalbitContext:FindFirstChild(name)
	local planned = next(SeoulPlan[key]) ~= nil
	line(string.format("section %s: module %s %s, plan %s", key, name, m and m.ClassName or "ABSENT",
		planned and "non-empty" or "empty"))
end
local club = ReplicatedStorage:FindFirstChild("DalbitClub")
line("ReplicatedStorage.DalbitClub.VenueNames " .. ((club and club:FindFirstChild("VenueNames")) and "present" or "ABSENT"))
local seoulRoots, districtRoots = 0, 0
for _, c in workspace:GetChildren() do
	if c.Name == SeoulNames.Root then
		seoulRoots += 1
	elseif c.Name == districtName then
		districtRoots += 1
	end
end
line(string.format("Workspace.%s x%d   Workspace.%s x%d", districtName, districtRoots, SeoulNames.Root, seoulRoots))
-- any ServerStorage child named after a live root (a backup left over) makes the swap refuse
local left = {}
for _, c in ServerStorage:GetChildren() do
	if c ~= marker and c.Name ~= districtName and c.Name ~= SeoulNames.Root
		and (string.sub(c.Name, 1, #districtName) == districtName
			or string.sub(c.Name, 1, #SeoulNames.Root) == SeoulNames.Root) then
		table.insert(left, c.Name)
	end
end
line("ServerStorage backups left: " .. (#left == 0 and "none" or table.concat(left, ", ")))
line("FallenPartsDestroyHeight " .. tostring(workspace.FallenPartsDestroyHeight))
line("marker ServerStorage." .. MARKER)
return table.concat(out, "\n")
