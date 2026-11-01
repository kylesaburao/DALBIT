--!strict
-- Tipsy on the drinker's own screen (6b3-D D2; contract C5, docs/detail-notes/6b/6b3-c5-tipsy.md), on each client: the
-- local character's level (its Kit.Food.Tipsy.LevelAttribute; absent is 0, sober) and the player's REDUCE MOTION (the
-- player attribute Kit.Food.Tipsy.ReduceMotion names) go through Tipsy.effects, and this script draws three of them:
--   - the sway (level 2 up): the camera's slow roll and drifting gaze (TipsyFxRules.angles);
--   - the swirl (level 4): the gaze circling over a slower roll, on top of the sway;
--   - the edge (the HUD spec's panel 17; from Fx.EdgeFrom, its own gate): four bands in the panels' dark glass
--     fading from the screen's edges to clear toward the centre, which stays clear, each level's depth and peak
--     opacity (TipsyFxRules.edgeDepth and edge: px at Kit.Display.ReferenceHeight times the HUD scale,
--     SettingsRules.scale of the screen's height), tweened over Fx.Ease; a ScreenGui (Fx.GuiName) under every house
--     GUI, its bands re-sized when the screen's size changes.
-- All three are off under REDUCE MOTION. The camera's turn eases in and out over Fx.Ease as the level changes. It is
-- applied the way ECLIPSE's shake and the lift rumble apply theirs: taken back off before the camera's own update
-- (Enum.RenderPriority.Camera minus Fx.RenderUndo) and laid on after it (plus Fx.RenderApply), outside both of theirs,
-- so each offset nests in the others and nothing accumulates. It is identity while the camera is Scriptable (photo
-- mode, a cutscene). The two render steps are bound only while the sway or swirl shows or is easing out; sober, nothing
-- runs per frame. The frame builds no tables or closures: the level's targets are upvalues the signals set.
-- The level is watched per character (its attribute signal, stored and disconnected when the character goes); a new
-- character starts from its own attribute.
-- Not drawn here: the hiccups (level 2 up; the server tracker, ServerScriptService.DalbitPlayer.TipsyTracker, plays
-- them on every tipsy model so everyone sees them) and the wobbly walk (level 3 up; ReplicatedStorage.DalbitPlayer.
-- TipsyWalk for the local player, the NPC side for NPCs).
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.TipsyFx. Mirror of studio/player/client/TipsyFx.client.luau
-- in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local NAMES = table.freeze({
	Shared = "DalbitShared",
	Kit = "Kit",
	PlayerGui = "PlayerGui",
	AbsoluteSize = "AbsoluteSize", -- the ScreenGui's property the bands' depth follows
})
-- the shared Kit's type from its static path; the runtime require below waits for it by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local Kit = require(ReplicatedStorage:WaitForChild(NAMES.Shared):WaitForChild(NAMES.Kit)) :: KitT
local Tipsy = require("./Tipsy")
local TipsyFxRules = require("./TipsyFxRules")
local SettingsRules = require("./SettingsRules")

local RULES = Kit.Food.Tipsy
local FX = RULES.Fx
local LEVEL: string = RULES.LevelAttribute
local REDUCE: string = RULES.ReduceMotion
local UNDO_AT: number = Enum.RenderPriority.Camera.Value - FX.RenderUndo
local APPLY_AT: number = Enum.RenderPriority.Camera.Value + FX.RenderApply
local SETTLED = 1e-4 -- an eased amount this close to its target of 0 is off (a float floor, not a look value)

local player = Players.LocalPlayer

-- ---------------------------------------------------------------- the edge
local gui = Instance.new("ScreenGui")
gui.Name = FX.GuiName
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = FX.DisplayOrder
gui.Enabled = false

-- one band per edge: anchored on it, the screen's full length along it (`across`, true for the top and bottom), its
-- depth the level's, its gradient opaque at the edge and clear inward
local BANDS = {
	{ anchor = Vector2.new(0.5, 0), pos = UDim2.fromScale(0.5, 0), across = true, turn = 90 },
	{ anchor = Vector2.new(0.5, 1), pos = UDim2.fromScale(0.5, 1), across = true, turn = -90 },
	{ anchor = Vector2.new(0, 0.5), pos = UDim2.fromScale(0, 0.5), across = false, turn = 0 },
	{ anchor = Vector2.new(1, 0.5), pos = UDim2.fromScale(1, 0.5), across = false, turn = 180 },
}
-- a band's size `px` deep on the screen
local function bandSize(across: boolean, px: number): UDim2
	return if across then UDim2.new(1, 0, 0, px) else UDim2.new(0, px, 1, 0)
end
local bands: { Frame } = {}
for _, b in BANDS do
	local band = Instance.new("Frame")
	band.AnchorPoint = b.anchor
	band.Position = b.pos
	band.Size = bandSize(b.across, 0)
	band.BackgroundColor3 = FX.EdgeColor
	band.BackgroundTransparency = 1
	band.BorderSizePixel = 0
	local fade = Instance.new("UIGradient")
	fade.Rotation = b.turn
	fade.Transparency = NumberSequence.new(0, 1)
	fade.Parent = band
	band.Parent = gui
	table.insert(bands, band)
end
gui.Parent = player:WaitForChild(NAMES.PlayerGui)

-- the bands' depth in px on this screen for a depth `depth` px at ReferenceHeight
local function onScreen(depth: number): number
	return depth * SettingsRules.scale(gui.AbsoluteSize.Y, Kit.Display)
end

local edgeTweens: { Tween } = {}
local edgeDepth = 0 -- the depth shown or tweening to, px at ReferenceHeight; kept while the bands fade out
-- Shows the edge at `transparency` and `depth` (px at ReferenceHeight), or fades it out when transparency is nil.
local function showEdge(transparency: number?, depth: number?)
	for _, t in edgeTweens do
		t:Cancel()
	end
	table.clear(edgeTweens)
	if transparency ~= nil then
		gui.Enabled = true
	end
	if depth ~= nil then
		edgeDepth = depth
	end
	local info = TweenInfo.new(FX.Ease)
	local px = onScreen(edgeDepth)
	for i, band in bands do
		local goal = {
			BackgroundTransparency = if transparency ~= nil then transparency else 1,
			Size = bandSize(BANDS[i].across, px),
		}
		local tween = TweenService:Create(band, info, goal)
		table.insert(edgeTweens, tween)
		tween:Play()
	end
end

-- ---------------------------------------------------------------- the camera
local swayTarget, swirlTarget = 0, 0
local sway, swirl = 0, 0
local applied = CFrame.identity
local bound = false
local start = os.clock()

local function undo()
	local camera = workspace.CurrentCamera
	if camera ~= nil and applied ~= CFrame.identity then
		camera.CFrame *= applied:Inverse()
	end
	applied = CFrame.identity
end

local function unbindCamera()
	if bound then
		RunService:UnbindFromRenderStep(FX.UndoStep)
		RunService:UnbindFromRenderStep(FX.ApplyStep)
		bound = false
	end
end

local function apply(dt: number)
	sway = TipsyFxRules.approach(sway, swayTarget, dt, FX.Ease)
	swirl = TipsyFxRules.approach(swirl, swirlTarget, dt, FX.Ease)
	if swayTarget == 0 and swirlTarget == 0 and sway < SETTLED and swirl < SETTLED then
		sway, swirl = 0, 0
		unbindCamera() -- this frame's undo already took the last offset off
		return
	end
	local camera = workspace.CurrentCamera
	if camera == nil or camera.CameraType == Enum.CameraType.Scriptable then
		return
	end
	local pitch, yaw, roll = TipsyFxRules.angles(RULES, sway, swirl, os.clock() - start)
	applied = CFrame.Angles(pitch, yaw, roll)
	camera.CFrame *= applied
end

local function bindCamera()
	if not bound then
		RunService:BindToRenderStep(FX.UndoStep, UNDO_AT, undo)
		RunService:BindToRenderStep(FX.ApplyStep, APPLY_AT, apply)
		bound = true
	end
end

-- ---------------------------------------------------------------- the level
local level = 0
local shownEdge: number? = nil
local shownDepth: number? = nil

-- the screen's size changed: the bands tween to their depth on it (the level's look stays)
local function resizeEdge()
	showEdge(shownEdge, shownDepth)
end

local function refresh()
	local reduceMotion = player:GetAttribute(REDUCE) == true
	local effects = Tipsy.effects(RULES, level, reduceMotion)
	swayTarget, swirlTarget = TipsyFxRules.targets(RULES, level, effects.Sway, effects.Swirl)
	if swayTarget > 0 or swirlTarget > 0 then
		bindCamera()
	end
	-- the edge has its own level gate (Fx.EdgeFrom, in TipsyFxRules); REDUCE MOTION's switch for it is Tipsy.effects'
	-- Blur at the top level, where every gate is open and only the setting decides
	local edgeAllowed = Tipsy.effects(RULES, #RULES.Steps, reduceMotion).Blur
	local edge = if edgeAllowed then TipsyFxRules.edge(RULES, level) else nil
	local depth = if edge ~= nil then TipsyFxRules.edgeDepth(RULES, level) else nil
	if edge ~= shownEdge or depth ~= shownDepth then
		shownEdge, shownDepth = edge, depth
		showEdge(edge, depth)
	end
end

local function readLevel(character: Model?)
	local value = if character ~= nil then character:GetAttribute(LEVEL) else nil
	level = if type(value) == "number" then value else 0
	refresh()
end

local characterConnections: { RBXScriptConnection } = {}
local function unwatch()
	for _, c in characterConnections do
		c:Disconnect()
	end
	table.clear(characterConnections)
end

local function watch(character: Model)
	unwatch()
	table.insert(
		characterConnections,
		character:GetAttributeChangedSignal(LEVEL):Connect(function()
			readLevel(character)
		end)
	)
	readLevel(character)
end

-- the script's own connections: they last as long as the LocalPlayer does
local connections: { RBXScriptConnection } = {
	player.CharacterAdded:Connect(watch),
	player.CharacterRemoving:Connect(function()
		unwatch()
		readLevel(nil)
	end),
	player:GetAttributeChangedSignal(REDUCE):Connect(refresh),
	gui:GetPropertyChangedSignal(NAMES.AbsoluteSize):Connect(resizeEdge),
}
local function stop()
	for _, c in connections do
		c:Disconnect()
	end
	unwatch()
	unbindCamera()
	undo()
end
table.insert(connections, script.Destroying:Connect(stop))

local character = player.Character
if character ~= nil then
	watch(character)
end
