--!strict
-- Tipsy's rosy cheeks (6b3-D D3; contract C5, docs/detail-notes/6b/6b3-c5-tipsy.md), the look everyone sees: a SurfaceGui
-- (Kit.Food.Tipsy.Look.GuiName) on the character's Head part, on its Front face, holding two soft ovals, each
-- Look.Layers nested rounded Frames in Look.Color, so the blush deepens toward its middle; no uploaded image. Each
-- layer's transparency steps with the level (TipsyFxRules.cheeks); below the Cheeks gate (Tipsy.effects) the gui is
-- removed. It works on any R15 rig: a player's character and the NPC rigs (NpcLooks builds them from a
-- HumanoidDescription, so their Head is the same part). The server tracker (D4) calls apply on each level it writes,
-- so the gui replicates to every client; the NPC side calls it the same way. A cheek is never a motion effect, so
-- REDUCE MOTION leaves it.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.TipsyLook (server and clients may require it). Mirror of
-- studio/player/client/TipsyLook.luau in the project folder.
--
-- API:
--   apply(character, level)      shows, updates or removes the cheeks on character for level (0 sober to #Steps)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAMES = table.freeze({ Shared = "DalbitShared", Kit = "Kit" })
-- the shared Kit's type from its static path; the runtime require below waits for it by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local Kit = require(ReplicatedStorage:WaitForChild(NAMES.Shared):WaitForChild(NAMES.Kit)) :: KitT
local Tipsy = require("./Tipsy")
local TipsyFxRules = require("./TipsyFxRules")

local RULES = Kit.Food.Tipsy
local LOOK = RULES.Look
local SIDES = { -1, 1 }

local TipsyLook = {}

local function build(head: BasePart): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = LOOK.GuiName
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 1
	gui.AlwaysOnTop = false
	gui.ResetOnSpawn = false
	for _, side in SIDES do
		local scale = 1
		for _ = 1, LOOK.Layers do
			local oval = Instance.new("Frame")
			oval.AnchorPoint = Vector2.new(0.5, 0.5)
			oval.Position = UDim2.fromScale(0.5 + side * LOOK.Across, LOOK.Down)
			oval.Size = UDim2.fromScale(LOOK.Width * scale, LOOK.Height * scale)
			oval.BackgroundColor3 = LOOK.Color
			oval.BorderSizePixel = 0
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = oval
			oval.Parent = gui
			scale *= LOOK.Shrink
		end
	end
	gui.Parent = head
	return gui
end

function TipsyLook.apply(character: Model, level: number)
	local head = character:FindFirstChild(LOOK.Head)
	if head == nil or not head:IsA("BasePart") then
		warn("TipsyLook: " .. character:GetFullName() .. " has no head part; its cheeks are not shown")
		return
	end
	local existing = head:FindFirstChild(LOOK.GuiName)
	local transparency = if Tipsy.effects(RULES, level, false).Cheeks then TipsyFxRules.cheeks(RULES, level) else nil
	if transparency == nil then
		if existing ~= nil then
			existing:Destroy()
		end
		return
	end
	local gui = if existing ~= nil and existing:IsA("SurfaceGui") then existing else build(head)
	for _, child in gui:GetChildren() do
		if child:IsA("Frame") then
			child.BackgroundTransparency = transparency
		end
	end
end

return table.freeze(TipsyLook)
