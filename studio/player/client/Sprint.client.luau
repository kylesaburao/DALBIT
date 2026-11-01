--!strict
-- Sprint on the local player's character, the one writer of its Humanoid's WalkSpeed: while LeftShift or RightShift is
-- held, or the touch disc is on, the WalkSpeed is the base times SprintScale (Kit.Player.SprintScale, published by the
-- server script on ReplicatedStorage.DalbitPlayer.Config), and the base otherwise (SprintRules.target). The base is the
-- WalkSpeed the Humanoid has at spawn; while the character's Kit.Food.Tipsy.LevelAttribute shows the wobbly walk
-- (Tipsy.effects' Walk, contract C5) it is the wobbly walk's speed for the rig's height (Tipsy.walkSpeed), so the walk
-- staggers with its feet planted and sprint scales it as it scales the base (TipsyWalk plays the walk at the rate the
-- actual WalkSpeed gives). The level's attribute signal, the inputs, sitting and the WalkSpeed's own signal recompute
-- it. It yields to other systems: a Shift the chat or a TextBox took is ignored, sprint doesn't start (or ends) while
-- seated, and it writes only while the WalkSpeed is still the value it last set or the spawn base (SprintRules.write),
-- so a lift, seat or cutscene that set its own keeps it until it puts one of those back. Bound again on each spawn; its
-- connections last one character. NPCs are untouched: only the LocalPlayer's character.
-- The touch disc (phase 5q, README section 29): on a touch screen whose last input was a touch, a disc in the house UI
-- kit's look (ReplicatedStorage.DalbitDisplay, Kit.Display: black glass, a ring lit while on, its word SprintLabel
-- through HudText, Primary while on and Secondary at rest)
-- stands SprintDiscGap of the jump button's size left of Roblox's jump button (PlayerGui.TouchGui's JumpButton),
-- centred on it, SprintDiscShare of its size across; with no jump button to measure, where Roblox's small-screen one
-- stands (SprintJumpSize, SprintJumpRight, SprintJumpBottom). A tap turns sprint on or off as a held Shift does, by
-- the same start and stop and the same seated rule; a respawn turns it off. Hidden on keyboards, mice and gamepads.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.Sprint. Mirror of
-- studio/player/client/Sprint.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- the shared modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local this = script
local folder = this.Parent
local player = Players.LocalPlayer
local PlayerNames = require("./PlayerNames")
local NAMES = require("./SprintNames")
local ROBLOX = PlayerNames.Roblox
local SHARED = PlayerNames.Shared
-- the Dalbit tree's names (the shared Kit's folder and module, the house UI kit's folder)
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local config = folder:WaitForChild(PlayerNames.Config.Player)
local function cfg(name: string): any
	return config:GetAttribute(name)
end
local scale: number = cfg("SprintScale")
local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
local Tipsy = require("./Tipsy")
local SprintRules = require("./SprintRules")
local TIPSY = Kit.Food.Tipsy
local LEVEL: string = TIPSY.LevelAttribute

local KEYS = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift }
local TOUCH = "Touch" -- the touch disc's entry among the held keys while it is on
local toggleTouch: (() -> ())? = nil -- the bound character's toggle, nil between characters
local showTouch: (boolean) -> () -- lights the disc's ring (set below)

local connections: { RBXScriptConnection } = {}
local function unbind()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	toggleTouch = nil
	showTouch(false)
end

-- the wobbly walk's speed for a rig of hipHeight while `level` (the attribute's value) shows it, else nil
local function tipsySpeed(value: any, hipHeight: number): number?
	local level = if type(value) == "number" then value else 0
	if not Tipsy.effects(TIPSY, level, false).Walk then
		return nil
	end
	return Tipsy.walkSpeed(TIPSY, Tipsy.heightScale(TIPSY, hipHeight))
end

local function bind(character: Model)
	unbind()
	local humanoid = character:WaitForChild(ROBLOX.Humanoid) :: Humanoid
	local spawnBase = humanoid.WalkSpeed
	local lastSet = spawnBase -- the WalkSpeed sprint last set, as the Humanoid reads it back
	local down: { [any]: boolean? } = {}

	-- the one write: the target for the inputs, the seat and the level, if the WalkSpeed is still sprint's
	local function apply()
		local sprinting = next(down) ~= nil and humanoid.SeatPart == nil
		local tipsy = tipsySpeed(character:GetAttribute(LEVEL), humanoid.HipHeight)
		local target = SprintRules.target(spawnBase, tipsy, sprinting, scale)
		local value = SprintRules.write(humanoid.WalkSpeed, lastSet, spawnBase, target)
		if value ~= nil then
			humanoid.WalkSpeed = value
			lastSet = humanoid.WalkSpeed
		end
	end
	local function clear()
		table.clear(down)
		apply()
		showTouch(false)
	end
	toggleTouch = function()
		down[TOUCH] = if down[TOUCH] == true then nil else true
		apply()
		showTouch(down[TOUCH] == true)
	end

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if not processed and table.find(KEYS, input.KeyCode) ~= nil then
				down[input.KeyCode] = true
				apply()
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input)
			if down[input.KeyCode] == true then
				down[input.KeyCode] = nil
				apply()
			end
		end)
	)
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(clear))
	table.insert(connections, humanoid.Seated:Connect(apply))
	table.insert(connections, humanoid.Died:Connect(clear))
	table.insert(connections, character:GetAttributeChangedSignal(LEVEL):Connect(apply))
	-- another system putting sprint's value (or the spawn base) back hands the WalkSpeed back to sprint
	table.insert(connections, humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(apply))
	table.insert(connections, humanoid:GetPropertyChangedSignal("HipHeight"):Connect(apply))
	apply()
