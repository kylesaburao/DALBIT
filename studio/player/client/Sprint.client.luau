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
-- The touch RUN disc is an EdgeDisc pinned to the left of the Jump box in HudViewport's snapshot.
-- HudHost owns movement reservations and the published jump rectangle. Loss of space, touch, or
-- jumping releases the toggle. Cover holds JumpHold.Reason.Cover independently of the other holds.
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
local JumpHold = require("./JumpHold")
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

local KEYS = table.freeze({ Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift })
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
	local h = jumper
	jumper = nil
	if h ~= nil then
		JumpHold.set(h, JumpHold.Reason.Cover, false)
	end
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
	if player.Character ~= character then
		return
	end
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
			if
				not processed
				and UserInputService:GetFocusedTextBox() == nil
				and table.find(KEYS, input.KeyCode) ~= nil
			then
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
	local function followCover()
		local covered = player:GetAttribute(COVER) ~= nil and HudViewport.touch(UserInputService.TouchEnabled)
		JumpHold.set(humanoid, JumpHold.Reason.Cover, covered)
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
local HudText = require("./HudText")
local HudLook = require("./HudLook")
local Fusion = require("../Packages/Fusion")
local HudHost = require("./HudHost")
local HudRegions = require("./HudRegions")
local EdgeSlot = require("./EdgeSlot")
local OPEN: string = Kit.Display.EdgeOpenAttribute -- the LocalPlayer's: the edge panel open
local DECKS: string = Kit.Display.EdgeDecks -- the hall DJ panel's name among the edge panels
local scope = Fusion.scoped(Fusion)
local gui = scope:New("ScreenGui")({
	Name = NAMES.Gui.Screen,
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.None,
	Enabled = false,
	Parent = player:WaitForChild(ROBLOX.PlayerGui),
}) :: ScreenGui
-- the RUN disc, lit while sprint is on; sized in screen px by place
local disc = EdgeDisc.new(gui, {
	name = NAMES.Gui.Disc,
	label = cfg(ATTR.SprintLabel),
	onActivated = function()
		if gui.Enabled and toggleTouch ~= nil then
			toggleTouch()
		end
	end,
})
local words = assert(disc.words, "Sprint requires a text disc")
disc.root.AnchorPoint = Vector2.zero
showTouch = function(on: boolean)
	EdgeDisc.lit(disc, on)
end
showTouch(false)

-- the script's own connections: they last as long as the LocalPlayer does
local scriptConnections: { RBXScriptConnection } = {}

local function measure(screen: HudViewport.Snapshot): HudRegions.Claim?
	if coverJump ~= nil then
		coverJump()
	end
	local h = jumper
	local clear = EdgeSlot.clear(NAMES.Gui.Disc, player:GetAttribute(COVER), player:GetAttribute(OPEN), DECKS)
	local canJump = h == nil or h:GetStateEnabled(Enum.HumanoidStateType.Jumping)
	local jump = screen.movement.Jump
	if
		jump == nil
		or player:GetAttribute(PHOTO) == true
		or not SprintRules.disc(screen.touch and screen.input == Enum.PreferredInput.Touch, clear, canJump)
	then
		return nil
	end
	local diameter = HudLook.screen(screen.phone == true).Disc
	local at = SprintRules.beside(jump, diameter, cfg(ATTR.SprintDiscGap))
	return {
		region = HudRegions.Region.Touch,
		size = { w = diameter, h = diameter },
		at = at,
		priority = HudHost.Priority.Sprint,
		visible = true,
	}
end

local function place(box: HudRegions.Rect?, screen: HudViewport.Snapshot)
	if box ~= nil then
		HudText.pixels(words, HudLook.screen(screen.phone == true).Action)
		disc.root.Size = UDim2.fromOffset(box.w, box.h)
		disc.root.Position = UDim2.fromOffset(box.x, box.y)
	elseif releaseTouch ~= nil then
		releaseTouch()
	end
	gui.Enabled = box ~= nil
end

HudViewport.confine(gui)
local unregister = HudHost.claim(NAMES.Gui.Disc, measure, place)
showDisc = HudHost.invalidate
for _, attribute in { PHOTO, COVER, OPEN } do
	table.insert(scriptConnections, player:GetAttributeChangedSignal(attribute):Connect(HudHost.invalidate))
end

table.insert(scriptConnections, player.CharacterAdded:Connect(bind))
table.insert(scriptConnections, player.CharacterRemoving:Connect(unbind))
table.insert(
	scriptConnections,
	this.Destroying:Connect(function()
		for _, c in scriptConnections do
			c:Disconnect()
		end
		showDisc = nil
		unregister()
		unbind()
		Fusion.doCleanup(scope)
	end)
)
local character = player.Character
if character ~= nil then
	task.spawn(bind, character)
end
