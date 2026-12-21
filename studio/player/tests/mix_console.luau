--!strict
-- python3 studio/gates/luau_bundle.py studio/player/tests/mix_console.luau kit studio/npc/tests/kit.luau
local D = require("./kit_arg").load(...).Display
local Pages = require("../client/DjLinePages")
local Console = require("../client/MixConsole")
local Parts = require("../../services/ReplicatedStorage/DalbitMix/MixPanelNames")
local Names = require("../../services/ReplicatedStorage/DalbitMix/MixNames")
local View = require("../../services/ReplicatedStorage/DalbitMix/MixPanelDeckView")
local Panel = require("../../services/ReplicatedStorage/DalbitMix/MixLinePanel")
local Config = require("../../services/ReplicatedStorage/DalbitMix/MixConfig")
local Access = require("../../services/ReplicatedStorage/DalbitMix/MixPanelAccess")
local Strip = require("../../services/ReplicatedStorage/DalbitMix/MixLineView")
local Layout = require("../../services/ReplicatedStorage/DalbitMix/MixPanelLayout")
local function missing(): unknown
	return nil
end
local input: Panel.Input = {
	strip = Strip.stripOf(missing),
	mine = Strip.mineOf(missing),
	hall = Panel.hallOf(missing),
	extra = Panel.extraOf(missing),
	now = 0,
	loading = false,
	refused = false,
}
input.strip.voteEndsAt = Config.Vote.BarSeconds
input.strip.voteText = "VOTE"
input.mine.canVote = true
local rows = Panel.model(input).rows
local verb: string? = nil
local function press(i: number, j: number, part: Pages.Part)
	assert(rows[i].parts[j] == part, "lost action identity")
	verb = part.verb
end
local queue = assert(Pages.queue(Panel, Names, rows, press, nil), "missing vote")
local votes = assert(queue.rows[#queue.rows].actions, "missing ballot")
votes[1].onActivated()
assert(verb == Names.Verb.VoteYes, "wrong vote")
input.mine.state = Names.LineState.HandingOver
assert(Pages.queue(Panel, Names, Panel.model(input).rows, press, nil) == nil, "vote still visible on handover")
local tools = View.new()
local a, b = Names.Deck.A, Names.Deck.B
local access: Access.Access = {
	mode = Access.Mode.Owner,
	mine = { [a] = true, [b] = true },
	playhead = function()
		return 0, nil
	end,
}
local function available(name: string): boolean
	return Access.available(name, access)
end
View.press(tools, Parts.DeckPart.Size, a)
View.press(tools, Parts.DeckPart.Quantize, b)
for _, id in Names.Deck.Ids do
	local grid = View.settings(tools, id)
	assert((grid.size == Config.Grid.DefaultSize) == (id == b), "size leaked")
	assert((grid.quantize == Config.Grid.Quantize) == (id == a), "quantize leaked")
	access.mine[id] = false
	assert(not available(Parts.deck(id, Parts.DeckPart.Play)), "lost ownership")
	access.mine[id] = true
	for _, w in { D.ScreenInner, D.ScreenCompactInner } do
		local style = {
			Inner = w,
			Target = D.ScreenTarget,
			Pad = D.ScreenPad,
			Gap = D.ScreenGap,
			Action = D.ScreenAction,
			Meta = D.ScreenMeta,
			SectionGap = D.ScreenSectionGap,
		}
		for _, kind in { Parts.InputKind.Touch, Parts.InputKind.Mouse, Parts.InputKind.Gamepad } do
			for _, active in { {}, { [id] = true }, { [a] = true, [b] = true } } do
				local result = Layout.compute({
					viewport = { w = 1600, h = 900 },
					kind = kind,
					display = D,
					open = true,
					tab = Parts.Tab.DeckA,
					moreOpen = true,
					tools = active,
				})
				local named: { [string]: Layout.Rect } = {}
				local bank = Console.place(Parts, Names, function(name)
					local e = result.elements[name]
					if not e then
						return nil
					end
					named[name] = e.rect
					return e.rect
				end, active, w, style)
				assert(bank.tracks > bank.mixer, "navigation")
				for name, entry in result.elements do
					if name == Parts.deck(a, Parts.DeckPart.Back) or name == Parts.deck(b, Parts.DeckPart.Back) then
						assert(not named[name], "back must be in header")
						continue
					end
					if entry.interactive then
						assert(named[name], "missing control " .. name)
						assert(entry.rect.w >= style.Target and entry.rect.h >= style.Target, "undersized " .. name)
					end
				end
				for name, rect in named do
					assert(rect.x >= 0 and rect.x + rect.w <= w and rect.y + rect.h <= bank.height, "clipped " .. name)
					for other, r in named do
						assert(
							name == other
								or r.x >= rect.x + rect.w
								or rect.x >= r.x + r.w
								or r.y >= rect.y + rect.h
								or rect.y >= r.y + r.h,
							"overlap " .. name .. " " .. other
						)
					end
				end
			end
		end
	end
end
print("PASS live mixer banks, isolated deck tools, role loss and handover during vote")
