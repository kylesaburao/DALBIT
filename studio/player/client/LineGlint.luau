--!strict
-- LineGlint: a laid Perfect dish's sheen (brief 61 item 52). FoodLay lays the dish's TableItems entries carrying the
-- boolean LineNames.GlintAttr; each client's TableDetailClient builds an entry into a model under
-- Workspace.<Kit.Food.Detail.ClientFolder>/<table key> and records it in TableDetail.live.entryOf. LineGlint watches
-- that folder's table folders for new models (ChildAdded, no polling), reads the entry the model was built from, and
-- when the entry carries the attribute puts a Highlight over the model: the display's lit colour, LineConfig.Hud's
-- GlintFill transparent at first, fading out over GlintSeconds, no outline, then gone. An entry glints once per client:
-- a model built again for the same entry (the player walking away and back) stays still. Nothing else moves or shows.
--
--   LineGlint.new(Kit, scope) -> ()    starts the watch; everything it makes is scope's
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LineConfig = require("../DalbitLine/LineConfig")
local LineNames = require("../DalbitLine/LineNames")
local whenChild = require("./LineWhenChild")
local LineHudRules = require("../DalbitLine/LineHudRules")
local Scope = require("../DalbitShared/Scope")
local TableDetail = require("../DalbitFood/TableDetail")

type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local HIDDEN = 1 -- Transparency

local LineGlint = {}

function LineGlint.new(Kit: KitT, scope: Scope.Scope)
	local detail = Kit.Food.Detail
	local lit: Color3 = Kit.Display.RingLit
	local H = LineConfig.Hud
	local seen = setmetatable({} :: { [Instance]: boolean }, { __mode = "k" }) -- an entry glints once
	local fade = TweenInfo.new(H.GlintSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

	local function sheen(model: Instance)
		local entry = TableDetail.live.entryOf[model]
		if entry == nil then
			return
		end
		if not LineHudRules.glintWanted(entry:GetAttribute(LineNames.GlintAttr), seen[entry] == true) then
			return
		end
		seen[entry] = true
		local light = Instance.new("Highlight")
		light.Name = LineNames.GlintAttr
		light.FillColor = lit
		light.FillTransparency = H.GlintFill
		light.OutlineTransparency = HIDDEN
		light.DepthMode = Enum.HighlightDepthMode.Occluded
		light.Adornee = model
		light.Parent = model
		local tween = TweenService:Create(light, fade, { FillTransparency = HIDDEN })
		tween.Completed:Once(function()
			light:Destroy()
			tween:Destroy()
		end)
		tween:Play()
	end

	local function watchTable(key: Instance)
		scope:add(key.ChildAdded:Connect(function(model)
			-- TableDetailClient records the model's entry as its build returns, which is after this event
			task.defer(sheen, model)
		end))
		for _, model in key:GetChildren() do
			task.defer(sheen, model)
		end
	end

	whenChild(Workspace, detail.ClientFolder, scope, function(folder)
		scope:add(folder.ChildAdded:Connect(watchTable))
		for _, key in folder:GetChildren() do
			watchTable(key)
		end
	end)
end

return LineGlint
