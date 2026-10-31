local build = require("./lib_mocked")
-- Offline check of src/ArrivalLag.lib.luau against a small mock of the Roblox API (run: luau tests/mock_test.luau).
-- Virtual time: os.clock and the scheduler advance together in 1/60 s frames.
local now = 0

-- signals
local function Signal()
	local s = { fns = {} }
	function s:Connect(fn) table.insert(self.fns, fn); return { Disconnect = function() end } end
	function s:Once(fn) return self:Connect(fn) end
	function s:Fire(...) for _, fn in table.clone(self.fns) do fn(...) end end
	return s
end

-- scheduler
local sleepers, ready = {}, {}
local realTaskSpawn = nil
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then print("THREAD ERROR", err) end
end
local Task = {}
function Task.spawn(f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	resume(co, ...)
	return co
end
function Task.defer(f, ...) local co = coroutine.create(f); table.insert(ready, { co, ... }); return co end
function Task.delay(t, f, ...) local co = coroutine.create(f); table.insert(sleepers, { co = co, at = now + t, args = { ... }, fresh = true }); return co end
function Task.wait(t)
	local co = coroutine.running()
	table.insert(sleepers, { co = co, at = now + (t or 1 / 60) })
	coroutine.yield()
	return t or 1 / 60
end
task = Task

-- instances
local methods = {}
local mt = {}
local function new(class, parent)
	local o = { ClassName = class, Name = class, IsMock = true, _kids = {}, _attrs = {}, _sig = {} }
	setmetatable(o, mt)
	if parent then o.Parent = parent end
	return o
end
local function ancestors(o) local p = o._parent; return function() local r = p; if p then p = p._parent end; return r end end
mt.__index = function(o, k)
	if k == "Parent" then return rawget(o, "_parent") end
	if k == "DescendantAdded" or k == "DescendantRemoving" or k == "ChildAdded" then
		o._sig[k] = o._sig[k] or Signal()
		return o._sig[k]
	end
	return methods[k]
end
mt.__newindex = function(o, k, v)
	if k == "Parent" then
		local old = rawget(o, "_parent")
		if old then
			for a in ancestors(o) do if a._sig.DescendantRemoving then a._sig.DescendantRemoving:Fire(o) end end
			if old._sig.DescendantRemoving then old._sig.DescendantRemoving:Fire(o) end
			table.remove(old._kids, table.find(old._kids, o))
		end
		rawset(o, "_parent", v)
		if v then
			table.insert(v._kids, o)
			if v._sig.DescendantAdded then v._sig.DescendantAdded:Fire(o) end
			for a in ancestors(v) do if a._sig.DescendantAdded then a._sig.DescendantAdded:Fire(o) end end
		end
	else
		rawset(o, k, v)
	end
end
function methods.FindFirstChild(o, name, rec)
	for _, c in o._kids do if c.Name == name then return c end end
	if rec then for _, c in o._kids do local r = c:FindFirstChild(name, true); if r then return r end end end
	return nil
end
methods.WaitForChild = function(o, name) return o:FindFirstChild(name) or error("missing " .. name) end
function methods.GetChildren(o) return table.clone(o._kids) end
function methods.GetDescendants(o) local out = {}; local function go(x) for _, c in x._kids do table.insert(out, c); go(c) end end; go(o); return out end
function methods.SetAttribute(o, k, v)
	if o._attrs[k] == v then return end
	o._attrs[k] = v
	if o._sig["Attr_" .. k] then o._sig["Attr_" .. k]:Fire() end
end
function methods.GetAttribute(o, k) return o._attrs[k] end
function methods.GetAttributeChangedSignal(o, k) o._sig["Attr_" .. k] = o._sig["Attr_" .. k] or Signal(); return o._sig["Attr_" .. k] end
function methods.Destroy(o) o.Parent = nil end
function methods.PivotTo(o, cf) o._pivot = cf; local r = o:FindFirstChild("HumanoidRootPart"); if r then r.Position = cf end end
function methods.GetServerTimeNow() return 1000 + now end
Instance = { new = new }
typeof = function(v) if type(v) == "table" and v.IsMock then return "Instance" end return type(v) end
Enum = { RenderPriority = { First = { Value = 0 } } }

local services = {}
local function service(name) local s = new("Service"); s.Name = name; services[name] = s; return s end
local RunService = service("RunService")
RunService.Heartbeat, RunService.RenderStepped = Signal(), Signal()
local bound = {}
function RunService:BindToRenderStep(name, prio, fn) bound[name] = fn end
function RunService:IsClient() return true end
local Players = service("Players")
local RS, SoundService, Lighting = service("ReplicatedStorage"), service("SoundService"), service("Lighting")
workspace = new("Workspace")
workspace.Name = "Workspace"
local lp = new("Player"); Players.LocalPlayer = lp
lp.Parent = Players
local gui = new("PlayerGui", lp); gui.Name = "PlayerGui"
local char = new("Model", workspace); char.Name = "Char"
local root = new("Part", char); root.Name = "HumanoidRootPart"; root.Position = Vector3 and 0 or 0
lp.Character = char
game = { GetService = function(_, name) return services[name] end }
-- Vector3 stand-in: root.Position is a table with Y
root.Position = { Y = 20 }
function char:PivotTo(cf) root.Position = { Y = cf.Y } end
-- lifts
local lifts = new("Folder", RS); lifts.Name = "DalbitLifts"
local cfg = new("Configuration", lifts); cfg.Name = "Config"; cfg:SetAttribute("PlayerAttribute", "LiftCar"); cfg:SetAttribute("RideFar", 9)
local cars = new("Folder", lifts); cars.Name = "Cars"
local car = new("Configuration", cars); car.Name = "Lift1"; car:SetAttribute("Floor", "151"); car:SetAttribute("DoorState", "Open")
local request = new("RemoteEvent", lifts); request.Name = "LiftRequest"
local pending = nil
function request.FireServer(_, c, a, floor) pending = { at = now + 0.1, floor = floor } end
local wl = new("Folder", workspace); wl.Name = "DalbitLifts"
local m = new("Model", wl); m.Name = "Lift1"
local cab = new("Part", m); cab.Name = "Cab"; cab.CFrame = { Y = 120 }
-- a scripted patched script
local sc = new("Script"); sc.Name = "FakeClient"
-- food modules
local food = new("Folder", RS); food.Name = "DalbitFood"
local TD = { recipe = function(name) return { full = function(parent, attrs, entry) local b = os.clock(); while os.clock() - b < 0.03 do end; local mdl = new("Model", parent); new("Part", mdl); new("Part", mdl); return mdl end, simple = function(parent) return new("Part", parent) end } end,
	scan = function() return { a = true }, { "T1", "T2" } end }
local FR = { onSlab = function(parent, slab) return new("Model", parent) end, follow = function() end }
local tdm, frm = new("ModuleScript", food), new("ModuleScript", food)
tdm.Name, frm.Name = "TableDetail", "FoodRecipes"
local mods = { [tdm] = TD, [frm] = FR }
local function mockRequire(x) return mods[x] end

-- load the library
local AL = build(function() return now + os.clock() end, mockRequire)
-- a patched script's env
local tk, I, R = AL.env(sc)
local ctl = AL.start()
-- the script's behaviour
R.Heartbeat:Connect(function() local t = os.clock(); end)
local ownFolder = new("Folder", workspace); ownFolder.Name = "DalbitDetail"
local tbl = new("Folder", ownFolder); tbl.Name = "T1"
tk.spawn(function() while true do
	for _ = 1, 3 do I.new("Part") end
	tk.wait(0.2)
end end)

-- scripted car events: after the request, ride 3 s, land 1 s, open
local timeline = {}
local function step()
	now += 1 / 60
	bound.__ArrivalLagFrame()
	RunService.RenderStepped:Fire(); RunService.Heartbeat:Fire(1 / 60)
	-- scripted
	if pending and now >= pending.at then
		local p = pending; pending = nil
		car:SetAttribute("Riding", true); car:SetAttribute("RideFrom", "151"); car:SetAttribute("DoorState", "Closed")
		timeline = { { now + 3, function() car:SetAttribute("Riding", nil); car:SetAttribute("Floor", p.floor); root.Position = { Y = 0 }; car:SetAttribute("Loading", true)
			-- streamed content and a heavy build in one frame
			for i = 1, 200 do new("Part", ownFolder).Name = "x" end
			TD.recipe("Plate").full(tbl); TD.scan(); FR.onSlab(tbl, {}) end },
			{ now + 4, function() car:SetAttribute("Loading", false); car:SetAttribute("DoorState", "Opening") end },
			{ now + 5, function() car:SetAttribute("DoorState", "Open") end } }
	end
	for i = #timeline, 1, -1 do if now >= timeline[i][1] then local f = timeline[i][2]; table.remove(timeline, i); f() end end
	-- scheduler
	for i = #sleepers, 1, -1 do
		local s = sleepers[i]
		if now >= s.at then table.remove(sleepers, i); if s.fresh then resume(s.co, table.unpack(s.args)) else resume(s.co) end end
	end
	local r = ready; ready = {}
	for _, e in r do resume(e[1], table.unpack(e, 2)) end
end

-- the server names the rider (the Scan) shortly after the teleport
local boarded = false
local origPivot = char.PivotTo
ctl:SetAttribute("Floors", "150,151"); ctl:SetAttribute("Car", "Lift1"); ctl:SetAttribute("Cmd", "run")
-- the Client script loop
local rc = coroutine.create(function()
	while true do
		local cmd = ctl:GetAttribute("Cmd")
		if cmd then ctl:SetAttribute("Cmd", nil); if cmd == "run" then local ok, err = pcall(AL.run, ctl:GetAttribute("Floors"), ctl:GetAttribute("Car")); if not ok then print("RUN ERR", err) end end end
		task.wait(0.25)
	end
end)
resume(rc)
local ridden = 0
for _ = 1, 60 * 60 do
	step()
	if root.Position.Y == 120 and not boarded then boarded = true; lp:SetAttribute("LiftCar", "Lift1") end
	if ctl:GetAttribute("Done") then break end
	-- second ride: the car at 150 goes back up; reuse pending logic through FireServer
end
print("status", ctl:GetAttribute("Status"), "done", ctl:GetAttribute("Done"), "parts", ctl:GetAttribute("ResultParts"))
print(AL.report())
