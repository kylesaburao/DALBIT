--!strict
-- Local seat choices, meal receipt and wrap book. The seat owner must still compare
-- the current chair before applying a switch and supplies its timeout callback.
local Page = require("./DiningPage")
local Place = require("./PlaceWords")
local Summary = require("./MealSummaryRules")
local Wrap = require("./WrapRules")
local Meal = {}
function Meal.seat(card: Place.Card, current: string, answer: (boolean) -> ()): (Page.Page, () -> ())
	local answered = false
	local function choose(switch: boolean)
		if answered then
			return
		end
		answered = true
		answer(switch)
	end
	local function keep()
		choose(false)
	end
	local page = Page.new(card.ask, keep)
	Page.row(page, "CURRENT SEAT", current)
	Page.action(page, card.keep, keep)
	Page.action(page, card.yes, function()
		choose(true)
	end, true)
	return page, keep
end
function Meal.thanks(title: string, total: string, label: string, back: () -> (), details: (() -> ())?): Page.Page
	local page = Page.new(title, back)
	Page.row(page, "TOTAL", total)
	if details ~= nil then
		Page.action(page, label, details, true)
	else
		Page.row(page, label, "UNAVAILABLE")
	end
	return page
end
function Meal.receipt(title: string, summary: Summary.Summary, words: Summary.Words, back: () -> ()): Page.Page
	local page = Page.new(title, back)
	for _, row in Summary.rows(summary, words, "Card") do
		Page.row(page, row.label, row.value)
	end
	return page
end
export type BookWords = { Title: string, Locked: string, Count: string }
function Meal.book(found: { [string]: boolean }, classics: { Wrap.Classic }, words: BookWords): Page.Page
	local page = Page.new(words.Title)
	page.grid = true
	local count = 0
	for _, classic in Wrap.book(found, classics) do
		if classic.found then
			count += 1
		end
		local row = Page.row(page, if classic.found then classic.name else words.Locked)
		row.locked = not classic.found
		row.art = classic.id
	end
	page.tag = string.format(words.Count, count, #classics)
	return page
end
return table.freeze(Meal)
