-- Sprint on the local player's character: while LeftShift or RightShift is held, or the touch disc is on, the
-- Humanoid's WalkSpeed is the base times SprintScale (Kit.Player.SprintScale, published by the server script on
-- ReplicatedStorage.DalbitPlayer.Config). The base is the WalkSpeed the Humanoid has at spawn. It yields to other
-- systems: a Shift the chat or a TextBox took is ignored, sprint doesn't start (or ends) while seated, and the release
-- restores the base only if WalkSpeed is still the value sprint set, so a lift, seat or cutscene that set its own keeps
-- it. Bound again on each spawn; its connections last one character. NPCs are untouched: only the LocalPlayer's
-- character.
-- The touch disc (phase 5q, README section 28): on a touch screen whose last input was a touch, a disc in the house UI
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

local player = Players.LocalPlayer
local config = script.Parent:WaitForChild("Config")
local function cfg(name: string): any
	return config:GetAttribute(name)
end
local scale: number = cfg("SprintScale")

local KEYS = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift }
local TOUCH = "Touch" -- the touch disc's entry among the held keys while it is on
local toggleTouch: (() -> ())? = nil -- the bound character's toggle, nil between characters
local showTouch: (boolean) -> () -- lights the disc's ring (set below)

local connections = {}
local function unbind()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	toggleTouch = nil
	showTouch(false)
end

local function bind(character: Model)
	unbind()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local base = humanoid.WalkSpeed
	local sprinting: number? = nil -- the WalkSpeed sprint set, as the Humanoid reads it back; nil when not sprinting
	local down = {}

	local function start()
		-- only from the base: a WalkSpeed another system set isn't sprint's to scale
		if sprinting or humanoid.SeatPart or humanoid.WalkSpeed ~= base then
			return
		end
		humanoid.WalkSpeed = base * scale
		sprinting = humanoid.WalkSpeed
	end
	local function stop()
		if sprinting and humanoid.WalkSpeed == sprinting then
			humanoid.WalkSpeed = base
		end
		sprinting = nil
	end
	local function clear()
		table.clear(down)
		stop()
		showTouch(false)
	end
	toggleTouch = function()
		if down[TOUCH] then
			down[TOUCH] = nil
			if next(down) == nil then
				stop()
			end
		else
			down[TOUCH] = true
			start()
		end
		showTouch(down[TOUCH] == true)
	end

	table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and table.find(KEYS, input.KeyCode) then
			down[input.KeyCode] = true
			start()
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if down[input.KeyCode] then
			down[input.KeyCode] = nil
			if next(down) == nil then
				stop()
			end
		end
	end))
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(clear))
	table.insert(connections, humanoid.Seated:Connect(function(active)
		if active then
			stop()
		elseif next(down) ~= nil then
			start()
		end
	end))
	table.insert(connections, humanoid.Died:Connect(clear))
end

-- ---------------------------------------------------------------- the touch disc
local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local HudText = require(script.Parent:WaitForChild("HudText"))
local function kit(name: string): any
	return look:GetAttribute(name)
end
local gui = Instance.new("ScreenGui")
gui.Name = "SprintTouch"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.None -- screen px; the jump button is placed from AbsolutePositions
gui.Enabled = false
-- its word through HudText, scaled to the disc (sized from the jump button in screen px, not the spacing system)
local disc = HudText.new("TextButton", nil, { text = cfg("SprintLabel"), scaled = true })
disc.Name = "Sprint"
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
disc.Activated:Connect(function()
	if toggleTouch then
		toggleTouch()
	end
end)

-- the jump button, once the touch controls have made it
local function jumpButton(): GuiObject?
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local touch = playerGui and playerGui:FindFirstChild("TouchGui")
	local button = touch and touch:FindFirstChild("JumpButton", true)
	return if button and button:IsA("GuiObject") then button else nil
end

-- beside the jump button: left of it by SprintDiscGap of its size, centred on it
local watchedJump: GuiObject? = nil
local function place()
	local jump = jumpButton()
	local size, right, middle
	if jump then
		size = jump.AbsoluteSize.Y
		local at = jump.AbsolutePosition - gui.AbsolutePosition
		right, middle = at.X, at.Y + size / 2
		if jump ~= watchedJump then
			watchedJump = jump
			jump:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
			jump:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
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
UserInputService.LastInputTypeChanged:Connect(visible)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(visible)
gui.Parent = player:WaitForChild("PlayerGui")
gui.Parent.DescendantAdded:Connect(function(inst)
	if inst.Name == "JumpButton" then
		visible()
	end
end)
visible()

player.CharacterAdded:Connect(bind)
player.CharacterRemoving:Connect(unbind)
if player.Character then
	task.spawn(bind, player.Character)
end
