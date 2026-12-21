--!strict
-- Passive tool target label. WorkToolsMark owns the adornee and its lifetime.
-- A hidden word clears its target so photo mode cannot restore an obsolete hint.
local Fusion = require("../Packages/Fusion")
local Scope = require("../DalbitShared/Scope")
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")
local HudViewport = require("./HudViewport")
local Metrics = require("./HudFontMetrics")
local Word = {}
export type Word = { show: (Instance?, string?) -> () }
function Word.new(playerGui: Instance, _display: { [string]: any }, scope: Scope.Scope): Word
	local life = Fusion.scoped(Fusion)
	scope:add(function()
		Fusion.doCleanup(life)
	end)
	local gui = life:New("BillboardGui")({
		Name = "WorkToolsWord",
		AlwaysOnTop = true,
		Active = false,
		ResetOnSpawn = false,
		ExtentsOffsetWorldSpace = Vector3.yAxis,
		SizeOffset = Vector2.new(0, 0.5),
		Enabled = false,
		Parent = playerGui,
	}) :: BillboardGui
	local plate = life:New("Frame")({ Name = "Plate", Size = UDim2.fromScale(1, 1), Parent = gui }) :: Frame
	local edge = HudText.plate(plate, HudText.PlateRole.Panel)
	local corner = HudLook.corner(plate)
	local compact = life:Value(false)
	local function spec(text: string): HudTypes.TextSpec
		return { tier = HudNames.Tier.Action, text = text }
	end
	local words = life:Value(spec(""))
	local label = HudType.Label(life, { compact = compact, spec = words, fit = {} })
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Parent = plate
	local function fit()
		local phone = HudViewport.snapshot().phone == true
		compact:set(phone)
		local s = HudLook.screen(phone)
		plate.BackgroundColor3 = s.Glass
		plate.BackgroundTransparency = s.GlassTransparency
		edge.Transparency = s.EdgeTransparency
		corner.CornerRadius = UDim.new(0, s.ControlRadius)
		local width = math.ceil(Metrics.width(HudText.upper(Fusion.peek(words).text), s.Action))
		gui.Size = UDim2.fromOffset(width + 2 * s.PromptPad, s.Target)
	end
	for _, connection in HudViewport.watch(fit) do
		table.insert(life, connection)
	end
	table.insert(life, HudViewport.followCamera(fit))
	return {
		show = function(target: Instance?, text: string?)
			if target == nil or text == nil then
				gui.Enabled = false
				local billboard = (gui :: unknown) :: { Adornee: Instance? }
				billboard.Adornee = nil
				return
			end
			words:set(spec(text))
			fit()
			gui.Adornee = target
			gui.Enabled = true
		end,
	}
end
return table.freeze(Word)
