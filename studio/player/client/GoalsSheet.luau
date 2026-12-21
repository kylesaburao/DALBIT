--!strict
-- Swap review is tied to the exact GoalsStore publication that offered it.
-- A refreshed payload invalidates even a same-day offer in the same slot.
local Store = require("./GoalsStore")
local Grid = require("./MoonGoalsGrid")
local GoalsRowText = require("./GoalsRowText")
local Sheet = require("./MoonSheet")
local Directory = require("./MoonDirectory")
local Tab = require("./MoonNames").Tab
local Names = require("./HudNames")
local Goals = {}
export type Offer = { snapshot: Store.Payload, slot: string, words: string }
export type Inputs = { back: () -> (), invite: () -> (), review: (Offer) -> (), select: (number) -> () }
function Goals.confirm(offer: Offer, latest: Store.Payload?): (string?, number?)
	if latest ~= offer.snapshot then
		return nil, nil
	end
	return offer.slot, offer.snapshot.view.day
end
function Goals.review(offer: Offer, swap: string, cancel: () -> (), confirm: (Offer) -> ()): Sheet.Page
	local page = Sheet.page(swap .. "?", Tab.Goals, cancel)
	Sheet.grid(page.rows, { Sheet.label(offer.words) }, 1)
	Sheet.grid(
		page.footer,
		{ Sheet.button("CANCEL", cancel), Sheet.button(swap, function()
			confirm(offer)
		end, Names.Role.Primary) },
		2
	)
	return page
end
function Goals.page(snapshot: Store.Payload, selected: number, words: Grid.Words, inputs: Inputs): Sheet.Page
	local page = Sheet.page(Tab.Goals, Directory.Title, inputs.back)
	local sections = snapshot.view.sections
	local labels = {}
	for _, section in sections do
		table.insert(labels, section.words)
	end
	local section = sections[selected]
	page.wide = true
	page.tabs = { labels = labels, selected = selected, pick = inputs.select }
	for index, row in Grid.rows(section, words, false) do
		local goal = section.rows[index]
		local name = Sheet.label(row.name)
		name.shares = 3
		local cells: { Sheet.Cell } =
			{ name, Sheet.label(row.tag or row.count or "", Names.Tier.Meta, true), { amount = row.amount } }
		local slot = goal.slot
		if row.action ~= nil and slot ~= nil then
			local offer: Offer = { snapshot = snapshot, slot = slot, words = goal.words }
			table.insert(
				cells,
				Sheet.button(words.Swap, function()
					inputs.review(offer)
				end)
			)
		end
		table.insert(page.rows, { cells = cells })
	end
	local bonus = GoalsRowText.bonus(section)
	if bonus ~= nil then
		table.insert(
			page.rows,
			{ cells = { Sheet.label(GoalsRowText.bonusWords(words, section) or section.words), { amount = bonus } } }
		)
	end
	Sheet.grid(page.footer, { Sheet.button(words.InviteRow, inputs.invite) }, 1)
	return page
end
function Goals.summary(snapshot: Store.Payload?, tonight: string): (string?, number?, string?)
	if snapshot ~= nil then
		for _, section in snapshot.view.sections do
			if section.id == tonight and #section.rows > 0 then
				local done = 0
				local nextGoal: string? = nil
				for _, row in section.rows do
					if row.done then
						done += 1
					elseif nextGoal == nil then
						nextGoal = row.words
					end
				end
				return section.words .. " " .. tostring(done) .. "/" .. tostring(#section.rows),
					done / #section.rows,
					nextGoal
			end
		end
	end
	return nil, nil, nil
end
return table.freeze(Goals)
