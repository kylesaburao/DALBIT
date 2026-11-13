--!strict
-- WorkClocks: the time clocks, one brass punch clock per floor at WorkRules.clocks' places (the core's west face south of the
-- main service door, its north face west of the lower one), built at run time under Workspace.<Clock.Folder>: each a Model
-- by its floor (Clock.Model) of a brass body and a porcelain dial, with one server ProximityPrompt (Clock.PromptName,
-- ActionText Clock.Prompt for everyone; the HUD shows Clock.PromptOnShift on its own copy while the player is on shift: an
-- ActionText is one for all players). A press calls onPress(player). Every piece is anchored and takes no collision.
-- ModuleScript at ServerScriptService.DalbitWork.WorkClocks.
--
--   WorkClocks.build(ctx) -> ()   ctx: { W, Kit, Plan, scope, onPress }
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame) -- Kit's sibling (ctx.Kit is DalbitBuild's)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkRules = require(ReplicatedStorage.DalbitWork.WorkRules)

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))
type FinishEntry = { Enum.Material | Color3 }

export type Ctx = {
	W: WorkConfig.Config,
	Kit: KitT,
	Plan: PlanT,
	scope: Scope.Scope,
	onPress: (player: Player) -> (),
}

local WorkClocks = {}

local PART = { Body = "Body", Dial = "Dial" }
local DIAL_TURN = math.pi / 2 -- a Cylinder's axis is its X: turned to face the way the clock does
local TWO = 2

local function part(
	model: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	finish: FinishEntry,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Material = finish[1] :: Enum.Material
	p.Color = finish[2] :: Color3
	if shape ~= nil then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.Parent = model
	return p
end

local function buildOne(ctx: Ctx, spot: WorkRules.ClockPlace, folder: Folder)
	local C = ctx.W.Clock
	local Kit = ctx.Kit
	-- the clock's plate place and facing on the Building, through its frame
	local at = BuildingFrame.toWorld(Kit.Building, spot.at[1], spot.at[2], spot.at[3])
	local face = BuildingFrame.toWorldVector(Kit.Building, spot.face[1], spot.face[2], 0).Unit
	local frame = CFrame.lookAt(at, at + face)
	local model = Instance.new("Model")
	model.Name = string.format(C.Model, spot.floor)
	local body = part(model, PART.Body, Vector3.new(C.Width, C.Height, C.Depth), frame, C.Finish :: FinishEntry, nil)
	local dial = C.Face * C.Width
	local dialAt = frame
		* CFrame.new(0, C.Lift * C.Height, -(C.Depth + C.DialDepth) / TWO)
		* CFrame.Angles(0, DIAL_TURN, 0)
	part(
		model,
		PART.Dial,
		Vector3.new(C.DialDepth, dial, dial),
		dialAt,
		C.DialFinish :: FinishEntry,
		Enum.PartType.Cylinder
	)
	model.PrimaryPart = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = C.PromptName
	prompt.ActionText = C.Prompt
	prompt.ObjectText = ctx.W.Client.Title :: string
	prompt.MaxActivationDistance = C.PromptReach
	prompt.RequiresLineOfSight = false
	ctx.scope:add(prompt.Triggered:Connect(ctx.onPress))
	prompt.Parent = body
	model.Parent = folder
end

function WorkClocks.build(ctx: Ctx)
	local C = ctx.W.Clock
	local old = workspace:FindFirstChild(C.Folder)
	if old ~= nil then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = C.Folder
	ctx.scope:add(folder)
	local Kit = ctx.Kit
	for _, spot in WorkRules.clocks(ctx.Plan, ctx.W, Kit.Lifts.Floors, Kit.Lifts.MAIN, Kit.Lifts.LOWER) do
		buildOne(ctx, spot, folder)
	end
	folder.Parent = workspace
end

return WorkClocks
