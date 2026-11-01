--!strict
-- Tipsy on the drinker's own screen (6b3-D D2; contract C5, docs/detail-notes/6b/6b3-c5-tipsy.md), on each client: the
-- local character's level (its Kit.Food.Tipsy.LevelAttribute; absent is 0, sober) and the player's REDUCE MOTION (the
-- player attribute Kit.Food.Tipsy.ReduceMotion names) go through Tipsy.effects, and this script draws three of them:
--   - the sway (level 2 up): the camera's slow roll and drifting gaze (TipsyFxRules.angles);
--   - the swirl (level 4): the gaze circling over a slower roll, on top of the sway;
--   - the edge (level 3 up): four bands in the panels' dark glass fading from the screen's edges toward the centre,
--     which stays clear (TipsyFxRules.edge), tweened over Fx.Ease; a ScreenGui (Fx.GuiName) under every house GUI.
-- All three are off under REDUCE MOTION. The camera's turn eases in and out over Fx.Ease as the level changes. It is
-- applied the way ECLIPSE's shake and the lift rumble apply theirs: taken back off before the camera's own update
-- (Enum.RenderPriority.Camera minus Fx.RenderUndo) and laid on after it (plus Fx.RenderApply), outside both of theirs,
-- so each offset nests in the others and nothing accumulates. It is identity while the camera is Scriptable (photo
-- mode, a cutscene). The two render steps are bound only while the sway or swirl shows or is easing out; sober, nothing
-- runs per frame. The frame builds no tables or closures: the level's targets are upvalues the signals set.
-- The level is watched per character (its attribute signal, stored and disconnected when the character goes); a new
-- character starts from its own attribute.
-- Not drawn here: the hiccups (level 2 up; an uploaded hop animation and a sound, played on effects.Hiccups as an
-- Action track on the character's Animator, with the hiccup sound in the Mixer's Effects group) and the wobbly walk
-- (level 3 up; an uploaded walk animation swapped for the base walk on effects.Walk, for players here and for NPCs by
-- NpcBody's base track). Both hook into `refresh` below once their animation ids are in Kit.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.TipsyFx. Mirror of studio/player/client/TipsyFx.client.luau
-- in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local NAMES = table.freeze({
	Shared = "DalbitShared",
	Kit = "Kit",
	Tipsy = "Tipsy",
	Rules = "TipsyFxRules",
	PlayerGui = "PlayerGui",
})

local folder = script.Parent :: Instance
local Kit = require(ReplicatedStorage:WaitForChild(NAMES.Shared):WaitForChild(NAMES.Kit)) :: any
local Tipsy = require(folder:WaitForChild(NAMES.Tipsy)) :: any
local TipsyFxRules = require(folder:WaitForChild(NAMES.Rules)) :: any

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

-- one band per edge: anchored on it, EdgeShare deep, its gradient opaque at the edge and clear inward
local BANDS = {
	{ anchor = Vector2.new(0.5, 0), pos = UDim2.fromScale(0.5, 0), size = UDim2.fromScale(1, FX.EdgeShare), turn = 90 },
	{
		anchor = Vector2.new(0.5, 1),
		pos = UDim2.fromScale(0.5, 1),
		size = UDim2.fromScale(1, FX.EdgeShare),
		turn = -90,
	},
	{ anchor = Vector2.new(0, 0.5), pos = UDim2.fromScale(0, 0.5), size = UDim2.fromScale(FX.EdgeShare, 1), turn = 0 },
	{
		anchor = Vector2.new(1, 0.5),
		pos = UDim2.fromScale(1, 0.5),
		size = UDim2.fromScale(FX.EdgeShare, 1),
		turn = 180,
	},
}
local bands: { Frame } = {}
for _, b in BANDS do
	local band = Instance.new("Frame")
	band.AnchorPoint = b.anchor
	band.Position = b.pos
	band.Size = b.size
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

local edgeTweens: { Tween } = {}
local function showEdge(transparency: number?)
	for _, t in edgeTweens do
		t:Cancel()
	end
	table.clear(edgeTweens)
	if transparency ~= nil then
		gui.Enabled = true
	end
	local info = TweenInfo.new(FX.Ease)
	for _, band in bands do
		local tween = TweenService:Create(band, info, { BackgroundTransparency = transparency or 1 })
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

local function refresh()
	local reduceMotion = player:GetAttribute(REDUCE) == true
	local effects = Tipsy.effects(RULES, level, reduceMotion)
	swayTarget, swirlTarget = TipsyFxRules.targets(RULES, level, effects.Sway, effects.Swirl)
	if swayTarget > 0 or swirlTarget > 0 then
		bindCamera()
	end
	local edge = if effects.Blur then TipsyFxRules.edge(RULES, level) else nil
	if edge ~= shownEdge then
		shownEdge = edge
		showEdge(edge)
	end
	-- the hiccups (effects.Hiccups) and the wobbly walk (effects.Walk) start and stop here once their animations exist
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
