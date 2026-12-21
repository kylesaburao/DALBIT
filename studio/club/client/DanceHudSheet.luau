--!strict
-- Pure presentation of DanceHudDance's choices. Its onChoose still decides
-- whether to stop, play, pair or open the shop. Venue state owns the dock.
local Rules = require("./DanceHudRules")
local Word = require("./DanceHudNames").Word
local Dance = {}
-- Mix the club violet toward its LED white for readable controls on glass.
Dance.Tint = table.freeze({ Accent = 0.78, Ring = 0.60 })
export type Move = { name: string, icon: string?, price: number?, lit: boolean, enabled: boolean, choose: () -> () }
export type Meter = {
	label: string,
	value: number,
	min: number,
	max: number,
	step: number,
	format: (number) -> string,
	onChange: (number) -> (),
}
export type Model = {
	title: string,
	tag: string?,
	labels: { string },
	selected: number,
	pick: (number) -> (),
	moves: { Move },
	actions: { Move },
	meters: { Meter },
	columns: number,
}
export type Input = {
	tabs: { Rules.Tab },
	selected: number,
	playing: Rules.Slice?,
	sticks: boolean,
	venue: boolean,
	playable: (Rules.Slice) -> boolean,
	price: (Rules.Slice) -> number?,
	onChoose: (Rules.Slice) -> (),
	onTab: (number) -> (),
	onSticks: (boolean) -> (),
	onRandom: () -> (),
	onThrow: () -> (),
	lastThrow: number?,
	now: number,
	throwGap: number?,
	randomReady: boolean,
	randomOn: boolean,
	columns: number,
	speed: Meter,
	shake: Meter,
}
function Dance.model(input: Input): Model
	local labels = {}
	for _, tab in input.tabs do
		table.insert(labels, tab.group.name)
	end
	local playing = input.playing
	local out: Model = {
		title = Word.Dance,
		tag = if playing ~= nil then playing.name else nil,
		labels = labels,
		selected = input.selected,
		pick = input.onTab,
		moves = {},
		columns = input.columns,
		meters = { input.speed },
		actions = {
			{ name = Word.Random, lit = input.randomOn, enabled = input.randomReady, choose = input.onRandom },
			{
				name = Word.Glowsticks,
				lit = input.sticks,
				enabled = true,
				choose = function()
					input.onSticks(not input.sticks)
				end,
			},
		},
	}
	for _, slice in input.tabs[input.selected].slices do
		local spans = Rules.spans(slice, input.playable(slice))
		local move: Move = {
			name = slice.name,
			price = if spans then input.price(slice) else nil,
			lit = playing == slice and not input.randomOn,
			enabled = true,
			choose = function()
				input.onChoose(slice)
			end,
		}
		table.insert(out.moves, move)
	end
	if input.venue then
		table.insert(out.meters, input.shake)
	end
	if Rules.showThrow(input.venue, input.sticks) then
		table.insert(out.actions, {
			name = Word.Throw,
			enabled = Rules.throwReady(input.lastThrow, input.now, input.throwGap),
			lit = false,
			choose = input.onThrow,
		})
	end
	return out
end
return table.freeze(Dance)
