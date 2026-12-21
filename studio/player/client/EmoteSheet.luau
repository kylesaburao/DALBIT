--!strict
-- The gesture, pose and dance grids. Choices always return the original
-- published slice so animation ownership stays with the playback client.
local Pages = require("./EmotePages")
local Sheet = require("./MoonSheet")
local Names = require("./HudNames")
local Icons = require("./HudIconShapes").Name
local Types = require("./HudTypes")
local Emote = {}
export type Move = { name: string, icon: string?, price: number?, lit: boolean, enabled: boolean, choose: () -> () }
export type Model = {
	title: string,
	tag: string?,
	labels: { string },
	selected: number,
	pick: (number) -> (),
	moves: { Move },
	actions: { Move },
	meters: { Types.SliderSpec },
	columns: number,
}
export type Input = {
	title: string,
	tag: string?,
	pages: { Pages.Page },
	seated: Pages.Page?,
	index: number,
	short: { [string]: string },
	icon: (Pages.Slice) -> string?,
	active: (Pages.Slice) -> boolean,
	playable: (Pages.Slice) -> boolean,
	choose: (Pages.Slice) -> (),
	turn: (number) -> (),
}
local function cell(move: Move): Sheet.Cell
	local price = move.price
	return {
		button = {
			text = move.name,
			icon = if price ~= nil then Icons.lock else move.icon,
			price = if price ~= nil
				then { currency = Names.Currency.Moon, value = price, tier = Names.Tier.Meta }
				else nil,
			role = Names.Role.Secondary,
			state = if not move.enabled
				then Names.ButtonState.Unavailable
				elseif move.lit then Names.ButtonState.Lit
				else Names.ButtonState.Rest,
			onActivated = move.choose,
		},
	}
end
function Emote.page(model: Model): Sheet.Page
	local page = Sheet.page(model.title, nil, nil)
	page.wide = true
	page.header.tag = model.tag
	if #model.labels > 1 then
		page.tabs = { labels = model.labels, selected = model.selected, pick = model.pick }
	end
	local regular: { Sheet.Cell } = {}
	local locked: { Sheet.Cell } = {}
	for _, move in model.moves do
		table.insert(if move.price ~= nil then locked else regular, cell(move))
	end
	Sheet.grid(page.rows, regular, model.columns)
	Sheet.grid(page.rows, locked, 1)
	for _, meter in model.meters do
		table.insert(page.rows, { cells = { { slider = meter } } })
	end
	local actions: { Sheet.Cell } = {}
	for _, action in model.actions do
		table.insert(actions, cell(action))
	end
	if #actions > 0 then
		Sheet.grid(page.footer, actions, #actions)
	end
	return page
end
function Emote.wheel(input: Input): Sheet.Page
	local labels = {}
	local current = input.seated or input.pages[input.index]
	if input.seated == nil then
		for _, page in input.pages do
			table.insert(labels, page.group.name)
		end
	end
	local moves: { Move } = {}
	for _, slice in current.slices do
		local available = input.playable(slice)
		local price = if available then nil else slice.price
		table.insert(moves, {
			name = Pages.wheelName(slice, input.short),
			icon = input.icon(slice),
			price = price,
			lit = input.active(slice),
			enabled = available or price ~= nil,
			choose = function()
				input.choose(slice)
			end,
		})
	end
	return Emote.page({
		title = input.title,
		tag = input.tag,
		labels = labels,
		selected = input.index,
		pick = function(index)
			input.turn(index - input.index)
		end,
		moves = moves,
		actions = {},
		meters = {},
		columns = if input.seated == nil and input.index == 1 then 3 else 2,
	})
end
return table.freeze(Emote)
