--!strict
-- The eating hints on this client (brief 74 item 14; Kit.Settings.Hints, Kit.Food.Eat.Hints): thin glue over HintRules
-- (which hint is due) and HintLabel (the pill beside its subject). It reads what the client knows: a food tool in the
-- hand (a Tool with Kit.Food.Tools.ToolAttr.Kind), whether it is a cooked piece (kind Piece with a grade, not Under), hot
-- (ToolAttr.HotUntil after the server's clock) and whether a lettuce leaf lies on the player's own plate (a table entry
-- whose Hand.ENTRY.Item is a Leaf and whose Seat the player sits in; looked for only while a cooked piece is out and the
-- Wrap hint is not seen). It asks again when the character's tool changes, a tool's attributes change, a table entry is
-- added and when the player's settings arrive, and once at the end of the hot time (one delay). A due hint stands beside
-- the tool (else the head) for Hints.Seconds, or until the tool goes; once shown it is marked seen through the settings'
-- remote (the hidden flag Hints.Seen[id], only-true; SHOW HINTS AGAIN clears them). Nothing shows before the settings
-- have loaded (the flags' attributes exist then) and never while photo mode is on. Hints never limit anything.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.HintClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HintClient.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local EatDepthNames = require("./EatDepthNames")
local Fusion = require("../Packages/Fusion")
local Hand = require("./Hand")
local HintLabel = require("./HintLabel")
local HintRules = require("./HintRules")
local HudText = require("../DalbitPlayer/HudText")
local PlayerNames = require("../DalbitPlayer/PlayerNames")
local Kit = require("../DalbitShared/Kit")
local Scope = require("./Scope")
local TableItems = require("./TableItems")

local player = Players.LocalPlayer
local peek = Fusion.peek
local H, TOOL = Kit.Settings.Hints, Kit.Food.Tools.ToolAttr
local E, T, D = Kit.Food.Eat, Kit.Food.Table, Kit.Food.Detail
local ROBLOX = table.freeze({ PlayerGui = "PlayerGui", Handle = "Handle", Head = "Head" })
local CLIENT = Kit.Settings.Client

local playerGui = player:WaitForChild(ROBLOX.PlayerGui)
local session: { [string]: boolean } = {} -- the hints shown this session, whatever the save does
local lifetime = Fusion.scoped(Fusion)
local connections = Scope.new() -- this script's connections, which last as long as it does
local hidden = lifetime:Value(player:GetAttribute(Kit.PhotoMode.Attribute) == true)
local ask: () -> () -- asks the rule again (below)
connections:add(player:GetAttributeChangedSignal(Kit.PhotoMode.Attribute):Connect(function()
	hidden:set(player:GetAttribute(Kit.PhotoMode.Attribute) == true)
	ask() -- a hint held back while photo mode was on is due again
end))

local function settingOf(flag: string): any
	return player:GetAttribute(CLIENT.Prefix .. flag)
end

-- the hints seen, from the settings' flags and this session; loaded once the flags' attributes are there
local function seenSet(): ({ [string]: boolean }, boolean)
	local seen: { [string]: boolean } = {}
	local loaded = true
	for _, id in H.Ids do
		local flag = settingOf(H.Seen[id])
		loaded = loaded and flag ~= nil
		seen[id] = flag == true or session[id] == true
	end
	return seen, loaded
end

-- the food tool in the hand now, nil with none (gear and no tool are not food)
local function toolOf(character: Model?): Tool?
	local found = if character ~= nil then character:FindFirstChildWhichIsA("Tool") else nil
	return if found ~= nil and found:GetAttribute(TOOL.Kind) ~= nil then found else nil
end

-- whether a leaf lies on a plate of the table the player sits at: an entry laid as a Leaf whose Seat is theirs
local function leafOnPlate(character: Model): boolean
	local food = workspace:FindFirstChild(E.WorkspaceFolder)
	if food == nil then
		return false
	end
	for _, rootName in { E.TablesFolder, T.SettingsFolder } do
		local root = food:FindFirstChild(rootName)
		for _, folder in if root ~= nil then root:GetChildren() else {} do
			for _, entry in TableItems.entries(folder) do
				local seat = TableItems.read(entry)[D.SeatRef]
				local occupant = if seat ~= nil then seat.Occupant else nil
				if
					entry:GetAttribute(Hand.ENTRY.Item) == Hand.ITEM.Leaf
					and occupant ~= nil
					and occupant.Parent == character
				then
					return true
				end
			end
		end
	end
	return false
end

local function deviceOf(): HintRules.Device
	return HintRules.device({
		touch = UserInputService.TouchEnabled,
		mouse = UserInputService.MouseEnabled,
		keyboard = UserInputService.KeyboardEnabled,
		gamepad = UserInputService.GamepadEnabled,
	})
end

type Shown = { scope: Fusion.Scope<typeof(Fusion)>, timer: thread? }
local shown: Shown? = nil
local measuring = false -- a hint's words are being measured (HudText.width yields): no second one starts meanwhile
local hotTimer: thread? = nil
local evaluate: () -> ()

local function clear()
	local now = shown
	if now ~= nil then
		shown = nil
		if now.timer ~= nil then
			task.cancel(now.timer)
		end
		Fusion.doCleanup(now.scope)
	end
end

local function mark(id: string)
	session[id] = true
	local remote = ReplicatedStorage:WaitForChild(PlayerNames.Folder):FindFirstChild(CLIENT.Remote)
	if remote == nil or not remote:IsA("RemoteEvent") then
		warn("HintClient: no " .. CLIENT.Remote .. " to mark " .. id .. ": the hint may show again in a later session")
		return
	end
	remote:FireServer(H.Seen[id], true)
end

local function show(id: string, tool: Tool, character: Model)
	clear()
	if peek(hidden) then
		return -- photo mode is on: not shown, so not marked seen; the end of photo mode asks again
	end
	local subject = tool:FindFirstChild(ROBLOX.Handle) or character:FindFirstChild(ROBLOX.Head)
	if subject == nil or not subject:IsA("BasePart") then
		warn("HintClient: no part to stand the " .. id .. " hint beside; it is not shown")
		return
	end
	local words = HintRules.text(id :: HintRules.HintId, deviceOf(), E.Hints)
	measuring = true
	local width = HudText.width(words, HudText.Size.Label, nil, HudText.Face.World)
	measuring = false
	if toolOf(character) ~= tool then
		return -- the tool went while the words were measured
	end
	local scope = Fusion.scoped(Fusion)
	HintLabel.Label(scope, { adornee = subject, parent = playerGui, text = words, width = width, hidden = hidden })
	mark(id)
	shown = {
		scope = scope,
		timer = task.delay(H.Seconds, function()
			clear()
			ask() -- the next hint that is due, if any, shows now
		end),
	}
end

function evaluate()
	local character = player.Character
	local tool = toolOf(character)
	if character == nil or tool == nil then
		clear()
		return
	end
	local seen, loaded = seenSet()
	if not loaded then
		return
	end
	local serverNow = workspace:GetServerTimeNow()
	local hotUntil = tool:GetAttribute(TOOL.HotUntil)
	local grade = tool:GetAttribute(TOOL.Grade)
	local cooked = tool:GetAttribute(TOOL.Kind) == Hand.ITEM.Piece
		and type(grade) == "string"
		and grade ~= EatDepthNames.GRADE.Under
	local hot = type(hotUntil) == "number" and hotUntil > serverNow
	if hotTimer ~= nil then
		task.cancel(hotTimer)
		hotTimer = nil
	end
	if hot then
		hotTimer = task.delay((hotUntil :: number) - serverNow, evaluate)
	end
	local id = HintRules.due({
		toolOut = true,
		cookedPiece = cooked,
		hot = hot,
		leafOnPlate = cooked and not seen[EatDepthNames.HINT.Wrap] and leafOnPlate(character),
	}, seen)
	if id ~= nil and shown == nil and not measuring then
		show(id, tool, character)
	end
end

-- one evaluation per burst of changes
local pending = false
function ask()
	if pending then
		return
	end
	pending = true
	task.defer(function()
		pending = false
		evaluate()
	end)
end

local watching = Scope.new() -- the connections of the tool in the hand
local function watchTool(character: Model)
	watching:clean()
	local tool = toolOf(character)
	if tool ~= nil then
		watching:add(tool.AttributeChanged:Connect(ask))
	end
	ask()
end

local function onCharacter(character: Model)
	watchTool(character)
	connections:add(character.ChildAdded:Connect(function()
		watchTool(character)
	end))
	connections:add(character.ChildRemoved:Connect(function()
		watchTool(character)
	end))
end

connections:add(player.CharacterAdded:Connect(onCharacter))
if player.Character ~= nil then
	onCharacter(player.Character)
end
for _, id in H.Ids do
	connections:add(player:GetAttributeChangedSignal(CLIENT.Prefix .. H.Seen[id]):Connect(function()
		if settingOf(H.Seen[id]) == false then
			session[id] = nil -- SHOW HINTS AGAIN cleared the flag: this session's mark goes too
		end
		ask()
	end))
end
connections:add(workspace.DescendantAdded:Connect(function(added: Instance)
	if added:IsA("Configuration") then
		ask() -- a table entry may be a leaf on the player's plate
	end
end))
