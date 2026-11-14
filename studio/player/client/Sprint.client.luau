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
-- The touch disc (phase 5q, README section 29; the HUD spec's panel 16): on a touch screen whose last input was a
-- touch, the house icon disc (EdgeDisc: the glass face, a ring, the run icon, icon-only; SprintLabel is its hover
-- label), lit while sprint is on, Kit.Display.ButtonSize across at the HUD scale (SettingsRules.scale of the screen's
-- height), stands SprintDiscGap of the jump button's size left of Roblox's jump button (PlayerGui.TouchGui's
-- JumpButton, which stays Roblox's), centred on it; with no jump button to measure, where Roblox's small-screen one
-- stands (SprintJumpSize, SprintJumpRight, SprintJumpBottom; EdgeSlot.jumpRule). While it shows, the jump button's box
-- (that measured one, else the rule's) is the LocalPlayer attribute Kit.Display.EdgeJumpAttribute, a Rect in absolute
-- GUI px, which the right-edge discs stand over (EdgeSlot); nil off touch. A tap turns sprint on or off as a held Shift
-- does, by the same start and stop and the same seated rule; a respawn turns it off. Hidden on keyboards, mice and
-- gamepads, and while a panel covers the rail (Kit.Display.EdgeCoverAttribute) or the hall DJ panel is open (Kit.Display.EdgeOpenAttribute
-- names Kit.Display.EdgeDecks), so nothing overlaps it (EdgeSlot.clear; brief 61 items 155.2 and 158); hiding it turns its sprint
-- off. Photo mode (Kit.PhotoMode.Attribute) turning off puts it back as the last
-- input says. The screen and its touch are HudViewport's (Studio's phone override). While an edge panel covers the rail
-- on a phone (Kit.Display.EdgeCoverAttribute set: the DJ panel, the DJ LINE panel; brief 61 items 158 and 165.4) the
-- Humanoid's Jumping state is also off, which hides the touch jump button (as photo mode does); the thumbstick stays, so
-- the player still walks. Both come back as they were when it clears.
-- The disc shows only while the Humanoid's Jumping state is on (SprintRules.disc), the condition Roblox's touch jump
-- button follows, read on each Humanoid.StateEnabledChanged of Jumping: whatever hides the jump hides RUN with it (a
-- sky car's locked seat, the boards' R9; the rail's cover above; photo mode), and RUN is back once jumping is (the seat
-- unlocked or left, a death's release, a respawn's new Humanoid; no character reads as jumping on).
-- The open edge panel's published box (EdgeBox, the panel Kit.Display.EdgeOpenAttribute names) hides the disc wherever
-- it meets it, and hiding it turns its sprint off (EdgeBox.clearOf: the compact MOON panel on a phone reaches over it;
-- board-check R3-7).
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
local ATTR = NAMES.Attr
local scale: number = cfg(ATTR.SprintScale)
local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
local Tipsy = require("./Tipsy")
local SprintRules = require("./SprintRules")
local HudViewport = require("./HudViewport")
local TIPSY = Kit.Food.Tipsy
local LEVEL: string = TIPSY.LevelAttribute
local PHOTO: string = Kit.PhotoMode.Attribute -- the LocalPlayer's, true while photo mode is on
local COVER: string = Kit.Display.EdgeCoverAttribute -- the LocalPlayer's: the disc a panel covering the rail keeps

local KEYS = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift }
local TOUCH = "Touch" -- the touch disc's entry among the held keys while it is on
local toggleTouch: (() -> ())? = nil -- the bound character's toggle, nil between characters
local coverJump: (() -> ())? = nil -- the bound character's: the jump follows the rail's cover
local releaseTouch: (() -> ())? = nil -- the bound character's: turns the touch disc's sprint off
local showTouch: (boolean) -> () -- lights the disc's ring (set below)
local showDisc: (() -> ())? = nil -- shows or hides the disc by its rule (set below)
local jumper: Humanoid? = nil -- the bound character's Humanoid, whose Jumping state the disc follows

local connections: { RBXScriptConnection } = {}
local function unbind()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	toggleTouch, releaseTouch, coverJump = nil, nil, nil
	jumper = nil
	showTouch(false)
	if showDisc ~= nil then
		showDisc()
	end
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
	releaseTouch = function()
		if down[TOUCH] == true then
			down[TOUCH] = nil
			apply()
			showTouch(false)
		end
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
	-- the disc follows the Humanoid's Jumping state, as the touch jump button does
	jumper = humanoid
	table.insert(
		connections,
		humanoid.StateEnabledChanged:Connect(function(state: Enum.HumanoidStateType)
			if state == Enum.HumanoidStateType.Jumping and showDisc ~= nil then
				showDisc()
			end
		end)
	)
	-- the rail's cover on a phone turns the jump off (its touch button hides) and back to what it was
	local jumpWas: boolean? = nil
	local function followCover()
		local covered = player:GetAttribute(COVER) ~= nil and HudViewport.touch(UserInputService.TouchEnabled)
		if covered and jumpWas == nil then
			jumpWas = humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		elseif not covered and jumpWas ~= nil then
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, jumpWas)
			jumpWas = nil
		end
	end
	coverJump = followCover
	followCover()
	apply()
	if showDisc ~= nil then
		showDisc()
	end
