--!strict
-- WorkToolsWord: the work tools' hover word (brief 61 item 88; mech-design.md section 2 "Words"): one small word over
-- the target a use press would take, on this client only. One BillboardGui in the player's PlayerGui, adorned to the
-- target and standing on its top (ExtentsOffsetWorldSpace one extent up, lifted half its own height), always on top:
-- a glass plate (HudText's Panel plate) with the word in the house HudText at Chip size, Kit.Display.ChipPaddingX inside
-- each side and Kit.Display.ChipHeight tall, so the word never touches its edge. Its width is measured once per word
-- (HudText.width yields, so off the caller's thread; a later show wins).
--
--   WorkToolsWord.new(playerGui, D, scope) -> Word     D is Kit.Display; the gui is the scope's
--   word.show(target, text)                            the word over target; nil target or text: hidden
-- Types: Word. ModuleScript at ReplicatedStorage.DalbitPlayer.WorkToolsWord. Mirror of
-- studio/player/client/WorkToolsWord.luau.
local HudText = require("./HudText")
local Scope = require("../DalbitShared/Scope")

local WorkToolsWord = {}

export type Word = { show: (target: Instance?, text: string?) -> () }

local NAME = table.freeze({ Gui = "WorkToolsWord", Plate = "Plate" })
local HALF = 0.5 -- half the gui's own height: its foot sits on the target's top

function WorkToolsWord.new(playerGui: Instance, D: { [string]: any }, scope: Scope.Scope): Word
	local padX: number, chipH: number = D.ChipPaddingX, D.ChipHeight
	local gui = Instance.new("BillboardGui")
	gui.Name = NAME.Gui
	gui.AlwaysOnTop = true
	gui.Active = false
	gui.ResetOnSpawn = false
	gui.ExtentsOffsetWorldSpace = Vector3.yAxis
	gui.SizeOffset = Vector2.new(0, HALF)
	gui.Enabled = false
	scope:add(gui)
	local plate = Instance.new("Frame")
	plate.Name = NAME.Plate
	plate.Size = UDim2.fromScale(1, 1)
	HudText.plate(plate, HudText.PlateRole.Panel)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, padX), UDim.new(0, padX)
	pad.Parent = plate
	plate.Parent = gui
	local label = HudText.new("TextLabel", plate, { size = HudText.Size.Chip, role = HudText.Role.Primary })
	label.Size = UDim2.fromScale(1, 1)
	gui.Parent = playerGui

	local widths: { [string]: number } = {}
	local serial = 0
	local function fit(text: string, n: number)
		local w = widths[text]
		if w == nil then
			w = HudText.width(text, HudText.Size.Chip)
			widths[text] = w
		end
		if n == serial then
			gui.Size = UDim2.fromOffset(w + 2 * padX, chipH)
			gui.Enabled = true
		end
	end

	local word = {} :: Word
	function word.show(target: Instance?, text: string?)
		serial += 1
		if target == nil or text == nil then
			gui.Enabled = false
			-- Photo release can re-enable the billboard. The engine accepts a nil target despite the nonoptional stub.
			local billboard = (gui :: unknown) :: { Adornee: Instance? }
			billboard.Adornee = nil
			return
		end
		gui.Adornee = target
		HudText.text(label, text)
		local w = widths[text]
		if w ~= nil then
			gui.Size = UDim2.fromOffset(w + 2 * padX, chipH)
			gui.Enabled = true
			return
		end
		gui.Enabled = false
		task.spawn(fit, text, serial)
	end
	return word
end

return table.freeze(WorkToolsWord)
