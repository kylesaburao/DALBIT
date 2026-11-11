--!strict
-- WorkToolsMark: the work tools' marks on this client (brief 61 item 88; mech-design.md section 2 "Targets" and
-- "Words"), WorkTools' part: the outline and the hover word. One HandOutline (DalbitFood's, in Kit.Food.Hand's brass
-- at HandGlow's levels): its pick Highlight on the aimed target at GlowBright, its top Highlight on PASS's picked plate
-- at GlowDim (none while that plate is the aimed one), so at most two of its Highlights are enabled; a wrong MATCH
-- blinks the plate and the ticket at GlowBright for WorkConfig.Client.Flash, then the marks come back. A Highlight goes
-- on the pick box's parent when that is a Model (the prop), else on the box. The word (WorkToolsWord) stands over the
-- aimed target.
--
--   WorkToolsMark.new(scope, playerGui, flash) -> Mark
--   mark.aim(part, word)        the aimed target's box and word (nil: none)
--   mark.picked(part)           the picked plate's box (nil: none)
--   mark.blink(a, b)            both boxes blink (a wrong MATCH)
-- Types: Mark. ModuleScript at ReplicatedStorage.DalbitPlayer.WorkToolsMark. Mirror of
-- studio/player/client/WorkToolsMark.luau.
local HandOutline = require("../DalbitFood/HandOutline")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local WorkToolsWord = require("./WorkToolsWord")

local WorkToolsMark = {}

export type Mark = {
	aim: (part: BasePart?, word: string?) -> (),
	picked: (part: BasePart?) -> (),
	blink: (a: BasePart?, b: BasePart?) -> (),
}

local H = Kit.Food.Hand
local MODEL = "Model"

local function adornee(part: BasePart?): Instance?
	if part == nil then
		return nil
	end
	local parent = part.Parent
	if parent ~= nil and parent:IsA(MODEL) then
		return parent
	end
	return part
end

function WorkToolsMark.new(scope: Scope.Scope, playerGui: Instance, flash: number): Mark
	local outline = HandOutline.new(H)
	scope:add(function()
		outline:destroy()
	end)
	local word = WorkToolsWord.new(playerGui, Kit.Display, scope)
	local aimed: BasePart? = nil
	local plate: BasePart? = nil
	local blinks = 0

	local function draw()
		if blinks > 0 then
			return
		end
		outline:pick(adornee(aimed), H.GlowBright)
		outline:top(adornee(if plate ~= aimed then plate else nil), H.GlowDim)
	end

	local mark = {} :: Mark
	function mark.aim(part: BasePart?, text: string?)
		aimed = part
		word.show(part, text)
		draw()
	end
	function mark.picked(part: BasePart?)
		plate = part
		draw()
	end
	function mark.blink(a: BasePart?, b: BasePart?)
		blinks += 1
		outline:pick(adornee(a), H.GlowBright)
		outline:top(adornee(b), H.GlowBright)
		task.delay(flash, function()
			blinks -= 1
			draw()
		end)
	end
	return mark
end

return table.freeze(WorkToolsMark)
