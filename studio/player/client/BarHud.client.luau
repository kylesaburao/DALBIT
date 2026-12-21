--!strict
-- The current drink owns the tray. The shift server remains the only judge of
-- the recipe and outcome. A method submits once and clears the local taps.
local Fusion = require("../Packages/Fusion")
local Work = require("../DalbitWork/WorkNames")
local Names = require("./WorkClientNames")
local Pages = require("./WorkPages")
local Surface = require("./WorkSurface")
local State = require("./WorkState")
local state = State.get()
local T, rules = state.T, state.rules
local life = Fusion.scoped(Fusion)
local gui = Surface.gui(life, Names.Gui.Bar, T.DisplayOrder)
local taps: { string } = {}
local mixKey: string? = nil
local dismissed = false
local panel: Surface.Window
local function close()
	dismissed = true
	panel.show(nil)
	state.send(Work.Request.Close, Work.Panel.Mix)
end
panel = Surface.new({ name = Names.Panel.Mixer, gui = gui, back = close })
table.insert(life, panel.destroy)
local function word(key: string): string
	local value = T[Work.Prefix.Bar .. key]
	return if type(value) == "string" then value else string.upper(key)
end
local function render()
	local view = state.view()
	local mix = if view ~= nil and view.shift ~= nil and view.job ~= nil then view.job.mix else nil
	local key = if mix ~= nil then mix.drink or T.FreeMix else nil
	if key ~= mixKey then
		taps = {}
		mixKey = key
	end
	if mix == nil then
		dismissed = false
		panel.show(nil)
		return
	end
	if dismissed then
		return
	end
	local title = if mix.drink ~= nil then rules.dishWord(mix.drink, state.dishes) or mix.drink else nil
	local recipe = rules.recipe(state.config.Bar.Recipes, mix.drink)
	local function valid(): boolean
		return state.view() == view and not dismissed
	end
	panel.show(Pages.bar(T, rules, title, recipe, taps, {
		word = word,
		close = close,
		add = function(k)
			if valid() then
				taps = rules.tap(taps, k)
				render()
			end
		end,
		undo = function()
			if valid() then
				taps = rules.untap(taps)
				render()
			end
		end,
		finish = function(method)
			if valid() and #taps > 0 then
				state.send(Work.Request.Mix, taps, method)
				taps = {}
				render()
			end
		end,
	}))
end
table.insert(life, state.changed:Connect(render))
table.insert(
	life,
	script.Destroying:Connect(function()
		Fusion.doCleanup(life)
	end)
)
render()
