-- datamodel Client, Play. Before the ride: the probe is up, which floors are live, which car is idle, and whether
-- execute_luau shares the game's module copies (informational: the probe's wraps live in the game's own VM, so the
-- measurement does not depend on it).
local RS = game:GetService("ReplicatedStorage")
local out = {}
local function add(s)
	table.insert(out, s)
end
local ctl = RS:FindFirstChild("__ArrivalLagCtl")
add("probe ctl folder: " .. tostring(ctl ~= nil) .. ", Ready " .. tostring(ctl and ctl:GetAttribute("Ready")))
local lifts = RS:FindFirstChild("DalbitLifts")
local config = lifts and lifts:FindFirstChild("Config")
add("Config Floors: " .. tostring(config and config:GetAttribute("Floors")))
for _, car in if lifts and lifts:FindFirstChild("Cars") then lifts.Cars:GetChildren() else {} do
	add(("  %s Floor %s DoorState %s Riding %s Calls '%s' Loading %s"):format(car.Name, tostring(car:GetAttribute("Floor")),
		tostring(car:GetAttribute("DoorState")), tostring(car:GetAttribute("Riding")), tostring(car:GetAttribute("Calls")),
		tostring(car:GetAttribute("Loading"))))
end
local lp = game.Players.LocalPlayer
local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
add("player root Y " .. (root and ("%.1f"):format(root.Position.Y) or "none"))
local food = RS:FindFirstChild("DalbitFood")
if food and food:FindFirstChild("TableDetail") then
	local ok, TD = pcall(require, food.TableDetail)
	local own = workspace:FindFirstChild("DalbitDetail")
	if ok then
		local n = 0
		for _ in TD.live.entryOf do
			n += 1
		end
		add(("TableDetail.live.entryOf has %d entries via execute_luau's require; Workspace.DalbitDetail has %d descendants -> %s"):format(
			n, own and #own:GetDescendants() or 0,
			if n > 0 then "execute_luau SHARES the game's module copy" elseif own and #own:GetDescendants() > 0 then "separate copy (as 5d tools found)" else "undecided: nothing built yet"))
	else
		add("require TableDetail failed: " .. tostring(TD))
	end
end
add("Workspace.DalbitDetail: " .. tostring(workspace:FindFirstChild("DalbitDetail") ~= nil))
return table.concat(out, "\n")
