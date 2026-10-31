local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
for _, p in { {RS,"__ALClient"}, {SSS,"__ALServer"} } do local o = p[1]:FindFirstChild(p[2]) if o then o:Destroy() end end
local CLIENT = [==[
-- ReplicatedStorage.__ALClient (Script, RunContext Client; temporary, TestPlace3 only): frame gaps, DescendantAdded counts under
-- Workspace per frame and bucket, the cars' attributes, the Loaded relay, the rider's root Y, the cab, the HUD's LOADING, the
-- landing leaves, GameplayPaused; and the autopilot. Control: ReplicatedStorage.__ALCtl attributes Floors, Car, Cmd = "run".
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CS = game:GetService("CollectionService")
local lp = Players.LocalPlayer
local clock = os.clock
local ctl = Instance.new("Folder")
ctl.Name = "__ALCtl"
ctl.Parent = RS
local DEEP = { Dalbit = true, DalbitContext = true, DalbitDistrict = true, DalbitFood = true, DalbitLifts = true }
local TOP_ATTRS = { "Riding", "Loading", "DoorState", "Floor", "RideFrom", "RideTo", "Ride" }
local n = 0
local T, ADD, BK, Y = {}, {}, {}, {}
local EV = {}
local RIDES = {}
local cur = nil
local base0, base1

local function ev(label) table.insert(EV, { clock(), workspace:GetServerTimeNow(), label }) end

-- Workspace descendants arriving, per frame and bucket
local named = setmetatable({}, { __mode = "k" })
local function bucketOf(d)
	local top, sub = d, nil
	local p = d.Parent
	while p and p ~= workspace do sub, top, p = top, p, p.Parent end
	if sub and DEEP[top.Name] then
		local b = named[sub]
		if not b then b = top.Name .. "/" .. sub.Name named[sub] = b end
		return b
	end
	local b = named[top]
	if not b then b = top.Name named[top] = b end
	return b
end
workspace.DescendantAdded:Connect(function(d)
	ADD[n] = (ADD[n] or 0) + 1
	local bk = BK[n]
	if not bk then bk = {} BK[n] = bk end
	local b = bucketOf(d)
	bk[b] = (bk[b] or 0) + 1
end)

local lifts = RS:WaitForChild("DalbitLifts")
local cars = lifts:WaitForChild("Cars")
local config = lifts:WaitForChild("Config")
local request = lifts:WaitForChild("LiftRequest")
local PLAYER_ATTR = config:GetAttribute("PlayerAttribute")
local LEAF_TAG = config:GetAttribute("LeafTag") or "LiftLeaf"
local LEAF_CAR, LEAF_FLOOR = "LiftCar", "LiftFloor"

local function stamp(rec, name)
	if rec and rec[name] == nil then rec[name] = clock() rec[name .. "S"] = workspace:GetServerTimeNow() end
end
local function hook(car)
	for _, a in TOP_ATTRS do
		car:GetAttributeChangedSignal(a):Connect(function()
			local v = car:GetAttribute(a)
			ev(("%s %s=%s"):format(car.Name, a, tostring(v)))
			local r = cur
			if r and r.car == car.Name then
				if a == "Riding" then
					if v == true then stamp(r, "tStart") elseif r.tStart then stamp(r, "tEnd") end
				elseif a == "Loading" and r.tStart then
					if v == true then
						stamp(r, "tLoad0" .. (r.tEnd and "A" or "R"))
					else
						stamp(r, "tLoad1")
					end
				elseif a == "DoorState" and r.tStart then
					if v == "Opening" then stamp(r, "tOpening") elseif v == "Open" then stamp(r, "tOpen") end
				elseif a == "Ride" and v then
					r.ride = v
				end
			end
		end)
	end
end
for _, c in cars:GetChildren() do hook(c) end
cars.ChildAdded:Connect(hook)

local relay = RS:WaitForChild("__ALRelay", 30)
if relay then
	relay:GetAttributeChangedSignal("Loaded"):Connect(function()
		local v = relay:GetAttribute("Loaded")
		ev("RELAY Loaded " .. tostring(v))
		if cur then stamp(cur, "tLoaded") end
	end)
end

local function landed(car, floor)
	local c = 0
	for _, leaf in CS:GetTagged(LEAF_TAG) do
		if leaf:GetAttribute(LEAF_CAR) == car and leaf:GetAttribute(LEAF_FLOOR) == floor and leaf:IsDescendantOf(workspace) then c += 1 end
	end
	return c
end

-- HUD label
local hudLabel
local function findHud()
	if hudLabel and hudLabel.Parent then return hudLabel end
	for _, d in lp:WaitForChild("PlayerGui"):GetDescendants() do
		if d:IsA("TextLabel") and d.Name == "Loading" then hudLabel = d return d end
	end
end
local function visibleChain(l)
	local o = l
	while o and o ~= lp.PlayerGui do
		if o:IsA("GuiObject") and not o.Visible then return false end
		if o:IsA("LayerCollector") and not o.Enabled then return false end
		o = o.Parent
	end
	return true
end

local cabPart = nil
local lastCabOk, lastHud, lastWP, lastPP = true, false, false, false
RunService:BindToRenderStep("__ALFrame", Enum.RenderPriority.First.Value, function()
	n += 1
	T[n] = clock()
	local ch = lp.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	Y[n] = root and root.Position.Y or nil
	if cur then
		if cabPart then
			local ok = cabPart:IsDescendantOf(workspace)
			if ok ~= lastCabOk then lastCabOk = ok ev("CAB present=" .. tostring(ok)) end
		end
		local l = findHud()
		local on = l ~= nil and visibleChain(l)
		if on ~= lastHud then lastHud = on ev("HUD LOADING visible=" .. tostring(on)) end
		local wp, pp = workspace.GameplayPaused, lp.GameplayPaused
		if wp ~= lastWP then lastWP = wp ev("workspace.GameplayPaused=" .. tostring(wp)) end
		if pp ~= lastPP then lastPP = pp ev("player.GameplayPaused=" .. tostring(pp)) end
	end
end)

-- slow poll: the destination's landing leaf first present
task.spawn(function()
	while true do
		local r = cur
		if r and r.tStart and not r.tLeaf and r.target then
			if landed(r.car, r.target) > 0 then stamp(r, "tLeaf") end
		end
		task.wait(0.1)
	end
end)

local function partCount(car)
	local m = workspace:FindFirstChild(lifts.Name) and workspace[lifts.Name]:FindFirstChild(car)
	if not m then return -1 end
	local c = 0
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then c += 1 end end
	return c
end

local function waitFor(cond, timeout)
	local t0 = clock()
	while not cond() do
		if clock() - t0 > timeout then return false end
		task.wait()
	end
	return true
end

local function run(floorsCsv, carName)
	ctl:SetAttribute("Done", nil)
	local car = cars:WaitForChild(carName)
	ctl:SetAttribute("Status", "baseline")
	base0 = clock() task.wait(3) base1 = clock()
	local char = lp.Character or lp.CharacterAdded:Wait()
	local cab = workspace:WaitForChild(lifts.Name):WaitForChild(carName):FindFirstChild("Cab", true)
	cabPart = cab
	char:PivotTo(cab.CFrame)
	if not waitFor(function() return lp:GetAttribute(PLAYER_ATTR) == carName end, 6) then
		ctl:SetAttribute("Status", "error: not aboard") ctl:SetAttribute("Done", true) return
	end
	task.wait(1)
	local floors = string.split(floorsCsv, ",")
	for k, target in floors do
		local rec = { k = k, target = target, car = carName, from = car:GetAttribute("Floor") }
		stamp(rec, "tReq")
		cur = rec
		table.insert(RIDES, rec)
		lastCabOk, lastHud, lastWP, lastPP = true, false, workspace.GameplayPaused, lp.GameplayPaused
		rec.leavesSrcBefore = landed(carName, rec.from)
		ctl:SetAttribute("Status", ("ride %d/%d to %s"):format(k, #floors, target))
		if rec.from == target then rec.note = "already there" cur = nil continue end
		rec.partsBefore = partCount(carName)
		request:FireServer(carName, "Floor", target)
		if not waitFor(function() return rec.tStart ~= nil end, 15) then rec.note = "no ride started" cur = nil continue end
		rec.leavesDestAtStart = landed(carName, target)
		if not waitFor(function() return rec.tEnd ~= nil end, (car:GetAttribute("RideDuration") or 8) + 10) then rec.note = "ride did not end" cur = nil continue end
		rec.partsEnd = partCount(carName)
		task.delay(0.5, function() rec.srcLeaves05 = landed(carName, rec.from) end)
		task.delay(2, function() rec.srcLeaves2 = landed(carName, rec.from) end)
		if not waitFor(function() return rec.tOpen ~= nil end, 30) then rec.note = "doors did not open" end
		task.wait(2.5)
		rec.partsAfter = partCount(carName)
		rec.srcLeavesAfter = landed(carName, rec.from)
		rec.at = car:GetAttribute("Floor")
		rec.tDone = clock()
		cur = nil
		task.wait(1)
	end
	ctl:SetAttribute("Status", "done")
	ctl:SetAttribute("Done", true)
end

-- the report
local function ms(v) return ("%.0f"):format((v or 0) * 1000) end
local function median(list) if #list == 0 then return 0 end table.sort(list) return list[math.ceil(#list / 2)] end
local function sumWin(t0, t1)
	local total, bk = 0, {}
	for i = 1, n do
		if T[i] >= t1 then break end
		if T[i] >= t0 then
			total += ADD[i] or 0
			for b, c in BK[i] or {} do bk[b] = (bk[b] or 0) + c end
		end
	end
	return total, bk
end
local function topStr(bk, k)
	local l = {}
	for b, c in bk do table.insert(l, { b, c }) end
	table.sort(l, function(a, b) return a[2] > b[2] end)
	local p = {}
	for i = 1, math.min(k, #l) do table.insert(p, ("%s %d"):format(l[i][1], l[i][2])) end
	return #p > 0 and table.concat(p, "; ") or "none"
end
local function report()
	local out = {}
	local function add(s) table.insert(out, s) end
	local gaps = {}
	for i = 1, n - 1 do if base0 and T[i] >= base0 and T[i + 1] <= base1 then table.insert(gaps, T[i + 1] - T[i]) end end
	local med = median(gaps)
	local thr = med * 2.5
	add(("baseline %d frames, median gap %s ms, threshold %s ms"):format(#gaps, ms(med), ms(thr)))
	for _, r in RIDES do
		add("")
		local e = r.tEnd
		add(("== ride %d: %s -> %s in %s (ride number %s)%s"):format(r.k, tostring(r.from), r.target, r.car, tostring(r.ride), r.note and (" NOTE " .. r.note) or ""))
		if e then
			local function rel(t) return t and ("%+.2f"):format(t - e) or "none" end
			add(("client view, s from RideEnd: req %s | RideStart %s | dest leaf present %s | server Loaded relay %s | RideEnd 0 | Loading true in ride %s, after end %s, false %s | Opening %s | Open %s"):format(
				rel(r.tReq), rel(r.tStart), rel(r.tLeaf), rel(r.tLoaded), rel(r.tLoad0R), rel(r.tLoad0A), rel(r.tLoad1), rel(r.tOpening), rel(r.tOpen)))
			add(("dest leaves present at RideStart %s; source leaves before %s, RideEnd+0.5 %s, +2 %s, after doors %s; cab parts: before %s, RideEnd %s, after %s"):format(
				tostring(r.leavesDestAtStart), tostring(r.leavesSrcBefore), tostring(r.srcLeaves05), tostring(r.srcLeaves2), tostring(r.srcLeavesAfter),
				tostring(r.partsBefore), tostring(r.partsEnd), tostring(r.partsAfter)))
			local wins = { R = { r.tStart, e }, A = { e, e + 2 }, B = r.tOpening and { r.tOpening, r.tOpening + 2 } or nil }
			for _, name in { "R", "A", "B" } do
				local w = wins[name]
				if w then
					local tot, bk = sumWin(w[1], w[2])
					add(("window %s [%+.2f,%+.2f]: %d instances under Workspace; %s"):format(name, w[1] - e, w[2] - e, tot, topStr(bk, 6)))
					local longs = {}
					for i = 1, n - 1 do
						if T[i] >= w[1] and T[i] < w[2] and T[i + 1] - T[i] > thr then
							table.insert(longs, ("%+.2f:%sms"):format(T[i] - e, ms(T[i + 1] - T[i])))
						end
					end
					add(("window %s long frames: %s"):format(name, #longs > 0 and table.concat(longs, " ") or "none"))
				end
			end
			-- adds per 0.5 s from RideStart to Open + 2 s
			local t0 = r.tStart or e
			local t1 = (r.tOpen or e) + 2
			local series = {}
			local s = t0
			while s < t1 do
				local tot = sumWin(s, s + 0.5)
				table.insert(series, ("%+.1f:%d"):format(s - e, tot))
				s += 0.5
			end
			add("DescendantAdded per 0.5 s (start s from RideEnd): " .. table.concat(series, " "))
			-- root Y
			local function yAt(t)
				local best
				for i = 1, n do if T[i] <= t and Y[i] then best = Y[i] end if T[i] > t then break end end
				return best
			end
			local mn, mx
			for i = 1, n do
				if T[i] >= e + 0.3 and T[i] <= e + 1.3 and Y[i] then mn = math.min(mn or Y[i], Y[i]) mx = math.max(mx or Y[i], Y[i]) end
			end
			add(("root Y: RideEnd-0.1 %.1f | RideEnd %.1f | +0.3..+1.3 min %.1f max %.1f | +1 %.1f"):format(yAt(e - 0.1) or 0, yAt(e) or 0, mn or 0, mx or 0, yAt(e + 1) or 0))
		end
	end
	add("")
	add("events (clock s from first ride's request; server time):")
	local t0 = RIDES[1] and RIDES[1].tReq or 0
	for _, x in EV do
		if x[1] >= t0 - 0.1 then add(("%+.2f  %.3f  %s"):format(x[1] - t0, x[2], x[3])) end
	end
	return table.concat(out, "\n")
end
local function publish()
	local text = report()
	for _, c in ctl:GetChildren() do if string.sub(c.Name, 1, 7) == "Result_" then c:Destroy() end end
	local CH = 50000
	local parts = math.max(1, math.ceil(#text / CH))
	for i = 1, parts do
		local v = Instance.new("StringValue")
		v.Name = "Result_" .. i
		v.Value = string.sub(text, (i - 1) * CH + 1, i * CH)
		v.Parent = ctl
	end
	ctl:SetAttribute("ResultParts", parts)
end

ctl:SetAttribute("Ready", true)
while true do
	local cmd = ctl:GetAttribute("Cmd")
	if cmd then
		ctl:SetAttribute("Cmd", nil)
		if cmd == "run" then
			local ok, err = pcall(run, ctl:GetAttribute("Floors"), ctl:GetAttribute("Car"))
			if not ok then ctl:SetAttribute("Status", "error: " .. tostring(err)) ctl:SetAttribute("Done", true) end
		elseif cmd == "dump" then
			local ok, err = pcall(publish)
			if not ok then ctl:SetAttribute("Status", "report error: " .. tostring(err)) end
		end
	end
	task.wait(0.25)
end
]==]
local SERVER = [==[
-- ServerScriptService.__ALServer (temporary, TestPlace3 only): stamps every car's attributes with the server clock, every
-- LiftRequest "Loaded" received (as an extra OnServerEvent listener) and every warn/error mentioning Lift or ReplicationFocus.
-- Output: ServerStorage.__ALServer.Log (StringValue), and the attribute Loaded on ReplicatedStorage.__ALRelay (for the client probe).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local LogService = game:GetService("LogService")
local Kit = require(SS:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local L = Kit.Lifts
local ATTRS = { "Riding", "Loading", "DoorState", "Floor", "RideFrom", "RideTo", "Ride" }
local out = Instance.new("Folder")
out.Name = "__ALServer"
out.Parent = SS
local logValue = Instance.new("StringValue")
logValue.Name = "Log"
logValue.Parent = out
local relay = Instance.new("Folder")
relay.Name = "__ALRelay"
relay.Parent = RS
local lines = {}
local seq = 0
local function now() return workspace:GetServerTimeNow() end
local function add(s) table.insert(lines, ("%.3f %s"):format(now(), s)) logValue.Value = table.concat(lines, "\n") end
local folder = RS:WaitForChild(L.Folder)
local cars = folder:WaitForChild("Cars")
local function hook(car)
	for _, a in ATTRS do
		car:GetAttributeChangedSignal(a):Connect(function() add(("S %s %s=%s"):format(car.Name, a, tostring(car:GetAttribute(a)))) end)
	end
end
for _, c in cars:GetChildren() do hook(c) end
cars.ChildAdded:Connect(hook)
local remote = folder:WaitForChild("LiftRequest")
remote.OnServerEvent:Connect(function(p, car, action, ride)
	if action == "Loaded" then
		seq += 1
		add(("L %s ride=%s from %s"):format(tostring(car), tostring(ride), p.Name))
		relay:SetAttribute("Loaded", ("%d|%s|%s|%.3f"):format(seq, tostring(car), tostring(ride), now()))
	end
end)
LogService.MessageOut:Connect(function(msg, kind)
	if kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError then
		if string.find(msg, "Lift") or string.find(msg, "ReplicationFocus") then add("W " .. msg) end
	end
end)
add("probe up")
]==]
local c = Instance.new("Script") c.Name = "__ALClient" c.RunContext = Enum.RunContext.Client c.Source = CLIENT c.Parent = RS
local s = Instance.new("Script") s.Name = "__ALServer" s.Source = SERVER s.Parent = SSS
return ("installed client %d server %d"):format(#c.Source, #s.Source)
