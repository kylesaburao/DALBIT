-- Offline tests for the player settings (phase 5q: the pure modules studio/player/client/SettingsRules.luau with the
-- server's change and save scheduler and the panel's place beside the gear (its gap, and the gear's hover label kept off
-- it, studio/player/client/EdgeDiscRules.luau),
-- studio/player/client/MixerGraph.luau and studio/player/client/SettingsNames.luau). Run from the repo root:
--     luau studio/player/tests/settings.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The settings'
-- values below are the tests' own (Kit.Settings.Client's shape, not its numbers), except the HUD geometry, which takes
-- the dance HUD's and the topbar's sizes as published, so the clearance checks follow Kit.
local SettingsRules = require("../client/SettingsRules")
local EdgeSlot = require("../client/EdgeSlot")
local MixerGraph = require("../client/MixerGraph")
local SettingsNames = require("../client/SettingsNames")
local EdgeDiscRules = require("../client/EdgeDiscRules")
local HudLayout = require("../client/HudLayout")
local HudNames = require("../client/HudNames")
local TextWidth = require("./text_width")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local CLIENT = {
	Sliders = "Music,Ambience,Effects",
	Toggles = "ReduceMotion",
	Default_Music = 1,
	Default_Ambience = 1,
	Default_Effects = 1,
	Default_ReduceMotion = false,
	Min = 0,
	Max = 1,
	Step = 0.05,
}
local R = SettingsRules.fromConfig(function(name)
	return CLIENT[name]
end)
local VERSION = 1

-- ---------------------------------------------------------------- the rules
test("rules: the names, kinds and order from the config", function()
	local K = SettingsRules.KIND
	truthy(R.kinds.Music == K.Slider and R.kinds.Effects == K.Slider, "sliders are numbers")
	truthy(R.kinds.ReduceMotion == SettingsRules.KIND.Toggle, "toggles are booleans")
	truthy(table.concat(R.order, ",") == "Music,Ambience,Effects,ReduceMotion", "sliders then toggles")
	truthy(R.defaults.Music == 1 and R.defaults.ReduceMotion == false, "defaults")
end)

test("check: whitelist and types", function()
	truthy(not SettingsRules.check(R, "Volume", 0.5), "an unknown name")
	truthy(not SettingsRules.check(R, nil, 0.5), "no name")
	truthy(not SettingsRules.check(R, 5, 0.5), "a number for a name")
	truthy(not SettingsRules.check(R, "Music", "0.5"), "a string for a volume")
	truthy(not SettingsRules.check(R, "Music", true), "a boolean for a volume")
	truthy(not SettingsRules.check(R, "ReduceMotion", 1), "a number for a toggle")
	truthy(not SettingsRules.check(R, "Music", 0 / 0), "NaN")
	truthy(not SettingsRules.check(R, "Music", math.huge), "infinity")
	truthy(not SettingsRules.check(R, "Music", {}), "a table")
	local ok, v = SettingsRules.check(R, "ReduceMotion", true)
	truthy(ok and v == true, "a toggle passes as it is")
end)

test("check: clamps and rounds to the step", function()
	local function value(x)
		local ok, v = SettingsRules.check(R, "Ambience", x)
		truthy(ok, "passes")
		return v
	end
	near(value(-3), 0, "below the range")
	near(value(7), 1, "above the range")
	near(value(0.52), 0.5, "down to a step")
	near(value(0.53), 0.55, "up to a step")
	near(value(1), 1, "the top")
	for i = 0, 20 do
		local v = value(i * 0.05 + 0.01)
		near(SettingsRules.snap(R, v), v, "a snapped value is stable")
	end
end)

test("store: encode, decode and their guards", function()
	local values = { Music = 0.25, Ambience = 0.5, Effects = 0, ReduceMotion = true }
	local stored = SettingsRules.encode(R, values, VERSION)
	truthy(stored.v == VERSION and stored.music == 0.25 and stored.reduceMotion == true, "the stored keys")
	local back = SettingsRules.decode(R, stored, VERSION)
	for name, v in values do
		truthy(back[name] == v, "round trip " .. name)
	end
	local fresh = SettingsRules.decode(R, nil, VERSION)
	truthy(fresh.Music == 1 and fresh.ReduceMotion == false, "nothing stored: the defaults")
	local other = SettingsRules.decode(R, { v = VERSION + 1, music = 0 }, VERSION)
	truthy(other.Music == 1, "another format: the defaults")
	local bad = SettingsRules.decode(R, { v = VERSION, music = "loud", effects = 9, reduceMotion = 1 }, VERSION)
	truthy(bad.Music == 1 and bad.Effects == 1 and bad.ReduceMotion == false, "bad entries: defaults or clamped")
	truthy(SettingsRules.decode(R, "junk", VERSION).Ambience == 1, "not a table")
	truthy(fresh ~= R.defaults, "decode never hands out the defaults table itself")
end)

test("labels", function()
	truthy(SettingsRules.label("Music") == "MUSIC", "one word")
	truthy(SettingsRules.label("ReduceMotion") == "REDUCE MOTION", "two words")
	truthy(SettingsRules.storeKey("ReduceMotion") == "reduceMotion", "the store key")
	truthy(SettingsRules.labelOf(R, "ReduceMotion") == "REDUCE MOTION", "no own label: its name's words")
end)

