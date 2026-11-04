-- Offline dry-run of TestPlace5 build 5 (RUNBOOK.md) on the repo's seoul_mock.
-- Run from tp5build:  python3 gen_dryrun.py && luau dryrun.luau [-a stub]
--   (no arg): the real modules everywhere the mock can run them; "stub": stand-in District and Seoul sections.
-- Each snippet runs as execute_luau runs it: one chunk, `game`/`workspace`/`require`(Instance) and the place's
-- shared _G, in a thread of a small frame scheduler, so the spawned builds, swaps, checks and deletes run in their
-- own threads and progress only while frames pass between calls (task.wait yields one frame).
local MODE = (...) or "real"
local SRC = require("./out/sources")
local Mock = require("./mirror/studio/context/tests/seoul_mock")

local failures = 0
local function check(ok, what)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end
-- a RUNBOOK stop: report and end the run
local function stop(ok, what)
	check(ok, what)
	if not ok then
		print(failures .. " FAILED (stopped at: " .. what .. ")")
		print("DONE")
		error("STOP", 0)
	end
end
local function has(s, part)
	return type(s) == "string" and string.find(s, part, 1, true) ~= nil
end

-- ================================================================ shims over seoul_mock (harness-side only)
local Inst = getmetatable(Mock.new("Folder"))
local mockEnv = getmetatable(Mock.load("return getfenv(1)", "probe", {})).__index