end

-- ---------------------------------------------------------------- the touch disc
local look = ReplicatedStorage:WaitForChild(P.Display) -- Kit.Display, the house UI kit
local HudText = require("./HudText")
local function kit(name: string): any
	return look:GetAttribute(name)
end
local gui = Instance.new("ScreenGui")
gui.Name = NAMES.Gui.Screen
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.None -- screen px; the jump button is placed from AbsolutePositions
gui.Enabled = false
-- its word through HudText, scaled to the disc (sized from the jump button in screen px, not the spacing system)
local disc = HudText.new("TextButton", nil, { text = cfg("SprintLabel"), scaled = true })
disc.Name = NAMES.Gui.Disc
disc.AnchorPoint = Vector2.new(1, 0.5)
disc.BackgroundColor3 = kit("Glass")
disc.BackgroundTransparency = kit("GlassTransparency")
disc.BorderSizePixel = 0
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0.5, 0)
round.Parent = disc
local textPad = Instance.new("UIPadding") -- the word clear of the round edge
local inset = UDim.new(1 - cfg("SprintDiscShare"), 0)
textPad.PaddingLeft, textPad.PaddingRight, textPad.PaddingTop, textPad.PaddingBottom = inset, inset, inset, inset
textPad.Parent = disc
local ring = Instance.new("UIStroke")
ring.Thickness = kit("RingWidth")
ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
ring.Parent = disc
disc.Parent = gui
showTouch = function(on: boolean)
	ring.Color = if on then kit("RingLit") else kit("Ring")
	ring.Transparency = if on then 0 else kit("RingTransparency")
	HudText.role(disc, if on then "Primary" else "Secondary")
end
showTouch(false)

-- the script's own connections: they last as long as the LocalPlayer does
local scriptConnections: { RBXScriptConnection } = {}
table.insert(
	scriptConnections,
	disc.Activated:Connect(function()
		if toggleTouch ~= nil then
			toggleTouch()
		end
	end)
)

-- the jump button, once the touch controls have made it
local function jumpButton(): GuiObject?
	local playerGui = player:FindFirstChildOfClass(ROBLOX.PlayerGui)
	local touch = if playerGui ~= nil then playerGui:FindFirstChild(ROBLOX.TouchGui) else nil
	local button = if touch ~= nil then touch:FindFirstChild(ROBLOX.JumpButton, true) else nil
	return if button ~= nil and button:IsA("GuiObject") then button else nil
end

-- beside the jump button: left of it by SprintDiscGap of its size, centred on it
local watchedJump: GuiObject? = nil
local jumpConnections: { RBXScriptConnection } = {}
local function place()
	local jump = jumpButton()
	local size, right, middle
	if jump ~= nil then
		size = jump.AbsoluteSize.Y
		local at = jump.AbsolutePosition - gui.AbsolutePosition
		right, middle = at.X, at.Y + size / 2
		if jump ~= watchedJump then
			watchedJump = jump
			for _, c in jumpConnections do
				c:Disconnect()
			end
			table.clear(jumpConnections)
			table.insert(jumpConnections, jump:GetPropertyChangedSignal("AbsolutePosition"):Connect(place))
			table.insert(jumpConnections, jump:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))
		end
	else
		local screen = gui.AbsoluteSize
		size = cfg("SprintJumpSize")
		right = screen.X - cfg("SprintJumpRight") - size
		middle = screen.Y - cfg("SprintJumpBottom") - size / 2
	end
	local d = size * cfg("SprintDiscShare")
	disc.Size = UDim2.fromOffset(d, d)
	disc.Position = UDim2.fromOffset(right - size * cfg("SprintDiscGap"), middle)
end

-- shown on a touch screen while the last input is a touch
local function visible()
	local touching = UserInputService.TouchEnabled and UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	if touching then
		place()
	end
	gui.Enabled = touching
end
local playerGui = player:WaitForChild(ROBLOX.PlayerGui)
gui.Parent = playerGui
table.insert(scriptConnections, UserInputService.LastInputTypeChanged:Connect(visible))
table.insert(scriptConnections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(visible))
table.insert(
	scriptConnections,
	playerGui.DescendantAdded:Connect(function(inst)
		if inst.Name == ROBLOX.JumpButton then
			visible()
		end
	end)
)
visible()

table.insert(scriptConnections, player.CharacterAdded:Connect(bind))
table.insert(scriptConnections, player.CharacterRemoving:Connect(unbind))
table.insert(
	scriptConnections,
	this.Destroying:Connect(function()
		for _, c in scriptConnections do
			c:Disconnect()
		end
		for _, c in jumpConnections do
			c:Disconnect()
		end
		unbind()
	end)
)
local character = player.Character
if character ~= nil then
	task.spawn(bind, character)
end
