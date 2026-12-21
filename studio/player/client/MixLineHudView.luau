--!strict
-- The call and result are independent left-stack claims. The line owner gives
-- them server time and decides when a closed result can return.
local Input = game:GetService("UserInputService")
local Fusion = require("../Packages/Fusion")
local Line = require("../DalbitMix/MixLineView")
local Names = require("../DalbitMix/MixNames")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local Pages = require("./DjLinePages")
local Surface = require("./WorkSurface")
local Focus = require("./HudFocus")
local Sheet = require("./WorkSheet")
local Hud = {}
export type Deps = {
	send: (string) -> (),
	close: () -> (),
	player: Player,
	edgeOpen: string,
	edgeBox: string,
	order: number,
}
export type View = { render: (Line.Model) -> () }
local GUI = "MixLineHud"
function Hud.new(playerGui: Instance, deps: Deps, scope: Scope.Scope): View
	local life = Fusion.scoped(Fusion)
	scope:add(function()
		Fusion.doCleanup(life)
	end)
	local gui = life:New("ScreenGui")({
		Name = GUI,
		Parent = playerGui,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = deps.order,
		ResetOnSpawn = false,
	}) :: ScreenGui
	local windows: { [string]: Surface.Window } = {}
	for _, id in { Line.RowId.Line, Line.RowId.Set } do
		local window = Surface.new({ gui = gui, name = GUI .. id, side = true, back = deps.close })
		scope:add(window.destroy)
		windows[id] = window
	end
	local result = windows[Line.RowId.Set]
	local focused = false
	local model: Line.Model = { rows = {} }
	local card: Line.Card? = nil
	local page: Sheet.Page? = nil
	local function focus()
		local on = deps.player:GetAttribute(deps.edgeOpen) == nil and result.root.Visible
		local take = Line.takesFocus(card, on, Input.PreferredInput == Enum.PreferredInput.Gamepad)
		if take == focused then
			return
		end
		focused = take
		if take then
			local actions = if page ~= nil then page.footer else nil
			Focus.enter(result.root, nil, deps.close, if actions ~= nil then result.button(actions[1]) else nil)
		else
			Focus.leave(result.root)
		end
	end
	local function update()
		local seen: { [string]: boolean } = {}
		local visible = deps.player:GetAttribute(deps.edgeOpen) ~= Kit.Display.EdgeDecks
		card, page = nil, nil
		if visible then
			for _, row in model.rows do
				seen[row.id] = true
				local current = Pages.notice(Line, Names, row, deps.send)
				windows[row.id].show(current)
				if row.card ~= nil then
					card, page = row.card, current
				end
			end
		end
		for id, window in windows do
			if not seen[id] then
				window.show(nil)
			end
		end
		focus()
	end
	scope:add(deps.player:GetAttributeChangedSignal(deps.edgeOpen):Connect(update))
	scope:add(Input:GetPropertyChangedSignal("PreferredInput"):Connect(focus))
	scope:add(result.root:GetPropertyChangedSignal("Visible"):Connect(focus))
	scope:add(function()
		Focus.leave(result.root)
	end)
	return {
		render = function(nextModel: Line.Model)
			model = nextModel
			update()
		end,
	}
end
return table.freeze(Hud)