end

-- ---------------------------------------------------------------- the touch disc
local EdgeDisc = require("./EdgeDisc")
local HudIcons = require("./HudIcons")
local HudLook = require("./HudLook")
local SettingsRules = require("./SettingsRules")
local EdgeSlot = require("./EdgeSlot")
local JUMP: string = Kit.Display.EdgeJumpAttribute -- the LocalPlayer's: the jump button's box while touch shows
local OPEN: string = Kit.Display.EdgeOpenAttribute -- the LocalPlayer's: the edge panel open
local DECKS: string = Kit.Display.EdgeDecks -- the hall DJ panel's name among the edge panels
-- Roblox's small-screen jump button, where there is none to measure (Kit.Player's, published on the Config)
local JUMP_RULE: EdgeSlot.JumpRule = {
	SprintJumpSize = cfg(ATTR.SprintJumpSize),
	SprintJumpRight = cfg(ATTR.SprintJumpRight),
	SprintJumpBottom = cfg(ATTR.SprintJumpBottom),
}
local gui = Instance.new("ScreenGui")
gui.Name = NAMES.Gui.Screen
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.None -- screen px; the jump button is placed from AbsolutePositions
gui.Enabled = false
-- the run icon disc, lit while sprint is on; sized in screen px by place
local disc = EdgeDisc.new(gui, {
	name = NAMES.Gui.Disc,
	icon = HudIcons.Name.run,
	label = cfg(ATTR.SprintLabel),
	onActivated = function()
		if toggleTouch ~= nil then
			toggleTouch()
		end
	end,
})
disc.root.AnchorPoint = Vector2.new(1, 0.5)
showTouch = function(on: boolean)
	EdgeDisc.lit(disc, on)
end
showTouch(false)

-- the script's own connections: they last as long as the LocalPlayer does
local scriptConnections: { RBXScriptConnection } = {}

-- the jump button, once the touch controls have made it
local function jumpButton(): GuiObject?
	local playerGui = player:FindFirstChildOfClass(ROBLOX.PlayerGui)
	local touch = if playerGui ~= nil then playerGui:FindFirstChild(ROBLOX.TouchGui) else nil
	local button = if touch ~= nil then touch:FindFirstChild(ROBLOX.JumpButton, true) else nil
	return if button ~= nil and button:IsA("GuiObject") then button else nil
end

-- beside the jump button: left of it by SprintDiscGap of its size, centred on it; its box published for the right-edge
-- discs that stand over it (Kit.Display.EdgeJumpAttribute, absolute GUI px)
local watchedJump: GuiObject? = nil
local jumpConnections: { RBXScriptConnection } = {}
local function place()
	local jump = jumpButton()
	local screen = HudViewport.area(gui)
	local size, right, middle
	if jump ~= nil then
		size = jump.AbsoluteSize.Y
		local at = jump.AbsolutePosition - gui.AbsolutePosition
		right, middle = at.X, at.Y + size / 2
		local corner = jump.AbsolutePosition + jump.AbsoluteSize
		player:SetAttribute(JUMP, Rect.new(jump.AbsolutePosition, corner))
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
		local origin = gui.AbsolutePosition
		local rule = EdgeSlot.jumpRule(screen.X, screen.Y, JUMP_RULE)
		size = rule.size
		right, middle = rule.x, rule.y + size / 2
		local at = origin + Vector2.new(rule.x, rule.y)
		player:SetAttribute(JUMP, Rect.new(at, at + Vector2.new(size, size)))
	end
	local d = HudLook.number(HudLook.Name.ButtonSize) * SettingsRules.scale(screen.Y, Kit.Display)
	disc.root.Size = UDim2.fromOffset(d, d)
	disc.root.Position = UDim2.fromOffset(right - size * cfg(ATTR.SprintDiscGap), middle)