-- 1. index: method, then property, then a child by that name (Roblox's member lookup)
Inst.__index = function(t, k)
	local m = rawget(Inst, k)
	if m ~= nil then
		return m
	end
	local v = rawget(t, "_p")[k]
	if v ~= nil then
		return v
	end
	if type(k) == "string" then
		for _, c in rawget(t, "_c") do
			if rawget(c, "_p").Name == k then
				return c
			end
		end
	end
	return nil
end

-- 2. IsA with Roblox's class hierarchy for the classes the counts and checks read
local SUPER = {
	BasePart = { Part = true, WedgePart = true, Seat = true, MeshPart = true, TrussPart = true, CornerWedgePart = true,
		VehicleSeat = true, UnionOperation = true, SpawnLocation = true, Terrain = true, PartOperation = true },
	Light = { PointLight = true, SpotLight = true, SurfaceLight = true },
	BaseScript = { Script = true, LocalScript = true },
	LuaSourceContainer = { Script = true, LocalScript = true, ModuleScript = true },
	GuiObject = { Frame = true, TextLabel = true, ImageLabel = true, TextButton = true, ImageButton = true },
	LayerCollector = { SurfaceGui = true, BillboardGui = true, ScreenGui = true },
}
function Inst:IsA(class)
	local cn = rawget(self, "_p").ClassName
	if cn == class or class == "Instance" then
		return true
	end
	local set = SUPER[class]
	return set ~= nil and set[cn] == true
end

-- 3. GetFullName without the DataModel (Roblox: "Workspace.X", "ServerStorage.X")
function Inst:GetFullName()
	local p = rawget(self, "_p")
	local parent = p.Parent
	if parent == nil or rawget(parent, "_p").ClassName == "DataModel" then
		return tostring(p.Name)
	end
	return parent:GetFullName() .. "." .. tostring(p.Name)
end

-- 4. Clone (deep: properties but Parent, attributes, tags, children; a ModuleScript keeps its Source and gets a
--    fresh require cache, being a new instance), Destroy (Parent nil, locked, children destroyed), GetAttributes
function Inst:Clone()
	if rawget(self, "_p").Archivable == false then
		return nil
	end
	local o = Mock.new(rawget(self, "_p").ClassName)
	for k, v in rawget(self, "_p") do
		if k ~= "Parent" then
			rawget(o, "_p")[k] = v
		end
	end
	for k, v in rawget(self, "_a") do
		rawget(o, "_a")[k] = v
	end
	for k, v in rawget(self, "_t") do
		rawget(o, "_t")[k] = v
	end
	for _, c in rawget(self, "_c") do
		local cc = c:Clone()
		if cc then
			cc.Parent = o
		end
	end
	return o
end
local destroyed = setmetatable({}, { __mode = "k" })
local origNewindex = Inst.__newindex
Inst.__newindex = function(t, k, v)
	if k == "Parent" and destroyed[t] then
		error("The Parent property of " .. tostring(rawget(t, "_p").Name) .. " is locked (destroyed)", 2)
	end
	return origNewindex(t, k, v)
end
function Inst:Destroy()
	for _, c in self:GetChildren() do
		c:Destroy()
	end
	if not destroyed[self] then
		origNewindex(self, "Parent", nil)
		destroyed[self] = true
	end
end
function Inst:GetAttributes()
	return table.clone(rawget(self, "_a"))
end
function Inst:ClearAllChildren()
	for _, c in self:GetChildren() do
		c:Destroy()
	end
end
function Inst:FindFirstChildOfClass(class)
	for _, c in rawget(self, "_c") do
		if rawget(c, "_p").ClassName == class then
			return c
		end
	end
	return nil
end
function Inst:FindFirstChildWhichIsA(class)
	for _, c in rawget(self, "_c") do
		if c:IsA(class) then
			return c
		end
	end
	return nil
end
function Inst:WaitForChild(name)
	return assert(self:FindFirstChild(name), "WaitForChild would wait forever: " .. tostring(name))
end
-- 4b. GetPivot/PivotTo: a part's CFrame; a model's PrimaryPart's, else its WorldPivot (identity by default); PivotTo
--     moves every BasePart under it by the same transform
function Inst:GetPivot()
	local p = rawget(self, "_p")
	if self:IsA("BasePart") then
		return p.CFrame or mockEnv.CFrame.new()
	end
	if p.PrimaryPart ~= nil then
		return p.PrimaryPart.CFrame or mockEnv.CFrame.new()
	end
	return p.WorldPivot or mockEnv.CFrame.new()
end
function Inst:PivotTo(target)
	local delta = target * self:GetPivot():Inverse()
	if self:IsA("BasePart") then
		self.CFrame = target
		return
	end
	for _, d in self:GetDescendants() do
		if d:IsA("BasePart") and rawget(d, "_p").CFrame ~= nil then
			d.CFrame = delta * d.CFrame
		end
	end
	if rawget(self, "_p").PrimaryPart == nil then
		rawget(self, "_p").WorldPivot = target
	end
end
-- 5. GetService creates a missing service, as Roblox's does
function Inst:GetService(name)
	local s = self:FindFirstChild(name)
	if s == nil then
		s = Mock.new(name)
		s.Parent = self
	end
	return s
end

-- 6. the frame scheduler: task.spawn resumes at once until the thread's first yield; task.wait() in a scheduled
--    thread yields until the next frame (on the main thread it returns at once)
local queue = {}
local threads = {} -- every thread spawned, for the thread-error report
local threadErrors = {}
local frame = 0
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		table.insert(threadErrors, debug.traceback(co, tostring(err)))
		print("THREAD ERROR " .. tostring(err))
	end
end
local Task = {}
function Task.spawn(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	threads[co] = true
	resume(co, ...)
	return co
end
function Task.defer(f, ...)
	local co = coroutine.create(f)
	local args = table.pack(...)
	table.insert(queue, function()
		resume(co, table.unpack(args, 1, args.n))
	end)
	return co
end
function Task.wait(_)
	Mock.waits += 1
	local co = coroutine.running()
	if threads[co] and coroutine.isyieldable() then
		table.insert(queue, function()
			resume(co, 1 / 60)
		end)
		return coroutine.yield()
	end
	return 0
end
Task.delay = function(_, f, ...)
	return Task.defer(f, ...)
end
local function step(n)
	for _ = 1, n do
		frame += 1
		local now = queue
		queue = {}
		for _, f in now do
			f()
		end
	end
end
local function busy()
	return #queue > 0
end

-- 7. Roblox's Random (an LCG; only ranges matter here), as seoul_site.luau's stand-in
local LCG_A, LCG_C, LCG_M = 1103515245, 12345, 2 ^ 31
local Random = {}
function Random.new(seed)
	local state = math.floor(math.abs(seed or os.clock() * 1e6)) % LCG_M
	local function draw()
		state = (LCG_A * state + LCG_C) % LCG_M
		return state / LCG_M
	end
	local rng = {}
	function rng.NextNumber(_self, lo, hi)
		local a, b = lo or 0, hi or 1
		return a + (b - a) * draw()
	end
	function rng.NextInteger(_self, lo, hi)
		return lo + math.floor(draw() * (hi - lo + 1))
	end
	function rng.Clone(_self)
		return Random.new(state)
	end
	return rng
end

-- 9. Vector3 methods the mock lacks (Cross, Dot, Lerp, Abs, Min, Max), on its metatable
local V3mt = getmetatable(mockEnv.Vector3.new(0, 0, 0))
local V3index = V3mt.__index
local V3new = mockEnv.Vector3.new
local V3methods = {
	Cross = function(a, b)
		return V3new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
	end,
	Dot = function(a, b)
		return a.X * b.X + a.Y * b.Y + a.Z * b.Z
	end,
	Lerp = function(a, b, t)
		return V3new(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t)
	end,
	Abs = function(a)
		return V3new(math.abs(a.X), math.abs(a.Y), math.abs(a.Z))
	end,
	Min = function(a, b)
		return V3new(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
	end,
	Max = function(a, b)
		return V3new(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
	end,
}
V3mt.__index = function(v, k)
	local m = V3methods[k]
	if m ~= nil then
		return m
	end
	return V3index(v, k)
end
V3mt.__unm = function(a)
	return V3new(-a.X, -a.Y, -a.Z)
end

-- the place's _G (shared by every module and every execute_luau call)
local PlaceG = {}
-- 10. other Roblox datatypes the constructors build with that the mock lacks (values kept as given)
local UDim2 = {
	new = function(xs, xo, ys, yo)
		return { xs, xo, ys, yo }
	end,
	fromScale = function(x, y)
		return { x, 0, y, 0 }
	end,
	fromOffset = function(x, y)
		return { 0, x, 0, y }
	end,
}
local UDim = {
	new = function(s, o)
		return { Scale = s, Offset = o }
	end,
}
local env = setmetatable({ _G = PlaceG, task = Task, Random = Random, UDim2 = UDim2, UDim = UDim },
	{ __index = mockEnv })

-- 8. require: a ModuleScript instance, or a string ("./X", "../X", "@self/X") relative to the requiring script;
--    one value per instance (cached), each module run with script = its own instance
local cache = setmetatable({}, { __mode = "k" })
local requireFrom
local function loadModule(m)
	local hit = cache[m]
	if hit ~= nil then
		return hit.value
	end
	assert(m.ClassName == "ModuleScript", "require: " .. m:GetFullName() .. " is a " .. m.ClassName)
	local src = rawget(m, "_p").Source
	assert(type(src) == "string", "require: " .. m:GetFullName() .. " has no Source")
	local f, err = loadstring(src, "=" .. m:GetFullName())
	assert(f, err)
	setfenv(f, setmetatable({ script = m, require = requireFrom(m) }, { __index = env }))
	local v = f()
	cache[m] = { value = v }
	return v
end
function requireFrom(scriptInst)
	return function(x)
		if type(x) ~= "string" then
			assert(x ~= nil, "require(nil) from " .. (scriptInst and scriptInst:GetFullName() or "the command bar"))
			return loadModule(x)
		end
		assert(scriptInst ~= nil, "a string require from the command bar: " .. x)
		local segs = string.split(x, "/")
		local at
		local i = 1
		if segs[1] == "@self" then
			at, i = scriptInst, 2
		elseif segs[1] == "." then
			at, i = scriptInst.Parent, 2
		else
			at = scriptInst.Parent
			while segs[i] == ".." do
				at = at and at.Parent
				i += 1
			end
		end
		for j = i, #segs do
			at = at and at:FindFirstChild(segs[j])
		end
		assert(at ~= nil, scriptInst:GetFullName() .. ": require('" .. x .. "') finds nothing")
		return loadModule(at)
	end
end

-- ================================================================ the place (TestPlace5 as build 4 left it)
local game, workspace, ServerStorage = Mock.game, Mock.workspace, Mock.ServerStorage
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local services = { ServerStorage = ServerStorage, ReplicatedStorage = ReplicatedStorage }
for _, tree in SRC.trees do
	local nodes = {}
	for _, item in tree.items do
		local inst = Mock.new(item.class)
		if #item.path == 0 then
			inst.Name = tree.root
		else
			inst.Name = item.path[#item.path]
		end
		if item.src ~= nil then
			inst.Source = item.src
		end
		local key = table.concat(item.path, "/")
		nodes[key] = inst
		local parentKey = table.concat(item.path, "/", 1, math.max(#item.path - 1, 0))
		if #item.path == 0 then
			inst.Parent = services[tree.service]
		else
			inst.Parent = assert(nodes[parentKey], "no parent for " .. key)
		end
	end
end

-- stand-ins for the constructors the mock can't run (MODE "stub"): small builds with the same shape
local STUB_DISTRICT = [[
local Kit = require(require(script.Parent.BuildRoot).Kit)
local District = {}
function District.build(folder)
	for c = 1, 3 do
		local m = Instance.new("Model")
		m.Name = "Chunk" .. c
		for i = 1, 400 do
			local p = Instance.new("Part")
			p.Name = "P" .. i
			p.Anchored = true
			if i % 4 == 0 then
				p:SetAttribute(Kit.STRUCTURAL, true)
				p.Locked = true
			end
			p.Parent = m
		end
		m.Parent = folder
		task.wait()
	end
end
return District
]]
local function stubSection(name)
	return [[
local SeoulNames = require("./SeoulNames")
local Kit = require(script.Parent.Parent.DalbitBuild.Kit)
local M = {}
function M.build(section, plan, kit)
	for c = 1, 2 do
		local m = Instance.new("Model")
		m.Name = section.Name .. SeoulNames.ChunkSeparator .. c
		for i = 1, 300 do
			local p = Instance.new("Part")
			p.Anchored = true
			if i % 3 == 0 then
				p:SetAttribute(Kit.STRUCTURAL, true)
				p.Locked = true
			end
			p.Parent = m
		end
		m.Parent = section
		task.wait()
	end
	if section.Name == SeoulNames.Models.Towers then
		for _, floors in plan.Towers.Lifts do
			for _, row in floors do
				local segs = string.split(row.path, ".")
				local at = section
				for j = 4, #segs do -- Workspace.DalbitSeoul.Towers.<...>
					local nxt = at:FindFirstChild(segs[j])
					if nxt == nil then
						nxt = Instance.new("Model")
						nxt.Name = segs[j]
						nxt.Parent = at
					end
					at = nxt
				end
			end
		end
	end
end
return M
]]
end
local ctx = ServerStorage.DalbitContext
if MODE == "stub" then
	ctx.District.Source = STUB_DISTRICT
	for _, name in { "SeoulSite", "SeoulStadium", "SeoulProduction", "SeoulTowers" } do
		ctx[name].Source = stubSection(name)
	end
end

-- the live roots build 4 left (to be backed up by the swaps), and the rest of Workspace
local LiveKit = loadModule(ServerStorage.DalbitBuild.Kit)
local LiveSeoulNames = loadModule(ctx.SeoulNames)
local L = LiveKit.Lifts
local DISTRICT = string.split(L.Floors[L.STREET].lobby, ".")[1]
-- each a root of `sections` Models of `chunks` chunk Models of 1,000 parts (over the swaps' chunk, so they move
-- child by child and 07 deletes them across frames)
local OLD_CHUNK = 1000
local function oldRoot(class, name, sections, chunks)
	local r = Mock.new(class)
	r.Name = name
	for s = 1, sections do
		local sec = Mock.new("Model")
		sec.Name = "OldSection" .. s
		for c = 1, chunks do
			local m = Mock.new("Model")
			m.Name = "OldChunk" .. c
			for i = 1, OLD_CHUNK do
				local p = Mock.new("Part")
				p.Name = "Old" .. i
				p.Anchored = true
				p:SetAttribute(LiveKit.STRUCTURAL, true)
				p.Locked = true
				p.Parent = m
			end
			m.Parent = sec
		end
		sec.Parent = r
	end
	r.Parent = workspace
	return r
end
local OLD_DISTRICT = oldRoot("Folder", DISTRICT, 4, 5)
local OLD_SEOUL = oldRoot("Model", LiveSeoulNames.Root, 3, 4)
local terrain = Mock.new("Terrain")
terrain.Name = "Terrain"
terrain.Anchored = true
terrain.Parent = workspace
local house = Mock.new("Model")
house.Name = "Dalbit"
house.Parent = workspace
for i = 1, 50 do
	local p = Mock.new("Part")
	p.Name = "House" .. i
	p.Anchored = true
	p.Parent = house
end
workspace.FallenPartsDestroyHeight = -500

-- ================================================================ running the snippets
-- frames that pass between two execute_luau calls (stub mode: one, so its short jobs are still running when polled)
local FRAMES_BETWEEN = if MODE == "stub" then 1 else 30
local MAX_FRAMES = 2000000 -- a snippet that hasn't returned by then counts as hung

local function runSnippet(name, text)
	text = text or SRC.snippets[name]
	local f, err = loadstring(text, "=" .. name)
	if not f then
		return false, "compile: " .. tostring(err)
	end
	setfenv(f, setmetatable({ script = nil, require = requireFrom(nil) }, { __index = env }))
	local result, done = nil, false
	local co = coroutine.create(function()
		local ok, res = xpcall(f, debug.traceback)
		result = { ok = ok, res = res }
		done = true
	end)
	threads[co] = true
	resume(co)
	local frames = 0
	while not done and frames < MAX_FRAMES do
		step(1)
		frames += 1
	end
	step(FRAMES_BETWEEN)
	if not done then
		return false, "hung (" .. frames .. " frames)"
	end
	return result.ok, result.res
end

local function warnings()
	if #Mock.warnings > 0 then
		print("  warnings:")
		for _, w in Mock.warnings do
			print("    " .. w)
		end
	end
	Mock.clearWarnings()
end

local log = {}
local function call(label, name, text)
	local t0 = os.clock()
	local ok, res = runSnippet(name, text)
	print(string.format("---- %s (%s) %s in %.2f s, frame %d", label, name, ok and "ok" or "ERROR", os.clock() - t0, frame))
	print(tostring(res))
	warnings()
	table.insert(log, { label = label, ok = ok, res = res })
	return ok, res
end

-- 04 until attr reads done or failed; returns the last 04 text and the polls it took
local function poll(attrOrFn, label)
	local last
	for i = 1, 20000 do
		local ok, res = runSnippet("04_status")
		last = res
		if not ok then
			print("---- 04 ERROR while polling " .. label .. "\n" .. tostring(res))
			return res, i, false
		end
		local state = if type(attrOrFn) == "function" then attrOrFn(res) else ServerStorage.TP5Build5:GetAttribute(attrOrFn)
		if state == "done" or state == "failed" then
			print(string.format("---- 04 x%d (%s) -> %s, frame %d", i, label, state, frame))
			print(res)
			if state == "failed" then
				for kind, j in PlaceG.Build5oJobs or {} do
					print("  job " .. kind .. ": " .. tostring(j.state) .. " " .. tostring(j.result))
				end
				local m = ServerStorage:FindFirstChild("TP5Build5")
				for k, v in (m and m:GetAttributes() or {}) do
					if string.sub(k, -6) == "_Error" then
						print("  " .. k .. " = " .. tostring(v))
					end
				end
			end
			warnings()
			return res, i, state == "done"
		end
		if i == 1 or i % 25 == 0 then
			print(string.format("  04 poll %d (%s): %s", i, label, (string.gsub(res, "\n", " | "))))
		end
	end
	return last, -1, false
end
-- a build's state as 04's own text reads it (04 walks a running build with yields, so the job can finish during
-- that 04, which still prints running: the next 04 prints done)
local function jobState(kind)
	return function(text)
		if has(text, "Build_" .. kind .. " = " .. kind .. ": done in ") then
			return "done"
		elseif has(text, "Build_" .. kind .. " = " .. kind .. ": failed in ") then
			return "failed"
		end
		return "running"
	end
end

print("MODE " .. MODE .. "   district root " .. DISTRICT .. "   seoul root " .. LiveSeoulNames.Root)

-- step 1
local ok, out = call("1", "01_fresh_tree")
stop(ok, "01 runs")
check(has(out, "kit: fresh clone "), "01: kit reads fresh clone")
check(not has(out, "VenueNames ABSENT"), "01: VenueNames present")
check(has(out, "x1   Workspace." .. LiveSeoulNames.Root .. " x1"), "01: one of each live root")
check(has(out, "backups left: none"), "01: no backup left")
for _, l in string.split(out or "", "\n") do
	if has(l, "ABSENT, plan non-empty") then
		check(false, "01: a module ABSENT while its plan is non-empty: " .. l)
	end
end
check(ServerStorage:FindFirstChild("TP5Build5") ~= nil and PlaceG.TP5 ~= nil, "01: the marker and _G.TP5 exist")

-- optional baseline
ok, out = call("opt", "06_checks")
check(ok and has(out, "Checks: started"), "06 baseline starts")
local res, n, fine = poll("Checks_State", "baseline checks")
check(fine, "06 baseline reads done")

-- steps 2-3
ok, out = call("2", "02_spawn_district")
stop(ok and has(out, "district: running "), "02 starts the district job: " .. tostring(out))
res, n, fine = poll(jobState("district"), "district build")
stop(fine and has(res, "Build_district = district: done in "), "04 reads the district done")
-- 02 again while done is allowed, while running is refused: check the refusal by a second spawn mid-run later

-- steps 4-5
ok, out = call("4", "05_swap")
stop(ok and has(out, "Swap_district: started"), "05 district starts")
res, n, fine = poll("Swap_district_State", "district swap")
stop(fine, "the district swap reads done")
local marker = ServerStorage:FindFirstChild("TP5Build5")
local dres = marker and marker:GetAttribute("Swap_district_Result")
check(has(dres, "backup ServerStorage." .. DISTRICT .. "_Pre5o"), "Swap_district_Result names the backup: " .. tostring(dres))
check(has(dres, "Workspace." .. DISTRICT .. " parts "), "Swap_district_Result has the new root's counts")
check(OLD_DISTRICT.Parent == ServerStorage and OLD_DISTRICT.Name == DISTRICT .. "_Pre5o", "the old district is ServerStorage." .. DISTRICT .. "_Pre5o")
check(PlaceG.TP5.backups.district == OLD_DISTRICT, "_G.TP5.backups.district is the old district")

-- steps 6-7
ok, out = call("6", "03_spawn_seoul")
stop(ok and has(out, "seoul: running "), "03 starts the seoul job: " .. tostring(out))
-- a second 03 while it runs must be refused (only meaningful if the job yields)
if (PlaceG.Build5oJobs.seoul or {}).state == "running" then
	local ok2, out2 = runSnippet("03_spawn_seoul")
	check(not ok2 and has(out2, "already building"), "03 refuses a second spawn while seoul builds")
	local ok3, out3 = runSnippet("05_swap", (string.gsub(SRC.snippets["05_swap"], 'local KIND = "district"', 'local KIND = "seoul"', 1)))
	check(not ok3 and has(out3, "is not built"), "05 seoul refuses while the build runs")
end
res, n, fine = poll(jobState("seoul"), "seoul build")
stop(fine and has(res, "Build_seoul = seoul: done in "), "04 reads seoul done")

-- steps 8-9
local swapSeoul = string.gsub(SRC.snippets["05_swap"], 'local KIND = "district"', 'local KIND = "seoul"', 1)
ok, out = call("8", "05_swap", swapSeoul)
stop(ok and has(out, "Swap_seoul: started"), "05 seoul starts")
res, n, fine = poll("Swap_seoul_State", "seoul swap")
stop(fine, "the seoul swap reads done")
local sres = marker and marker:GetAttribute("Swap_seoul_Result")
local SB = LiveSeoulNames.Root .. LiveSeoulNames.BackupSuffix
check(has(sres, "backup ServerStorage." .. SB), "Swap_seoul_Result names the backup: " .. tostring(sres))
check(OLD_SEOUL.Parent == ServerStorage and OLD_SEOUL.Name == SB, "the old DalbitSeoul is ServerStorage." .. SB)
check(PlaceG.TP5.backups.seoul == OLD_SEOUL, "_G.TP5.backups.seoul is the old DalbitSeoul")

-- stub mode: the refusals the fixes add, before 06 runs again (Checks_State still reads the baseline's done)
if MODE == "stub" then
	local okA, outA = call("neg", "07_delete_backups")
	check(not okA and has(outA, "doesn't list"), "07 refuses while 06's last result is the baseline")
	local okB, outB = call("neg", "05_swap")
	check(okB and has(outB, "Swap_district: started"), "a second 05 district starts its thread")
	poll("Swap_district_State", "second district swap")
	check(marker:GetAttribute("Swap_district_State") == "failed", "a second district swap fails: "
		.. tostring(marker:GetAttribute("Swap_district_Error")))
	check(PlaceG.TP5.backups.district == OLD_DISTRICT, "the failed swap leaves the recorded district backup")
	check(workspace:FindFirstChild(DISTRICT) ~= nil and OLD_DISTRICT.Parent == ServerStorage, "the failed swap moved nothing")
	local okC, outC = call("neg", "01_fresh_tree")
	check(not okC and has(outC, "would drop the backups"), "01 refuses while backups are recorded")
end

-- step 10
ok, out = call("10", "05b_settings")
check(ok and has(out, "FallenPartsDestroyHeight ") and not has(out, "not written"), "05b writes FallenPartsDestroyHeight")

-- step 11
ok, out = call("11", "06_checks")
check(ok and has(out, "Checks: started"), "06 starts")
res, n, fine = poll("Checks_State", "checks")
stop(fine, "06 reads done")
local cres = marker:GetAttribute("Checks_Result") or ""
print("Checks_Result:\n" .. cres)
check(has(cres, "Workspace." .. DISTRICT .. ": parts ") and has(cres, "Workspace." .. LiveSeoulNames.Root .. ": parts "), "06 tallies both roots")
check(has(cres, "LiftLobby paths (SeoulPlan.Towers.Lifts): 6"), "06 reads 6 LiftLobby paths")
check(not has(cres, "MISSING"), "06: no LiftLobby MISSING")
check(has(cres, "Workspace: BaseParts "), "06 prints Workspace's totals")
check(has(cres, "backups held: ") and has(cres, "ServerStorage." .. DISTRICT .. "_Pre5o") and has(cres, "ServerStorage." .. SB), "06 lists both backups")
local verdicts = 0
for _, l in string.split(cres, "\n") do
	if string.sub(l, 1, 10) == "Workspace." and (has(l, " PASS") or has(l, " FAIL")) then
		verdicts += 1
		check(has(l, " PASS"), "root verdict: " .. l)
	end
end
check(verdicts == 2, "two root verdicts")

-- step 12: what 07 may delete, and that it deletes nothing else
local before = {}
local function all(root, into)
	into[root] = true
	for _, d in root:GetDescendants() do
		into[d] = true
	end
end
all(game, before)
local expected = {}
all(OLD_DISTRICT, expected)
all(OLD_SEOUL, expected)
ok, out = call("12", "07_delete_backups")
stop(ok and has(out, "Delete: started"), "07 starts")
res, n, fine = poll("Delete_State", "delete")
check(fine, "07 reads done: " .. tostring(marker:GetAttribute("Delete_Result")))
local after = {}
all(game, after)
local wrong, gone = 0, 0
for inst in before do
	if after[inst] == nil then
		gone += 1
		if not expected[inst] then
			wrong += 1
			print("  deleted but not a backup: " .. inst:GetFullName())
		end
	end
end
local expectedN = 0
for _ in expected do
	expectedN += 1
end
check(wrong == 0 and gone == expectedN, string.format("07 deleted exactly the two backups (%d of %d instances)", gone, expectedN))
check(next(PlaceG.TP5.backups) == nil, "07 empties _G.TP5.backups")

-- step 13
ok, out = call("13", "08_cleanup")
check(ok, "08 runs")
check(ServerStorage:FindFirstChild("TP5Build5") == nil, "08 destroys the marker")
for _, k in { "TP5", "B5", "B5tree", "Build5oJobs" } do
	check(PlaceG[k] == nil, "08 clears _G." .. k)
end
check(workspace:FindFirstChild(DISTRICT) ~= nil and workspace:FindFirstChild(LiveSeoulNames.Root) ~= nil, "the new roots stay live")
local ssNames = {}
for _, c in ServerStorage:GetChildren() do
	table.insert(ssNames, c.Name)
end
print("ServerStorage after: " .. table.concat(ssNames, ", "))
check(#threadErrors == 0, "no thread errors (" .. #threadErrors .. ")")
for _, e in threadErrors do
	print(e)
end
check(not busy(), "no thread still queued at the end")

print(if failures == 0 then "ALL PASS" else failures .. " FAILED")
print("DONE")
