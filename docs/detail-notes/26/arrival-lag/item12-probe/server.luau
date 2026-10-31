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