end

-- whether the bound Humanoid's Jumping state is on (no character: on)
local function canJump(): boolean
	local h = jumper
	return h == nil or h:GetStateEnabled(Enum.HumanoidStateType.Jumping)
end

-- shown by SprintRules.disc: on a touch screen while the last input is a touch, EdgeSlot.clear allows and the jump is
-- on; hiding it turns its sprint off, so no sprint stays on without its disc to turn it off. The rail's cover sets the
-- jump first, so the rule reads the jump as the cover leaves it
local function visible()
	if coverJump ~= nil then
		coverJump()
	end
	local touching = HudViewport.touch(
		UserInputService.TouchEnabled and UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	)
	local clear = EdgeSlot.clear(NAMES.Gui.Disc, player:GetAttribute(COVER), player:GetAttribute(OPEN), DECKS)
	local shown = SprintRules.disc(touching, clear, canJump())
	if touching then
		place() -- the jump button's box stays published while the disc hides: the rail stands over the jump button
	else
		player:SetAttribute(JUMP, nil) -- off touch: the edge discs stand on the screen's middle again
	end
	if not shown and releaseTouch ~= nil then
		releaseTouch()
	end
	gui.Enabled = shown
end
showDisc = visible
local playerGui = player:WaitForChild(ROBLOX.PlayerGui)
gui.Parent = playerGui
HudViewport.confine(gui)
table.insert(scriptConnections, UserInputService.LastInputTypeChanged:Connect(visible))
for _, c in HudViewport.watch(visible) do
	table.insert(scriptConnections, c)
end
table.insert(scriptConnections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(visible))
-- photo mode turns every HUD off and back on as it found them: when it ends, the disc is put back as the last input
-- says (it may have changed meanwhile)
table.insert(scriptConnections, player:GetAttributeChangedSignal(PHOTO):Connect(visible))
table.insert(scriptConnections, player:GetAttributeChangedSignal(COVER):Connect(visible))
table.insert(scriptConnections, player:GetAttributeChangedSignal(OPEN):Connect(visible))
table.insert(
	scriptConnections,
	playerGui.DescendantAdded:Connect(function(inst)
		if inst.Name == ROBLOX.JumpButton then
			visible()
		end
	end)
)
visible()

-- the disc hides where the open edge panel's box meets it (EdgeBox.clearOf), turning its sprint off
local EdgeBox = require("./EdgeBox")
local OPEN_PANEL: string = Kit.Display.EdgeOpenAttribute -- the LocalPlayer's: the edge panel open
local BOX_PREFIX: string = Kit.Display.EdgeBoxAttribute -- each edge panel's box: this and its name (EdgeBox.name)
local DISC_PLACE = { "AbsolutePosition", "AbsoluteSize" } -- the disc's properties that move its box
local function clearOfPanel()
	local open = player:GetAttribute(OPEN_PANEL)
	local box = if type(open) == "string"
		then EdgeBox.read(player, EdgeBox.name(BOX_PREFIX, open), Vector2.zero)
		else nil
	local at, size = disc.root.AbsolutePosition, disc.root.AbsoluteSize
	local shown = EdgeBox.clearOf({ x = at.X, y = at.Y, w = size.X, h = size.Y }, box)
	if not shown and disc.root.Visible and releaseTouch ~= nil then
		releaseTouch()
	end
	disc.root.Visible = shown
end
table.insert(
	scriptConnections,
	player.AttributeChanged:Connect(function(name: string)
		if name == OPEN_PANEL or EdgeBox.isName(BOX_PREFIX, name) then
			clearOfPanel()
		end
	end)
)
for _, prop in DISC_PLACE do
	table.insert(scriptConnections, disc.root:GetPropertyChangedSignal(prop):Connect(clearOfPanel))
end
clearOfPanel()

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
