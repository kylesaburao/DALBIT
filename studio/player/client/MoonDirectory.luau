--!strict
-- MOON home and non-commerce pages. The tab registry supplies available
-- destinations. A registered Store still requires the player's buy policy.
local Names = require("./HudNames")
local Icons = require("./HudIconShapes").Name
local Tab = require("./MoonNames").Tab
local Rules = require("./MoonRules")
local Content = require("./MoonContentRules")
local Sheet = require("./MoonSheet")
local Directory = {}
local ORDER = table.freeze({ Tab.Shop, Tab.Owned, Tab.Album, Tab.Stats, Tab.Wraps, Tab.Events, Tab.Vip, Tab.Store })
local ICON: { [string]: string } = table.freeze({
	[Tab.Shop] = "cart",
	[Tab.Owned] = Icons.check,
	[Tab.Album] = Icons.star,
	[Tab.Stats] = "people",
	[Tab.Wraps] = Icons.cloche,
	[Tab.Events] = "clock",
	[Tab.Vip] = Icons.moon,
	[Tab.Store] = Icons.gift,
})
Directory.Title = "MOON"
export type Home = {
	registered: { string },
	profile: Rules.View?,
	status: string?,
	figure: string?,
	goal: string?,
	nextGoal: string?,
	progress: number?,
	open: (string) -> (),
}
function Directory.home(model: Home): Sheet.Page
	local page = Sheet.page(Directory.Title, nil, nil)
	page.wide = true
	local profile = model.profile
	local mission = if table.find(model.registered, Tab.Goals) ~= nil
		then Sheet.button(model.goal or Tab.Goals, function()
			model.open(Tab.Goals)
		end)
		else nil
	if profile ~= nil then
		page.lead = {
			wallet = {
				balance = profile.balance,
				figure = model.figure,
				mission = if mission ~= nil then mission.button else nil,
				progress = model.progress,
				nextGoal = model.nextGoal,
			},
		}
	elseif mission ~= nil then
		Sheet.grid(page.rows, { mission }, 1)
	end
	page.header.tag = model.status
	local links: { Sheet.Cell } = {}
	for _, tab in ORDER do
		if table.find(model.registered, tab) == nil then
			continue
		end
		if tab == Tab.Store and (profile == nil or not profile.canBuy) then
			continue
		end
		if profile == nil and tab ~= Tab.Events then
			continue
		end
		table.insert(links, {
			tile = true,
			button = {
				text = tab,
				icon = ICON[tab],
				role = if tab == Tab.Shop then Names.Role.Primary else Names.Role.Secondary,
				onActivated = function()
					model.open(tab)
				end,
			},
		})
	end
	Sheet.grid(page.rows, links, 2)
	return page
end
function Directory.facts(title: string, groups: { Content.Group }, back: () -> ()): Sheet.Page
	local page = Sheet.page(title, Directory.Title, back)
	for _, group in groups do
		Sheet.fact(page, group.heading, group.state or "")
		for _, fact in group.facts do
			Sheet.fact(page, fact.label, fact.value)
		end
	end
	return page
end
function Directory.album(sections: { Rules.AlbumSection }, open: (string) -> (), back: () -> ()): Sheet.Page
	local page = Sheet.page(Tab.Album, Directory.Title, back)
	page.wide = true
	local total, owned = 0, 0
	for _, section in sections do
		if section.group ~= nil then
			Sheet.fact(page, section.group, section.set or "")
		end
		local cells: { Sheet.Cell } = {}
		for _, card in section.cards do
			total += 1
			if card.collected then
				owned += 1
				table.insert(cells, {
					card = {
						key = card.id,
						name = card.name,
						onActivated = function()
							open(card.id)
						end,
					},
				})
			else
				local locked = Sheet.button("LOCKED", function() end, nil, false)
				locked.tile = true
				if locked.button ~= nil then
					locked.button.icon = Icons.lock
				end
				table.insert(cells, locked)
			end
		end
		Sheet.grid(page.rows, cells, 2)
	end
	page.header.tag = tostring(owned) .. " / " .. tostring(total)
	return page
end
function Directory.card(
	card: Rules.Card,
	reverse: boolean,
	flip: () -> (),
	hold: (string) -> (),
	back: () -> ()
): Sheet.Page
	local page = Sheet.page(card.name, Tab.Album, back)
	table.insert(page.rows, { targets = 3, cells = { { art = card.id } } })
	if reverse then
		Sheet.fact(page, "COLLECTED", card.date or "")
	end
	Sheet.grid(page.footer, {
		Sheet.button("FLIP", flip),
		Sheet.button(if card.held then "PUT AWAY" else "HOLD", function()
			hold(card.id)
		end, Names.Role.Primary, card.collected),
	}, 2)
	return page
end
return table.freeze(Directory)
