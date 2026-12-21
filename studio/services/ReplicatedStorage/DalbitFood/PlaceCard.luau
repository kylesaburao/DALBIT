--!strict
-- The seat offer is a temporary edge panel. Only the current offer can answer.
-- A player dismissal keeps the old place. The owner may withdraw without answering.
local Players = game:GetService("Players")
local Fusion = require("../Packages/Fusion")
local Meal = require("./MealPages")
local Window = require("./DiningWindow")
local Place = require("./PlaceWords")
local PlaceCard = {}
local GUI = "DalbitPlaceCard"
export type Deps = { onYes: () -> (), onKeep: () -> (), current: () -> string }
export type Card = { show: (Place.Card) -> (), hide: () -> (), destroy: () -> () }
function PlaceCard.new(parent: Instance, kit: any, deps: Deps): Card
	local scope = Fusion.scoped(Fusion)
	local gui = scope:New("ScreenGui")({
		Name = GUI,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = kit.Food.Place.DisplayOrder,
		Parent = parent,
	}) :: ScreenGui
	local current: (() -> ())? = nil
	local window = Window.new(scope, gui, Players.LocalPlayer, GUI, function()
		local keep = current
		if keep then
			keep()
		end
	end)
	local function show(words: Place.Card)
		local page, keep
		page, keep = Meal.seat(words, deps.current(), function(switch)
			if current ~= keep then
				return
			end
			current = nil
			if switch then
				deps.onYes()
			else
				deps.onKeep()
			end
		end)
		current = keep
		window.show(page)
	end
	local function hide()
		current = nil
		window.close()
	end
	return {
		show = show,
		hide = hide,
		destroy = function()
			hide()
			Fusion.doCleanup(scope)
		end,
	}
end
return table.freeze(PlaceCard)