test("left-handed: a toggle with its own label, off by default, stored and read back", function()
	local client = table.clone(CLIENT)
	client.Toggles = "ReduceMotion,LeftHanded"
	client.Default_LeftHanded = false
	client.Label_LeftHanded = "LEFT-HANDED"
	local r = SettingsRules.fromConfig(function(name)
		return client[name]
	end)
	truthy(r.kinds.LeftHanded == "boolean", "a toggle")
	truthy(r.order[#r.order] == "LeftHanded", "after reduce motion")
	truthy(r.defaults.LeftHanded == false, "right-handed by default")
	truthy(SettingsRules.labelOf(r, "LeftHanded") == "LEFT-HANDED", "its own label, hyphen kept")
	truthy(SettingsRules.labelOf(r, "Music") == "MUSIC", "the others keep their names' words")
	local ok, v = SettingsRules.check(r, "LeftHanded", true)
	truthy(ok and v == true, "may be switched on")
	local stored = SettingsRules.encode(
		r,
		{ Music = 1, Ambience = 1, Effects = 1, ReduceMotion = false, LeftHanded = true },
		VERSION
	)
	truthy(stored.leftHanded == true, "stored as leftHanded")
	truthy(SettingsRules.decode(r, stored, VERSION).LeftHanded == true, "read back")
	-- a stored table from before the setting: the default
	truthy(SettingsRules.decode(r, { v = VERSION, music = 1 }, VERSION).LeftHanded == false, "older stores: off")
end)

test("a flag alone may only turn on", function()
	-- catches a client that clears a flag by naming it
	local client = table.clone(CLIENT)
	client.Flags = "FlashSeen_Club"
	local r = SettingsRules.fromConfig(function(name)
		return client[name]
	end)
	local ok = SettingsRules.check(r, "FlashSeen_Club", false)
	truthy(not ok, "a flag cannot be turned off by naming it")
	truthy(SettingsRules.check(r, "FlashSeen_Club", true), "a flag turns on")
end)

test("the panel's test entry takes a change only as its own control would", function()
	-- catches a hook that applies before the server's values arrive (the panel would then send a default over them), one
	-- that reaches a setting the panel doesn't draw (a flag), and one that skips check's types and steps
	local client = table.clone(CLIENT)
	client.Flags = "FlashSeen_Club"
	local r = SettingsRules.fromConfig(function(name)
		return client[name]
	end)
	truthy(not SettingsRules.hookChange(r, false, "ReduceMotion", true), "refused before the server's values")
	truthy(not SettingsRules.hookChange(r, true, "FlashSeen_Club", true), "a flag is no panel setting")
	truthy(not SettingsRules.hookChange(r, true, "Volume", 0.5), "an unknown name")
	truthy(not SettingsRules.hookChange(r, true, nil, true), "no name")
	truthy(not SettingsRules.hookChange(r, true, "ReduceMotion", 1), "a number for a toggle")
	local ok, v = SettingsRules.hookChange(r, true, "ReduceMotion", true)
	truthy(ok and v == true, "a toggle turns on")
	ok, v = SettingsRules.hookChange(r, true, "ReduceMotion", false)
	truthy(ok and v == false, "and off")
	ok, v = SettingsRules.hookChange(r, true, "Music", 0.52)
	truthy(ok, "a volume passes")
	near(v, 0.5, "on a step, as check gives it")
	truthy(SettingsNames.Inst.Hook ~= nil, "the hook has its name")
end)

-- ---------------------------------------------------------------- the slider
test("slider: pointer to value and back", function()
	near(SettingsRules.fromPointer(R, 100, 100, 200), 0, "at the rail's left end")
	near(SettingsRules.fromPointer(R, 300, 100, 200), 1, "at its right end")
	near(SettingsRules.fromPointer(R, 50, 100, 200), 0, "left of the rail")
	near(SettingsRules.fromPointer(R, 999, 100, 200), 1, "right of the rail")
	near(SettingsRules.fromPointer(R, 200, 100, 200), 0.5, "the middle")
	near(SettingsRules.fromPointer(R, 204, 100, 200), 0.5, "snaps to the nearest step")
	near(SettingsRules.fromPointer(R, 150, 100, 0), 1, "a rail not laid out yet stays finite")
	for i = 0, 20 do
		local v = i * 0.05
		local x = 100 + SettingsRules.share(R, v) * 200
		near(SettingsRules.fromPointer(R, x, 100, 200), SettingsRules.snap(R, v), "the fill's end maps back")
	end
	truthy(SettingsRules.percent(R, SettingsRules.snap(R, 0.35)) == 35, "the readout")
end)

test("slider: share to volume, its snaps and its readout (HudInputs.slider)", function()
	near(SettingsRules.fromShare(R, 0), 0, "the left end: silent")
	near(SettingsRules.fromShare(R, 1), 1, "the right end: as built")
	near(SettingsRules.fromShare(R, 0.79), 0.8, "a share between steps lands on the nearest")
	near(SettingsRules.fromShare(R, -0.5), 0, "left of the rail")
	near(SettingsRules.fromShare(R, 1.5), 1, "right of the rail")
	local snaps = SettingsRules.snaps(R)
	truthy(#snaps == math.round((R.max - R.min) / R.step) + 1, "a snap per step, both ends included")
	near(snaps[1], 0, "the first snap at the left end")
	near(snaps[#snaps], 1, "the last at the right end")
	for i = 2, #snaps do
		truthy(snaps[i] > snaps[i - 1], "snaps in order")
		near(SettingsRules.fromShare(R, snaps[i]), SettingsRules.snap(R, R.min + (i - 1) * R.step), "snap " .. i)
	end
	local FORMAT = "%d%%" -- the tests' own: Kit.Settings.Client.ReadoutFormat's shape
	truthy(SettingsRules.readout(R, 0.8, FORMAT) == "80%", "the readout: 80%")
	truthy(SettingsRules.readout(R, 1, FORMAT) == "100%", "100%")
	truthy(SettingsRules.readout(R, 0, FORMAT) == "0%", "0%")
end)

test("the change gap", function()
	truthy(SettingsRules.wait(0, 10, 0.25) == 0, "long after: now")
	near(SettingsRules.wait(10, 10.1, 0.25), 0.15, "inside the gap: its rest")
	truthy(SettingsRules.wait(-math.huge, 0, 0.25) == 0, "never applied: now")
end)

-- the server's scheduler, on the tests' own clock and gap
local GAP = 0.25

test("scheduler: a first change flushes now; one inside the gap waits for its rest, then the latest applies", function()
	local s = SettingsRules.scheduler()
	truthy(SettingsRules.queue(s, "Music", 0.5, 10, GAP) == 0, "the first change: now")
	local applied: { [string]: any } = {}
	local function apply(name: string, v: any)
		applied[name] = v
	end
	local token = SettingsRules.flush(s, 10, apply)
	truthy(token ~= nil and applied.Music == 0.5, "flushed: applied, a save due")
	near(SettingsRules.queue(s, "Music", 0.6, 10.1, GAP) :: number, 0.15, "inside the gap: its rest")
	truthy(s.waiting, "a flush waits")
	truthy(SettingsRules.queue(s, "Music", 0.7, 10.2, GAP) == nil, "another change while it waits: no new timer")
	truthy(SettingsRules.queue(s, "ReduceMotion", true, 10.2, GAP) == nil, "another setting joins the wait")
	SettingsRules.gapEnded(s)
	truthy(not s.waiting, "the wait is over")
	table.clear(applied)
	local later = SettingsRules.flush(s, 10.25, apply)
	truthy(applied.Music == 0.7 and applied.ReduceMotion == true, "each setting's latest")
	truthy(later ~= nil and token ~= nil and later > token, "a new save due")
	truthy(SettingsRules.flush(s, 10.3, apply) == nil, "nothing queued: no flush, no save due")
	truthy(SettingsRules.queue(s, "Music", 0.8, 11, GAP) == 0, "after the gap: now again")
end)

test("scheduler: only the latest save due runs, and only what is unsaved and may be saved", function()
	local s = SettingsRules.scheduler()
	local function forbidden(): boolean
		error("unexpected write")
	end
	SettingsRules.save(s, true, forbidden, nil)
	SettingsRules.queue(s, "Music", 0.5, 0, GAP)
	local first = SettingsRules.flush(s, 0, function() end) :: number
	SettingsRules.queue(s, "Music", 0.4, 1, GAP)
	local second = SettingsRules.flush(s, 1, function() end) :: number
	truthy(not SettingsRules.isLatest(s, first), "an earlier save is overtaken")
	truthy(SettingsRules.isLatest(s, second), "the latest runs")
	SettingsRules.save(s, false, forbidden, nil)
	SettingsRules.save(s, true, function()
		return false
	end, nil)
	truthy(s.dirty, "failed save stays dirty")
	SettingsRules.save(s, true, function()
		return true
	end, nil)
	truthy(not s.dirty, "successful save clears dirty")
	SettingsRules.save(s, true, forbidden, nil)
end)

test("leave joins the timed write and drains the newest value through success or exhaustion", function()
	for _, recover in { true, false } do
		local s = SettingsRules.scheduler()
		local value, saved, writes, retries, completed = 0, 0, 0, 0, 0
		local function change(v: number)
			SettingsRules.queue(s, "Music", v, 0, GAP)
			SettingsRules.flush(s, 0, function(_, current)
				value = current
			end)
		end
		local function write(): boolean
			local snapshot = value
			writes += 1
			if writes == 1 then
				coroutine.yield()
				return false
			end
			if recover then
				saved = snapshot
			end
			return recover
		end
		change(0.5)
		local timed = coroutine.create(function()
			SettingsRules.save(s, true, write, nil)
		end)
		assert(coroutine.resume(timed))
		change(0.7)
		SettingsRules.save(s, true, write, {
			attempts = 2,
			retry = function()
				retries += 1
			end,
			done = function(ok)
				truthy(ok == recover, "exhaustion reported")
				completed += 1
			end,
		})
		truthy(writes == 1 and completed == 0, "close waits for the writer")
		assert(coroutine.resume(timed))
		truthy(completed == 1 and s.dirty ~= recover, "one terminal result")
		truthy(if recover then saved == 0.7 and writes == 2 else writes == 3 and retries == 2, "bounded drain")
	end
end)

-- ---------------------------------------------------------------- the panel beside the gear
-- The gear's place is EdgeSlot's (studio/player/tests/edge.luau proves it, on Kit's own values); here the panel
-- beside it, on the tests' own copy of the dance HUD's sizes (Kit.ClubLife.Client) and the edge discs' order
-- (Kit.Display.EdgeButtons).
local P = {
	ReferenceHeight = 720,
	MinScale = 0.7,
	MaxScale = 1.4,
	ScreenMargin = 16,
	ButtonSize = 64,
	ButtonGap = 16,
	RowGap = 8,
	TargetSpacing = 8,
}
local EDGE = "Settings,Staff,Dance,Emote,Moon,Photo"
-- screens: width, height and the topbar's inset (landscape phones and tablets, desktops)
local SCREENS =
	{ { 667, 375, 58 }, { 640, 360, 58 }, { 844, 390, 58 }, { 1024, 768, 58 }, { 1920, 1080, 58 }, { 1366, 768, 36 } }
local PANEL_H = 400 -- the tests' own: a panel's content height (px at ReferenceHeight), taller than a phone's screen

test("panel: beside the gear and on screen", function()
	for _, screen in SCREENS do
		local w, h = screen[1], screen[2] - screen[3]
		local s = SettingsRules.scale(screen[2], P)
		for _, staff in { true, false } do
			local slot = EdgeSlot.place(EDGE, "Settings", { Staff = staff, Dance = true }, h, s, P) :: EdgeSlot.Slot
			local right, centre, size = w - slot.inset, h / 2 - slot.rise, slot.size
			local where = w .. "x" .. screen[2] .. (if staff then " staff" else "")
			local pRight, top, ph = SettingsRules.panel(right, centre, size, PANEL_H * s, h, s, P)
			truthy(pRight <= right - size and top >= 0 and top + ph <= h, "the panel beside it, on screen at " .. where)
		end
	end
end)

-- the spec's gap between a disc and its panel (panel 03: "a 16 px gap", calculations section 4), between the two as
-- drawn; the tests' own copy of Kit.Display's RingWidth (the panel's edge line, drawn outside its frame; the disc's
-- ring stands inside its ButtonSize, EdgeDisc), PanelWidth, PanelPadding and RowGap (the hover label's gap from its disc)
local SPEC_GAP, RING_WIDTH, PANEL_W, PANEL_PAD = 16, 2, 240, 20
local LINES = RING_WIDTH

test("panel: the spec's gap from the gear between the panel's edge line and the gear's ring as drawn", function()
	truthy(P.ButtonGap == SPEC_GAP, "ButtonGap is the spec's gap")
	for _, screen in SCREENS do
		local w, h = screen[1], screen[2] - screen[3]
		local s = SettingsRules.scale(screen[2], P)
		for _, staff in { true, false } do
			local slot = EdgeSlot.place(EDGE, "Settings", { Staff = staff, Dance = true }, h, s, P) :: EdgeSlot.Slot
			local right, centre, size = w - slot.inset, h / 2 - slot.rise, slot.size
			local pRight = SettingsRules.panel(right, centre, size, PANEL_H * s, h, s, P, LINES)
			-- the panel's line ends RING_WIDTH outside its frame; the gear's ring ends at its own edge
			local drawn = (right - size) - (pRight + RING_WIDTH * s)
			near(drawn, SPEC_GAP * s, "the gap as drawn at " .. w .. "x" .. screen[2])
		end
	end
	local plain = SettingsRules.panel(1000, 300, 64, 200, 600, 1, P)
	near(plain, 1000 - 64 - P.ButtonGap, "no lines: the frames ButtonGap apart (the other panels' call)")
end)

test("panel: the gear's hover label would cross the open panel's controls, so the lit gear shows none", function()
	local w, h = 1920, 1080 - 58 -- the tests' own: a desktop under the topbar's inset
	local s = SettingsRules.scale(1080, P)
	local slot = EdgeSlot.place(EDGE, "Settings", { Staff = true, Dance = true }, h, s, P) :: EdgeSlot.Slot
	local right, centre, size = w - slot.inset, h / 2 - slot.rise, slot.size
	local pRight, top, ph = SettingsRules.panel(right, centre, size, PANEL_H * s, h, s, P, LINES)
	-- the controls' column: PanelPadding inside the panel's sides, the panel's full height
	local colLeft, colRight = pRight - (PANEL_W - PANEL_PAD) * s, pRight - PANEL_PAD * s
	-- the label: its right edge RowGap left of the gear, centred on it, at least its words wide (SETTINGS)
	local labelRight = right - HudLayout.hoverLabel(size, P.RowGap * s)
	local labelLeft = labelRight - TextWidth.width("Settings", TextWidth.AT) * s
	local crosses = labelLeft < colRight and labelRight > colLeft and centre > top and centre < top + ph
	truthy(crosses, "shown, the label would stand over the panel's controls")
	for _, motion in { HudNames.Motion.Still, HudNames.Motion.Breathe } do
		local look = EdgeDiscRules.look(HudNames.State.Lit, true, motion, false)
		truthy(look.label == false, "the lit (open) gear under the mouse shows no label")
	end
	truthy(EdgeDiscRules.look(HudNames.State.Rest, true, HudNames.Motion.Still, false).label, "closed: it shows")
end)

test("panel: cut short (and scrolling) only when its content is taller than the screen's margins allow", function()
	local w, h = 1920, 1080 - 58 -- the tests' own: a desktop under the topbar's inset
	local s = SettingsRules.scale(1080, P)
	local slot = EdgeSlot.place(EDGE, "Settings", { Staff = true, Dance = true }, h, s, P) :: EdgeSlot.Slot
	local right, centre, size = w - slot.inset, h / 2 - slot.rise, slot.size
	local room = h - 2 * P.ScreenMargin * s
	local _, _, fitH, fitCut = SettingsRules.panel(right, centre, size, room, h, s, P)
	truthy(fitH == room and fitCut == false, "content that fits exactly: not cut, no scroll bar")
	local _, _, tallH, tallCut = SettingsRules.panel(right, centre, size, room + 1, h, s, P)
	truthy(tallH == room and tallCut == true, "a pixel taller: cut to the margins, the scroll bar shown")
end)

test("gear: a ring with square teeth proud of it, inside its circle, the hole open", function()
	-- the tests' own: a 32-unit gear (half a 64-unit disc), 4-unit ring, six teeth 6 wide, a third of the radius long
	local size, weight, teeth, width, share = 32, 4, 6, 6, 1 / 3
	local art = SettingsRules.gear(size, weight, teeth, width, share)
	local outer = size / 2
	local edge = art.ring + weight / 2 -- the ring's outer edge
	truthy(#art.bars == teeth, "a bar per tooth")
	near(outer - edge, outer * share, "the teeth stand a share of the radius proud of the ring")
	truthy(art.ring - weight / 2 > 0, "the ring's hole open")
	for i, b in art.bars do
		local r = math.sqrt(b.x * b.x + b.y * b.y)
		near(b.width, width, "tooth " .. i .. "'s width")
		truthy(b.width > weight, "tooth " .. i .. " wider than the ring's line")
		-- a radial bar: its outer end on the circle, its inner corners on the ring's outer edge
		near(r + b.length / 2, outer, "tooth " .. i .. " reaches the circle")
		near((r - b.length / 2) ^ 2 + (b.width / 2) ^ 2, edge * edge, "tooth " .. i .. "'s corners on the ring")
		-- along its radius: its rotation and its direction from the centre the same line (either way)
		near(math.sin(math.atan2(b.y, b.x) - math.rad(b.rotation)), 0, "tooth " .. i .. " radial")
	end
	-- neighbouring teeth clear of each other where they meet the ring: the arc between centres wider than a tooth
	truthy(2 * math.pi * edge / teeth > width, "the teeth apart")
	near(art.bars[1].x, 0, "the first tooth at the top")
	truthy(art.bars[1].y < 0, "the first tooth above the centre")
end)

-- ---------------------------------------------------------------- the Mixer's grouping
local MAP = { MusicGroup = "Music", CharacterGroup = "Effects", DefaultGroup = "Ambience" }

test("classify: the tag, a character, the asset, the default", function()
	local tagged = { tagged = true, character = true, assetGroup = "Effects" }
	truthy(MixerGraph.classify(tagged, MAP) == "Music", "the tag first")
	truthy(MixerGraph.classify({ character = true, assetGroup = "Music" }, MAP) == "Effects", "a character's footsteps")
	truthy(MixerGraph.classify({ assetGroup = "Effects" }, MAP) == "Effects", "by asset")
	truthy(MixerGraph.classify({ assetGroup = "Music" }, MAP) == "Music", "a playlist track by asset")
	truthy(MixerGraph.classify({}, MAP) == "Ambience", "the rest")
	-- Catches a crossfade's tail (an untagged local player of a playlist asset) left out of the Music group
	local tail = { tagged = false, tail = true, character = false, assetGroup = "Effects" }
	truthy(MixerGraph.classify(tail, MAP) == "Music", "a crossfade tail is music")
end)

-- a mock audio tree: instances are tables { class, name, group (a player's) }; Wires { class = "Wire", from, to }
local function mock()
	local made = { faders = {}, wires = {}, gone = {} }
	local K = MixerGraph.KIND
	local KIND = {
		AudioPlayer = K.Player,
		AudioEmitter = K.Output,
		AudioDeviceOutput = K.Output,
		AudioFader = K.Node,
		AudioFilter = K.Node,
	}
	local api = {
		kind = function(inst)
			return KIND[inst.class] or K.Other
		end,
		source = function(w)
			return w.from
		end,
		target = function(w)
			return w.to
		end,
		setSource = function(w, inst)
			w.from = inst
		end,
		classify = function(player)
			return player.group
		end,
		fader = function(source, group)
			local f = { class = "AudioFader", name = "Mixer" .. group, volume = 1, local_ = true, parent = source }
			local w = { class = "Wire", from = source, to = f, local_ = true }
			table.insert(made.faders, f)
			table.insert(made.wires, w)
			return f, w
		end,
		volume = function(f, v)
			f.volume = v
		end,
		rename = function(f, group)
			f.name = "Mixer" .. group
		end,
		-- the callbacks wait here until a test says the instance left the game
		onGone = function(i, fn)
			made.gone[i] = fn
		end,
	}
	local function inst(class, fields)
		local t = fields or {}
		t.class = class
		return t
	end
	local function wire(from, to)
		return { class = "Wire", from = from, to = to }
	end
	return api, made, inst, wire
end

-- What reaches an output: each Wire's chain back to its players, as "player>...>output" paths through the faders.
local function reaches(wires, output)
	local out = {}
	for _, w in wires do
		if w.to == output then
			table.insert(out, w.from)
		end
	end
	return out
end

test("mixer: a zone chain (player, filter, fader, many emitters) gets one fader after its last node", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local p = inst("AudioPlayer", { group = "Music" })
	local filter, fader = inst("AudioFilter"), inst("AudioFader")
	local e1, e2, e3 = inst("AudioEmitter"), inst("AudioEmitter"), inst("AudioEmitter")
	local analyzer = inst("AudioAnalyzer")
	-- the emitter wires arrive first (the order streaming may give), then the chain
	local ws =
		{ wire(fader, e1), wire(fader, e2), wire(p, analyzer), wire(p, filter), wire(filter, fader), wire(fader, e3) }
	for _, w in ws do
		g:consider(w)
	end
	g:retry()
	truthy(#made.faders == 1, "one group fader for the source, made " .. #made.faders)
	local gf = made.faders[1]
	truthy(gf.parent == fader and made.wires[1].from == fader and made.wires[1].to == gf, "fed by the source")
	for _, e in { e1, e2, e3 } do
		local from = reaches(ws, e)
		truthy(#from == 1 and from[1] == gf, "each emitter hears the group fader only")
	end
	truthy(ws[3].from == p and ws[3].to == analyzer, "the analyzer stays on the player")
	truthy(ws[4].from == p and ws[5].from == filter, "the chain's own wires stay")
end)

test("mixer: idempotent", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local p, e = inst("AudioPlayer", { group = "Effects" }), inst("AudioEmitter")
	local w = wire(p, e)
	truthy(g:consider(w) == MixerGraph.RESULT.Done, "inserted")
	truthy(g:consider(w) == MixerGraph.RESULT.Done, "again: nothing to do")
	g:consider(made.wires[1])
	g:retry()
	truthy(#made.faders == 1 and w.from == made.faders[1], "still one fader, still in place")
	-- a second emitter wired from the same player later (an emitter streamed in) shares the fader
	local e2 = inst("AudioEmitter")
	local w2 = wire(p, e2)
	g:consider(w2)
	truthy(#made.faders == 1 and w2.from == made.faders[1], "shared")
	-- a fresh copy of the same wire (streamed out and in) with its original source
	local w3 = wire(p, e)
	g:consider(w3)
	truthy(#made.faders == 1 and w3.from == made.faders[1], "a re-streamed wire joins the fader")
end)

test("mixer: shared emitters keep each sound's group (music and walla on one emitter)", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local music, walla = inst("AudioPlayer", { group = "Music" }), inst("AudioPlayer", { group = "Ambience" })
	local wallaFader = inst("AudioFader")
	local e = inst("AudioEmitter")
	local ws = { wire(music, e), wire(walla, wallaFader), wire(wallaFader, e) }
	for _, w in ws do
		g:consider(w)
	end
	truthy(#made.faders == 2, "a fader per source")
	local groups = {}
	for _, f in made.faders do
		groups[f.name] = f
	end
	truthy(groups.MixerMusic and groups.MixerAmbience, "one of each group")
	g:setVolume("Music", 0.3)
	g:setVolume("Ambience", 0.7)
	near(groups.MixerMusic.volume, 0.3, "music's volume")
	near(groups.MixerAmbience.volume, 0.7, "ambience's volume")
	-- a fader made after the volume is set starts at it
	local late = inst("AudioPlayer", { group = "Music" })
	g:consider(wire(late, inst("AudioEmitter")))
	near(made.faders[3].volume, 0.3, "a new fader takes its group's volume")
end)

test("mixer: waits for streamed ends and chains, leaves foreign chains and other targets", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local p, e = inst("AudioPlayer", { group = "Effects" }), inst("AudioEmitter")
	local w = wire(nil, e)
	truthy(g:consider(w) == MixerGraph.RESULT.Pending, "no source yet")
	w.from = p
	g:retry()
	truthy(w.from == made.faders[1], "inserted once the source resolved")
	-- a sizzle-style chain whose input wire comes later
	local tableFader, e2 = inst("AudioFader"), inst("AudioEmitter")
	local w2 = wire(tableFader, e2)
	truthy(g:consider(w2) == MixerGraph.RESULT.Pending, "the chain is incomplete")
	g:consider(wire(p, tableFader))
	g:retry()
	truthy(w2.from == made.faders[2] and made.faders[2].parent == tableFader, "inserted once the chain arrived")
	-- voice chat: a microphone's chain is not the Mixer's
	local mic = inst("AudioDeviceInput")
	local w3 = wire(mic, inst("AudioEmitter"))
	truthy(g:consider(w3) == MixerGraph.RESULT.Skip and w3.from == mic, "a microphone's wire is left")
	-- the listener's output stays
	local listener, out = inst("AudioListener"), inst("AudioDeviceOutput")
	local w4 = wire(listener, out)
	truthy(g:consider(w4) == MixerGraph.RESULT.Skip and w4.from == listener, "the listener's output is left")
	-- a player wired straight to a device output (a UI sound) is grouped
	local ui = inst("AudioPlayer", { group = "Effects" })
	local w5 = wire(ui, out)
	truthy(g:consider(w5) == MixerGraph.RESULT.Done and w5.from ~= ui, "a non-spatial player is grouped")
	-- a loop of wires between processors ends
	local a, b = inst("AudioFader"), inst("AudioFader")
	g:consider(wire(a, b))
	g:consider(wire(b, a))
	truthy(
		g:consider(wire(a, inst("AudioEmitter"))) == MixerGraph.RESULT.Skip,
		"a loop with no player ends, left alone"
	)
end)

local function count(t): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

-- Catches a player wired before its music tag arrives: its fader was made under the group classify gave then (the
-- default or asset group) and stayed there, so the Music slider never reached it (Sound_Dj's MusicDj under Ambience).
test("mixer: a tag added or removed after the wires regroups the player's fader", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local p, filter, e = inst("AudioPlayer", { group = "Ambience" }), inst("AudioFilter"), inst("AudioEmitter")
	g:consider(wire(p, filter))
	g:consider(wire(filter, e))
	local fader = made.faders[1]
	truthy(made.faders[2] == nil and g.groups.Ambience[fader] == true, "wired untagged: the fader is in Ambience")
	g:setVolume("Music", 0.3)
	g:setVolume("Ambience", 0.8)
	near(fader.volume, 0.8, "the fader hears Ambience")
	truthy(g:regroup(p) == 0, "nothing to move while the group is unchanged")
	p.group = "Music"
	truthy(g:regroup(p) == 1, "tagged: the fader moves")
	truthy(g.groups.Music[fader] == true and g.groups.Ambience[fader] == nil, "it is in Music, out of Ambience")
	truthy(g.ours[fader] == "Music" and g.faders[filter].group == "Music", "its records follow")
	truthy(fader.name == "MixerMusic", "its name follows")
	near(fader.volume, 0.3, "it takes the Music volume at once")
	g:setVolume("Music", 0.5)
	near(fader.volume, 0.5, "the Music slider moves it")
	g:setVolume("Ambience", 0.1)
	near(fader.volume, 0.5, "the Ambience slider no longer does")
	-- another player's fader stays
	local q = inst("AudioPlayer", { group = "Effects" })
	g:consider(wire(q, e))
	g:regroup(p)
	truthy(g.faders[q].group == "Effects", "another player's fader is not moved")
	p.group = "Ambience"
	truthy(g:regroup(p) == 1 and g.groups.Ambience[fader] == true and g.groups.Music[fader] == nil, "untagged: back")
	near(fader.volume, 0.1, "and at Ambience's volume")
end)

-- Catches a node fed by two players (a zone's fader while a crossfade's tail plays): the fader follows a tag change on
-- either player, not only on the one the first Wire leads to.
test("mixer: a node fed by two players regroups on a tag change of either", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api, "Music")
	local pa, pb = inst("AudioPlayer", { group = "Ambience" }), inst("AudioPlayer", { group = "Effects" })
	local node, e = inst("AudioFader"), inst("AudioEmitter")
	g:consider(wire(pa, node))
	g:consider(wire(pb, node))
	g:consider(wire(node, e))
	local fader = made.faders[1]
	truthy(made.faders[2] == nil and fader ~= nil, "one fader for the node")
	pb.group = "Music"
	truthy(g:regroup(pb) == 1 and g.groups.Music[fader] == true, "the tag on one player moves the node's fader")
	pb.group = "Effects"
	truthy(g:regroup(pb) == 1 and g.groups.Music[fader] == nil, "its removal moves the fader out of music")
	pa.group = "Music"
	truthy(g:regroup(pa) == 1 and g.groups.Music[fader] == true, "a tag on the other player moves it too")
end)

-- Catches the hall's DJ fader (MusicDj and both decks' chains wired into one node, the deck first): the source's group
-- came from the first player found, so the whole output went to the deck's group (Ambience) and the Music slider did
-- not move it.
test("mixer: a node fed by an untagged deck first and a music player second is music", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api, "Music")
	local deck = inst("AudioPlayer", { group = "Ambience" })
	local deckChain, music = inst("AudioFilter"), inst("AudioPlayer", { group = "Music" })
	local node, e = inst("AudioFader"), inst("AudioEmitter")
	g:consider(wire(deck, deckChain))
	g:consider(wire(deckChain, node))
	g:consider(wire(music, node))
	g:consider(wire(node, e))
	local fader = made.faders[1]
	truthy(made.faders[2] == nil and g.groups.Music[fader] == true and fader.name == "MixerMusic", "the fader is music")
	g:setVolume("Music", 0.4)
	near(fader.volume, 0.4, "the Music slider moves it")
end)

-- Catches a player wired into a chain after its fader exists (a deck first, then the music player): the fader stayed
-- in the group the first player gave.
test("mixer: a music player wired into the node after its fader exists moves the fader to music", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api, "Music")
	local deck, music = inst("AudioPlayer", { group = "Ambience" }), inst("AudioPlayer", { group = "Music" })
	local node, e = inst("AudioFader"), inst("AudioEmitter")
	g:consider(wire(deck, node))
	g:consider(wire(node, e))
	local fader = made.faders[1]
	truthy(g.groups.Ambience[fader] == true, "the deck alone: Ambience")
	g:setVolume("Music", 0.25)
	g:setVolume("Ambience", 0.9)
	g:consider(wire(music, node))
	truthy(made.faders[2] == nil and g.groups.Music[fader] == true and g.groups.Ambience[fader] == nil, "moved")
	truthy(g.ours[fader] == "Music" and fader.name == "MixerMusic", "its records and name follow")
	near(fader.volume, 0.25, "it takes the music volume")
	deck.group = "Effects"
	truthy(g:regroup(deck) == 0 and g.groups.Music[fader] == true, "music still wins")
end)

test("mixer: a source that leaves the game takes its fader and filings with it", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local p, e = inst("AudioPlayer", { group = "Effects" }), inst("AudioEmitter")
	local w = wire(p, e)
	g:consider(w)
	local fader = made.faders[1]
	made.gone[p]()
	truthy(next(g.faders) == nil and g.ours[fader] == nil and g.ours[made.wires[1]] == nil, "the source's records go")
	truthy(next(g.groups.Effects) == nil, "the fader leaves its group")
	g:setVolume("Effects", 0.2)
	near(fader.volume, 1, "a gone fader is not set")
	-- the emitter and the wire go the same way
	made.gone[e]()
	truthy(g.into[e] == nil and g.targetOf[w] == nil, "the target's filing goes")
	made.gone[w]()
	truthy(g.hooked[w] == nil, "the wire is no longer watched")
	-- a late arrival still gets its group fader
	local q = inst("AudioPlayer", { group = "Effects" })
	g:consider(wire(q, inst("AudioEmitter")))
	near(made.faders[2].volume, 0.2, "a new fader takes the group's volume")
end)

test("mixer: a wire that leaves the game leaves no filing or wait", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local e = inst("AudioEmitter")
	local waiting, filed = wire(nil, e), wire(inst("AudioFader"), e)
	g:consider(waiting)
	g:consider(filed)
	truthy(g.pending[waiting] == true and g.into[e][filed] == true, "both are held")
	made.gone[waiting]()
	made.gone[filed]()
	truthy(next(g.pending) == nil and g.into[e] == nil and next(g.targetOf) == nil, "both are released")
end)

-- nothing outside the graph holds the instances, as with a server-built AudioPlayer on a client
test("mixer: faders survive a collection when only the graph holds their source", function()
	local api, _, inst, wire = mock()
	local reached = 0
	api.fader = function(source, group) -- unlike the mock's, keeps no reference to what it makes
		return { class = "AudioFader" }, { class = "Wire", from = source }
	end
	api.volume = function()
		reached += 1
	end
	local g = MixerGraph.new(api)
	local function arrive(n: number)
		for _ = 1, n do
			g:consider(wire(inst("AudioPlayer", { group = "Effects" }), inst("AudioEmitter")))
		end
	end
	arrive(5)
	local globals: { [string]: any } = _G -- the type definitions list only collectgarbage's "count" option
	globals.collectgarbage("collect")
	g:setVolume("Effects", 0.5)
	truthy(reached == 5, "the volume reached all five faders, reached " .. reached)
	truthy(count(g.faders) == 5 and count(g.groups.Effects) == 5, "all five are still held")
end)

-- every name a non-empty string, every table frozen
test("names: frozen names, each a non-empty string", function()
	local function walk(t, path: string)
		truthy(table.isfrozen(t), path .. " is frozen")
		for k, v in t do
			if type(v) == "table" then
				walk(v, path .. "." .. k)
			else
				truthy(type(v) == "string" and #v > 0, path .. "." .. k .. " is a name")
			end
		end
	end
	walk(SettingsNames, "SettingsNames")
end)

-- a setting's kind is the type of its value
test("kinds: the types of the values", function()
	truthy(type(0) == SettingsRules.KIND.Slider, "a volume is a number")
	truthy(type(false) == SettingsRules.KIND.Toggle, "a switch is a boolean")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
