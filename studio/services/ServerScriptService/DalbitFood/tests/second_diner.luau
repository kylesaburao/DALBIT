-- The scripted second diner for the 6b1 Play gate (decision 9: the toast "testable with a scripted second diner in
-- Play"; the user does no manual tests). A script body a Play-run subagent pastes into the Server command bar (Studio
-- MCP execute_luau, server side, during Play) once the one real player sits at a grill table: it seats an R15 dummy
-- (no Player, so Eat treats it as an NPC diner) on a free seat at the player's table, puts a glass in its hand through
-- the live Eat (ServerStorage.DalbitFood.EatCall: a command-bar require is not the game's), gives the player a glass
-- too when they hold none, and, with START_TOAST, starts the toast from the player as their ToastKey would.
-- The glasses come from the live setting (Workspace.DalbitFood/Tables/<key>, FoodKind Glass); where it has no free
-- one, a soju glass is built (FoodModels.sojuGlass) on the table between the seat and the grill.
--
-- What the run should observe (the checklist):
--  1. The output prints the table key, "SecondDiner" seated, and both diners' HeldKind = Glass. The dummy's glass
--     (Model "Held" under SecondDiner) sits in its right hand; the player's in theirs.
--  2. The toast: press Kit.Food.Eat.ToastKey (T) as the player (user_keyboard_input with the game focused), or run this
--     again with START_TOAST = true. About ToastLead (1.5 s) later both raise their glasses together: the player's
--     Toast on their own Animator while seated, the dummy's on the server. One capture at the cue shows both arms up.
--  3. One clink: on the client a Part "ToastClink" appears in Workspace for Clink.life seconds at the two diners'
--     centre with an AudioPlayer (Clink.id) playing; there is one, not one per member.
--  4. A sip and a put-back: a click (or EatCall "sip") lowers the player's glass (Fill 0.5 for a soju glass) and plays
--     Drink; DropKey (R) puts it back on the table where it was picked up, HeldKind cleared.
--  5. A pour: with a bottle on the table, EatCall "pour" (SecondDiner, the player's glass) fills it (Fill 1), the
--     dummy plays Pour, the bottle drops a shot.
--  6. F9 clean on the server and the client. Last, remove the dummy (SecondDiner:Destroy()): its glass goes back.
local START_TOAST = false -- true: start the toast from the player now (the server's side of their ToastKey)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage.DalbitBuild.Kit)
local V = Kit.Food.Eat
local call = ServerStorage:WaitForChild(V.ServerFolder):WaitForChild(V.CallName) :: BindableFunction

local player = Players:GetPlayers()[1]
assert(player and player.Character, "second_diner: no player in Play")
local humanoid = player.Character:FindFirstChildOfClass("Humanoid") :: Humanoid
local seat = humanoid and humanoid.SeatPart
assert(seat, "second_diner: seat the player at a grill table first")
local key, seats = call:Invoke("seatInfo", seat)
assert(key, "second_diner: the player's seat is not at a grill table (Tables.ofSeat)")
print("second_diner: table", key)

-- the dummy on a free seat at that table (an existing one is reused)
local dummy = workspace:FindFirstChild("SecondDiner")
if not dummy then
	local free = nil
	for _, s in seats do
		if s ~= seat and not s.Occupant then
			free = s
			break
		end
	end
	assert(free, "second_diner: no free seat at " .. key)
	dummy = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	dummy.Name = "SecondDiner"
	dummy:PivotTo(free.CFrame + Vector3.yAxis * dummy:GetExtentsSize().Y / 2)
	dummy.Parent = workspace
	free:Sit(dummy:FindFirstChildOfClass("Humanoid"))
	task.wait(0.5)
end
local dummyHumanoid = dummy:FindFirstChildOfClass("Humanoid") :: Humanoid
print("second_diner: SecondDiner seated:", dummyHumanoid.SeatPart ~= nil)

-- a free glass at the table nearest the diner, or one built on the table in front of them
local function tableFolder(): Folder
	local food = workspace:FindFirstChild(V.WorkspaceFolder)
	if not food then
		food = Instance.new("Folder")
		food.Name = V.WorkspaceFolder
		food.Parent = workspace
	end
	local tables = food:FindFirstChild(V.TablesFolder)
	if not tables then
		tables = Instance.new("Folder")
		tables.Name = V.TablesFolder
		tables.Parent = food
	end
	local mine = tables:FindFirstChild(key)
	if not mine then
		mine = Instance.new("Folder")
		mine.Name = key
		mine.Parent = tables
	end
	return mine
end

local function glassFor(diner: Model): Model
	local root = diner:FindFirstChild("HumanoidRootPart") :: BasePart
	local best, bestD = nil, V.Reach
	for _, d in tableFolder():GetDescendants() do
		if d:IsA("Model") and d:GetAttribute(V.KindAttribute) == "Glass" and d.Name ~= V.HeldName then
			local dist = (d:GetPivot().Position - root.Position).Magnitude
			if dist < bestD then
				best, bestD = d, dist
			end
		end
	end
	if best then
		return best
	end
	local grill = nil
	for _, part in CollectionService:GetTagged(V.GrillTag) do
		if part:GetAttribute(V.GrillKeyAttribute) == key then
			grill = part
		end
	end
	assert(grill, "second_diner: no grill Part for " .. key)
	local FoodModels = require(ServerScriptService.DalbitFood.FoodModels)
	local built = FoodModels.sojuGlass(tableFolder(), 0, 0, 0, 0)
	local m = built.model
	local seatAt = (diner:FindFirstChildOfClass("Humanoid") :: Humanoid).SeatPart.Position
	local top = grill.Position.Y + grill.Size.Y / 2
	local mid = seatAt:Lerp(grill.Position, 0.5)
	m:PivotTo(CFrame.new(mid.X, top, mid.Z))
	m:SetAttribute(V.KindAttribute, "Glass")
	m:SetAttribute(V.ItemAttribute, "SOJU")
	m:SetAttribute(V.FillAttribute, 1)
	return m
end

local function give(diner: Model)
	if diner:GetAttribute(V.HeldKindAttribute) == "Glass" then
		return
	end
	if diner:GetAttribute(V.HeldKindAttribute) ~= nil then
		call:Invoke("drop", diner)
	end
	print("second_diner: pick", diner.Name, call:Invoke("pick", diner, glassFor(diner)))
end

give(dummy)
give(player.Character)
print("second_diner: HeldKind", "SecondDiner =", dummy:GetAttribute(V.HeldKindAttribute), "player =",
	player.Character:GetAttribute(V.HeldKindAttribute))

if START_TOAST then
	print("second_diner: toast", call:Invoke("toast", player.Character))
end
