-- ServerScriptService.__ArrivalLagServer (Script; temporary, TestPlace3 only): the server's side of the arrival-lag
-- measurement. It stamps every car's ride, landing and door transitions with workspace:GetServerTimeNow(), and
-- optionally makes a second RequestStreamAroundAsync for each ride's riders at the ride's destination to time when that
-- area has streamed in (Lifts' own request is a pcall inside Lifts and its completion is not otherwise visible; the
-- second request is the same call at the same point, so it completes no earlier than Lifts' own). The results are the
-- StringValues Summary and Log under ServerStorage.__ArrivalLagServer; the attribute Shadow (default true) switches the
-- second request.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local L = Kit.Lifts
local CAR_ATTRS = { "Riding", "Loading", "DoorState", "Floor", "RideFrom", "RideTo", "RideDuration" }

local out = ServerStorage:FindFirstChild("__ArrivalLagServer") or Instance.new("Folder")
out.Name = "__ArrivalLagServer"
out:ClearAllChildren()
out.Parent = ServerStorage
out:SetAttribute("Shadow", true)
local summary = Instance.new("StringValue")
summary.Name = "Summary"
summary.Parent = out
local logValue = Instance.new("StringValue")
logValue.Name = "Log"
logValue.Parent = out

local cars = ReplicatedStorage:WaitForChild(L.Folder):WaitForChild("Cars")
local log, rides, open = {}, {}, {}

-- the Heartbeat period, for telling a landing that ran to the deadline from one released a frame early
local beats, beatSum = 0, 0
RunService.Heartbeat:Connect(function(dt)
	beats += 1
	beatSum += dt
end)

local function stamp(): number
	return workspace:GetServerTimeNow()
end

local function fmt(t: number?, from: number): string
	return if t then ("%+.2f"):format(t - from) else "none"
end

local function render()
	local tol = 2 * beatSum / math.max(beats, 1)
	local lines = {
		("Kit.Lifts: ArrivalLoadMax %s, RideNear %s, RideFar %s, SlideTime %s; deadline tolerance %.3f s (two server beats)"):format(
			L.ArrivalLoadMax, L.RideNear, L.RideFar, L.SlideTime, tol),
		("Kit.Food.Detail: ScanSeconds %s, Radius %s, Hysteresis %s (TableDetail's scan beat and near radius)"):format(
			Kit.Food.Detail.ScanSeconds, Kit.Food.Detail.Radius, Kit.Food.Detail.Hysteresis),
		"times in s from each ride's RideEnd (Riding cleared), server clock",
	}
	for i, r in rides do
		local verdict
		if not r.tEnd then
			verdict = "ride not ended"
		elseif not r.tLand0 then
			verdict = "streaming complete before RideEnd (no Landing)"
		elseif not r.tLand1 then
			verdict = "still Landing"
		else
			local d = r.tLand1 - r.tLand0
			if d >= L.ArrivalLoadMax - tol then
				verdict = ("NOT complete: doors held to the deadline (landing %.2f s)"):format(d)
			else
				verdict = ("complete during Landing (released after %.2f s)"):format(d)
			end
		end
		local base = r.tEnd or r.tStart
		table.insert(lines, ("ride %d %s %s -> %s (%ss): start %s | Landing %s to %s | Opening %s | Open %s | %s"):format(i, r.car, tostring(r.from),
			tostring(r.to), tostring(r.duration), fmt(r.tStart, base), fmt(r.tLand0, base), fmt(r.tLand1, base), fmt(r.tOpening, base),
			fmt(r.tOpen, base), verdict))
		if r.shadow ~= nil then
			table.insert(lines, ("   second stream request at the destination: %s (%s)"):format(
				if r.shadowAt then ("returned %s s from RideEnd, %.2f s after its own call"):format(fmt(r.shadowAt, base), r.shadowAt - r.shadowCall)
				else "not returned yet", r.shadow))
		end
	end
	summary.Value = table.concat(lines, "\n")
	logValue.Value = table.concat(log, "\n")
end

local function shadowRequest(r, car)
	local player
	for _, p in Players:GetPlayers() do
		if p:GetAttribute(L.PlayerAttribute) == car.Name then
			player = p
		end
	end
	local cab = workspace:FindFirstChild(L.Folder) and workspace[L.Folder]:FindFirstChild(car.Name)
	cab = cab and cab:FindFirstChild("Cab", true)
	if not (player and cab and L.Floors[r.from] and L.Floors[r.to]) then
		r.shadow = "skipped: no rider or cab"
		return
	end
	local dest = cab.Position + Vector3.new(0, L.Floors[r.to].z - L.Floors[r.from].z, 0)
	r.shadowCall = stamp()
	r.shadow = "pending"
	task.spawn(function()
		local ok, err = pcall(player.RequestStreamAroundAsync, player, dest, (r.duration or 0) + L.ArrivalLoadMax)
		r.shadowAt = stamp()
		r.shadow = if ok then "ok" else tostring(err)
		render()
	end)
end

local function onAttr(car, name)
	local v = car:GetAttribute(name)
	table.insert(log, ("%.3f %s %s=%s"):format(stamp(), car.Name, name, tostring(v)))
	local r = open[car.Name]
	if name == "Riding" then
		if v == true then
			task.defer(function() -- the ride's other attributes are set in the same publish
				r = {
					car = car.Name, from = car:GetAttribute("RideFrom"), to = car:GetAttribute("RideTo"),
					duration = car:GetAttribute("RideDuration"), tStart = stamp(),
				}
				open[car.Name] = r
				table.insert(rides, r)
				if out:GetAttribute("Shadow") then
					shadowRequest(r, car)
				end
				render()
			end)
		elseif r and not r.tEnd then
			r.tEnd = stamp()
		end
	elseif r then -- Loading and DoorState may be published in the same step as Riding's end, in either order
		if name == "Loading" then
			if v == true and not r.tLand0 then
				r.tLand0 = stamp()
			elseif v ~= true and r.tLand0 and not r.tLand1 then
				r.tLand1 = stamp()
			end
		elseif name == "DoorState" then
			if v == "Opening" and not r.tOpening then
				r.tOpening = stamp()
			elseif v == "Open" and not r.tOpen then
				r.tOpen = stamp()
			end
		end
	end
	render()
end

local function hook(car)
	for _, name in CAR_ATTRS do
		car:GetAttributeChangedSignal(name):Connect(function()
			onAttr(car, name)
		end)
	end
end
-- the car states are made in Lifts.start after the Cars folder: hook each as it arrives
for _, car in cars:GetChildren() do
	hook(car)
end
cars.ChildAdded:Connect(hook)
render()
