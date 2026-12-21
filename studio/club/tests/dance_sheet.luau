--!strict
-- luau studio/club/tests/dance_sheet.luau
local Dance = require("../client/DanceHudSheet")
local Rules = require("../client/DanceHudRules")
local Emote = require("../../player/client/EmoteSheet")
local Names = require("../../player/client/HudNames")
local function noop() end
local move: Rules.Slice = { dance = true, name = "ACTIVE", loop = true }
local paid: Rules.Slice = { dance = true, name = "LOCKED", loop = true, item = "fixture", price = 45 }
local meter: Dance.Meter = {
	label = "SPEED",
	min = 1,
	max = 3,
	step = 1,
	value = 2,
	onChange = noop,
	format = function(n: number)
		return tostring(n)
	end,
}
local chosen: Rules.Slice? = nil
local input: Dance.Input = {
	tabs = { { group = { key = "fixture", name = "GROUP" }, slices = { paid, move } } },
	selected = 1,
	playing = move,
	sticks = true,
	venue = true,
	playable = function(slice)
		return slice ~= paid
	end,
	price = function(slice)
		return slice.price
	end,
	onChoose = function(slice)
		chosen = slice
	end,
	onTab = noop,
	onSticks = noop,
	onRandom = noop,
	onThrow = noop,
	lastThrow = 7,
	now = 8,
	throwGap = 3,
	randomReady = true,
	randomOn = false,
	columns = 2,
	speed = meter,
	shake = meter,
}
local page = Emote.page(Dance.model(input))
assert(assert(page.rows[1].cells[1].button, "move").state == Names.ButtonState.Lit, "active dance")
assert(page.rows[2].cells[1].button, "locked").onActivated()
assert(chosen == paid, "locked choice keeps item")
assert(assert(page.footer[1].cells[3].button, "throw").state == Names.ButtonState.Unavailable, "cooldown")
input.venue = false
local away = Emote.page(Dance.model(input))
assert(#away.footer[1].cells == 2 and #away.rows == 3, "away hides shake and throw")
local gesture = { group = "sample", name = "GESTURE" }
local pose = { group = "seated", name = "POSE" }
local wheel: Emote.Input = {
	title = "EMOTE",
	pages = { { group = { key = "sample", name = "SAMPLE" }, slices = { gesture } } },
	index = 1,
	short = {},
	icon = function()
		return nil
	end,
	active = function()
		return false
	end,
	playable = function()
		return true
	end,
	choose = noop,
	turn = noop,
}
assert(assert(Emote.wheel(wheel).rows[1].cells[1].button, "gesture").text == gesture.name, "standing gesture")
wheel.seated = { group = { key = "seated", name = "SEATED" }, slices = { pose } }
assert(assert(Emote.wheel(wheel).rows[1].cells[1].button, "pose").text == pose.name, "seated pose")
print("PASS dance and emote sheets")
