local function build(_VCLOCK, _MOCKREQ)
-- ReplicatedStorage.__ArrivalLag: the arrival-lag measurement library (temporary, TestPlace3 only). A ModuleScript the
-- client probe (__ArrivalLagClient) and the client scripts the install patches both require, so it runs in the game's own
-- Luau VM: its wraps reach the module tables and signals the game's scripts hold, which execute_luau's own require
-- cannot. It times and counts; it changes no game behaviour.
--   AL.env(script)      for a patched script: its task, Instance and RunService stand-ins (timing and counting)
--   AL.loaded(script)   for a patched script: the end of its first run (its load segment)
--   AL.start()          the frame marker, the DescendantAdded counters, the car and player watchers, the module wraps
--   AL.run(floors, car) the ride autopilot; AL.report() the result text; AL.publishResult() writes it under the ctl folder
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AL = {}

-- the measurement's own parameters
AL.WINDOW_S = 2 -- seconds measured after each arrival (the user's brief)
AL.BASELINE_S = 3 -- idle seconds recorded before the first ride: the long-frame threshold's baseline
AL.LONG_FRAME_FACTOR = 2.5 -- a frame is long when its gap is this many baseline medians
AL.TELEPORT_Y = 10 -- studs of root height change in one frame that count as the ride's move (free fall stays far under)
AL.SETTLE_S = 1 -- seconds between a ride's last window and the next request
AL.RIDE_START_GUARD_S = 15 -- longest wait from a request to the ride starting; must exceed Kit.Lifts.Dwell plus Kit.Lifts.SlideTime
-- (a request while the doors stand open waits for them to close) plus a lift scan and a remote hop
AL.OPEN_GUARD_S = 30 -- longest wait for a ride's doors to open; must exceed Kit.Lifts.ArrivalLoadMax plus a door slide
AL.TOP = 3 -- long frames listed per window
-- the protocol names, from Lifts.luau (STATE_KEYS, Config) and LiftBuild.luau (the cab part)
local CAR_ATTRS = { "Riding", "Loading", "DoorState", "Floor", "RideFrom", "RideTo", "RideDuration" }
local CAB_NAME = "Cab"
-- a Workspace top-level container whose children are reported one level down
local DEEP = { Dalbit = true, DalbitContext = true, DalbitDistrict = true, DalbitFood = true, DalbitLifts = true }

local clock = _VCLOCK
local realTask, realInstance = task, Instance

-- ---------------------------------------------------------------- the record
local T = {} -- frame i -> its marker's os.clock
local F = {} -- frame i -> { seg = { ["script|kind"] = seconds }, made = { ["script|class"] = n }, added = {}, removed = {} }
local n = 0
local started = false
local RIDES = {}
AL.cur = nil -- the ride record being measured
AL.base0, AL.base1 = nil, nil

local function frame()
	local f = F[n]
	if not f then
		f = { seg = {}, made = {}, added = {}, removed = {} }
		F[n] = f
	end
	return f
end

function AL.seg(script: string, kind: string, dur: number)
	local seg = frame().seg
	local key = script .. "|" .. kind
	seg[key] = (seg[key] or 0) + dur
end

function AL.made(script: string, class: string, count: number?)
	local made = frame().made
	local key = script .. "|" .. class
	made[key] = (made[key] or 0) + (count or 1)
end

-- ---------------------------------------------------------------- the stand-ins of a patched script
local open = setmetatable({}, { __mode = "k" }) -- thread -> os.clock when its current run began

function AL.env(scr: Instance)
	local label = scr.Name
	local function run(kind, fn, ...)
		local co = coroutine.running()
		open[co] = clock()
		fn(...)
		local t0 = open[co]
		if t0 then
			AL.seg(label, kind, clock() - t0)
			open[co] = nil
		end
	end

	local Tk = setmetatable({}, { __index = realTask })
	function Tk.wait(...)
		local co = coroutine.running()
		local t0 = open[co]
		if t0 then
			AL.seg(label, "thread", clock() - t0)
			open[co] = nil
		end
		local waited = realTask.wait(...)
		open[co] = clock()
		return waited
	end
	function Tk.spawn(f, ...)
		if type(f) == "function" then
			return realTask.spawn(run, "spawn", f, ...)
		end
		return realTask.spawn(f, ...)
	end
	function Tk.defer(f, ...)
		if type(f) == "function" then
			return realTask.defer(run, "defer", f, ...)
		end
		return realTask.defer(f, ...)
	end
	function Tk.delay(t, f, ...)
		if type(f) == "function" then
			return realTask.delay(t, run, "delay", f, ...)
		end
		return realTask.delay(t, f, ...)
	end

	local keys = {}
	local I = setmetatable({}, { __index = realInstance })
	function I.new(class, parent)
		local key = keys[class]
		if not key then
			key = label .. "|" .. class
			keys[class] = key
		end
		local made = frame().made
		made[key] = (made[key] or 0) + 1
		return realInstance.new(class, parent)
	end

	local function timed(kind, fn)
		return function(...)
			local t0 = clock()
			fn(...)
			AL.seg(label, kind, clock() - t0)
		end
	end
	local SIGNALS = {
		Heartbeat = true, RenderStepped = true, Stepped = true, PreRender = true, PreAnimation = true,
		PreSimulation = true, PostSimulation = true,
	}
	local signals = {}
	local function signal(name)
		local s = signals[name]
		if not s then
			local real = RunService[name]
			s = {
				Connect = function(_, fn)
					return real:Connect(timed(name, fn))
				end,
				Once = function(_, fn)
					return real:Once(timed(name, fn))
				end,
				Wait = function()
					return real:Wait()
				end,
			}
			signals[name] = s
		end
		return s
	end
	local R = setmetatable({}, {
		__index = function(_, k)
			if SIGNALS[k] then
				return signal(k)
			end
			if k == "BindToRenderStep" then
				return function(_, name, priority, fn)
					return RunService:BindToRenderStep(name, priority, timed("bind:" .. name, fn))
				end
			end
			local v = RunService[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(RunService, ...)
				end
			end
			return v
		end,
	})

	open[coroutine.running()] = clock()
	return Tk, I, R
end

function AL.loaded(scr: Instance)
	local co = coroutine.running()
	local t0 = open[co]
	if t0 then
		AL.seg(scr.Name, "load", clock() - t0)
		open[co] = nil
	end
end

-- ---------------------------------------------------------------- the module wraps (the food detail)
local function descendantCount(model: Instance): number
	return #model:GetDescendants() + 1
end

function AL.hookFood()
	local food = ReplicatedStorage:FindFirstChild("DalbitFood")
	if not food then
		return "no ReplicatedStorage.DalbitFood"
	end
	local TD = _MOCKREQ(food:WaitForChild("TableDetail", 10))
	local FR = _MOCKREQ(food:WaitForChild("FoodRecipes", 10))
	local wrapped = setmetatable({}, { __mode = "k" })
	local rawRecipe = TD.recipe
	local function build(label, fn)
		return function(parent, ...)
			local t0 = clock()
			local model = fn(parent, ...)
			local dur = clock() - t0
			AL.seg("TableDetail.modules", label, dur)
			if typeof(model) == "Instance" then
				AL.made("TableDetail.modules", "descendants of the built models", descendantCount(model))
				AL.ownContainer = AL.ownContainer or (typeof(parent) == "Instance" and parent.Parent and parent.Parent.Name)
			end
			return model
		end
	end
	function TD.recipe(name)
		local def = rawRecipe(name)
		if not def then
			return def
		end
		local w = wrapped[def]
		if not w then
			w = {
				full = build(tostring(name) .. ".full", def.full),
				simple = def.simple and build(tostring(name) .. ".simple", def.simple) or nil,
				update = def.update,
			}
			wrapped[def] = w
		end
		return w
	end
	local rawScan = TD.scan
	function TD.scan(...)
		local t0 = clock()
		local now, changed = rawScan(...)
		AL.seg("TableDetail.modules", "scan", clock() - t0)
		local near = 0
		for _ in now do
			near += 1
		end
		AL.scans = AL.scans or {}
		table.insert(AL.scans, { t = clock(), swapped = #changed, near = near })
		return now, changed
	end
	for _, name in { "onSlab", "follow" } do
		local raw = FR[name]
		if type(raw) == "function" then
			FR[name] = function(...)
				local t0 = clock()
				local a, b = raw(...)
				AL.seg("TableDetail.modules", "FoodRecipes." .. name, clock() - t0)
				return a, b
			end
		end
	end
	return "wrapped TableDetail.recipe, TableDetail.scan, FoodRecipes.onSlab, FoodRecipes.follow"
end

-- ---------------------------------------------------------------- start
local lp = Players.LocalPlayer

local function watchRoot(root: Instance, tag: string)
	local named = setmetatable({}, { __mode = "k" }) -- a container (or its child) -> its bucket name
	local function bucketOf(d: Instance): string
		local top, sub = d, nil
		local p = d.Parent
		while p and p ~= root do
			sub, top, p = top, p, p.Parent
		end
		if sub and DEEP[top.Name] then
			local name = named[sub]
			if not name then
				name = tag .. top.Name .. "/" .. sub.Name
				named[sub] = name
			end
			return name
		end
		local name = named[top]
		if not name then
			name = tag .. top.Name
			named[top] = name
		end
		return name
	end
	-- the counters are timed and booked as the script "__probe", so the probe's own cost shows as its own row
	root.DescendantAdded:Connect(function(d)
		local t0 = clock()
		local added = frame().added
		local b = bucketOf(d)
		added[b] = (added[b] or 0) + 1
		AL.seg("__probe", "DescendantAdded", clock() - t0)
	end)
	root.DescendantRemoving:Connect(function(d)
		local t0 = clock()
		local removed = frame().removed
		local b = bucketOf(d)
		removed[b] = (removed[b] or 0) + 1
		AL.seg("__probe", "DescendantRemoving", clock() - t0)
	end)
end

local function stamp(rec, name)
	if rec and rec[name] == nil then
		rec[name] = clock()
		rec[name .. "S"] = workspace:GetServerTimeNow()
	end
end

function AL.start()
	if started then
		return AL.ctl
	end
	started = true
	local ctl = ReplicatedStorage:FindFirstChild("__ArrivalLagCtl") or realInstance.new("Folder")
	ctl.Name = "__ArrivalLagCtl"
	ctl.Parent = ReplicatedStorage
	AL.ctl = ctl

	local lastY = nil
	RunService:BindToRenderStep("__ArrivalLagFrame", Enum.RenderPriority.First.Value, function()
		n += 1
		T[n] = clock()
		local char = lp.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			local y = root.Position.Y
			if lastY and AL.cur and AL.cur.tRideStart and math.abs(y - lastY) > AL.TELEPORT_Y then
				stamp(AL.cur, "tTp")
			end
			lastY = y
		end
	end)

	watchRoot(workspace, "W:")
	watchRoot(lp:WaitForChild("PlayerGui"), "PG:")
	watchRoot(game:GetService("SoundService"), "SS:")
	watchRoot(game:GetService("Lighting"), "L:")
	watchRoot(ReplicatedStorage, "RS:")

	local lifts = ReplicatedStorage:WaitForChild("DalbitLifts", 30)
	local cars = lifts and lifts:WaitForChild("Cars", 30)
	local config = lifts and lifts:WaitForChild("Config", 30)
	if cars and config then
		AL.liftsName = lifts.Name
		local function hook(car)
			for _, attr in CAR_ATTRS do
				car:GetAttributeChangedSignal(attr):Connect(function()
					local r = AL.cur
					local v = car:GetAttribute(attr)
					if r and r.car == car.Name then
						if attr == "Riding" then
							if v == true then
								stamp(r, "tRideStart")
							elseif r.tRideStart then
								stamp(r, "tRideEnd")
							end
						elseif attr == "Loading" and r.tRideStart then
							if v == true then
								stamp(r, "tLand0")
							elseif r.tLand0 then
								stamp(r, "tLand1")
							end
						elseif attr == "DoorState" and r.tRideStart then
							if v == "Opening" then
								stamp(r, "tOpening")
							elseif v == "Open" then
								stamp(r, "tOpen")
							end
						end
					end
				end)
			end
		end
		for _, car in cars:GetChildren() do
			hook(car)
		end
		cars.ChildAdded:Connect(hook)
	end
	AL.notes = {}
	local ok, why = pcall(AL.hookFood)
	table.insert(AL.notes, "food wraps: " .. (if ok then tostring(why) else "failed: " .. tostring(why)))
	ctl:SetAttribute("Ready", true)
	return ctl
end

-- ---------------------------------------------------------------- the autopilot
function AL.status(text: string)
	if AL.ctl then
		AL.ctl:SetAttribute("Status", text)
	end
end

local function waitFor(cond, timeout: number): boolean
	local t0 = clock()
	while not cond() do
		if clock() - t0 > timeout then
			return false
		end
		realTask.wait()
	end
	return true
end

function AL.run(floorsCsv: string, carName: string)
	local ctl = AL.ctl
	ctl:SetAttribute("Done", nil)
	local lifts = ReplicatedStorage:WaitForChild("DalbitLifts")
	local request = lifts:WaitForChild("LiftRequest")
	local car = lifts:WaitForChild("Cars"):WaitForChild(carName)
	local config = lifts:WaitForChild("Config")
	local playerAttr = config:GetAttribute("PlayerAttribute")
	local rideFar = config:GetAttribute("RideFar")

	AL.status("baseline")
	AL.base0 = clock()
	realTask.wait(AL.BASELINE_S)
	AL.base1 = clock()

	AL.status("boarding " .. carName)
	local char = lp.Character or lp.CharacterAdded:Wait()
	local cab = workspace:WaitForChild(AL.liftsName):WaitForChild(carName):FindFirstChild(CAB_NAME, true)
	if not cab then
		AL.status("error: no " .. CAB_NAME .. " in " .. carName)
		ctl:SetAttribute("Done", true)
		return
	end
	char:PivotTo(cab.CFrame)
	if not waitFor(function()
		return lp:GetAttribute(playerAttr) == carName
	end, 6) then
		AL.status("error: " .. playerAttr .. " never named " .. carName .. " (not aboard; run the server teleport fallback)")
		ctl:SetAttribute("Done", true)
		return
	end
	realTask.wait(AL.SETTLE_S)

	local floors = string.split(floorsCsv, ",")
	for k, target in floors do
		local rec = {
			k = k, target = target, car = carName, from = car:GetAttribute("Floor"),
		}
		stamp(rec, "tReq")
		AL.cur = rec
		table.insert(RIDES, rec)
		AL.status(("ride %d/%d to %s"):format(k, #floors, target))
		if rec.from == target then
			rec.note = "already at " .. target .. ": no ride"
			AL.cur = nil
			continue
		end
		request:FireServer(carName, "Floor", target)
		if not waitFor(function()
			return rec.tRideStart ~= nil
		end, AL.RIDE_START_GUARD_S) then
			rec.note = "no ride started within " .. AL.RIDE_START_GUARD_S .. " s"
			AL.cur = nil
			continue
		end
		if not waitFor(function()
			return rec.tRideEnd ~= nil
		end, (car:GetAttribute("RideDuration") or rideFar) + 10) then
			rec.note = "ride did not end"
			AL.cur = nil
			continue
		end
		if not waitFor(function()
			return rec.tOpen ~= nil
		end, AL.OPEN_GUARD_S) then
			rec.note = "doors did not open within the guard"
		end
		realTask.wait(AL.WINDOW_S + 0.5)
		rec.at = car:GetAttribute("Floor")
		if rec.at ~= target then
			rec.note = (rec.note and rec.note .. "; " or "") .. "car stopped at " .. tostring(rec.at)
		end
		rec.tDone = clock()
		AL.cur = nil
		realTask.wait(AL.SETTLE_S)
	end
	AL.status("done")
	AL.publishResult()
	ctl:SetAttribute("Done", true)
end

-- ---------------------------------------------------------------- the report
local function split(key: string): (string, string)
	local at = string.find(key, "|", 1, true) :: number
	return string.sub(key, 1, at - 1), string.sub(key, at + 1)
end

local function bump(map, key, v)
	map[key] = (map[key] or 0) + v
end

-- everything recorded in the frames whose marker lies in [t0, t1)
local function collect(t0: number, t1: number)
	local out = {
		frames = 0, made = {}, ms = {}, maxMs = {}, added = {}, removed = {}, recs = {}, madeClass = {},
	}
	for i = 1, n do
		local ti = T[i]
		if ti >= t1 then
			break
		end
		if ti >= t0 then
			out.frames += 1
			local f = F[i]
			local rec = { i = i, at = ti, gap = (T[i + 1] or ti) - ti, byScript = {}, added = f and f.added or {} }
			if f then
				for key, v in f.made do
					local script, class = split(key)
					bump(out.made, script, v)
					out.madeClass[script] = out.madeClass[script] or {}
					bump(out.madeClass[script], class, v)
				end
				for key, v in f.seg do
					local script = split(key)
					bump(out.ms, script, v)
					bump(rec.byScript, script, v)
				end
				for b, v in f.added do
					bump(out.added, b, v)
				end
				for b, v in f.removed do
					bump(out.removed, b, v)
				end
			end
			for script, v in rec.byScript do
				if v > (out.maxMs[script] or 0) then
					out.maxMs[script] = v
				end
			end
			table.insert(out.recs, rec)
		end
	end
	return out
end

local function median(list)
	if #list == 0 then
		return 0
	end
	table.sort(list)
	return list[math.ceil(#list / 2)]
end

local function top(map, count, floor)
	local list = {}
	for k, v in map do
		if v > (floor or 0) then
			table.insert(list, { k, v })
		end
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	local out = {}
	for i = 1, math.min(count, #list) do
		out[i] = list[i]
	end
	return out
end

local function ms(v: number?): string
	return ("%.1f"):format((v or 0) * 1000)
end

local function describe(map, count, scale, floor)
	local parts = {}
	for _, kv in top(map, count, floor) do
		table.insert(parts, ("%s %s"):format(kv[1], if scale then ms(kv[2]) else tostring(kv[2])))
	end
	return if #parts > 0 then table.concat(parts, "; ") else "none"
end

function AL.report(): string
	local lines = {}
	local function add(s)
		table.insert(lines, s)
	end
	local gaps = {}
	if AL.base0 and AL.base1 then
		for i = 1, n - 1 do
			if T[i] >= AL.base0 and T[i + 1] <= AL.base1 then
				table.insert(gaps, T[i + 1] - T[i])
			end
		end
	end
	local base = median(gaps)
	local threshold = base * AL.LONG_FRAME_FACTOR
	add(("baseline: %d frames, median gap %s ms, long-frame threshold %s ms (x%.1f). Studio caps frame time, so gaps clip."):format(
		#gaps, ms(base), ms(threshold), AL.LONG_FRAME_FACTOR))
	for _, note in AL.notes or {} do
		add("note: " .. note)
	end
	if AL.ownContainer then
		add("client-owned container (TableDetail's): W:" .. AL.ownContainer)
	end
	for _, r in RIDES do
		add("")
		local arrive = nil
		if r.tRideEnd and r.tTp then
			arrive = math.min(r.tRideEnd, r.tTp)
		else
			arrive = r.tRideEnd or r.tTp
		end
		add(("== ride %d: %s -> %s in %s%s"):format(r.k, tostring(r.from), r.target, r.car,
			if r.note then " (" .. r.note .. ")" else ""))
		if arrive then
			local function rel(t)
				return if t then ("%+.2f"):format(t - arrive) else "none"
			end
			add(("client timeline, s from arrival: request %s | rideStart %s | rideEnd(attr) %s | root move %s | landing start %s | landing end %s | opening %s | open %s"):format(
				rel(r.tReq), rel(r.tRideStart), rel(r.tRideEnd), rel(r.tTp), rel(r.tLand0), rel(r.tLand1), rel(r.tOpening),
				rel(r.tOpen)))
			add(("landing (client view): %s"):format(
				if r.tLand0 then (if r.tLand1 then ("%.2f s"):format(r.tLand1 - r.tLand0) else "still loading") else "none"))
			local W = AL.WINDOW_S
			local windows = {
				R = { r.tReq, arrive }, A = { arrive, arrive + W }, B = { r.tOpening, r.tOpening and r.tOpening + W },
			}
			local data = {}
			for name, w in windows do
				if w[1] and w[2] then
					data[name] = collect(w[1], w[2])
				end
			end
			local scripts = {}
			for _, d in data do
				for s in d.made do
					scripts[s] = true
				end
				for s in d.ms do
					scripts[s] = true
				end
			end
			local order = {}
			for s in scripts do
				local a, b = data.A, data.B
				table.insert(order, { s, ((a and a.ms[s]) or 0) + ((b and b.ms[s]) or 0) })
			end
			table.sort(order, function(x, y)
				return x[2] > y[2]
			end)
			add("window R = request to arrival; A = arrival +" .. W .. " s; B = opening +" .. W
				.. " s. inst = instances created through the script's Instance.new (module rows: descendants of what it built); ms = its timed callbacks and thread runs; mx = its most ms in one frame")
			add(("%-24s | %6s %7s | %6s %7s %7s | %6s %7s %7s"):format("script", "R inst", "R ms", "A inst", "A ms", "A mx", "B inst",
				"B ms", "B mx"))
			for i, o in order do
				if i > 16 then
					break
				end
				local s = o[1]
				local function cell(d, withMax)
					if not d then
						return withMax and "     -       -       -" or "     -       -"
					end
					local inst, t = d.made[s] or 0, d.ms[s] or 0
					if withMax then
						return ("%6d %7s %7s"):format(inst, ms(t), ms(d.maxMs[s]))
					end
					return ("%6d %7s"):format(inst, ms(t))
				end
				add(("%-24s | %s | %s | %s"):format(string.sub(s, 1, 24), cell(data.R, false), cell(data.A, true), cell(data.B, true)))
			end
			for _, name in { "R", "A", "B" } do
				local d = data[name]
				if d then
					add(("window %s: %d frames; instances added by bucket (streamed or script-made): %s"):format(name, d.frames,
						describe(d.added, 8, false)))
					add(("window %s: instances removed by bucket: %s"):format(name, describe(d.removed, 4, false)))
				end
			end
			for _, name in { "A", "B" } do
				local d = data[name]
				if d then
					table.sort(d.recs, function(x, y)
						return x.gap > y.gap
					end)
					add(("window %s longest frames (threshold %s ms):"):format(name, ms(threshold)))
					for i = 1, math.min(AL.TOP, #d.recs) do
						local f = d.recs[i]
						local lead = top(f.byScript, 1)[1]
						local excess = f.gap - base
						local owner = if f.gap < threshold then "-" elseif lead and lead[2] >= 0.5 * excess then lead[1] else "no single script"
						add(("  +%s ms: gap %s ms%s | owner: %s | scripts in frame: %s | added: %s"):format(
							ms(f.at - windows[name][1]), ms(f.gap), if f.gap >= threshold then " LONG" else "", owner,
							describe(f.byScript, 3, true), describe(f.added, 3, false)))
					end
				end
			end
		end
	end
	if AL.scans then
		add("")
		add("TableDetail scans that swapped tables (client clock, s from the run's first ride request):")
		local t0 = RIDES[1] and RIDES[1].tReq or 0
		for _, s in AL.scans do
			if s.swapped > 0 then
				add(("  %+.2f: %d tables changed near/far, %d near now"):format(s.t - t0, s.swapped, s.near))
			end
		end
	end
	return table.concat(lines, "\n")
end

function AL.publishResult()
	local ok, text = pcall(AL.report)
	if not ok then
		text = "report failed: " .. tostring(text)
	end
	local ctl = AL.ctl
	for _, old in ctl:GetChildren() do
		if string.sub(old.Name, 1, 7) == "Result_" then
			old:Destroy()
		end
	end
	local CHUNK = 50000
	local parts = math.max(1, math.ceil(#text / CHUNK))
	for i = 1, parts do
		local v = realInstance.new("StringValue")
		v.Name = "Result_" .. i
		v.Value = string.sub(text, (i - 1) * CHUNK + 1, i * CHUNK)
		v.Parent = ctl
	end
	ctl:SetAttribute("ResultParts", parts)
end

return AL
end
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
