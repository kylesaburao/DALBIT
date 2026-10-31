-- datamodel Server, Play. Counts the house's guests and the food tables per floor. Run after the house has filled (see
-- the runbook's wait). Pass: guests at least Kit.Npc.ThinFloor, at least half seated, and tables with entries on both
-- 150 and 151.
local Kit = require(game.ServerStorage.DalbitBuild.Kit)
local N = Kit.Npc
local function floorOf(y)
	local best, bestD = nil, math.huge
	for key, f in Kit.Lifts.Floors do
		local d = math.abs(y - (Kit.Y0 + f.z))
		if d < bestD then
			best, bestD = key, d
		end
	end
	return best
end
local per = {}
local function floor(key)
	per[key] = per[key] or { guests = 0, seated = 0, bodies = 0 }
	return per[key]
end
local house = workspace:FindFirstChild("DalbitHouse")
local total = 0
for _, m in if house then house:GetChildren() else {} do
	local h = m:FindFirstChildOfClass("Humanoid")
	if h and h.RootPart then
		local f = floor(floorOf(h.RootPart.Position.Y))
		f.bodies += 1
		total += 1
		if h.SeatPart then
			f.seated += 1
		end
	end
end
local crowd = workspace:FindFirstChild(N.CrowdFolder)
local out = {}
table.insert(out, ("DalbitHouse bodies %d (staff included); ceiling %d, floor %d; crowd folder bodies %d"):format(total,
	math.max(N.ThinFloor, N.Cap - #game.Players:GetPlayers() * N.ThinPerPlayer), N.ThinFloor, crowd and #crowd:GetChildren() or 0))
for key, f in per do
	table.insert(out, ("  floor %s: %d bodies, %d seated"):format(key, f.bodies, f.seated))
end
local food = workspace:FindFirstChild(Kit.Food.Eat.WorkspaceFolder)
for _, name in { Kit.Food.Eat.TablesFolder, Kit.Food.Table.SettingsFolder, Kit.Food.Eat.GrillsFolder } do
	local root = food and food:FindFirstChild(name)
	local byFloor, entries = {}, 0
	for _, t in if root then root:GetChildren() else {} do
		local fl = t:GetAttribute(Kit.Food.Detail.Attr.Floor) or "?"
		byFloor[fl] = (byFloor[fl] or 0) + 1
		entries += #t:GetChildren()
	end
	local parts = {}
	for fl, c in byFloor do
		table.insert(parts, fl .. "=" .. c)
	end
	table.insert(out, ("%s: table folders by floor {%s}, children %d"):format(name, table.concat(parts, " "), entries))
end
return table.concat(out, "\n")
